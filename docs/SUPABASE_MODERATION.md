# Supabase UGC moderation — deployment and operations

**Status:** production database foundation deployed and verified on 2026-12-05; in-app moderation UI also merged to main via PR #139; contact and operational response process still pending  
**Migrations:** `supabase/migrations/202612050001_ugc_moderation.sql`, `supabase/migrations/202612050002_ugc_private_visibility_helper.sql`, `supabase/migrations/202612050003_ugc_deck_copies_private_visibility_helper.sql`  
**Preflight:** `supabase/preflight/ugc_moderation_preflight.sql`  
**Owner decision:** retain the public shared-deck library and require moderator approval before publication.

## Production deployment record (2026-12-05)

The production project `alternativeflashcardsDB` (project ref `icwmcoxscwpswrhmfiht`) has the moderation database foundation deployed. The deployment was preceded by a verified local logical export of roles, schema and data. The verified application-table row counts before deployment were 50 `shared_decks`, 8 `deck_copies` and 4 `profiles`.

Applied migrations:
- `ugc_moderation_202612050001` — moderation schema, functions, triggers and RLS guards
- `ugc_private_visibility_helper_20261205` — moves the visibility policy helper behind a non-exposed `private` schema boundary and revokes direct public RPC execution
- `ugc_deck_copy_guard_private_helper_20261205` — routes the deck-copy insert guard through the private helper

The owner Auth account has been granted the moderator role. Runtime verification confirmed that the owner is recognized as a moderator and can read all 50 pending submissions; a regular authenticated account is not a moderator and cannot read another author's pending decks.

A transactional live smoke test passed for:
- new submissions defaulting to pending
- non-moderator denial from the moderation queue
- moderator approval and removal without deleting deck rows
- reporting, report review and resolution
- reciprocal user blocking and isolation from unrelated viewers
- approved-deck copy insertion and `copy_count` trigger increment
- author suspension preventing publication and hiding public decks, followed by restoration
- audit-history creation

All smoke-test fixtures were run inside a transaction ending in `ROLLBACK`; test accounts, decks, reports, blocks, copies, suspensions and audit rows were not persisted. Production data remains at 50 shared decks, 8 copies and 4 profiles. All 50 existing decks are now `pending` and require manual review before public visibility.

**Current product status (2026-12-05):** the database protections and in-app moderation UI are on `main` after PR #139; full CI runs #143 and #144 passed. Ordinary users see only approved public decks; pending/rejected/removed submissions are separated from the public catalogue. This does not complete App Store UGC readiness: production account/device verification, a published verified contact and an operational report-response process are still required. All 50 pre-existing decks were moved to `pending`; review them manually before treating the public library as populated.

## Moderation policy

AltCards uses a manual pre-publication review gate. A shared deck inserted after migration defaults to `pending`; it is not publicly visible or copyable until a moderator approves it. No automated moderation vendor, AI API, analytics, ads or recurring moderation cost is introduced.

All existing `shared_decks` rows and card payloads are preserved. When the migration adds the `moderation_status` column, existing rows receive `pending`; they appear in the moderator queue. The owner must review those rows and approve or reject them. The migration never silently republishes existing content and never deletes a deck.

The controls are separate:
- A user block is personal and reciprocal: once A blocks B, neither A nor B can see or copy the other's public decks. Other users remain unaffected; unblocking restores visibility for both accounts.
- A moderator suspension is global: it prevents new public submissions and hides that author's public decks from everyone until a moderator restores the author.
- Reports are private to moderators. Each report has a category, optional details, status and resolution; moderator actions are audit-logged.
- Rejection and removal change the moderation status; they do not hard-delete the deck/card payload.

## Apple App Review Guideline 1.2

Apple's current guideline requires UGC apps to provide a method for filtering objectionable material before it is posted, a reporting mechanism with timely response, the ability to block abusive users, and published developer contact information. The manual pending-review gate is the content-filtering mechanism; in-app reporting, personal blocking, the moderator queue/audit trail and a real published support contact must all be operational before submission.

Apple also has a separate **1.2.1 Creator Content** section. It says creator apps must let users identify content that exceeds the app's age rating and use verified or declared age to restrict underage users. It is not yet established whether AltCards' shared flashcard decks will be classified as creator content for this sub-rule. Until that is confirmed, the safe product boundary is to keep public decks within the app's final age rating. If higher-rated decks are to be allowed, add per-deck age labels and an age-based access gate before submission; do not silently ship mature content without that mechanism.

Official reference: https://developer.apple.com/app-store/review/guidelines/#user-generated-content

The repository cannot supply the actual publisher identity or support email. Those remain explicit owner inputs. A queue without an assigned person and a practical response process is not enough to claim timely moderation. The owner must also choose and publish an achievable report-response target and make sure someone actually monitors the queue; the code does not create an on-call process.

## What this migration changes

