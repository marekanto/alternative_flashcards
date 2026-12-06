# Supabase UGC moderation — deployment and operations

**Status:** production database foundation deployed and verified (base moderation schema/RLS/RPCs); report-led instant-publication code and migration `202612050004` are merged to main via PR #151 (`815d6c3`); required CI and transactional rollback verification passed; production deployment of `202612050004` remains pending explicit owner approval.  
**Migrations:** `supabase/migrations/202612050001_ugc_moderation.sql`, `supabase/migrations/202612050002_ugc_private_visibility_helper.sql`, `supabase/migrations/202612050003_ugc_deck_copies_private_visibility_helper.sql`, `supabase/migrations/202612050004_ugc_publish_without_manual_approval.sql` (pending deploy)  
**Preflight:** `supabase/preflight/ugc_moderation_preflight.sql`  
**Owner decision:** retain the public shared-deck library but remove routine human pre-publication approval. New/edited decks publish immediately after a limited server-side rules filter; users can report decks and block creators; moderators can remove reported content and suspend repeat abusers.

## Production deployment record (2026-12-05)

The production project `alternativeflashcardsDB` (project ref `icwmcoxscwpswrhmfiht`) has the moderation database foundation deployed. The deployment was preceded by a verified local logical export of roles, schema and data. The verified application-table row counts before deployment were 50 `shared_decks`, 8 `deck_copies` and 4 `profiles`.

Applied migrations:
- `ugc_moderation_202612050001` — moderation schema, functions, triggers and RLS guards
- `ugc_private_visibility_helper_20261205` — moves the visibility policy helper behind a non-exposed `private` schema boundary and revokes direct public RPC execution
- `ugc_deck_copy_guard_private_helper_20261205` — routes the deck-copy insert guard through the private helper

The owner Auth account has been granted the moderator role. Runtime verification confirmed that the owner is recognized as a moderator; ordinary authenticated users cannot read private moderation data or invoke moderator-only RPCs.

A transactional live smoke test passed for:
- new submissions defaulting to pending
- non-moderator denial from the moderation queue
- moderator approval and removal without deleting deck rows
- reporting, report review and resolution
- reciprocal user blocking and isolation from unrelated viewers
- approved-deck copy insertion and `copy_count` trigger increment
- author suspension preventing publication and hiding public decks, followed by restoration
- audit-history creation

All smoke-test fixtures were run inside a transaction ending in `ROLLBACK`; test accounts, decks, reports, blocks, copies, suspensions and audit rows were not persisted. Production read-only verification on 5 Dec 2026 found 50 shared decks (all `approved`), 50 `deck_approved` audit actions, 8 copies and 4 profiles, with no report rows at that check. The new migration does not bulk-change these existing rows or card payloads.

**Current product status after PR #151 merge (5 Dec 2026):** the app code and migration for versioned Community Rules acceptance, limited deterministic filtering and automatic publication are on `main`; required CI and transactional rollback verification passed. The migration has not been applied to production, so the live database still uses the previous behavior. Existing 50 decks remain approved and must not be bulk-reset. The separate formal DSA Article 16 page was implemented in PR #155 and its production delivery to the owner mailbox was confirmed on 6 Dec 2026; the manual acknowledgement/decision/uploader-reasons workflow remains an operational release gate tracked in #133.

## Moderation policy

AltCards is moving to report-led moderation without routine human pre-publication approval. A new deck is published after the limited server-side rules filter passes and the author accepts the current Community Rules. A material edit is screened by the same filter. The filter is deterministic, local to the database, limited in scope and not an AI model or a guarantee that every violation is detected. No AI moderation vendor, API, analytics, ads or recurring moderation cost is introduced.

All existing `shared_decks` rows and card payloads are preserved. Follow-up migration `202612050004` changes the default and server trigger for new submissions/edits only; it performs no bulk update of existing rows.

The controls are separate:
- A user block is personal and reciprocal: once A blocks B, neither A nor B can see or copy the other's public decks. Other users remain unaffected; unblocking restores visibility for both accounts.
- A moderator suspension is global: it prevents new public submissions and hides that author's public decks from everyone until a moderator restores the author.
- Reports are private to moderators. Each report has a category, optional details, status and resolution; moderator actions are audit-logged.
- Removal changes the moderation status; it does not hard-delete the deck/card payload. Rejected status remains available for legacy rows but is no longer the normal publication workflow.

## Apple App Review Guideline 1.2

