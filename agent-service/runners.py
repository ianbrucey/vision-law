"""AgentRunner — the runtime swap seam (chat-slice plan, O-12-2).

Laravel and the chat UI talk to ONE interface:

    run_turn(session_id, message, context) -> stream of events

Events are dicts: {"type": "token", "text": str}
                  {"type": "tool", "name": str, ...}
                  {"type": "done", "text": str}
                  {"type": "error", "code": str, "message": str}

Implementations:
  ClaudeAgentRunner — claude-agent-sdk (ClaudeSDKClient). Provider and
    model arrive ONLY through ClaudeAgentOptions(env=...) built from
    the service env; nothing about a provider is hardcoded. If the SDK
    is not installed or no provider key is configured, the runner
    yields a clean, labeled "agent not configured" error event — the
    service still boots and serves health.
  GoogleAdkRunner, ADK on Gemini, same interface. Model is env only
    (ADK_MODEL, default gemini-2.5-flash); the key lives in the
    service env as GOOGLE_API_KEY. Writing this class against the
    interface is the entire ADK swap; Laravel never changes.
"""

from __future__ import annotations

import asyncio
import os
from abc import ABC, abstractmethod
from typing import Any, AsyncIterator

from config import Settings
from tools import format_matters, list_my_matters

FRONT_DESK_SYSTEM_PROMPT = """You are Ross, the front-desk agent for Vision Law.

You are read-only reception: you help the user see across their own
matters — rollups, triage, what is due, what is waiting on them — and
you route them into a matter when they ask. You cannot open a case
file, change anything, draft, or file. When a request needs case work,
say so plainly and offer to route the user into that matter's
workspace instead.

You have one tool in this slice: list_my_matters, which returns the
matters the current user can access (title, number, status). Use it
whenever the user asks about their matters. Never invent matters,
deadlines, or case facts that did not come from a tool result or the
user. Keep answers short and concrete."""


# Grounding rules for the ADK runner (Ross design law, traceability).
# No retrieval is wired in this slice, so the instruction states that
# plainly: the agent must say when it does not have a fact, note it as
# a gap, and never invent a source, a citation, or a number.
ADK_INSTRUCTION = FRONT_DESK_SYSTEM_PROMPT + """

No document retrieval is connected in this slice. The only tool you
have is list_my_matters. No case documents, files, or databases are
available to you beyond that tool. If the user asks about a document,
a case fact, a deadline, or a matter detail that did not come from a
tool result or from the user in this conversation, say plainly that
you do not have that information and note it as a gap. Never invent
a source, a citation, a document, a date, or a number. Never claim
you retrieved something you did not retrieve. When you are unsure,
say so in plain words, for example certain, likely, or uncertain,
and never state confidence as a percentage or a number."""


def not_configured_event(reason: str) -> dict[str, Any]:
    return {
        "type": "error",
        "code": "agent_not_configured",
        "message": f"Agent not configured: {reason}",
    }


def _unavailable_event() -> dict[str, Any]:
    """The single product line a failed turn may surface.

    No error detail ever leaves the runner: the caller sees only
    this line, whatever went wrong underneath.
    """
    return {
        "type": "error",
        "code": "agent_turn_failed",
        "message": "Ross isn't available right now, please try again later.",
    }


class AgentRunner(ABC):
    """The swap seam. One turn in, an event stream out."""

    name: str = "base"

    def __init__(self, settings: Settings) -> None:
        self.settings = settings

    @property
    @abstractmethod
    def configured(self) -> bool:
        """True when this runner can actually serve a turn."""

    @abstractmethod
    async def run_turn(
        self,
        session_id: str,
        message: str,
        context: dict[str, Any],
    ) -> AsyncIterator[dict[str, Any]]:
        """Yield token/tool/done/error events for one turn."""
        yield {}  # pragma: no cover — abstract
        raise NotImplementedError


