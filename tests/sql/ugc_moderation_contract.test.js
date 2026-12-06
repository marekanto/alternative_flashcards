import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";

const migration = await readFile(
  new URL("../../supabase/migrations/202612050001_ugc_moderation.sql", import.meta.url),
  "utf8",
);
const preflight = await readFile(
  new URL("../../supabase/preflight/ugc_moderation_preflight.sql", import.meta.url),
  "utf8",
);
const verification = await readFile(
  new URL("./ugc_moderation_verification.sql", import.meta.url),
  "utf8",
);
const privateHelper = await readFile(
  new URL("../../supabase/migrations/202612050002_ugc_private_visibility_helper.sql", import.meta.url),
  "utf8",
);
const deckCopiesHelper = await readFile(
  new URL("../../supabase/migrations/202612050003_ugc_deck_copies_private_visibility_helper.sql", import.meta.url),
  "utf8",
);
const publishMigration = await readFile(
  new URL("../../supabase/migrations/202612050004_ugc_publish_without_manual_approval.sql", import.meta.url),
  "utf8",
);
const publishVerification = await readFile(
  new URL("./ugc_publish_report_first_verification.sql", import.meta.url),
  "utf8",
);
const app = await readFile(new URL("../../index.html", import.meta.url), "utf8");
const docs = await readFile(
  new URL("../../docs/SUPABASE_MODERATION.md", import.meta.url),
  "utf8",
);

test("migration is transactional and preserves the existing shared-deck rows", () => {
  assert.match(migration, /^--[\s\S]*?\nBEGIN;/);
  assert.match(migration, /COMMIT;\s*$/);
  assert.match(migration, /ADD COLUMN IF NOT EXISTS moderation_status text NOT NULL DEFAULT 'pending'/);
  assert.doesNotMatch(migration, /\bDROP\s+TABLE\b/i);
  assert.doesNotMatch(migration, /\bDROP\s+COLUMN\b/i);
  assert.doesNotMatch(migration, /\bTRUNCATE\b/i);
  assert.doesNotMatch(migration, /\bDELETE\s+FROM\s+public\.shared_decks\b/i);
});

test("migration verifies the existing schema before changing it", () => {
  assert.match(migration, /to_regclass\('public\.shared_decks'\)/);
  assert.match(migration, /'shared_decks', 'author_id', 'uuid'/);
  assert.match(migration, /'deck_copies', 'user_id', 'uuid'/);
  assert.match(migration, /'profiles', 'id', 'uuid'/);
  assert.match(migration, /FROM public\.shared_decks WHERE author_id IS NULL/);
  assert.match(migration, /FROM public\.deck_copies WHERE user_id IS NULL/);
  assert.match(migration, /attname = 'id'[\s\S]*?attnotnull/);
  assert.match(migration, /ALTER COLUMN author_id SET NOT NULL/);
  assert.match(migration, /ALTER COLUMN user_id SET NOT NULL/);
  assert.match(migration, /'shared_decks', 'copy_count', 'integer'/);
  assert.match(migration, /'shared_decks', 'created_at', 'timestamp with time zone'/);
  assert.match(migration, /p_moderation_status IS DISTINCT FROM 'approved'/);
  assert.match(migration, /must be json or jsonb/);
  assert.match(migration, /moderation columns already exist/);
  assert.match(migration, /one or more ugc_.* tables already exist/);
  assert.match(preflight, /ugc_moderation_actions/);
  assert.match(preflight, /FROM pg_policies/);
  assert.match(preflight, /relrowsecurity/);
  assert.match(preflight, /shared_decks_null_author_id_count/);
  assert.match(preflight, /deck_copies_null_user_id_count/);
  assert.match(preflight, /row_count/);
});

