# AltCards UGC retention runbook

**Owner decision:** the 12/24-month retention schedule was approved as the implementation basis on 6 December 2026.  
**Implementation state:** SQL preview and rollback-first cleanup scripts are prepared on a feature branch; nothing has been run against production.  
**Execution mode:** quarterly manual review and cleanup. No scheduled job is configured.

## Production facts checked read-only on 6 December 2026

- Production database is PostgreSQL 17.11.
- Production migration history currently contains the base UGC moderation migrations 202612050001–202612050003. The report-first publication migration 202612050004 and profile least-privilege migration 202612050005 are not shown as applied in production.
- pg_cron is available in the extension catalogue but **is not installed**; the cron schema and cron.job table are absent. This workflow deliberately does not enable an extension or create a recurring job.
- Moderation data snapshot: 50 approved shared decks, 1 resolved report, 52 moderation actions (50 deck_approved, 1 report_review_started, 1 report_resolved), 0 blocks and 0 suspensions.
- The one closed report has a reviewed_at timestamp. As of the read-only preview at 2026-12-06 14:39 UTC, **zero** reports/actions/suspensions/deck moderation notes qualified for retention cleanup.
- ugc_community_acceptances does not yet exist in production because migration 202612050004 has not been deployed. If/when that migration is separately approved and deployed, its user FK cascades on account deletion; it needs no periodic cleanup under this schedule.

This snapshot contains counts only. No report text, moderator notes, user identifiers or deck contents were read.

## Approved schedule

| Data | Rule |
|---|---|
| Report details and resolution_notes | Redact after 12 months from final resolution/dismissal (reviewed_at). Never redact open or in-review reports. |
| Report metadata | Delete the resolved/dismissed report row after 24 months from reviewed_at. A missing reviewed_at is flagged for manual review and is not cleaned automatically. |
| Moderation actions | Redact free-text reason and metadata after 12 months from created_at; delete the action after 24 months. Protect actions related to open/in-review reports or active suspensions. |
| Suspension | Keep while active; redact reason and lifted_reason 12 months after lifted_at; delete the lifted row after 24 months. Protect suspensions linked to unresolved reports. |
| Deck moderation note | Redact shared_decks.moderation_reason 12 months after moderated_at where no report for that deck is open/in review. Do not delete the deck or change its moderation status/cards. |
| User block | Keep only while active. Existing unblock and account-deletion behavior removes it; no historical block log is added. |
| Community Rules acceptance | Retain only while the account exists. The acceptance table is not yet deployed; the migration defines an account-deletion cascade. |
| Formal DSA notice / feedback email | Outside this SQL workflow. Review the publisher mailbox quarterly; the internal target is deletion 24 months after final decision where appropriate. The Web3Forms copy may remain up to 3 years under the currently recorded provider setting/DPA; do not claim a shorter total retention without a verified provider-side deletion path. |

The GDPR storage-limitation principle does not prescribe these exact durations. The schedule is the controller's operational decision and must be revisited if purpose, scale, dispute patterns, provider terms or legal requirements change. The controller's distinct Article 6 legal-basis/LIA decisions remain open in #133.

## Quarterly procedure

1. Review open/in-review reports and live suspensions at least monthly. Resolve, escalate or document the next review date; never allow the cleanup script to close a case.
2. Take and verify the required logical backup under the existing Free-plan backup runbook. Do not assume point-in-time recovery is available.
3. Run supabase/retention/ugc_retention_preview.sql in Supabase SQL Editor. It returns category counts only. Investigate any unexpectedly large count and any closed report missing reviewed_at.
4. Check the restricted dispute/legal-hold register. If holds exist, add the same record identifiers to the manual_holds CTE in ugc_retention_preview.sql and the temporary _ugc_retention_holds table in ugc_retention_apply.sql (report UUID, action UUID, suspension user UUID or deck UUID). Do not put names, emails or free-text narratives into either SQL script.
5. Run ugc_retention_apply.sql unchanged. The script runs the candidate UPDATE/DELETE statements inside a transaction, displays the affected-row counts, and ends with **ROLLBACK**. This verifies the candidate set without persisting changes.
6. Review every count against the preview and documented holds. For an actual cleanup, copy the approved script into the SQL Editor scratch buffer, change only its final ROLLBACK to COMMIT, re-run it once, and retain the result counts and backup reference in the private operations log. Do not commit the scratch change to the repository.
7. Record the UTC date, operator, backup reference, preview counts, committed counts, and any exceptions/review dates. Never record the report text itself.

### What the SQL scripts can change

They only:
- set ugc_deck_reports.details / resolution_notes to NULL;
- set ugc_moderation_actions.reason to NULL and metadata to an empty JSON object, then delete expired action rows;
- redact/delete eligible lifted ugc_author_suspensions rows;
- set old shared_decks.moderation_reason to NULL.

They do **not** delete shared decks, flashcards, deck copies, user accounts, profiles, active user blocks, community-acceptance rows, or mailbox/email records. They do not update moderation_status, authors, card payloads, or publication visibility. The existing 50 approved decks remain untouched by the current cleanup candidate set.

### Holds and unresolved cases

The cleanup scripts exclude open/in-review reports, active suspensions and their linked moderation actions. The manual hold table is an additional protection for an active dispute, appeal, legal hold or regulator request. Add only record identifiers and keep the reason/authority for the hold in the restricted case register. Review each hold quarterly; do not silently let holds become permanent.

### Automation decision

Quarterly manual cleanup is selected for the first implementation. Production has no installed pg_cron; enabling it and scheduling recurring deletions would be a separate database configuration/deployment decision and is not included here. If automation is reconsidered later, use the documented cron.schedule / cron.unschedule functions; do not modify cron.job directly. See:
- https://supabase.com/docs/guides/cron
- https://supabase.com/docs/guides/cron/quickstart

## Verification and release gates

- ugc_retention_contract.test.js checks that the preview is read-only, the apply script defaults to rollback, and the script cannot alter protected content/tables.
- The SQL scripts are not executed against production by CI.
- This PR does not include a schema migration, extension installation, recurring job, backup, redaction, or deletion in production.
- Do not publish this runbook as the public privacy policy. Public retention disclosures must also state provider-side retention and be consistent with the final approved legal bases and actual execution process.