Apple's current guideline requires UGC apps to provide a method for filtering objectionable material before it is posted, a reporting mechanism with timely response, the ability to block abusive users, and published developer contact information. Apple does not state that a human must individually approve every deck. AltCards' selected mechanism is a limited deterministic server-side filter before publication, followed by user reporting, personal blocking, moderator removal/suspension and an operational response process. Filter sufficiency must be validated and remains subject to App Review; do not claim approval is guaranteed.

Apple also has a separate **1.2.1 Creator Content** section. It says creator apps must let users identify content that exceeds the app's age rating and use verified or declared age to restrict underage users. It is not yet established whether AltCards' shared flashcard decks will be classified as creator content for this sub-rule. Until that is confirmed, the safe product boundary is to keep public decks within the app's final age rating. If higher-rated decks are to be allowed, add per-deck age labels and an age-based access gate before submission; do not silently ship mature content without that mechanism.

Official reference: https://developer.apple.com/app-store/review/guidelines/#user-generated-content

Before release, publish the approved developer identity and **published developer contact information** through the public contact route. The owner is the assigned monitoring person and has selected an internal target of no more than 14 calendar days to acknowledge formal notices and communicate a reasoned handling decision with available redress. This target does not replace the DSA requirement to act without undue delay; urgent cases need faster triage. The formal Article 16 channel is implemented and its live form-to-mailbox delivery was owner-tested on 6 Dec 2026. Still test the manual receipt acknowledgement, reasoned decision/redress and (where applicable) Article 17 statement of reasons to an affected uploader. The published public contact route and general DSA Articles 11/12/14 contact-and-terms requirements remain release work. A generic report button alone is not sufficient.

## What this migration changes

- Adds `moderation_status`, `moderation_submitted_at`, `moderated_at`, `moderated_by` and `moderation_reason` to `public.shared_decks`.
- Creates private tables for moderator roles, user blocks, deck reports, author suspensions and moderation-action history.
- Uses SECURITY DEFINER RPCs with a fixed search path for user and moderator actions.
- Adds **restrictive** RLS guards to narrow existing shared-deck reads/inserts/updates/deletes and deck-copy reads/inserts. It also adds narrowly scoped permissive SELECT and UPDATE policies for authenticated authors/moderators. Authors can see their own pending/rejected status and edit only their own deck content; the policies do not replace the project's existing policies.
- Restricts public reads to approved, non-suspended creators; applies per-viewer blocks; lets authors see their own submissions and moderators see the moderation queue.
- A database trigger prevents authors from forging moderator fields or bypassing the rules filter. A materially edited public deck is rechecked by the same filter; if it passes, it remains public. Authors cannot change technical fields such as the deck ID, creation timestamp or copy counter.
- The existing `on_deck_copied` trigger remains responsible for incrementing `copy_count`; the migration hardens its function search path and explicitly permits only this nested counter-only update through the moderation guard.
- A server-side copy guard allows copy relationships only for published content owned by another user and visible to the current viewer; authors cannot create a copy relationship for their own deck.
- The follow-up publish migration lets only the server-side trigger set the published status after current rules acceptance and the deterministic filter; direct client-supplied moderation status remains overwritten by the trigger. This migration is merged but not yet deployed to the live project.

The base migration includes a schema preflight and stops if key existing table/column assumptions do not hold or moderation columns/tables already exist. The follow-up migration `202612050004` is additive and preflights that the base moderation objects exist and that the versioned acceptance table does not already exist. It does not reset or bulk-change existing deck statuses. Review the standalone read-only preflight and each migration before applying.

## Deployment sequence

1. Open the Supabase project used by AltCards and run `supabase/preflight/ugc_moderation_preflight.sql` in the SQL Editor. Review its output first; do not proceed if the live schema or row counts differ from the documented assumptions.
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
7. The base moderation database gate and report-led UI code are on `main`; PR #151 required CI and transactional rollback verification passed. The follow-up migration `202612050004` is still not deployed to production. Apply only after explicit owner approval and a fresh preflight; then run the production verification and test report-led publication with disposable accounts. Do not claim App Store UGC readiness until production behavior, a published verified contact and a real report-response process are operational.

## Current publish flow (follow-up migration 202612050004)