test("all moderation operations are server-side SECURITY DEFINER RPCs", () => {
  const functions = [
    "ugc_is_moderator",
    "ugc_can_publish",
    "ugc_can_read_shared_deck",
    "ugc_report_shared_deck",
    "ugc_block_user",
    "ugc_unblock_user",
    "ugc_list_blocked_users",
    "ugc_get_moderation_queue",
    "ugc_get_moderation_reports",
    "ugc_get_moderation_actions",
    "ugc_mark_report_in_review",
    "ugc_moderate_shared_deck",
    "ugc_resolve_deck_report",
    "ugc_suspend_author",
    "ugc_restore_author",
  ];
  for (const name of functions) {
    const start = migration.indexOf(`FUNCTION public.${name}(`);
    assert.notEqual(start, -1, `missing function ${name}`);
    const next = migration.indexOf("$function$;", start);
    assert.notEqual(next, -1, `function ${name} has no closing dollar quote`);
    const body = migration.slice(start, next);
    assert.match(body, /SECURITY DEFINER/);
    assert.match(body, /SET search_path = pg_catalog, public, auth, pg_temp/);
  }
  assert.match(migration, /IF NOT public\.ugc_is_moderator\(\) THEN/);
  assert.match(migration, /author_id = auth\.uid\(\)/);
  assert.match(migration, /moderation_status = 'pending'/);
  assert.match(migration, /FUNCTION public\.ugc_enforce_shared_deck_moderation\(\)/);
  assert.match(migration, /NEW\.moderated_by := NULL/);
  assert.match(migration, /NEW\.moderation_reason := NULL/);
  assert.match(migration, /NEW\.moderation_status := 'pending'/);
  assert.match(migration, /pg_trigger_depth\(\) > 1/);
  assert.match(migration, /Only a deck title, language, and card content may be edited/);
  assert.match(migration, /REVOKE ALL ON FUNCTION public\.update_copy_count\(\) FROM PUBLIC, anon, authenticated/);
  assert.match(migration, /sd\.moderation_status = 'approved'/);
  assert.match(migration, /sd\.author_id <> auth\.uid\(\)/);
  assert.match(migration, /b\.blocker_id = p_author_id AND b\.blocked_user_id = auth\.uid\(\)/);
});

test("new policies are restrictive and existing policies are not dropped", () => {
  for (const policy of [
    "ugc_shared_decks_select_guard",
    "ugc_shared_decks_insert_guard",
    "ugc_shared_decks_update_guard",
    "ugc_shared_decks_delete_guard",
    "ugc_deck_copies_select_guard",
    "ugc_deck_copies_insert_guard",
  ]) {
    const start = migration.indexOf(`CREATE POLICY ${policy}`);
    assert.notEqual(start, -1, `missing policy ${policy}`);
    const end = migration.indexOf(";", start);
    assert.match(migration.slice(start, end), /AS RESTRICTIVE/);
  }
  assert.match(migration, /Restrictive policies narrow any pre-existing permissive policies/);
  assert.match(migration, /CREATE POLICY ugc_shared_decks_owner_select/);
  assert.match(migration, /CREATE POLICY ugc_shared_decks_owner_update/);
  assert.match(migration, /author_id = auth\.uid\(\) OR public\.ugc_is_moderator\(\)/);
  assert.match(migration, /WITH CHECK \(author_id = auth\.uid\(\) OR public\.ugc_is_moderator\(\)\)/);
});

test("private moderation tables deny direct client access", () => {
  for (const table of [
    "ugc_moderators",
    "ugc_user_blocks",
    "ugc_deck_reports",
    "ugc_author_suspensions",
    "ugc_moderation_actions",
  ]) {
    assert.match(migration, new RegExp(`ALTER TABLE public\\.${table} ENABLE ROW LEVEL SECURITY`));
    assert.match(migration, new RegExp(`REVOKE ALL ON TABLE public\\.${table} FROM anon, authenticated`));
  }
});

test("verification SQL rolls back its disposable-account changes", () => {
  assert.match(verification, /TEST_USER_A_UUID/);
  assert.match(verification, /TEST_USER_B_UUID/);
  assert.match(verification, /ROLLBACK;/);
  assert.match(verification, /ugc_can_read_shared_deck/);
  assert.match(verification, /copy_count = v_copy_count_before \+ 1/);
});