- Adds `moderation_status`, `moderation_submitted_at`, `moderated_at`, `moderated_by` and `moderation_reason` to `public.shared_decks`.
- Creates private tables for moderator roles, user blocks, deck reports, author suspensions and moderation-action history.
- Uses SECURITY DEFINER RPCs with a fixed search path for user and moderator actions.
- Adds **restrictive** RLS guards to narrow existing shared-deck reads/inserts/updates/deletes and deck-copy reads/inserts. It also adds narrowly scoped permissive SELECT and UPDATE policies for authenticated authors/moderators. Authors can see their own pending/rejected status and edit only their own deck content; the policies do not replace the project's existing policies.
- Restricts public reads to approved, non-suspended creators; applies per-viewer blocks; lets authors see their own submissions and moderators see the moderation queue.
- A database trigger prevents authors from forging moderator fields or self-approving. Editing the name, language or card payload of an approved deck automatically returns it to `pending` for another review. Authors cannot change technical fields such as the deck ID, creation timestamp or copy counter.
- The existing `on_deck_copied` trigger remains responsible for incrementing `copy_count`; the migration hardens its function search path and explicitly permits only this nested counter-only update through the moderation guard.
- A server-side copy guard allows copy relationships only for approved content owned by another user and visible to the current viewer; authors cannot copy their own pending submissions.
- Prevents direct API clients from setting a new shared deck to `approved`.

The migration includes a schema preflight and stops if key existing table/column assumptions do not hold or any moderation columns/tables already exist. This ensures old shared-deck rows receive a first-time `pending` default instead of retaining unknown historical approval. The standalone preflight query is read-only. Review its output first.

## Deployment sequence

1. Open the Supabase project used by AltCards and run `supabase/preflight/ugc_moderation_preflight.sql` in the SQL Editor.
2. Save/review the schema, RLS policies, foreign keys and row counts. Confirm `shared_decks.author_id`, `deck_copies.user_id` and `profiles.id` are UUIDs; confirm the fields referenced by the app exist. The live schema may currently allow NULL in the two ownership columns: verify their NULL counts are zero. The migration checks this again inside its transaction and then applies `NOT NULL`. Stop if any NULL is found or moderation columns/tables already exist.
3. Review the migration SQL. Do not apply it if the preflight differs from the assumptions or an existing policy has an unexpected effect. The migration is not self-authorizing and has not been run against the production database from this repository.
4. Production deployment completed on 2026-12-05: the base migration and the two follow-up private-helper migrations listed above were applied. For a fresh project, apply all three in filename order after the preflight.
5. The production owner moderator grant was completed on 2026-12-05. For a fresh project, in Supabase Dashboard → Authentication → Users, copy the owner account's UUID and grant the moderator role in the SQL Editor:

   ```sql
   INSERT INTO public.ugc_moderators (user_id)
   VALUES ('<OWNER_AUTH_USER_UUID>'::uuid)
   ON CONFLICT (user_id) DO NOTHING;

   SELECT public.ugc_is_moderator();
   ```

   Replace the placeholder with the owner's own Auth user UUID. Do not use an email address, place a user UUID in a migration, or expose moderator assignment in the ordinary client.
6. The production deployment was verified with authenticated role simulation and a transactional end-to-end smoke test using three existing non-moderator Auth accounts and the owner moderator account. All fixtures were rolled back. For a fresh project, create disposable test users A/B/C, one moderator account and a fresh pending deck, then run `tests/sql/ugc_moderation_verification.sql` after replacing its placeholders.
7. The database gate and #132 in-app UI integration are complete on `main`; full CI passed. Continue with #133 privacy/community documentation and owner/provider inputs. Do not claim App Store UGC readiness until production account/device checks, a published verified contact and a real report-response process are operational.

## RPC contract for the shared app

| RPC | Purpose | Authorization |
|---|---|---|
| `ugc_is_moderator()` | Check whether the current signed-in user is a moderator | Returns only the caller's own role state |
| `ugc_report_shared_deck(p_deck_id, p_reason, p_details)` | Submit a report; returns report UUID | Signed-in user; cannot report own deck; only approved public deck |
| `ugc_block_user(p_blocked_user_id)` | Block a creator | Signed-in user; cannot self-block |
| `ugc_unblock_user(p_blocked_user_id)` | Remove a personal block | Signed-in user; only their own block |
| `ugc_list_blocked_users()` | Return the caller's blocked user IDs/nicknames | Signed-in user; only own list |
| `ugc_get_moderation_queue()` | Return pending decks with card payload and report count | Moderator only |
| `ugc_get_moderation_reports()` | Return open/in-review reports | Moderator only |
| `ugc_mark_report_in_review(p_report_id, p_notes)` | Mark an open report as under review and write an audit event | Moderator only |
| `ugc_get_moderation_actions(p_limit)` | Return recent audit history (capped at 500 actions) | Moderator only |
| `ugc_moderate_shared_deck(p_deck_id, p_action, p_reason)` | Approve, reject or remove a deck | Moderator only; reject/remove require a reason |
| `ugc_resolve_deck_report(p_report_id, p_resolution, p_notes)` | Resolve or dismiss a report | Moderator only |
| `ugc_suspend_author(p_user_id, p_reason)` | Globally suspend an author's public contributions | Moderator only; reason required |
| `ugc_restore_author(p_user_id, p_reason)` | Restore an author's public contributions | Moderator only |