- Before first sharing, the client explicitly confirms the current Community Rules and calls `ugc_accept_community_rules('v1.0-2026-12-05')`. The acceptance table is private, with no direct client table privileges.
- `ugc_can_publish()` returns true only for the signed-in user with this current acceptance and no active author suspension.
- New submissions and material edits pass a deterministic database-side filter for a limited set of clearly unsafe markup and high-confidence prohibited patterns. It is not a comprehensive filter, not an AI classifier, and can produce false positives. A blocked submission must be corrected or raised via the support channel.
- If the filter passes, the server trigger publishes the deck immediately; a content edit to an already published deck remains public. Existing production rows are not mass-updated by the migration.
- The generic in-app report remains separate from the formal DSA Article 16 legal notice mechanism. The separate legal notice page is implemented in PR #155 and delivery-tested on 6 Dec 2026; see the updated status below.

## RPC contract for the shared app

| RPC | Purpose | Authorization |
|---|---|---|
| `ugc_is_moderator()` | Check whether the current signed-in user is a moderator | Returns only the caller's own role state |
| `ugc_accept_community_rules(p_policy_version)` | Record acceptance of the current Community Rules version | Signed-in user; only current fixed version accepted; private acceptance table is not directly exposed |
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

1. With no moderator role, `ugc_is_moderator()` is false and calls to `ugc_get_moderation_reports()` and moderation-action RPCs fail with authorization error.
2. A signed-in author without recorded acceptance cannot publish. After accepting the fixed current rules version, a normal valid deck passes the filter, is inserted as `approved` automatically and becomes visible/copyable to other permitted users.
3. An unauthorised client cannot directly insert `moderation_status = 'approved'` to bypass the server filter; the trigger overwrites status and verifies acceptance.
4. Unsafe markup, a high-confidence prohibited-content test string and a suspended author are rejected on insert. A benign educational/quoted example does not produce an unexpected false positive.
5. A material edit to a public deck passes the same filter and stays public; a blocked edit fails without changing the existing shared row or removing its earlier public version.
6. A user reports a public deck. The report is private; the moderator can see and resolve/dismiss it, and the audit log records the action. The moderator can remove the published deck with a reason.
7. User A blocks User B. B's public decks disappear for A, A's public decks disappear for B, and neither can create a `deck_copies` row for the other's deck. The same deck remains visible to User C. Unblocking restores visibility for both.
8. The moderator suspends User B. B cannot publish new decks or edit shared decks; all B's public decks are hidden from A and C. Restoring B makes previously public decks visible again.
9. Existing rows and card JSON remain unchanged; current production rows are not mass-reset by the follow-up migration.
10. Copying an approved deck increments the existing `copy_count` through the `on_deck_copied` trigger; the moderation guard must not block that database-managed counter update.
11. A deck removed by moderation remains in the database with `moderation_status = 'removed'`; its content is no longer public.
12. The moderator can read audit history; ordinary users cannot read moderation tables or call moderator-only RPCs.
13. RLS and RPC tests are repeated after any Supabase policy changes. Retain the preflight output and test result with the deployment record.


## DSA Article 16 notice-and-action status — updated 6 Dec 2026

The generic `ugc_report_shared_deck` RPC records a target deck, reason category, reporter account and optional details. It remains a community-report mechanism and does not itself collect all Article 16 notice fields or replace the separate formal channel. PR #155 implemented the public `dsa-notice.html` page, including exact electronic location, sufficiently substantiated explanation, notifier identity/contact subject to the narrow Article 16(2)(c) exception, and a good-faith statement. The owner confirmed on 6 Dec 2026 that a test from the deployed GitHub Pages form reached the approved mailbox. This verifies technical delivery only. The owner must still operationally test manual receipt acknowledgement, a reasoned decision and available redress, and an Article 17 statement of reasons to the affected uploader where required. Do not claim full DSA readiness until those steps and the other #133 release gates are complete (DSA Articles 16–17: https://eur-lex.europa.eu/eli/reg/2022/2065/oj/eng/).

The current Web3Forms account is on the Free plan. Its published documentation lists automatic autoresponder/receipt emails as a Pro-only feature. A form submission can notify the publisher's mailbox, but does not automatically email the notifier a receipt. The owner confirmed on 5 Dec 2026 that they will personally monitor the approved mailbox, manually acknowledge formal notices and communicate reasoned decisions/redress. The internal target is no more than 14 calendar days from notice submission for both receipt acknowledgement and the handling decision. This is an AltCards service target, not a statutory DSA deadline; the DSA standard is without undue delay, and urgent/clearly illegal content must be triaged sooner where appropriate. Track completion in #133.

## Manual formal-notice operations and response target

