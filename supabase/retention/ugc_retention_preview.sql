-- AltCards UGC retention — READ-ONLY PREVIEW
-- Run this first in Supabase SQL Editor. It returns counts only; no row identifiers or free text.
-- This is a quarterly manual workflow. pg_cron is not installed in the production project.
--
-- To protect an individual record under an active dispute/legal hold, add its identifier
-- to the manual_holds CTE below (record_type: report, action, suspension_user, or deck).
-- Do not put personal details or legal narratives in this script.

WITH manual_holds (record_type, record_id) AS (
  SELECT NULL::text, NULL::text WHERE FALSE
  -- Example only; uncomment and replace with records from the restricted hold register:
  -- UNION ALL SELECT 'report', '00000000-0000-0000-0000-000000000000'
),
candidates AS (
  SELECT
    'report_free_text_redaction'::text AS action,
    count(*)::bigint AS eligible_rows
  FROM public.ugc_deck_reports r
  WHERE r.status IN ('resolved', 'dismissed')
    AND r.reviewed_at IS NOT NULL
    AND r.reviewed_at < now() - interval '12 months'
    AND (r.details IS NOT NULL OR r.resolution_notes IS NOT NULL)
    AND NOT EXISTS (
      SELECT 1
      FROM manual_holds h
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

  UNION ALL

  SELECT
    'report_metadata_deletion',
    count(*)::bigint
  FROM public.ugc_deck_reports r
  WHERE r.status IN ('resolved', 'dismissed')
    AND r.reviewed_at IS NOT NULL
    AND r.reviewed_at < now() - interval '24 months'
    AND NOT EXISTS (
      SELECT 1
      FROM manual_holds h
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

  UNION ALL

  SELECT
    'closed_reports_missing_reviewed_at',
    count(*)::bigint
  FROM public.ugc_deck_reports r
  WHERE r.status IN ('resolved', 'dismissed')
    AND r.reviewed_at IS NULL

  UNION ALL

  SELECT
    'audit_free_text_redaction',
    count(*)::bigint
  FROM public.ugc_moderation_actions a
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
      FROM manual_holds h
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

  UNION ALL

  SELECT
    'audit_action_deletion',
    count(*)::bigint
  FROM public.ugc_moderation_actions a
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
      FROM manual_holds h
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

  UNION ALL

  SELECT
    'suspension_reason_redaction',
    count(*)::bigint
  FROM public.ugc_author_suspensions s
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
      FROM manual_holds h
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

  UNION ALL

  SELECT
    'lifted_suspension_deletion',
    count(*)::bigint
  FROM public.ugc_author_suspensions s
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
      FROM manual_holds h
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

  UNION ALL

  SELECT
    'deck_moderation_reason_redaction',
    count(*)::bigint
  FROM public.shared_decks d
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
      FROM manual_holds h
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
)
SELECT
  now() AS previewed_at,
  action,
  eligible_rows
FROM candidates
ORDER BY action;