class ClaudeAgentRunner(AgentRunner):
    """Claude Agent SDK runner. Provider/model are env only."""

    name = "claude"

    def __init__(self, settings: Settings) -> None:
        super().__init__(settings)
        self._sdk_error: str | None = None
        try:
            import claude_agent_sdk  # noqa: F401
        except Exception as exc:  # noqa: BLE001 — missing SDK is a state, not a crash
            self._sdk_error = f"claude-agent-sdk is not installed ({exc})"

    @property
    def configured(self) -> bool:
        return self._sdk_error is None and self.settings.provider_configured

    @property
    def unconfigured_reason(self) -> str:
        if self._sdk_error is not None:
            return self._sdk_error
        if not self.settings.provider_configured:
            return (
                "no provider key in the agent service env "
                "(ANTHROPIC_AUTH_TOKEN / ANTHROPIC_API_KEY is empty). "
                "Add one via secure entry on the server and restart "
                "visionlaw-agent.service."
            )
        return "unknown"

    async def run_turn(
        self,
        session_id: str,
        message: str,
        context: dict[str, Any],
    ) -> AsyncIterator[dict[str, Any]]:
        if not self.configured:
            yield not_configured_event(self.unconfigured_reason)
            return

        # Imports stay lazy so the module loads (and health serves)
        # even when the SDK is absent.
        from claude_agent_sdk import (  # type: ignore[import-not-found]
            ClaudeAgentOptions,
            ClaudeSDKClient,
            create_sdk_mcp_server,
            tool,
        )

        settings = self.settings
        user_id = str(context.get("user_id") or "")

        @tool(
            "list_my_matters",
            "List the matters the current user can access "
            "(title, number, status). Read-only.",
            {},
        )
        async def _list_my_matters(args: dict[str, Any]) -> dict[str, Any]:
            payload = await asyncio.to_thread(
                list_my_matters,
                laravel_internal_url=settings.laravel_internal_url,
                internal_token=settings.internal_token,
                user_id=user_id,
            )
            return {
                "content": [
                    {"type": "text", "text": format_matters(payload)}
                ]
            }

        brain_tools = create_sdk_mcp_server(
            name="visionlaw",
            version="0.1.0",
            tools=[_list_my_matters],
        )

        options = ClaudeAgentOptions(
            system_prompt=FRONT_DESK_SYSTEM_PROMPT,
            mcp_servers={"visionlaw": brain_tools},
            allowed_tools=["mcp__visionlaw__list_my_matters"],
            env=dict(settings.provider_env),
            resume=session_id or None,
        )

        full_text = ""
        try:
            async with ClaudeSDKClient(options=options) as client:
                await client.query(message)
                async for sdk_message in client.receive_response():
                    for event in self._events_from_sdk_message(sdk_message):
                        if event.get("type") == "token":
                            full_text += str(event.get("text", ""))
                        yield event
        except Exception as exc:  # noqa: BLE001 — surface, never crash the stream
            yield {
                "type": "error",
                "code": "agent_turn_failed",
                "message": f"The agent turn failed: {exc}",
            }
            return

        yield {"type": "done", "text": full_text}

    @staticmethod
    def _events_from_sdk_message(sdk_message: Any) -> list[dict[str, Any]]:
        """Map SDK message blocks to our token/tool events.

        Defensive by design: unknown block shapes are ignored rather
        than crashing the stream.
        """
        events: list[dict[str, Any]] = []
        content = getattr(sdk_message, "content", None)
        if isinstance(content, str):
            if content:
                events.append({"type": "token", "text": content})
            return events
        if not isinstance(content, list):
            return events
        for block in content:
            text = getattr(block, "text", None)
            if isinstance(text, str) and text:
                events.append({"type": "token", "text": text})
                continue
            name = getattr(block, "name", None)
            if isinstance(name, str) and name:
                events.append({"type": "tool", "name": name})
        return events