The owner personally monitors the approved Web3Forms Free mailbox. For each formal notice submitted through the dedicated electronic notice route, the operating target is to (1) acknowledge receipt and (2) communicate the reasoned handling decision and available redress within no more than **14 calendar days** of submission. This is an internal service target selected by the owner on 5 Dec 2026, not a statutory DSA deadline or permission to delay: Articles 16 and 17 require action/communications without undue delay, so urgent or clearly illegal content must be triaged and acted on sooner where appropriate. Where content is restricted or removed, provide the affected uploader with the applicable statement of reasons. Record submission date, acknowledgement date, decision date, outcome, reasons, notifier communication and redress route in the approved operational record, subject to the retention policy still to be selected. Test the complete process before public launch.

## Account deletion and moderation records

- User blocks cascade when either account is deleted.
- Author suspensions cascade when the target account is deleted.
- Report rows retain the deck/category/details but set `reporter_id` to null when the reporting account is deleted.
- Moderation action history is retained; `actor_id` and `target_user_id` are set to null when the associated Auth user is deleted.
- Owner approved the moderation/notice retention schedule on 6 Dec 2026 as the implementation basis. See docs/APP_STORE_PRIVACY_INVENTORY.md §13 and docs/UGC_RETENTION_RUNBOOK.md. Quarterly manual SQL preview/cleanup scripts are prepared; no production cleanup, schema migration or pg_cron scheduling has been executed.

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


## Dedicated formal notice page — implementation prepared, verification pending

A standalone public electronic-notice page, `dsa-notice.html`, is implemented in source. The app links to it from the always-available feedback/contact dialog, so a person can open it without signing in. The mobile build also copies the page into the Capacitor web assets.

The form requests:
- exact electronic location (URL or deck identifier);
- a sufficiently substantiated explanation of the alleged illegality;
- notifier name and email, except for the narrow statutory exception in DSA Article 16(2)(c) for information alleged to involve an offence referred to in Articles 3–7 of Directive 2011/93/EU;
- a good-faith statement that the information and allegations are accurate and complete.

It reuses the already configured Web3Forms Free endpoint. The Free plan does not send an automatic acknowledgement email. On successful provider acceptance, the page displays an on-screen message explaining that it is not an email receipt; the owner must manually acknowledge notices when an email address is supplied and send the reasoned decision/redress. The selected internal target remains no more than 14 calendar days for acknowledgement and decision/redress, without delaying urgent cases or replacing the DSA standard of acting without undue delay.

This is implementation evidence only, not a compliance conclusion. The technical form-delivery gate is complete: the owner submitted a non-sensitive test through the deployed GitHub Pages form and confirmed mailbox receipt on 6 Dec 2026. The manual acknowledgement/decision/uploader-reasons workflow still needs a practical exercise. Under the owner's confirmed micro-enterprise status, the Article 19 exemption means the Section 3 online-platform obligations (including Articles 20–23) are not current release gates unless the provider is designated a VLOP; Article 24(3) remains relevant if AltCards is an online platform. Legal basis, recordkeeping, retention, final service classification and the general Articles 11/12/14 contact-and-terms duties remain open in #133.

## UGC retention operations — owner-approved implementation basis (2026-12-06)

The owner approved the 12/24-month retention schedule as the implementation basis. The current schema contains free-text report details/resolution notes, moderation action reasons/metadata, suspension reasons and shared-deck moderation_reason; the operational scripts cover each of these fields and preserve core records only for the approved period.

- Read-only preview: supabase/retention/ugc_retention_preview.sql
- Rollback-first manual cleanup: supabase/retention/ugc_retention_apply.sql
- Quarterly operating procedure: docs/UGC_RETENTION_RUNBOOK.md
- Safety contract test: tests/sql/ugc_retention_contract.test.js

The scripts redact report and moderation free text after 12 months, delete closed report metadata and expired audit/suspension rows after 24 months, and redact aged shared-deck moderation notes without changing decks/cards/status. They protect open/in-review reports, active suspensions, linked actions and explicitly held record IDs. The apply script defaults to ROLLBACK and must not be changed to COMMIT until preview counts, backup and holds have been reviewed.

Production read-only verification on 6 Dec 2026 found zero eligible rows at the approved thresholds. The production database does not have pg_cron installed; this implementation selects quarterly manual execution and does not enable an extension or create a recurring job. No production cleanup or schema change has been performed. The public privacy policy must not claim that cleanup is operating until an actual committed run is recorded and provider-side retention is also verified.
