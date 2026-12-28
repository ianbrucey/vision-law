{{--
    home/_frontdesk.blade.php — Spec 012: the front-desk chat panel on the
    app home (Variant A of the chat-placement mockup; front-desk routing
    flow per design/mockups/front-desk-routing-mockup.html).

    A Glass/Aurora surface scoped under .ga. Since the Spec 012 home
    redesign (2026-11-04) it sits in the dashboard grid as the primary
    surface, first in the document order (Spec 015 chat grid); the
    dashboard shell (layouts/dashboard) loads the workspace
    stylesheet and this panel's script, and every style lives in
    resources/css/workspace.css under .ga.
    Doors 2/3 exemption: recorded alongside the workspace exemption in
    docs/UI_Standards.md (same design system, same component library; door 1
    still applies — tokens only, no raw hex here).

    The desk conversation is live (chat slice, 2026-11-05): sends persist
    server-side and stream the agent's reply via resources/js/frontdesk.js
    and the /front-desk endpoints; product copy only is ever rendered —
    no preview/sample/wiring commentary (Ian's standing rule, 2026-11-05).
    The thread renders the persisted front-desk conversation, loaded from
    GET /front-desk/conversation; when there are no messages it shows the
    greeting and a plain hint, and no hard-coded exchange renders as
    history (Spec 015).

    Re-base (Spec 015, 015-D07): the header pills and the route card
    render from <x-vs.*> (pill, checkpoint) on the 013 token layer; the
    composer and the thread stay .ga (015-O02). The thinking indicator
    (three dots + "Ross is thinking…", walkthrough item 1, 2026-11-29)
    is styled in resources/css/app.css, not workspace.css, because
    workspace.css is frozen for the Ticket 6 scope; it uses the
    dashboard's own --ga-* tokens.
    The matter-route card: $routeMatter is the user's first accessible
    matter, assembled by HomeController from the same Matter::accessibleBy
    scope as the rest of this page (read-only; no new query, no grant
    bypass). When the user has no accessible matter, the card renders a
    plain empty state with no live link and no session state.

    "Open in workspace" performs the no-refresh handoff IN PLACE (plain DOM
    state, the passkey.js pattern): the header swaps to the matter, the
    position strip appears, the carried excerpt pins, and an in-matter
    message lands — all without leaving /home. "Open the full workspace"
    is the real route.

    Expects: $user, $routeMatter (Matter|null).
--}}
@php
    $fdInitials = collect(explode(' ', (string) ($user->name ?? '')))
        ->filter()
        ->take(2)
        ->map(fn (string $part): string => strtoupper(substr($part, 0, 1)))
        ->implode('');
@endphp

<section class="ga ga-frontdesk mb-6" data-ga-frontdesk aria-label="Front desk — agent chat">
    {{-- ============ State 1: the front desk (general chat) ============ --}}
    <div data-fd-state="desk">
        <div class="ga-fd-head">
            <span class="ga-avatar" aria-hidden="true">{{ $fdInitials === '' ? '?' : $fdInitials }}</span>
            <div class="ga-fd-titlewrap">
                <div class="ga-fd-title">Front desk</div>
                <div class="ga-fd-sub">Agent · all matters — your day, your calendar, any case</div>
            </div>
            <x-vs.pill tone="ghost">General chat</x-vs.pill>
            <x-vs.pill tone="ghost">Vision Law</x-vs.pill>
        </div>

        <div class="ga-chat" data-fd-thread>
            <div class="ga-msg ga-agent" data-fd-greeting>
                <div class="ga-who">Agent · Front desk</div>
                Morning. Ask me about any matter, your calendar, or what&rsquo;s waiting on you — or just tell me what&rsquo;s on your mind. Out here I can look across your cases, but I can&rsquo;t open one or change anything.
            </div>
            <p class="ga-dash-empty" data-fd-empty>Ask about your day, your calendar, or any matter.</p>

            @if ($routeMatter)
                <x-vs.checkpoint title="Likely matter" state="awaiting" data-fd-routecard>
                    <div>{{ $routeMatter->title }}</div>
                    <div>{{ $routeMatter->matter_number }} · your most recently updated matter.</div>
                    <x-slot:actions>
                        <x-vs.button variant="primary" type="button" data-fd-open>Open in workspace</x-vs.button>
                        <x-vs.button variant="ghost" type="button" data-fd-dismiss>Not this one</x-vs.button>
                    </x-slot:actions>
                </x-vs.checkpoint>
            @else
                <x-vs.checkpoint title="Likely matter" state="awaiting">
                    <div>No matters yet</div>
                    <div>When a matter matches your conversation, it will appear here with a button to open its workspace.</div>
                </x-vs.checkpoint>
            @endif
        </div>
    </div>

    @if ($routeMatter)
        {{-- ============ State 2: in the matter, without leaving /home ============ --}}
        <div data-fd-state="session" hidden>
            <div class="ga-fd-head">
                <button type="button" class="ga-fd-backbtn" data-fd-back>&larr; Front desk</button>
                <div class="ga-fd-titlewrap">
                    <div class="ga-fd-title">{{ $routeMatter->title }}</div>
                    <div class="ga-fd-sub">{{ $routeMatter->matter_number }} · workspace session</div>
                </div>
                <x-vs.pill tone="ok">In session</x-vs.pill>
            </div>

            <div class="ga-chat" data-fd-thread>
                <div class="ga-sysmsg">You entered the workspace session</div>
                <a class="ga-fd-openfull" href="{{ route('matters.workspace', $routeMatter) }}">Open the full workspace &rarr;</a>
            </div>
        </div>
    @endif

    {{-- ============ Composer (shared by both states) ============ --}}
    <form class="ga-composer" data-fd-form data-ga-voice>
        <textarea rows="1" data-fd-input placeholder="Ask about any matter, or anything…" aria-label="Message the agent"></textarea>
        <div class="ga-composer-strip">
            <label class="ga-ghostbtn" title="Attach a document">
                &plus;
                <input type="file" class="ga-fileinput" data-fd-file>
            </label>
            <span class="ga-composer-hint">Enter &crarr; to send</span>
            <button type="button" class="ga-ghostbtn" data-ga-mic title="Voice input" aria-label="Voice input">🎙</button>
            <button type="submit" class="ga-sendtext" data-fd-send aria-label="Send message">&uarr;</button>
            {{-- Walkthrough item 1 (2026-11-29): Stop ends the in-flight
                 reply (resources/js/frontdesk.js, root.__fdStop). Hidden
                 until a turn is in flight; the square is the stop glyph. --}}
            <button type="button" class="ga-ghostbtn ga-fd-stop" data-fd-stop hidden aria-label="Stop reply" title="Stop reply">&#9632;</button>
        </div>
        {{-- Voice mode recording bar (Spec 012): swapped in for the field
             + strip by resources/js/voice.js while recording. --}}
        <div class="ga-recbar" data-ga-recbar hidden>
            <div class="ga-rec-main" data-ga-rec-main>
                <button type="button" class="ga-ghostbtn ga-rec-trash" data-ga-rec-trash title="Discard recording" aria-label="Discard recording">🗑</button>
                <div class="ga-rec-wave" data-ga-rec-wave aria-hidden="true"></div>
                <span class="ga-rec-timer" data-ga-rec-timer>0:00</span>
                <button type="button" class="ga-rec-stop" data-ga-rec-stop title="Stop and transcribe" aria-label="Stop and transcribe"><i></i></button>
                <button type="button" class="ga-sendtext" data-ga-rec-send aria-label="Send message">&uarr;</button>
            </div>
            <div class="ga-rec-busy" data-ga-rec-busy hidden>Transcribing&hellip;</div>
            <div class="ga-rec-error" data-ga-rec-error hidden>
                <span class="ga-rec-errormsg" data-ga-rec-errormsg></span>
                <button type="button" class="ga-rec-retry" data-ga-rec-retry>Retry</button>
                <button type="button" class="ga-ghostbtn ga-rec-trash" data-ga-rec-discard title="Discard recording" aria-label="Discard recording">🗑</button>
            </div>
        </div>
    </form>
</section>