All moderation/private tables are denied direct access to `anon` and `authenticated`; clients use the RPCs. The visibility predicate used by RLS is `private.ugc_can_read_shared_deck` in the non-exposed `private` schema; do not call it as a client-facing RPC. Direct execution of the legacy public-schema implementation is revoked from `anon` and `authenticated`. The RLS helper functions are not a substitute for the underlying policies.

## Verification checklist

Use only disposable test decks and three disposable non-moderator accounts (A/B/C); use the owner account only as the temporary moderator fixture. Do not use the owner's only account to test account deletion.

1. With no moderator role, `ugc_is_moderator()` is false and calls to `ugc_get_moderation_queue()`, `ugc_get_moderation_reports()` and moderation-action RPCs fail with authorization error.
2. A signed-in author inserts a deck without a status. It receives `pending`; another non-moderator cannot read it through `shared_decks`.
3. The author can see their own pending status; the moderator sees the pending deck and its card payload in the review queue.
4. A client attempting to insert `moderation_status = 'approved'` is denied by RLS.
5. A normal author attempting to set `moderated_by`, `moderated_at` or `moderation_reason` cannot forge moderator metadata; editing an approved deck changes its status back to `pending`.
6. The moderator approves the deck. Other non-blocking users can read and copy it.
7. A user reports the deck. The report does not appear in ordinary table reads; the moderator can see it, resolve/dismiss it, and the audit log records the action.
8. User A blocks User B. B's approved decks disappear for A, A's approved decks disappear for B, and neither can create a `deck_copies` row for the other's deck. The same deck remains visible to User C. Unblocking restores visibility for both.
9. The moderator suspends User B. B cannot create public submissions and all B's public decks are hidden from A and C. Restoring B makes approved decks visible again.
10. Existing rows are all present, their card JSON is unchanged, and each starts as pending. The moderator reviews and approves only appropriate rows.
11. Copying an approved deck increments the existing `copy_count` through the `on_deck_copied` trigger; the moderation guard must not block that database-managed counter update.
12. A deck removed by moderation remains in the database with `moderation_status = 'removed'`; its content is no longer public.
13. The moderator can read the audit history; ordinary users cannot read moderation tables or call moderator-only RPCs.
14. RLS and RPC tests are repeated after any Supabase policy changes. Retain the preflight output and test result with the deployment record.

## Account deletion and moderation records

- User blocks cascade when either account is deleted.
- Author suspensions cascade when the target account is deleted.
- Report rows retain the deck/category/details but set `reporter_id` to null when the reporting account is deleted.
- Moderation action history is retained; `actor_id` and `target_user_id` are set to null when the associated Auth user is deleted.
- The exact retention period and whether report details need additional redaction are owner/legal decisions tracked in #133; do not claim indefinite retention as a settled policy.

## Rollback and recovery

Do not run a blanket `DROP POLICY`, `DROP TABLE` or `DROP COLUMN` rollback. That could remove unrelated policies or moderation/audit evidence.

If there is a release-blocking problem:
1. Roll back the app/UI deployment first so users no longer invoke new moderation RPCs. Keep the database guards and trigger active; this fails closed. The older app may show an incomplete/empty public library until a compatible UI is restored.
2. Review the saved preflight policy output and assess the issue before changing any database policies.
3. Do **not** drop the RLS guards alone as a routine rollback: the previous app does not understand `moderation_status`, and removing the guards would re-expose pending user content.
4. If the owner explicitly decides to restore the previous unmoderated behavior, prepare and review a separate emergency rollback migration that removes only this migration's six restrictive guards, the owner/moderator SELECT policy, and the `ugc_shared_decks_moderation_guard` trigger (plus its trigger function). Preserve all moderation columns, tables, reports and audit rows. Run a fresh policy check before applying it.
5. Keep existing rows and card payloads intact. Do not mass-set rows to approved or delete moderation/audit data as a rollback shortcut.
6. If moderation is later re-enabled, first review retained content, explicitly approve only appropriate rows, reapply the safeguards, and rerun the RLS verification before enabling the public-library UI.

The connected organization currently uses the Supabase Free plan. Free plan projects do not receive automatic daily database backups and cannot enable PITR. Before the first schema change, create a manual logical backup with the [Supabase CLI `db dump` command](https://supabase.com/docs/reference/cli/supabase-db-dump): export roles, schema and data to separate SQL files, keep the files off-project, and verify that they are readable. The CLI dump covers database roles/schema/data but not object bytes in Supabase Storage; check whether this project uses Storage and export those objects separately if relevant. Do not upgrade the plan or enable paid PITR for this task.
