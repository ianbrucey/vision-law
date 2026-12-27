# Runtime Decision Addendum — 2026-11-14

**Decision (Ian, 2026-11-14):** Google ADK is adopted as the presumptive agent-runtime destination for Vision Systems, subject to a confirming spike. This supersedes in part the 2026-11-05 decision (O-12-2, Claude Agent SDK first, ADK stub only).

**Basis:** Justice's comparison report, "Agent Framework Comparison: Anthropic Agent SDK vs Google ADK (and the Rest)," dated November 13, 2026, prepared for Ian and filed alongside this addendum as `AGENT_SDK_VS_ADK_COMPARISON.md`. Core grounds: model-agnostic runtime (government procurement cannot assume Claude-only), built-in evaluation tooling (the platform's grounding and citation accuracy claims must be provable), structured session/state/memory services (the open tenancy question is a hosting question), and a real deployment story that includes self-hosting in containers.

**What does not change:**
- The AgentRunner interface remains the seam. Laravel, the UI, and the Brain API and tool contracts are untouched by this decision.
- The Claude Agent SDK runner stays built and runnable. It is the spike's baseline and the fallback if the spike fails.
- The Laravel document spine (ingestion, OCR, page-anchored store, audit, retention) is unchanged; the report's greenfield stack suggestions (FastAPI, Next.js, Temporal) are not adopted by this decision.
- Spec 013 (Vision Systems UI and landing) remains the build front. No production ADK implementation starts before the spike confirms and Ian makes the tenancy call.
- Hosted Chinese models remain plumbing-test only, sample data only, per the 2026-11-05 ruling.

**What the spike must confirm** (brief: `adk-spike-brief.md` in this folder): ADK behind the AgentRunner contract end-to-end; Claude reachable and reliable as a model inside ADK; model swap by configuration only; database-backed sessions surviving restart; a working evalset; and findings that feed the tenancy decision.

**Roles:** Zuri drafts the spike brief and executes the spike. Justice reviews the brief and appends concerns before Ian approves it. Ian approves the brief and makes the final runtime commitment after the spike reports.
