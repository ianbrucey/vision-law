<?php

namespace Tests\Feature;

use App\Models\ChatMessage;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Helpers\FixtureLoader;
use Tests\TestCase;

/**
 * Spec 015 dashboard chat grid verdicts (00-brief.md §4).
 *
 * G-01: the chat grid is first in reading order on /home.
 * G-02: the thread renders the persisted front-desk conversation, or
 *   an honest empty state, and no hard-coded sample exchange renders.
 * G-03: covered by FrontDeskChatTest::test_unconfigured_agent_error_persists_no_fake_reply
 *   (cited, not duplicated): a failed turn renders only the product
 *   line and persists no fake reply.
 * G-04: drill-in links land in the matter workspace for an authorized
 *   user and are denied for an unauthorized user.
 * G-05: no dev or meta text on the rendered /home.
 *
 * Fixtures: specs/010-app-home/04-fixtures.json via
 * FixtureLoader::loadHomeFixtures(), the same canonical graph as the
 * Spec 010 home verdicts. The persisted messages are seeded from
 * specs/015-dashboard-chat-grid/04-fixtures.json.
 */
class DashboardChatGridTest extends TestCase
{
    use RefreshDatabase;

    private FixtureLoader $loader;

    protected function setUp(): void
    {
        parent::setUp();

        $this->loader = FixtureLoader::loadHomeFixtures();
    }

    /** G-01: the chat grid is first in reading order on /home. */
    public function test_dashboard_chat_grid_is_first(): void
    {
        $admin = $this->loader->user('user-home-admin');

        $html = (string) $this->actingAs($admin)->get(route('app.home'))
            ->assertOk()
            ->getContent();

        $chatPos = strpos($html, '<section class="ga-dash-chat" data-dash-panel="chat"');
        $contentPos = strpos($html, 'class="ga-dash-content"');
        $todayPos = strpos($html, 'data-dash-panel="today"');

        $this->assertTrue($chatPos !== false, 'chat grid section missing from /home');
        $this->assertTrue($contentPos !== false, 'content section missing from /home');
        $this->assertTrue($todayPos !== false, 'today section missing from /home');
        $this->assertTrue(
            $chatPos < $contentPos,
            'chat grid is not first in the document order (content precedes it)'
        );
        $this->assertTrue(
            $chatPos < $todayPos,
            'chat grid is not first in the document order (today precedes it)'
        );

        // The composer is present on the page, in the chat grid.
        $this->assertStringContainsString('data-fd-form', $html, 'composer missing from /home');
        $composerPos = strpos($html, 'data-fd-form');
        $this->assertTrue($composerPos !== false && $chatPos < $composerPos, 'composer is not inside the chat grid');

        // The phone stack follows the document order (the 820px layout
        // is block layout; the mobile gate renders with scripts stripped,
        // so DOM order is the visual stack order). AppHomeMobileTest
        // still runs unmodified and pins the 390px render.
        $this->assertTrue(
            $chatPos < $contentPos && $contentPos < strpos($html, 'Recent activity'),
            'phone stack does not read chat, then content'
        );
    }

