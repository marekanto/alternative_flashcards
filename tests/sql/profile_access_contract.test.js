import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";

const migration = await readFile(
  new URL("../../supabase/migrations/202612050005_profiles_least_privilege.sql", import.meta.url),
  "utf8",
);
const app = await readFile(new URL("../../index.html", import.meta.url), "utf8");
const verification = await readFile(
  new URL("./profiles_access_verification.sql", import.meta.url),
  "utf8",
);

test("profile access migration is transactional and fails closed on schema drift", () => {
  assert.match(migration, /^--[\s\S]*?\nBEGIN;/);
  assert.match(migration, /COMMIT;\s*$/);
  assert.match(migration, /profiles.*shared_decks/s);
  assert.match(migration, /RLS must be enabled on profiles and shared_decks/);
  assert.match(migration, /private\.ugc_can_read_shared_deck\(uuid,text\)/);
  assert.doesNotMatch(migration, /\bDROP\s+TABLE\b/i);
  assert.doesNotMatch(migration, /\bDELETE\s+FROM\s+public\.profiles\b/i);
  assert.doesNotMatch(migration, /\bTRUNCATE\b/i);
});

test("profile SELECT is column-limited and no longer globally enumerable", () => {
  assert.match(migration, /REVOKE SELECT ON TABLE public\.profiles FROM PUBLIC, anon, authenticated/);
  assert.match(migration, /REVOKE SELECT \(id, nickname, created_at\)/);
  assert.match(migration, /GRANT SELECT \(id, nickname\) ON TABLE public\.profiles TO anon, authenticated/);
  assert.match(migration, /DROP POLICY IF EXISTS "Public profiles are viewable by everyone"/);
  assert.match(migration, /CREATE POLICY profiles_select_own[\s\S]*?TO authenticated[\s\S]*?auth\.uid\(\)[\s\S]*?= id/);
  assert.match(migration, /CREATE POLICY profiles_select_visible_deck_authors[\s\S]*?TO anon, authenticated/);
  assert.match(migration, /sd\.moderation_status = 'approved'/);
  assert.match(migration, /private\.ugc_can_read_shared_deck\(sd\.author_id, sd\.moderation_status\)/);
});

test("application only selects the profile columns it needs", () => {
  assert.match(app, /from\('profiles'\)\.select\('id,nickname'\)\.eq\('id',this\.user\.id\)/);
  assert.match(app, /from\('profiles'\)\.select\('id,nickname'\)\.in\('id', profileIds\)/);
  assert.doesNotMatch(app, /from\('profiles'\)\.select\('\*'\)/);
});

test("verification checklist covers owner, visible authors, blocks and unrelated profiles", () => {
  for (const phrase of [
    "anon",
    "authenticated",
    "created_at",
    "profiles_select_visible_deck_authors",
    "approved public deck",
    "reciprocal block",
    "owner_can_read_own_pending_submission",
    "owner_can_read_own_rejected_submission",
    "blocked_author_cannot_read_viewer_profile",
    "unrelated profile",
  ]) assert.ok(verification.includes(phrase), `missing verification case: ${phrase}`);
});
