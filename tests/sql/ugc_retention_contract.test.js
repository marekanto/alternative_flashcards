import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";

const preview = await readFile(
  new URL("../../supabase/retention/ugc_retention_preview.sql", import.meta.url),
  "utf8",
);
const apply = await readFile(
  new URL("../../supabase/retention/ugc_retention_apply.sql", import.meta.url),
  "utf8",
);
const runbook = await readFile(
  new URL("../../docs/UGC_RETENTION_RUNBOOK.md", import.meta.url),
  "utf8",
);
const inventory = await readFile(
  new URL("../../docs/APP_STORE_PRIVACY_INVENTORY.md", import.meta.url),
  "utf8",
);

const withoutComments = (sql) => sql.replace(/^\s*--.*$/gm, "");

test("preview is non-mutating and outputs counts only", () => {
  const sql = withoutComments(preview);
  assert.doesNotMatch(sql, /\b(INSERT|UPDATE|DELETE|TRUNCATE|ALTER|DROP|COMMIT|BEGIN|ROLLBACK)\b/i);
  assert.match(sql, /eligible_rows/);
  assert.match(sql, /reports_due|report_metadata_deletion|audit_action_deletion|suspension_reason_redaction|deck_moderation_reason_redaction/i);
  assert.doesNotMatch(sql, /SELECT\s+(?:r\.)?(?:details|resolution_notes|reason|metadata)\b/i);
});

test("preview and apply support explicit record-level dispute/legal holds", () => {
  for (const sql of [preview, apply]) {
    assert.match(sql, /'report'/);
    assert.match(sql, /'action'/);
    assert.match(sql, /'suspension_user'/);
    assert.match(sql, /'deck'/);
  }
  assert.match(preview, /manual_holds \(record_type, record_id\)/);
  assert.match(apply, /_ugc_retention_holds/);
  assert.match(apply, /PRIMARY KEY \(record_type, record_id\)/);
});

test("manual holds protect linked report, deck, suspension and audit records", () => {
  for (const sql of [preview, apply]) {
    assert.match(sql, /h\.record_type = 'deck' AND h\.record_id = r\.target_deck_id/);
    assert.match(sql, /h\.record_type = 'report' AND h\.record_id = a\.report_id::text/);
    assert.match(sql, /h\.record_type = 'suspension_user'[\s\S]*?a\.target_user_id::text[\s\S]*?a\.actor_id::text/);
    assert.match(sql, /h\.record_type = 'report'[\s\S]*?r\.id::text = h\.record_id[\s\S]*?d\.author_id = s\.user_id/);
    assert.match(sql, /h\.record_type = 'deck'[\s\S]*?d\.id::text = h\.record_id[\s\S]*?d\.author_id = s\.user_id/);
  }
});

test("report retention uses the final resolution timestamp and protects open cases", () => {
  assert.match(apply, /status IN \('resolved', 'dismissed'\)[\s\S]*?reviewed_at IS NOT NULL[\s\S]*?reviewed_at < now\(\) - interval '12 months'/);
  assert.match(apply, /status IN \('resolved', 'dismissed'\)[\s\S]*?reviewed_at IS NOT NULL[\s\S]*?reviewed_at < now\(\) - interval '24 months'/);
  assert.match(apply, /status IN \('open', 'in_review'\)/);
  assert.match(preview, /closed_reports_missing_reviewed_at/);
});

test("audit text is redacted at 12 months and audit rows expire at 24 months", () => {
  assert.match(apply, /UPDATE public\.ugc_moderation_actions a[\s\S]*?SET reason = NULL,[\s\S]*?metadata = '\{\}'::jsonb[\s\S]*?created_at < now\(\) - interval '12 months'/);
  assert.match(apply, /DELETE FROM public\.ugc_moderation_actions a[\s\S]*?created_at < now\(\) - interval '24 months'/);
  assert.match(apply, /FROM public\.ugc_deck_reports r[\s\S]*?r\.status IN \('open', 'in_review'\)/);
  assert.match(apply, /FROM public\.ugc_author_suspensions s[\s\S]*?s\.lifted_at IS NULL/);
});

test("suspension retention protects active suspensions and unresolved author reports", () => {
  assert.match(apply, /UPDATE public\.ugc_author_suspensions s[\s\S]*?lifted_at IS NOT NULL[\s\S]*?lifted_at < now\(\) - interval '12 months'/);
  assert.match(apply, /DELETE FROM public\.ugc_author_suspensions s[\s\S]*?lifted_at IS NOT NULL[\s\S]*?lifted_at < now\(\) - interval '24 months'/);
  assert.match(apply, /JOIN public\.ugc_deck_reports r[\s\S]*?d\.author_id = s\.user_id[\s\S]*?r\.status IN \('open', 'in_review'\)/);
});

test("deck moderation cleanup only redacts the note, never deck/card visibility or payload", () => {
  assert.match(apply, /UPDATE public\.shared_decks d[\s\S]*?SET moderation_reason = NULL[\s\S]*?moderated_at < now\(\) - interval '12 months'/);
  const sql = withoutComments(apply);
  assert.doesNotMatch(sql, /DELETE FROM public\.shared_decks/i);
  assert.doesNotMatch(sql, /UPDATE public\.shared_decks[\s\S]*?moderation_status\s*=/i);
  assert.doesNotMatch(sql, /UPDATE public\.shared_decks[\s\S]*?cards\s*=/i);
  for (const protectedTable of [
    "public.deck_copies",
    "public.profiles",
    "auth.users",
    "public.ugc_user_blocks",
    "public.ugc_community_acceptances",
  ]) {
    assert.doesNotMatch(sql, new RegExp(`(?:UPDATE|DELETE FROM)\\s+${protectedTable.replace(".", "\\.")}`, "i"));
  }
});

test("apply is rollback-first and contains no scheduler or destructive schema change", () => {
  const sql = withoutComments(apply);
  assert.match(sql, /^\s*BEGIN;/);
  assert.match(sql, /SELECT\s+action,[\s\S]*?affected_rows[\s\S]*?FROM _ugc_retention_results/);
  assert.match(sql, /ROLLBACK;\s*$/);
  assert.doesNotMatch(sql, /^\s*COMMIT\s*;/im);
  assert.doesNotMatch(sql, /CREATE EXTENSION|cron\.schedule|cron\.job/i);
  assert.doesNotMatch(sql, /\b(DROP TABLE|DROP COLUMN|TRUNCATE)\b/i);
  assert.match(runbook, /quarterly manual review and cleanup/i);
  assert.match(runbook, /pg_cron.*not installed/i);
});

test("approved inventory documents owner decision but keeps production implementation separate", () => {
  assert.match(runbook, /approved as the implementation basis on 6 December 2026/i);
  assert.match(runbook, /nothing has been run against production/i);
  assert.match(inventory, /## 13\. .*retention schedule/i);
  assert.match(inventory, /12 months/);
  assert.match(inventory, /24 months/);
});