    /** G-02: the thread renders the persisted conversation. */
    public function test_dashboard_thread_renders_persisted_conversation(): void
    {
        $attorney = $this->loader->user('user-home-attorney');

        // Seed the persisted thread: one user message and one assistant
        // answer, from the Spec 015 fixtures.
        $created = $this->actingAs($attorney)->getJson('/front-desk/conversation')->assertOk();
        $conversationId = $created->json('conversation.id');
        $this->assertNotEmpty($conversationId, 'conversation was not created');

        ChatMessage::create([
            'conversation_id' => $conversationId,
            'sequence' => 1,
            'role' => ChatMessage::ROLE_USER,
            'content' => 'What do I have going on today?',
        ]);
        ChatMessage::create([
            'conversation_id' => $conversationId,
            'sequence' => 2,
            'role' => ChatMessage::ROLE_ASSISTANT,
            'content' => 'Two things are due and one reminder is still unacknowledged. The engagement letter for Harborview Lease Renewal is overdue, and the renewal notice for the same matter is due today. Open Harborview Lease Renewal to see both.',
        ]);

        // The conversation endpoint returns the seeded messages in
        // sequence; this is the thread source the grid renders.
        $this->actingAs($attorney)->getJson('/front-desk/conversation')
            ->assertOk()
            ->assertJsonPath('messages.0.role', 'user')
            ->assertJsonPath('messages.0.content', 'What do I have going on today?')
            ->assertJsonPath('messages.1.role', 'assistant')
            ->assertJsonPath('messages.1.content', 'Two things are due and one reminder is still unacknowledged. The engagement letter for Harborview Lease Renewal is overdue, and the renewal notice for the same matter is due today. Open Harborview Lease Renewal to see both.');

        // The rendered page carries none of the removed sample content.
        $this->actingAs($attorney)->get(route('app.home'))
            ->assertOk()
            ->assertDontSee('Sunset Skate')
            ->assertDontSee('opposing counsel check-in')
            ->assertDontSee('gray-zone claim call')
            ->assertDontSee('Two things on the calendar and one flag')
            ->assertDontSee('Stage 10 of 14')
            ->assertDontSee('Claim 1 computes');
    }

    /** G-02: an empty thread shows the greeting and the hint, nothing faked. */
    public function test_dashboard_empty_thread_shows_greeting_and_hint(): void
    {
        $admin = $this->loader->user('user-home-admin');

        $this->actingAs($admin)->get(route('app.home'))
            ->assertOk()
            ->assertSee('data-fd-greeting', false)
            ->assertSee('data-fd-empty', false)
            ->assertSee('Ask about your day, your calendar, or any matter.')
            ->assertDontSee('Sunset Skate')
            ->assertDontSee('opposing counsel check-in')
            ->assertDontSee('gray-zone claim call')
            ->assertDontSee('Two things on the calendar and one flag');
    }

    /** G-04: drill-in links land in the workspace, denied for the unauthorized. */
    public function test_dashboard_drill_in_links_land_in_workspace(): void
    {
        $admin = $this->loader->user('user-home-admin');
        $viewer = $this->loader->user('user-home-viewer');
        $matter = $this->loader->matter('matter-h1');

        // The authorized user sees the route card link to the matter
        // workspace, and following it lands on the workspace.
        $html = (string) $this->actingAs($admin)->get(route('app.home'))
            ->assertOk()
            ->getContent();
        $workspaceUrl = route('matters.workspace', $matter);
        $this->assertStringContainsString('href="'.$workspaceUrl.'"', $html, 'route card link to the workspace missing from /home');
        $this->actingAs($admin)->get($workspaceUrl)->assertOk();

        // Matter cards link to their matter pages.
        $this->assertStringContainsString('href="'.route('matters.show', $matter).'"', $html, 'matter card link missing from /home');

        // The grant-less viewer sees no workspace link on /home, and
        // following the route directly is denied (404, never leaking
        // the matter's existence).
        $viewerHtml = (string) $this->actingAs($viewer)->get(route('app.home'))
            ->assertOk()
            ->getContent();
        $this->assertStringNotContainsString('href="'.$workspaceUrl.'"', $viewerHtml, 'workspace link leaked to a user without access');
        $this->actingAs($viewer)->get($workspaceUrl)->assertNotFound();
    }

    /** G-05: no dev or meta text on the rendered /home. */
    public function test_dashboard_no_dev_or_meta_text(): void
    {
        $admin = $this->loader->user('user-home-admin');

        $this->actingAs($admin)->get(route('app.home'))
            ->assertOk()
            ->assertDontSee('SYNTHETIC')
            ->assertDontSee('PLACEHOLDER')
            ->assertDontSee('mockup')
            ->assertDontSee('lorem')
            ->assertDontSee('TODO')
            ->assertDontSee('Glass / Aurora')
            ->assertDontSee('not wired');
    }
}