class GoogleAdkRunner(AgentRunner):
    """ADK runner on Gemini, behind the same AgentRunner interface.

    Model is env only: ADK_MODEL, default gemini-3.5-flash.
    gemini-2.5-flash is retired for new users (404 on generateContent);
    gemini-3.8-flash was over capacity (503) at verification 2026-11-22. The key is read by the google-genai
    client from GOOGLE_API_KEY in the service env; this code never
    reads, prints, or stores the key value itself.

    No retrieval is wired in this slice: the only tool is the
    read-only list_my_matters. The instruction tells the model to say
    plainly when it does not have a fact, to note it as a gap, and
    never to invent a source, a citation, or a number. Sessions live
    in ADK InMemorySessionService, so history lasts for the life of
    the service process and does not survive a restart.
    """

    name = "google_adk"

    _APP_NAME = "vision-law"
    _DEFAULT_MODEL = "gemini-3.5-flash"

    def __init__(self, settings: Settings) -> None:
        super().__init__(settings)
        self._model = (
            os.environ.get("ADK_MODEL", self._DEFAULT_MODEL).strip()
            or self._DEFAULT_MODEL
        )
        self._adk_error: str | None = None
        self._session_service: Any = None
        try:
            from google.adk.sessions import InMemorySessionService

            self._session_service = InMemorySessionService()
        except Exception as exc:  # noqa: BLE001: missing ADK is a state
            self._adk_error = f"google-adk is not installed ({exc})"

    @property
    def configured(self) -> bool:
        return self._adk_error is None and bool(os.environ.get("GOOGLE_API_KEY"))

    @property
    def unconfigured_reason(self) -> str:
        if self._adk_error is not None:
            return self._adk_error
        return (
            "no provider key in the agent service env "
            "(GOOGLE_API_KEY is empty). Add one via secure entry on "
            "the server and restart visionlaw-agent.service."
        )

    async def run_turn(
        self,
        session_id: str,
        message: str,
        context: dict[str, Any],
    ) -> AsyncIterator[dict[str, Any]]:
        if not self.configured:
            yield _unavailable_event()
            return

        settings = self.settings
        user_id = str(context.get("user_id") or "")
        adk_user_id = user_id or "anonymous"
        adk_session_id = session_id or "default"

        def _list_my_matters() -> dict[str, Any]:
            """List the matters the current user can access (title, number, status). Read-only."""
            return list_my_matters(
                laravel_internal_url=settings.laravel_internal_url,
                internal_token=settings.internal_token,
                user_id=user_id,
            )

        full_text = ""
        runner: Any = None
        try:
            # Imports stay lazy so the module loads (and health serves)
            # even when ADK is absent.
            from google.adk.agents import LlmAgent
            from google.adk.agents.run_config import RunConfig, StreamingMode
            from google.adk.runners import Runner
            from google.genai import types

            agent = LlmAgent(
                name="ross",
                model=self._model,
                instruction=ADK_INSTRUCTION,
                tools=[_list_my_matters],
            )
            runner = Runner(
                agent=agent,
                app_name=self._APP_NAME,
                session_service=self._session_service,
            )
            try:
                session = await self._session_service.get_session(
                    app_name=self._APP_NAME,
                    user_id=adk_user_id,
                    session_id=adk_session_id,
                )
            except Exception:  # noqa: BLE001: no session yet is normal
                session = None
            if session is None:
                await self._session_service.create_session(
                    app_name=self._APP_NAME,
                    user_id=adk_user_id,
                    session_id=adk_session_id,
                )
            run_config = RunConfig(streaming_mode=StreamingMode.SSE)
            new_message = types.Content(
                role="user", parts=[types.Part(text=message)]
            )
            async for event in runner.run_async(
                user_id=adk_user_id,
                session_id=adk_session_id,
                new_message=new_message,
                run_config=run_config,
            ):
                for call in event.get_function_calls():
                    yield {"type": "tool", "name": str(call.name)}
                content = event.content
                if content is None:
                    continue
                try:
                    is_final = bool(event.is_final_response())
                except Exception:  # noqa: BLE001: older ADK without the method
                    is_final = False
                for part in content.parts or []:
                    text = getattr(part, "text", None)
                    if isinstance(text, str) and text:
                        if is_final and full_text:
                            # The final event repeats the full streamed
                            # text. Keep only a genuinely new tail.
                            if text == full_text:
                                continue
                            if text.startswith(full_text):
                                tail = text[len(full_text):]
                                if tail:
                                    full_text += tail
                                    yield {"type": "token", "text": tail}
                                continue
                        full_text += text
                        yield {"type": "token", "text": text}
        except Exception:  # noqa: BLE001: surface, never crash the stream
            yield _unavailable_event()
            return
        finally:
            if runner is not None:
                try:
                    await runner.close()
                except Exception:  # noqa: BLE001: close is best effort
                    pass

        if not full_text.strip():
            yield _unavailable_event()
            return

        yield {"type": "done", "text": full_text}


