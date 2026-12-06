-- AltCards UGC retention — CONTROLLED MANUAL CLEANUP
-- SAFETY: this script defaults to ROLLBACK. It is not scheduled and must not be run unattended.
-- 1) Run ugc_retention_preview.sql first.
-- 2) Review open disputes/legal holds and add affected record IDs to the temporary hold table.
-- 3) Take/verify the required backup and retain the preview counts.
-- 4) Run this script unchanged once; inspect the returned affected-row counts.
-- 5) Only if every count is expected, change the FINAL ROLLBACK to COMMIT and run again.
--
-- This script never deletes decks/cards, copies, accounts, profiles, active user blocks,
-- community acceptance records, or mailbox/email records. It never changes moderation_status.
-- The 50 currently approved shared decks are not candidates for deletion or status changes.

BEGIN;

CREATE TEMP TABLE _ugc_retention_holds (
  record_type text NOT NULL CHECK (
    record_type IN ('report', 'action', 'suspension_user', 'deck')
  ),
  record_id text NOT NULL,
  PRIMARY KEY (record_type, record_id)
) ON COMMIT DROP;

-- Example only; uncomment and replace with records from the restricted hold register:
-- INSERT INTO _ugc_retention_holds (record_type, record_id)
-- VALUES
--   ('report', '00000000-0000-0000-0000-000000000000'),
--   ('action', '00000000-0000-0000-0000-000000000000'),
--   ('suspension_user', '00000000-0000-0000-0000-000000000000'),
--   ('deck', 'replace-with-deck-uuid');

CREATE TEMP TABLE _ugc_retention_results (
  action text PRIMARY KEY,
  affected_rows bigint NOT NULL
) ON COMMIT DROP;

-- 12 months after final report resolution: remove reporter-provided and moderator free text.
WITH changed AS (
  UPDATE public.ugc_deck_reports r
  SET details = NULL,
      resolution_notes = NULL
  WHERE r.status IN ('resolved', 'dismissed')
    AND r.reviewed_at IS NOT NULL
    AND r.reviewed_at < now() - interval '12 months'
    AND (r.details IS NOT NULL OR r.resolution_notes IS NOT NULL)
    AND NOT EXISTS (
      SELECT 1
      FROM _ugc_retention_holds h
      WHERE (h.record_type = 'report' AND h.record_id = r.id::text)
         OR (h.record_type = 'deck' AND h.record_id = r.target_deck_id)
         OR (
           h.record_type = 'suspension_user'
           AND (
             h.record_id = r.reporter_id::text
             OR EXISTS (
               SELECT 1 FROM public.shared_decks d
               WHERE d.id::text = r.target_deck_id
                 AND d.author_id::text = h.record_id
             )
           )
         )
    )
  RETURNING 1
)
INSERT INTO _ugc_retention_results (action, affected_rows)
SELECT 'report_free_text_redaction', count(*)::bigint FROM changed;

-- 12 months after audit creation: remove free-text reason and any metadata payload,
-- while retaining the action/time/target identifiers until the 24-month expiry.
-- Actions linked to open/in-review reports or an active suspension are protected.
WITH changed AS (
  UPDATE public.ugc_moderation_actions a
  SET reason = NULL,
      metadata = '{}'::jsonb
  WHERE a.created_at < now() - interval '12 months'
    AND (a.reason IS NOT NULL OR a.metadata <> '{}'::jsonb)
    AND NOT EXISTS (
      SELECT 1
      FROM public.ugc_deck_reports r
      WHERE r.status IN ('open', 'in_review')
        AND (
          r.id = a.report_id
          OR (a.target_deck_id IS NOT NULL AND r.target_deck_id = a.target_deck_id)
        )
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.ugc_author_suspensions s
      WHERE s.user_id = a.target_user_id AND s.lifted_at IS NULL
    )
    AND NOT EXISTS (
      SELECT 1
      FROM _ugc_retention_holds h
      WHERE (h.record_type = 'action' AND h.record_id = a.id::text)
         OR (h.record_type = 'report' AND h.record_id = a.report_id::text)
         OR (h.record_type = 'deck' AND h.record_id = a.target_deck_id)
         OR (
           h.record_type = 'suspension_user'
           AND (
             h.record_id = a.target_user_id::text
             OR h.record_id = a.actor_id::text
           )
         )
    )
  RETURNING 1
)
INSERT INTO _ugc_retention_results (action, affected_rows)
SELECT 'audit_free_text_redaction', count(*)::bigint FROM changed;

-- 12 months after a suspension is lifted: redact its free-text reasons.
-- Never redact or delete an active suspension.
WITH changed AS (
  UPDATE public.ugc_author_suspensions s
  SET reason = NULL,
      lifted_reason = NULL
  WHERE s.lifted_at IS NOT NULL
    AND s.lifted_at < now() - interval '12 months'
    AND (s.reason IS NOT NULL OR s.lifted_reason IS NOT NULL)
    AND NOT EXISTS (
      SELECT 1
      FROM public.shared_decks d
      JOIN public.ugc_deck_reports r
        ON r.target_deck_id = d.id::text
      WHERE d.author_id = s.user_id
        AND r.status IN ('open', 'in_review')
    )
    AND NOT EXISTS (
      SELECT 1
      FROM _ugc_retention_holds h
      WHERE (h.record_type = 'suspension_user' AND h.record_id = s.user_id::text)
         OR (
           h.record_type = 'report'
           AND EXISTS (
             SELECT 1
             FROM public.ugc_deck_reports r
             JOIN public.shared_decks d ON d.id::text = r.target_deck_id
             WHERE r.id::text = h.record_id
               AND d.author_id = s.user_id
           )
         )
         OR (
           h.record_type = 'deck'
           AND EXISTS (
             SELECT 1 FROM public.shared_decks d
             WHERE d.id::text = h.record_id
               AND d.author_id = s.user_id
           )
         )
    )
  RETURNING 1
)
INSERT INTO _ugc_retention_results (action, affected_rows)
SELECT 'suspension_reason_redaction', count(*)::bigint FROM changed;

