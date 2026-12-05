import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";

const app = await readFile(new URL("../index.html", import.meta.url), "utf8");
const start = app.indexOf("// ============ LIBRARY & UGC MODERATION ============");
const end = app.indexOf("// ============ STATS ============", start);
assert.notEqual(start, -1, "moderation UI section must exist");
assert.notEqual(end, -1, "moderation UI section must have a closing boundary");
const ui = app.slice(start, end);

test("public library explicitly lists approved decks only", () => {
  assert.match(ui, /from\('shared_decks'\)[\s\S]*?\.eq\('moderation_status', 'approved'\)/);
  assert.match(ui, /from\('shared_decks'\)[\s\S]*?\.eq\('author_id', userId\)/);
  assert.match(ui, /function renderUgcSubmissions\(\)/);
  assert.match(ui, /function ugcStatusLabel\(status\)/);
  assert.match(app, /moderation\.status\.pending/);
  assert.match(app, /moderation\.status\.rejected/);
  assert.match(ui, /moderation\.reasonForDecision/);
});

test("users can report decks and manage reciprocal creator blocks through server RPCs", () => {
  for (const rpc of [
    "ugc_report_shared_deck",
    "ugc_block_user",
    "ugc_unblock_user",
    "ugc_list_blocked_users",
  ]) {
    assert.ok(app.includes("'" + rpc + "'") || app.includes("rpc('" + rpc + "'"), "missing " + rpc);
  }
  assert.match(ui, /p_deck_id:\s*String\(deckId\)/);
  assert.match(ui, /p_blocked_user_id:\s*userId/);
  assert.match(ui, /data-lib-report/);
  assert.match(ui, /data-lib-block/);
  assert.match(ui, /data-lib-unblock/);
  assert.match(ui, /catch \(error\)[\s\S]*?ugc-report-error/);
});

test("moderator UI is report-led and does not require a pre-publication approval queue", () => {
  assert.match(ui, /client\.rpc\('ugc_is_moderator'\)/);
  assert.match(ui, /_libIsModerator = !moderatorResult\.error && moderatorResult\.data === true/);
  for (const rpc of [
    "ugc_get_moderation_reports",
    "ugc_get_moderation_actions",
    "ugc_moderate_shared_deck",
    "ugc_mark_report_in_review",
    "ugc_resolve_deck_report",
    "ugc_suspend_author",
    "ugc_restore_author",
  ]) {
    assert.ok(app.includes("'" + rpc + "'") || app.includes("rpc('" + rpc + "'"), "missing " + rpc);
  }
  assert.doesNotMatch(ui, /client\.rpc\('ugc_get_moderation_queue'\)/);
  assert.doesNotMatch(ui, /ugcButton\(t\('moderation\.approve'\)/);
  assert.match(ui, /data-ugc-mod/);
  assert.match(ui, /ugcModerateDeck\(id, 'removed'\)/);
  assert.match(ui, /isPublished \? ugcButton\(t\('moderation\.remove'\)/);
  assert.match(ui, /p_resolution:resolution/);
  assert.match(ui, /p_user_id:userId/);
});

test("all newly introduced moderation labels include Polish, English and Spanish", () => {
  for (const key of [
    "moderation.mySubmissions",
    "moderation.reportTitle",
    "moderation.reportSent",
    "moderation.guidelines",
    "moderation.moderator",
    "moderation.suspend",
    "moderation.restore",
    "moderation.status.pending",
    "moderation.status.approved",
    "moderation.status.rejected",
    "moderation.status.removed",
  ]) {
    const entry = app.split("\n").find(line => line.includes("'" + key + "':"));
    assert.ok(entry && entry.includes("pl:'") && entry.includes("en:'") && entry.includes("es:'"), key + " must have pl/en/es text");
  }
});

test("user-generated content is escaped before it is inserted into moderation UI", () => {
  assert.match(ui, /esc\(deck\.name/);
  assert.match(ui, /esc\(report\.deck_name/);
  assert.match(ui, /esc\(report\.details/);
  assert.match(ui, /esc\(action\.reason/);
});

test("moderation actions show server and network failures instead of claiming success", () => {
  assert.match(ui, /if \(error\) \{/);
  assert.match(ui, /toast\(t\('moderation\.error'\)/);
  assert.match(ui, /modal\.querySelector\('#ugc-report-error'\)\.textContent/);
  assert.match(ui, /button\.disabled = false/);
  assert.match(ui, /loadUgcLibrary\(Sync\.user\.id\)/);
});

test("a server-side copy denial rolls back the optimistic local deck and cards", () => {
  assert.match(app, /S\.decks = S\.decks\.filter\(deck => deck\.id !== newDeckId\)/);
  assert.match(app, /S\.cards = S\.cards\.filter\(card => card\.deck !== newDeckId\)/);
  assert.match(app, /return t\(\x27library\.copyFailed\x27\) \+ \x27: \x27 \+ e3\.message/);
});

test("sharing accepts the versioned Community Rules and describes immediate publication", () => {
  assert.match(app, /ugc_accept_community_rules/);
  assert.match(app, /p_policy_version:'v1\.0-2026-12-05'/);
  assert.match(app, /Deck published in the public library\./);
  assert.match(app, /Publish \{n\} now\?/);
  assert.match(app, /const confirmation = t\('moderation\.rulesText'\)/);
  assert.match(app, /Opublikować talię/);
  assert.match(app, /moderation\.filterBlocked/);
  assert.match(app, /moderation\.acceptRulesError/);
  assert.match(app, /limited automatic rules-based filter/);
});

test("public sharing and edits are not described as requiring human pre-approval", () => {
  assert.match(app, /becomes public immediately after a limited automatic rules-based filter/);
  assert.doesNotMatch(app, /Every new or edited deck is manually reviewed/);
  assert.doesNotMatch(app, /will be visible after approval/);
});