class GlmAdkRunner(AgentRunner):
    """ADK runner on GLM via LiteLLM (Z.ai), behind the same AgentRunner interface.

    Model is env only: GLM_MODEL, default glm-4.7-flash; base URL env
    GLM_API_BASE, default https://api.z.ai/api/paas/v4; key env
    ZHIPUAI_API_KEY in the service env. The key is read by LiteLLM from
    the passed api_key; this code never reads, prints, or stores the
    key value itself.

    Thinking is disabled (extra_body thinking type disabled): with
    thinking on, GLM-4.7 Flash streams its internal reasoning as
    visible text, so Ross would show his thinking to the user.
    Verified in scratch 2026-11-23: thinking on leaks reasoning into
    the answer; thinking off gives a clean short answer, and the
    list_my_matters tool call works through LiteLLM.
    """

    name = "glm_adk"

    _APP_NAME = "vision-law"
    _DEFAULT_MODEL = "glm-4.7-flash"
    _DEFAULT_API_BASE = "https://api.z.ai/api/paas/v4"

    def __init__(self, settings: Settings) -> None:
        super().__init__(settings)
        self._model = (
            os.environ.get("GLM_MODEL", self._DEFAULT_MODEL).strip()
            or self._DEFAULT_MODEL
        )
        self._api_base = (
            os.environ.get("GLM_API_BASE", self._DEFAULT_API_BASE).strip()
            or self._DEFAULT_API_BASE
        )
        self._api_key = os.environ.get("ZHIPUAI_API_KEY", "").strip()
        self._adk_error: str | None = None
        self._session_service: Any = None
        try:
            from google.adk.sessions import InMemorySessionService

            self._session_service = InMemorySessionService()
        except Exception as exc:  # noqa: BLE001: missing ADK is a state
            self._adk_error = f"google-adk is not installed ({exc})"

    @property
    def configured(self) -> bool:
        return self._adk_error is None and bool(self._api_key)

    @property
    def unconfigured_reason(self) -> str:
        if self._adk_error is not None:
            return self._adk_error
        return (
            "no provider key in the agent service env "
            "(ZHIPUAI_API_KEY is empty). Add one via secure entry on "
            "the server and restart visionlaw-agent.service."
        )

    async def run_turn(
        self,
        session_id: str,
        message: str,
        context: dict[str, Any],
    ) -> AsyncIterator[dict[str, Any]]:
        if not self.configured:
            yield _unavailable_event()
            return

        settings = self.settings
        user_id = str(context.get("user_id") or "")

        def _list_my_matters() -> dict[str, Any]:
            """List the matters the current user can access (title, number, status). Read-only."""
            return list_my_matters(
                laravel_internal_url=settings.laravel_internal_url,
                internal_token=settings.internal_token,
                user_id=user_id,
            )

        full_text = ""
        runner: Any = None
        try:
            from google.adk.agents import LlmAgent
            from google.adk.agents.run_config import RunConfig, StreamingMode
            from google.adk.models.lite_llm import LiteLlm
            from google.adk.runners import Runner
            from google.genai import types

            model = LiteLlm(
                model=f"openai/{self._model}",
                api_base=self._api_base,
                api_key=self._api_key,
                extra_body={"thinking": {"type": "disabled"}},
            )
            agent = LlmAgent(
                name="ross",
                model=model,
                instruction=ADK_INSTRUCTION,
                tools=[_list_my_matters],
            )
            runner = Runner(
                agent=agent,
                app_name=self._APP_NAME,
                session_service=self._session_service,
            )
            adk_user_id = user_id or "anonymous"
            adk_session_id = session_id or "default"
            try:
                session = await self._session_service.get_session(
                    app_name=self._APP_NAME,
                    user_id=adk_user_id,
                    session_id=adk_session_id,
                )
            except Exception:  # noqa: BLE001: no session yet is normal
                session = None
            if session is None:
                await self._session_service.create_session(
                    app_name=self._APP_NAME,
                    user_id=adk_user_id,
                    session_id=adk_session_id,
                )
            run_config = RunConfig(streaming_mode=StreamingMode.SSE)
            new_message = types.Content(
                role="user", parts=[types.Part(text=message)]
            )
            async for event in runner.run_async(
                user_id=adk_user_id,
                session_id=adk_session_id,
                new_message=new_message,
                run_config=run_config,
            ):
                for call in event.get_function_calls():
                    yield {"type": "tool", "name": str(call.name)}
                content = event.content
                if content is None:
                    continue
                try:
                    is_final = bool(event.is_final_response())
                except Exception:  # noqa: BLE001: older ADK without the method
                    is_final = False
                for part in content.parts or []:
                    text = getattr(part, "text", None)
                    if isinstance(text, str) and text:
                        if is_final and full_text:
                            if text == full_text:
                                continue
                            if text.startswith(full_text):
                                tail = text[len(full_text):]
                                if tail:
                                    full_text += tail
                                    yield {"type": "token", "text": tail}
                                continue
                        full_text += text
                        yield {"type": "token", "text": text}
        except Exception:  # noqa: BLE001: surface, never crash the stream
            yield _unavailable_event()
            return
        finally:
            if runner is not None:
                try:
                    await runner.close()
                except Exception:  # noqa: BLE001: close is best effort
                    pass

        if not full_text.strip():
            yield _unavailable_event()
            return

        yield {"type": "done", "text": full_text}


def make_runner(settings: Settings) -> AgentRunner:
    if settings.runner in ("google", "google_adk", "adk"):
        return GoogleAdkRunner(settings)
    if settings.runner in ("glm", "glm_adk", "zai"):
        return GlmAdkRunner(settings)
    return ClaudeAgentRunner(settings)
