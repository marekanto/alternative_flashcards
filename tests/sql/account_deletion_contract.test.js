import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";

const migration = await readFile(
  new URL("../../supabase/migrations/202612060001_secure_delete_user_account.sql", import.meta.url),
  "utf8",
);
const app = await readFile(new URL("../../index.html", import.meta.url), "utf8");

test("account deletion migration fails closed on schema drift", () => {
  assert.match(migration, /^--[\s\S]*?\nBEGIN;/);
  assert.match(migration, /to_regprocedure\('public\.delete_user_account\(\)'\)/);
  assert.match(migration, /to_regclass\('public\.app_states'\)/);
  assert.match(migration, /app_states[\s\S]*?user_id[\s\S]*?uuid/);
  assert.match(migration, /auth\.users[\s\S]*?id[\s\S]*?uuid/);
  assert.match(migration, /COMMIT;\s*$/);
  assert.doesNotMatch(migration, /\bDROP\s+TABLE\b/i);
  assert.doesNotMatch(migration, /\bTRUNCATE\b/i);
});

test("account deletion requires an authenticated caller and a fixed search path", () => {
  assert.match(migration, /SECURITY DEFINER/);
  assert.match(migration, /SET search_path = pg_catalog, public, auth, pg_temp/);
  assert.match(migration, /v_user_id uuid := auth\.uid\(\)/);
  assert.match(migration, /IF v_user_id IS NULL THEN[\s\S]*?ERRCODE = '42501'/);
  assert.match(migration, /DELETE FROM public\.app_states[\s\S]*?user_id = v_user_id/);
  assert.match(migration, /DELETE FROM auth\.users[\s\S]*?id = v_user_id/);
  assert.match(migration, /GET DIAGNOSTICS v_deleted_users = ROW_COUNT/);
  assert.match(migration, /v_deleted_users <> 1/);
});

test("account deletion RPC is executable only by authenticated users", () => {
  assert.match(
    migration,
    /REVOKE ALL ON FUNCTION public\.delete_user_account\(\)\s+FROM PUBLIC, anon, authenticated, service_role;/,
  );
  assert.match(
    migration,
    /GRANT EXECUTE ON FUNCTION public\.delete_user_account\(\)\s+TO authenticated;/,
  );
  assert.doesNotMatch(migration, /GRANT EXECUTE ON FUNCTION public\.delete_user_account\(\)[\s\S]*?TO anon/i);
  assert.doesNotMatch(migration, /GRANT EXECUTE ON FUNCTION public\.delete_user_account\(\)[\s\S]*?TO service_role/i);
});

test("failed account deletion leaves local profile and learning data untouched", () => {
  const start = app.indexOf("  async executeDeleteAccount(){");
  const end = app.indexOf("\n  }\n};", start);
  assert.ok(start >= 0 && end > start, "account deletion method must exist");
  const method = app.slice(start, end);
  const rpcError = method.indexOf("if(error)");
  const clearCache = method.indexOf("this.clearProfileCache(userId)");
  const clearLearningData = method.indexOf("localStorage.removeItem('altcards-v1')");
  assert.ok(rpcError >= 0 && clearCache > rpcError && clearLearningData > rpcError);
  const failureBranch = method.slice(rpcError, method.indexOf("this.clearProfileCache(userId)", rpcError));
  assert.doesNotMatch(failureBranch, /clearProfileCache|signOut|localStorage\.removeItem|this\.user=null|S=null/);
  assert.match(method, /auth\.signOut\(\{scope:'local'\}\)/);
  assert.match(method, /settings\.deleteFailed/);
  assert.match(method, /settings\.deleteLocalClearFailed/);
  assert.match(method, /localStorage\.removeItem\('altcards-v1'\)/);
});