-- 12 months after moderation: redact the deck's stored moderation note only.
-- Deck rows, card payloads, author IDs and moderation statuses are not changed.
WITH changed AS (
  UPDATE public.shared_decks d
  SET moderation_reason = NULL
  WHERE d.moderated_at IS NOT NULL
    AND d.moderated_at < now() - interval '12 months'
    AND d.moderation_reason IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM public.ugc_deck_reports r
      WHERE r.target_deck_id = d.id::text
        AND r.status IN ('open', 'in_review')
    )
    AND NOT EXISTS (
      SELECT 1
      FROM _ugc_retention_holds h
      WHERE (h.record_type = 'deck' AND h.record_id = d.id::text)
         OR (
           h.record_type = 'report'
           AND EXISTS (
             SELECT 1 FROM public.ugc_deck_reports r
             WHERE r.id::text = h.record_id
               AND r.target_deck_id = d.id::text
           )
         )
         OR (h.record_type = 'suspension_user' AND h.record_id = d.author_id::text)
    )
  RETURNING 1
)
INSERT INTO _ugc_retention_results (action, affected_rows)
SELECT 'deck_moderation_reason_redaction', count(*)::bigint FROM changed;

-- 24 months after final resolution: delete closed report metadata.
-- The report_id FK on moderation actions is ON DELETE SET NULL, preserving the audit row.
WITH changed AS (
  DELETE FROM public.ugc_deck_reports r
  WHERE r.status IN ('resolved', 'dismissed')
    AND r.reviewed_at IS NOT NULL
    AND r.reviewed_at < now() - interval '24 months'
    AND NOT EXISTS (
      SELECT 1
      FROM _ugc_retention_holds h
      WHERE (h.record_type = 'report' AND h.record_id = r.id::text)
         OR (h.record_type = 'deck' AND h.record_id = r.target_deck_id)
         OR (
           h.record_type = 'suspension_user'
           AND (
             h.record_id = r.reporter_id::text
             OR EXISTS (
               SELECT 1 FROM public.shared_decks d
               WHERE d.id::text = r.target_deck_id
                 AND d.author_id::text = h.record_id
             )
           )
         )
    )
  RETURNING 1
)
INSERT INTO _ugc_retention_results (action, affected_rows)
SELECT 'report_metadata_deletion', count(*)::bigint FROM changed;

-- 24 months after action creation: delete expired audit events, but keep events
-- associated with active reports, active suspensions or an explicit manual hold.
WITH changed AS (
  DELETE FROM public.ugc_moderation_actions a
  WHERE a.created_at < now() - interval '24 months'
    AND NOT EXISTS (
      SELECT 1
      FROM public.ugc_deck_reports r
      WHERE r.status IN ('open', 'in_review')
        AND (
          r.id = a.report_id
          OR (a.target_deck_id IS NOT NULL AND r.target_deck_id = a.target_deck_id)
        )
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.ugc_author_suspensions s
      WHERE s.user_id = a.target_user_id AND s.lifted_at IS NULL
    )
    AND NOT EXISTS (
      SELECT 1
      FROM _ugc_retention_holds h
      WHERE (h.record_type = 'action' AND h.record_id = a.id::text)
         OR (h.record_type = 'report' AND h.record_id = a.report_id::text)
         OR (h.record_type = 'deck' AND h.record_id = a.target_deck_id)
         OR (
           h.record_type = 'suspension_user'
           AND (
             h.record_id = a.target_user_id::text
             OR h.record_id = a.actor_id::text
           )
         )
    )
  RETURNING 1
)
INSERT INTO _ugc_retention_results (action, affected_rows)
SELECT 'audit_action_deletion', count(*)::bigint FROM changed;

-- 24 months after restoration: delete lifted suspensions after linked open reports
-- and explicit manual holds have been ruled out.
WITH changed AS (
  DELETE FROM public.ugc_author_suspensions s
  WHERE s.lifted_at IS NOT NULL
    AND s.lifted_at < now() - interval '24 months'
    AND NOT EXISTS (
      SELECT 1
      FROM public.shared_decks d
      JOIN public.ugc_deck_reports r
        ON r.target_deck_id = d.id::text
      WHERE d.author_id = s.user_id
        AND r.status IN ('open', 'in_review')
    )
    AND NOT EXISTS (
      SELECT 1
      FROM _ugc_retention_holds h
      WHERE (h.record_type = 'suspension_user' AND h.record_id = s.user_id::text)
         OR (
           h.record_type = 'report'
           AND EXISTS (
             SELECT 1
             FROM public.ugc_deck_reports r
             JOIN public.shared_decks d ON d.id::text = r.target_deck_id
             WHERE r.id::text = h.record_id
               AND d.author_id = s.user_id
           )
         )
         OR (
           h.record_type = 'deck'
           AND EXISTS (
             SELECT 1 FROM public.shared_decks d
             WHERE d.id::text = h.record_id
               AND d.author_id = s.user_id
           )
         )
    )
  RETURNING 1
)
INSERT INTO _ugc_retention_results (action, affected_rows)
SELECT 'lifted_suspension_deletion', count(*)::bigint FROM changed;

-- Review this result before deciding whether to persist the transaction.
SELECT
  action,
  affected_rows
FROM _ugc_retention_results
ORDER BY action;

-- SAFETY DEFAULT: this rolls back every UPDATE/DELETE above.
-- Only change this final line to COMMIT after the preview, backup and counts have been reviewed.
ROLLBACK;