test("visibility helper is private and no client can invoke the public implementation", () => {
  assert.match(privateHelper, /CREATE SCHEMA IF NOT EXISTS private/);
  assert.match(privateHelper, /REVOKE ALL ON FUNCTION public\.ugc_can_read_shared_deck\(uuid, text\)\s+FROM PUBLIC, anon, authenticated/);
  assert.match(privateHelper, /USING \(private\.ugc_can_read_shared_deck/);
  assert.match(deckCopiesHelper, /private\.ugc_can_read_shared_deck/);
  assert.match(verification, /private\.ugc_can_read_shared_deck/);
  assert.doesNotMatch(verification, /public\.ugc_can_read_shared_deck/);
});


test("instant publishing migration requires rules acceptance and filters before publication", () => {
  assert.match(publishMigration, /^--[\s\S]*?\nBEGIN;/);
  assert.match(publishMigration, /COMMIT;\s*$/);
  assert.match(publishMigration, /CREATE TABLE public\.ugc_community_acceptances/);
  assert.match(publishMigration, /ENABLE ROW LEVEL SECURITY/);
  assert.match(publishMigration, /REVOKE ALL ON TABLE public\.ugc_community_acceptances FROM PUBLIC, anon, authenticated/);
  assert.match(publishMigration, /FUNCTION public\.ugc_accept_community_rules\(p_policy_version text\)/);
  assert.match(publishMigration, /p_policy_version IS DISTINCT FROM 'v1\.0-2026-12-05'/);
  assert.match(publishMigration, /FUNCTION private\.ugc_deck_submission_filter_reason/);
  assert.match(publishMigration, /unsafe_markup/);
  assert.match(publishMigration, /explicit_sexual_content/);
  assert.match(publishMigration, /direct_threat/);
  assert.match(publishMigration, /FUNCTION public\.ugc_can_publish\(\)[\s\S]*?ugc_community_acceptances/);
  assert.match(publishMigration, /NEW\.moderation_status := 'approved'/);
  assert.match(publishMigration, /private\.ugc_deck_submission_filter_reason\(NEW\.name, NEW\.lang, NEW\.cards\)/);
  assert.match(publishMigration, /ALTER COLUMN moderation_status SET DEFAULT 'approved'/);
  assert.match(publishMigration, /moderation_status = 'approved'/);
  assert.match(publishMigration, /REVOKE ALL ON FUNCTION private\.ugc_deck_submission_filter_reason/);
  assert.doesNotMatch(publishMigration, /UPDATE public\.shared_decks[\s\S]{0,100}SET moderation_status/i);
});

test("instant publishing verification is disposable and tests user reports/removal", () => {
  assert.match(publishVerification, /TEST_USER_A_UUID/);
  assert.match(publishVerification, /TEST_USER_B_UUID/);
  assert.match(publishVerification, /TEST_USER_C_UUID/);
  assert.match(publishVerification, /TEST_MODERATOR_UUID/);
  assert.match(publishVerification, /ugc_accept_community_rules/);
  assert.match(publishVerification, /v_status <> 'approved'/);
  assert.match(publishVerification, /UGC_FILTER_BLOCKED/);
  assert.match(publishVerification, /ugc_report_shared_deck/);
  assert.match(publishVerification, /ugc_block_user/);
  assert.match(publishVerification, /ugc_moderate_shared_deck/);
  assert.match(publishVerification, /ugc_suspend_author/);
  assert.match(publishVerification, /ROLLBACK;\s*$/);
});

test("report-led UI has no approval queue and exposes report removal only to moderators", () => {
  assert.doesNotMatch(app, /client\.rpc\('ugc_get_moderation_queue'\)/);
  assert.match(app, /ugc_accept_community_rules/);
  assert.match(app, /p_policy_version:'v1\.0-2026-12-05'/);
  assert.match(app, /limited automatic rules-based filter/);
  assert.match(app, /Other users can report it, and a moderator may remove it later/);
  assert.match(app, /function renderUgcModeratorPanel\(\)[\s\S]*?moderation\.reports/);
  assert.match(app, /isPublished \? ugcButton\(t\('moderation\.remove'\)/);
  assert.match(app, /ugcModerateDeck\(id, 'removed'\)/);
  assert.doesNotMatch(app, /Deck submitted for review\. It will be public after approval/);
});

test("runbook records the formal DSA notice route and remaining operational gates", () => {
  assert.match(docs, /does not itself collect all Article 16 notice fields or replace the separate formal channel/);
  assert.match(docs, /The owner confirmed on 6 Dec 2026 that a test from the deployed GitHub Pages form reached the approved mailbox/);
  assert.match(docs, /manual receipt acknowledgement/);
  assert.match(docs, /must still operationally test manual receipt acknowledgement/);
  assert.match(docs, /Article 16\(2\)\(c\) exception/);
  assert.match(docs, /server trigger publishes the deck immediately/);
  assert.match(docs, /limited server-side rules filter/);
});

test("deployment docs record live database status and retain release requirements", () => {
  assert.match(docs, /production database foundation deployed and verified/i);
  assert.match(docs, /review its output first/i);
  assert.match(docs, /published developer contact information/i);
});
