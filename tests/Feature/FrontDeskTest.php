<?php

namespace Tests\Feature;

use App\Models\Matter;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Helpers\FixtureLoader;
use Tests\TestCase;

/**
 * Spec 012 — the front-desk chat panel on the app home (Variant A).
 *
 * The panel renders the front-desk conversation on /home, wired live
 * since the chat slice (persistence covered by FrontDeskChatTest). The
 * matter-route card proposes the user's first accessible matter
 * (HomeController's accessibleBy scope, read-only) and links the real
 * workspace route. Rendered text is product copy only — no preview,
 * sample, or wiring commentary anywhere on the panel (2026-11-05).
 *
 * Spec 015: the thread renders the persisted conversation, or the
 * greeting plus a plain hint when there is none. No hard-coded sample
 * exchange, rollup, or carried excerpt renders as history.
 */
class FrontDeskTest extends TestCase
{
    use RefreshDatabase;

    private function htmlHeaders(): array
    {
        return ['Accept' => 'text/html'];
    }

    public function test_home_renders_front_desk_with_route_card_bound_to_accessible_matter(): void
    {
        $loader = FixtureLoader::loadMatterFixtures();
        $attorney = $loader->user('user-attorney');

        // The card binds the first matter in the same scope/order the
        // HomeController assembles for the My matters module.
        $expected = Matter::query()
            ->accessibleBy($attorney)
            ->orderByDesc('updated_at')
            ->orderByDesc('id')
            ->first();
        $this->assertNotNull($expected);

        $response = $this->actingAs($attorney)
            ->get('/home', $this->htmlHeaders());

        $response->assertOk();
        // The panel and its front-desk thread: the greeting and the
        // honest empty state. No hard-coded exchange renders as
        // history (Spec 015).
        $response->assertSee('Front desk', false);
        $response->assertSee('General chat', false);
        $response->assertSee('data-fd-greeting', false);
        $response->assertSee('Ask about your day, your calendar, or any matter.', false);
        $response->assertDontSee('What do I have going on today?', false);
        $response->assertDontSee('Calendar · today', false);
        $response->assertDontSee('Needs attention', false);
        $response->assertDontSee('Sunset Skate', false);
        $response->assertDontSee('gray-zone', false);
        // No dev/meta commentary is rendered (Ian's standing rule).
        $response->assertDontSee('Sample preview', false);
        $response->assertDontSee('UX preview', false);
        $response->assertDontSee('ga-chat-note', false);
        $response->assertDontSee('Sample routing', false);
        // The suggestion chips above the composer are gone (removed
        // 2026-11-05 at Ian's direction) — the desk takes typed input.
        $response->assertDontSee('data-fd-chip', false);
        $response->assertDontSee('due this week?', false);
        $response->assertDontSee('List my matters', false);
        $response->assertDontSee('Anything waiting on me?', false);
        // The route card binds the real accessible matter.
        $response->assertSee('Likely matter', false);
        $response->assertSee(e($expected->title), false);
        $response->assertSee(e($expected->matter_number), false);
        $response->assertSee('data-fd-open', false);
        // The in-place session state is rendered (hidden) with the real
        // link to the full workspace. The carried excerpt and the
        // fabricated position are gone (Spec 015).
        $response->assertSee('In session', false);
        $response->assertDontSee('Brought from front desk', false);
        $response->assertSee('Open the full workspace', false);
        $response->assertSee('href="'.route('matters.workspace', $expected).'"', false);
        // The panel does not displace the spec 010 dashboard modules.
        $response->assertSee('My matters', false);
    }

    public function test_front_desk_falls_back_to_empty_state_without_accessible_matter(): void
    {
        $loader = FixtureLoader::loadMatterFixtures();
        $viewer = $loader->user('user-viewer'); // org has matters; no grants

        $this->assertSame(
            0,
            Matter::query()->accessibleBy($viewer)->count(),
            'Fixture premise: the viewer can access no matters.'
        );

        $response = $this->actingAs($viewer)
            ->get('/home', $this->htmlHeaders());

        $response->assertOk();
        $response->assertSee('Front desk', false);
        // Graceful fallback: a plain empty-state card (no "sample"
        // wording), no live link, and no session state rendered at all.
        $response->assertSee('No matters yet', false);
        $response->assertSee('When a matter matches your conversation', false);
        $response->assertDontSee('Sample matter', false);
        $response->assertDontSee('data-fd-open', false);
        $response->assertDontSee('Brought from front desk', false);
        $response->assertDontSee('Open the full workspace', false);
    }

    public function test_front_desk_requires_authentication(): void
    {
        $this->get('/home', $this->htmlHeaders())
            ->assertRedirect('/login');
    }

    public function test_composer_carries_stop_button_and_send_hook(): void
    {
        $loader = FixtureLoader::loadMatterFixtures();
        $attorney = $loader->user('user-attorney');

        $response = $this->actingAs($attorney)
            ->get('/home', $this->htmlHeaders());

        $response->assertOk();
        // Walkthrough item 1 (2026-11-29): the composer carries a Stop
        // button, hidden until a turn is in flight, and the Send button
        // hook the script disables while a reply is in flight. The
        // thinking indicator itself is built by frontdesk.js at send
        // time (three dots + "Ross is thinking…"), not server-rendered.
        $response->assertSee('data-fd-stop', false);
        $response->assertSee('aria-label="Stop reply"', false);
        $response->assertSee('title="Stop reply"', false);
        $response->assertSee('data-fd-send', false);
    }
}
