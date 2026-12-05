-- AltCards UGC moderation foundation.
-- Apply only after reviewing supabase/preflight/ugc_moderation_preflight.sql output.
-- This migration preserves all existing shared_decks rows and card payloads.
-- Existing rows become pending because the new column default is applied to every row.

BEGIN;

DO $preflight$
DECLARE
  v_data_type text;
  v_table text;
  v_column text;
  v_expected_type text;
BEGIN
  IF to_regclass('public.shared_decks') IS NULL
     OR to_regclass('public.deck_copies') IS NULL
     OR to_regclass('public.profiles') IS NULL THEN
    RAISE EXCEPTION 'AltCards moderation migration stopped: expected public.shared_decks, public.deck_copies and public.profiles tables were not all found. Run the preflight query and review the current Supabase schema.';
  END IF;

  -- This migration intentionally places every pre-existing deck into the
  -- review queue by adding moderation_status for the first time. If any of
  -- its columns/tables already exist, stop rather than leave unknown rows
  -- silently approved or overwrite a separately managed moderation schema.
  IF EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'shared_decks'
      AND column_name IN (
        'moderation_status', 'moderation_submitted_at',
        'moderated_at', 'moderated_by', 'moderation_reason'
      )
  ) THEN
    RAISE EXCEPTION 'AltCards moderation migration stopped: moderation columns already exist on shared_decks. Review their values and policies manually; this migration must not silently preserve unknown approved rows.';
  END IF;

  IF to_regclass('public.ugc_moderators') IS NOT NULL
     OR to_regclass('public.ugc_user_blocks') IS NOT NULL
     OR to_regclass('public.ugc_deck_reports') IS NOT NULL
     OR to_regclass('public.ugc_author_suspensions') IS NOT NULL
     OR to_regclass('public.ugc_moderation_actions') IS NOT NULL THEN
    RAISE EXCEPTION 'AltCards moderation migration stopped: one or more ugc_* tables already exist. Review the existing moderation schema before applying this migration.';
  END IF;

  FOR v_table, v_column, v_expected_type IN
    SELECT * FROM (VALUES
      ('shared_decks', 'id', NULL::text),
      ('shared_decks', 'author_id', 'uuid'),
      ('shared_decks', 'name', NULL::text),
      ('shared_decks', 'lang', NULL::text),
      ('shared_decks', 'cards', NULL::text),
      ('shared_decks', 'created_at', 'timestamp with time zone'),
      ('shared_decks', 'copy_count', 'integer'),
      ('deck_copies', 'id', NULL::text),
      ('deck_copies', 'user_id', 'uuid'),
      ('deck_copies', 'deck_id', NULL::text),
      ('deck_copies', 'created_at', NULL::text),
      ('profiles', 'id', 'uuid'),
      ('profiles', 'nickname', NULL::text)
    ) AS expected(table_name, column_name, expected_type)
  LOOP
    SELECT c.data_type INTO v_data_type
    FROM information_schema.columns AS c
    WHERE c.table_schema = 'public'
      AND c.table_name = v_table
      AND c.column_name = v_column;

    IF v_data_type IS NULL THEN
      RAISE EXCEPTION 'AltCards moderation migration stopped: missing public.%.% column. Review the preflight output before continuing.', v_table, v_column;
    END IF;

    IF v_expected_type IS NOT NULL AND v_data_type <> v_expected_type THEN
      RAISE EXCEPTION 'AltCards moderation migration stopped: public.%.% is %, expected %. Review the schema before continuing.', v_table, v_column, v_data_type, v_expected_type;
    END IF;

  END LOOP;

  -- The current schema allows NULL in these ownership columns, but the live
  -- preflight confirmed that all existing rows contain values. Fail closed if
  -- any NULL appears; the ALTER statements below then enforce the invariant.
  IF EXISTS (SELECT 1 FROM public.shared_decks WHERE author_id IS NULL) THEN
    RAISE EXCEPTION 'AltCards moderation migration stopped: shared_decks.author_id contains NULL values. Resolve those rows before applying moderation.';
  END IF;
  IF EXISTS (SELECT 1 FROM public.deck_copies WHERE user_id IS NULL) THEN
    RAISE EXCEPTION 'AltCards moderation migration stopped: deck_copies.user_id contains NULL values. Resolve those rows before applying moderation.';
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM pg_attribute
    WHERE attrelid = 'public.profiles'::regclass
      AND attname = 'id'
      AND attnotnull
      AND NOT attisdropped
  ) THEN
    RAISE EXCEPTION 'AltCards moderation migration stopped: public.profiles.id must retain its NOT NULL constraint.';
  END IF;

  SELECT c.data_type INTO v_data_type
  FROM information_schema.columns AS c
  WHERE c.table_schema = 'public'
    AND c.table_name = 'shared_decks'
    AND c.column_name = 'cards';

  IF v_data_type NOT IN ('json', 'jsonb') THEN
    RAISE EXCEPTION 'AltCards moderation migration stopped: public.shared_decks.cards must be json or jsonb because the moderator queue returns card payloads as JSON. Found: %.', coalesce(v_data_type, 'missing');
  END IF;
END;
$preflight$;

-- Enforce the ownership constraints only after verifying that existing data
-- contains no NULL values. Both operations are in this transaction.
ALTER TABLE public.shared_decks
  ALTER COLUMN author_id SET NOT NULL;
ALTER TABLE public.deck_copies
  ALTER COLUMN user_id SET NOT NULL;

ALTER TABLE public.shared_decks
  ADD COLUMN IF NOT EXISTS moderation_status text NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS moderation_submitted_at timestamptz NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS moderated_at timestamptz,
  ADD COLUMN IF NOT EXISTS moderated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS moderation_reason text;

UPDATE public.shared_decks
SET moderation_status = 'pending'
WHERE moderation_status IS NULL OR btrim(moderation_status) = '';

UPDATE public.shared_decks
SET moderation_submitted_at = now()
WHERE moderation_submitted_at IS NULL;

ALTER TABLE public.shared_decks
  ALTER COLUMN moderation_status SET DEFAULT 'pending',
  ALTER COLUMN moderation_status SET NOT NULL,
  ALTER COLUMN moderation_submitted_at SET DEFAULT now(),
  ALTER COLUMN moderation_submitted_at SET NOT NULL;

DO $status_constraint$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM public.shared_decks
    WHERE moderation_status NOT IN ('pending', 'approved', 'rejected', 'removed')
  ) THEN
    RAISE EXCEPTION 'AltCards moderation migration stopped: shared_decks contains an unknown moderation_status. Review those rows before applying the status constraint.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'public.shared_decks'::regclass
      AND conname = 'shared_decks_moderation_status_check'
  ) THEN
    ALTER TABLE public.shared_decks
      ADD CONSTRAINT shared_decks_moderation_status_check
      CHECK (moderation_status IN ('pending', 'approved', 'rejected', 'removed'));
  END IF;
END;
$status_constraint$;

CREATE INDEX IF NOT EXISTS shared_decks_moderation_queue_idx
  ON public.shared_decks (moderation_status, moderation_submitted_at DESC);
CREATE INDEX IF NOT EXISTS shared_decks_author_moderation_idx
  ON public.shared_decks (author_id, moderation_status, moderation_submitted_at DESC);

CREATE TABLE IF NOT EXISTS public.ugc_moderators (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  granted_at timestamptz NOT NULL DEFAULT now(),
  granted_by uuid REFERENCES auth.users(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS public.ugc_user_blocks (
  blocker_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  blocked_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (blocker_id, blocked_user_id),
  CONSTRAINT ugc_user_blocks_no_self_block CHECK (blocker_id <> blocked_user_id)
);

CREATE INDEX IF NOT EXISTS ugc_user_blocks_blocked_user_idx
  ON public.ugc_user_blocks (blocked_user_id);

CREATE TABLE IF NOT EXISTS public.ugc_deck_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  target_deck_id text NOT NULL,
  deck_id text,
  reporter_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reason text NOT NULL CHECK (reason IN (
    'spam',
    'harassment',
    'hate_or_abuse',
    'sexual_content',
    'copyright',
    'personal_information',
    'misinformation',
    'other'
  )),
  details text CHECK (details IS NULL OR char_length(details) <= 2000),
  status text NOT NULL DEFAULT 'open'
    CHECK (status IN ('open', 'in_review', 'resolved', 'dismissed')),
  resolution_notes text,
  reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS ugc_deck_reports_one_open_per_reporter_idx
  ON public.ugc_deck_reports (reporter_id, target_deck_id)
  WHERE status IN ('open', 'in_review') AND reporter_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS ugc_deck_reports_queue_idx
  ON public.ugc_deck_reports (status, created_at DESC);
CREATE INDEX IF NOT EXISTS ugc_deck_reports_target_status_idx
  ON public.ugc_deck_reports (target_deck_id, status);

CREATE TABLE IF NOT EXISTS public.ugc_author_suspensions (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  reason text NOT NULL,
  suspended_at timestamptz NOT NULL DEFAULT now(),
  suspended_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  lifted_at timestamptz,
  lifted_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  lifted_reason text
);

CREATE TABLE IF NOT EXISTS public.ugc_moderation_actions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  action text NOT NULL CHECK (action IN (
    'deck_approved',
    'deck_rejected',
    'deck_removed',
    'report_review_started',
    'report_resolved',
    'report_dismissed',
    'author_suspended',
    'author_restored'
  )),
  target_deck_id text,
  target_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  report_id uuid REFERENCES public.ugc_deck_reports(id) ON DELETE SET NULL,
  reason text,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS ugc_moderation_actions_created_idx
  ON public.ugc_moderation_actions (created_at DESC);

CREATE INDEX IF NOT EXISTS ugc_moderation_actions_target_user_idx
  ON public.ugc_moderation_actions (target_user_id, created_at DESC);

-- Private moderation data: client roles receive no direct table access.
ALTER TABLE public.ugc_moderators ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ugc_user_blocks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ugc_deck_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ugc_author_suspensions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ugc_moderation_actions ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.ugc_moderators FROM anon, authenticated;
REVOKE ALL ON TABLE public.ugc_user_blocks FROM anon, authenticated;
REVOKE ALL ON TABLE public.ugc_deck_reports FROM anon, authenticated;
REVOKE ALL ON TABLE public.ugc_author_suspensions FROM anon, authenticated;
REVOKE ALL ON TABLE public.ugc_moderation_actions FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.ugc_is_moderator()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
  SELECT auth.uid() IS NOT NULL
     AND EXISTS (
       SELECT 1
       FROM public.ugc_moderators AS m
       WHERE m.user_id = auth.uid()
     );
$function$;

CREATE OR REPLACE FUNCTION public.ugc_can_publish()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
  SELECT auth.uid() IS NOT NULL
     AND NOT EXISTS (
       SELECT 1
       FROM public.ugc_author_suspensions AS s
       WHERE s.user_id = auth.uid()
         AND s.lifted_at IS NULL
     );
$function$;

CREATE OR REPLACE FUNCTION public.ugc_enforce_shared_deck_moderation()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;

  -- Moderators may change moderation state and its audit metadata through
  -- the dedicated moderator RPCs. The RLS policies still constrain who may
  -- update the row.
  IF public.ugc_is_moderator() THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF NEW.author_id IS DISTINCT FROM auth.uid() THEN
      RAISE EXCEPTION 'You may only submit decks for your own account.' USING ERRCODE = '42501';
    END IF;
    NEW.moderation_status := 'pending';
    NEW.moderation_submitted_at := now();
    NEW.moderated_at := NULL;
    NEW.moderated_by := NULL;
    NEW.moderation_reason := NULL;
    RETURN NEW;
  END IF;

  IF NEW.author_id IS DISTINCT FROM OLD.author_id THEN
    RAISE EXCEPTION 'A shared deck author cannot be changed.' USING ERRCODE = '42501';
  END IF;

  -- The existing on_deck_copied trigger increments copy_count through a
  -- nested UPDATE. Permit that counter-only write, but do not let an author
  -- use a nested write to alter deck content or moderation metadata.
  IF pg_trigger_depth() > 1
     AND NEW.copy_count IS DISTINCT FROM OLD.copy_count
     AND NEW.id IS NOT DISTINCT FROM OLD.id
     AND NEW.author_id IS NOT DISTINCT FROM OLD.author_id
     AND NEW.created_at IS NOT DISTINCT FROM OLD.created_at
     AND NEW.name IS NOT DISTINCT FROM OLD.name
     AND NEW.lang IS NOT DISTINCT FROM OLD.lang
     AND NEW.cards::text IS NOT DISTINCT FROM OLD.cards::text
     AND NEW.moderation_status IS NOT DISTINCT FROM OLD.moderation_status
     AND NEW.moderation_submitted_at IS NOT DISTINCT FROM OLD.moderation_submitted_at
     AND NEW.moderated_at IS NOT DISTINCT FROM OLD.moderated_at
     AND NEW.moderated_by IS NOT DISTINCT FROM OLD.moderated_by
     AND NEW.moderation_reason IS NOT DISTINCT FROM OLD.moderation_reason THEN
    RETURN NEW;
  END IF;

  -- Authors may edit only the public deck content. Technical fields remain
  -- database-managed; moderators retain their separately authorized path.
  IF NEW.id IS DISTINCT FROM OLD.id
     OR NEW.created_at IS DISTINCT FROM OLD.created_at
     OR NEW.copy_count IS DISTINCT FROM OLD.copy_count THEN
    RAISE EXCEPTION 'Only a deck title, language, and card content may be edited.' USING ERRCODE = '42501';
  END IF;

  -- Any change to public content invalidates its previous approval. A user
  -- cannot edit an approved deck and keep it publicly visible while bypassing
  -- review. Moderator metadata is always controlled by the server.
  IF NEW.name IS DISTINCT FROM OLD.name
     OR NEW.lang IS DISTINCT FROM OLD.lang
     OR NEW.cards::text IS DISTINCT FROM OLD.cards::text THEN
    NEW.moderation_status := 'pending';
    NEW.moderation_submitted_at := now();
    NEW.moderated_at := NULL;
    NEW.moderated_by := NULL;
    NEW.moderation_reason := NULL;
  ELSE
    NEW.moderation_status := OLD.moderation_status;
    NEW.moderation_submitted_at := OLD.moderation_submitted_at;
    NEW.moderated_at := OLD.moderated_at;
    NEW.moderated_by := OLD.moderated_by;
    NEW.moderation_reason := OLD.moderation_reason;
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS ugc_shared_decks_moderation_guard ON public.shared_decks;
CREATE TRIGGER ugc_shared_decks_moderation_guard
  BEFORE INSERT OR UPDATE ON public.shared_decks
  FOR EACH ROW
  EXECUTE FUNCTION public.ugc_enforce_shared_deck_moderation();

REVOKE ALL ON FUNCTION public.ugc_enforce_shared_deck_moderation() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.ugc_can_read_shared_deck(
  p_author_id uuid,
  p_moderation_status text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
  SELECT CASE
    WHEN auth.uid() IS NOT NULL AND public.ugc_is_moderator() THEN true
    WHEN p_author_id IS NULL THEN false
    WHEN auth.uid() IS NOT NULL AND p_author_id = auth.uid() THEN true
    WHEN p_moderation_status IS DISTINCT FROM 'approved' THEN false
    WHEN EXISTS (
      SELECT 1
      FROM public.ugc_author_suspensions AS s
      WHERE s.user_id = p_author_id
        AND s.lifted_at IS NULL
    ) THEN false
    WHEN auth.uid() IS NULL THEN true
    ELSE NOT EXISTS (
      SELECT 1
      FROM public.ugc_user_blocks AS b
      WHERE (b.blocker_id = auth.uid() AND b.blocked_user_id = p_author_id)
         OR (b.blocker_id = p_author_id AND b.blocked_user_id = auth.uid())
    )
  END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_report_shared_deck(
  p_deck_id text,
  p_reason text,
  p_details text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_reporter_id uuid := auth.uid();
  v_author_id uuid;
  v_reason text := lower(btrim(coalesce(p_reason, '')));
  v_report_id uuid;
  v_details text := nullif(btrim(p_details), '');
BEGIN
  IF v_reporter_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;
  IF p_deck_id IS NULL OR btrim(p_deck_id) = '' THEN
    RAISE EXCEPTION 'A deck is required.' USING ERRCODE = '22023';
  END IF;
  IF v_reason NOT IN (
    'spam', 'harassment', 'hate_or_abuse', 'sexual_content',
    'copyright', 'personal_information', 'misinformation', 'other'
  ) THEN
    RAISE EXCEPTION 'Invalid report reason.' USING ERRCODE = '22023';
  END IF;
  IF v_details IS NOT NULL AND char_length(v_details) > 2000 THEN
    RAISE EXCEPTION 'Report details are limited to 2000 characters.' USING ERRCODE = '22023';
  END IF;

  SELECT sd.author_id INTO v_author_id
  FROM public.shared_decks AS sd
  WHERE sd.id::text = p_deck_id
    AND sd.moderation_status = 'approved'
    AND public.ugc_can_read_shared_deck(sd.author_id, sd.moderation_status);

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Deck not found or not publicly available.' USING ERRCODE = 'P0002';
  END IF;
  IF v_author_id = v_reporter_id THEN
    RAISE EXCEPTION 'You cannot report your own deck.' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.ugc_deck_reports (
    target_deck_id, deck_id, reporter_id, reason, details
  )
  VALUES (p_deck_id, p_deck_id, v_reporter_id, v_reason, v_details)
  ON CONFLICT (reporter_id, target_deck_id)
    WHERE status IN ('open', 'in_review') AND reporter_id IS NOT NULL
    DO NOTHING;

  SELECT r.id INTO v_report_id
  FROM public.ugc_deck_reports AS r
  WHERE r.reporter_id = v_reporter_id
    AND r.target_deck_id = p_deck_id
    AND r.status IN ('open', 'in_review')
  ORDER BY r.created_at DESC
  LIMIT 1;

  RETURN v_report_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_block_user(p_blocked_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_blocker_id uuid := auth.uid();
BEGIN
  IF v_blocker_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;
  IF p_blocked_user_id IS NULL OR p_blocked_user_id = v_blocker_id THEN
    RAISE EXCEPTION 'You cannot block this account.' USING ERRCODE = '22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM auth.users AS u WHERE u.id = p_blocked_user_id) THEN
    RAISE EXCEPTION 'Account not found.' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.ugc_user_blocks (blocker_id, blocked_user_id)
  VALUES (v_blocker_id, p_blocked_user_id)
  ON CONFLICT (blocker_id, blocked_user_id) DO NOTHING;
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_unblock_user(p_blocked_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;

  DELETE FROM public.ugc_user_blocks
  WHERE blocker_id = auth.uid()
    AND blocked_user_id = p_blocked_user_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_list_blocked_users()
RETURNS TABLE (
  blocked_user_id uuid,
  nickname text,
  blocked_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT b.blocked_user_id, p.nickname::text, b.created_at
  FROM public.ugc_user_blocks AS b
  LEFT JOIN public.profiles AS p ON p.id = b.blocked_user_id
  WHERE b.blocker_id = auth.uid()
  ORDER BY b.created_at DESC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_get_moderation_queue()
RETURNS TABLE (
  deck_id text,
  author_id uuid,
  author_nickname text,
  deck_name text,
  deck_lang text,
  cards jsonb,
  moderation_status text,
  submitted_at timestamptz,
  moderation_reason text,
  report_count bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
BEGIN
  IF NOT public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'Moderator access required.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    sd.id::text,
    sd.author_id,
    COALESCE(p.nickname::text, ''),
    sd.name::text,
    sd.lang::text,
    sd.cards::jsonb,
    sd.moderation_status,
    sd.moderation_submitted_at,
    sd.moderation_reason,
    (
      SELECT count(*)::bigint
      FROM public.ugc_deck_reports AS r
      WHERE r.target_deck_id = sd.id::text
        AND r.status IN ('open', 'in_review')
    )
  FROM public.shared_decks AS sd
  LEFT JOIN public.profiles AS p ON p.id = sd.author_id
  WHERE sd.moderation_status = 'pending'
  ORDER BY sd.moderation_submitted_at ASC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_get_moderation_reports()
RETURNS TABLE (
  report_id uuid,
  deck_id text,
  deck_name text,
  reporter_id uuid,
  reporter_nickname text,
  reason text,
  details text,
  report_status text,
  reported_at timestamptz,
  resolution_notes text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
BEGIN
  IF NOT public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'Moderator access required.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    r.id,
    r.target_deck_id,
    COALESCE(sd.name::text, '[deck removed]'),
    r.reporter_id,
    COALESCE(p.nickname::text, '[deleted user]'),
    r.reason,
    r.details,
    r.status,
    r.created_at,
    r.resolution_notes
  FROM public.ugc_deck_reports AS r
  LEFT JOIN public.shared_decks AS sd ON sd.id::text = r.target_deck_id
  LEFT JOIN public.profiles AS p ON p.id = r.reporter_id
  WHERE r.status IN ('open', 'in_review')
  ORDER BY r.created_at ASC;
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_get_moderation_actions(
  p_limit integer DEFAULT 100
)
RETURNS TABLE (
  action_id uuid,
  actor_id uuid,
  action text,
  target_deck_id text,
  target_user_id uuid,
  report_id uuid,
  reason text,
  metadata jsonb,
  created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
BEGIN
  IF NOT public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'Moderator access required.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    a.id,
    a.actor_id,
    a.action,
    a.target_deck_id,
    a.target_user_id,
    a.report_id,
    a.reason,
    a.metadata,
    a.created_at
  FROM public.ugc_moderation_actions AS a
  ORDER BY a.created_at DESC
  LIMIT greatest(1, least(coalesce(p_limit, 100), 500));
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_moderate_shared_deck(
  p_deck_id text,
  p_action text,
  p_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_author_id uuid;
  v_action text := lower(btrim(coalesce(p_action, '')));
  v_reason text := nullif(btrim(p_reason), '');
BEGIN
  IF NOT public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'Moderator access required.' USING ERRCODE = '42501';
  END IF;
  IF v_action NOT IN ('approved', 'rejected', 'removed') THEN
    RAISE EXCEPTION 'Invalid moderation action.' USING ERRCODE = '22023';
  END IF;
  IF v_action IN ('rejected', 'removed') AND v_reason IS NULL THEN
    RAISE EXCEPTION 'A reason is required for rejection or removal.' USING ERRCODE = '22023';
  END IF;
  IF v_reason IS NOT NULL AND char_length(v_reason) > 2000 THEN
    RAISE EXCEPTION 'The moderation reason is limited to 2000 characters.' USING ERRCODE = '22023';
  END IF;

  SELECT sd.author_id INTO v_author_id
  FROM public.shared_decks AS sd
  WHERE sd.id::text = p_deck_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Deck not found.' USING ERRCODE = 'P0002';
  END IF;

  IF v_action = 'approved'
     AND EXISTS (
       SELECT 1 FROM public.ugc_author_suspensions AS s
       WHERE s.user_id = v_author_id AND s.lifted_at IS NULL
     ) THEN
    RAISE EXCEPTION 'Suspended authors cannot publish shared decks.' USING ERRCODE = '42501';
  END IF;

  UPDATE public.shared_decks
  SET moderation_status = v_action,
      moderated_at = now(),
      moderated_by = auth.uid(),
      moderation_reason = v_reason
  WHERE id::text = p_deck_id;

  INSERT INTO public.ugc_moderation_actions (
    actor_id, action, target_deck_id, target_user_id, reason
  )
  VALUES (
    auth.uid(),
    CASE v_action
      WHEN 'approved' THEN 'deck_approved'
      WHEN 'rejected' THEN 'deck_rejected'
      ELSE 'deck_removed'
    END,
    p_deck_id,
    v_author_id,
    v_reason
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_mark_report_in_review(
  p_report_id uuid,
  p_notes text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_deck_id text;
  v_notes text := nullif(btrim(p_notes), '');
BEGIN
  IF NOT public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'Moderator access required.' USING ERRCODE = '42501';
  END IF;
  IF v_notes IS NOT NULL AND char_length(v_notes) > 2000 THEN
    RAISE EXCEPTION 'Review notes are limited to 2000 characters.' USING ERRCODE = '22023';
  END IF;

  UPDATE public.ugc_deck_reports
  SET status = 'in_review',
      resolution_notes = v_notes,
      reviewed_by = auth.uid(),
      reviewed_at = now()
  WHERE id = p_report_id
    AND status = 'open'
  RETURNING target_deck_id INTO v_deck_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Open report not found.' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.ugc_moderation_actions (
    actor_id, action, target_deck_id, report_id, reason
  )
  VALUES (auth.uid(), 'report_review_started', v_deck_id, p_report_id, v_notes);
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_resolve_deck_report(
  p_report_id uuid,
  p_resolution text,
  p_notes text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_deck_id text;
  v_resolution text := lower(btrim(coalesce(p_resolution, '')));
  v_notes text := nullif(btrim(p_notes), '');
BEGIN
  IF NOT public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'Moderator access required.' USING ERRCODE = '42501';
  END IF;
  IF v_resolution NOT IN ('resolved', 'dismissed') THEN
    RAISE EXCEPTION 'Invalid report resolution.' USING ERRCODE = '22023';
  END IF;
  IF v_notes IS NOT NULL AND char_length(v_notes) > 2000 THEN
    RAISE EXCEPTION 'Resolution notes are limited to 2000 characters.' USING ERRCODE = '22023';
  END IF;

  UPDATE public.ugc_deck_reports
  SET status = v_resolution,
      resolution_notes = v_notes,
      reviewed_by = auth.uid(),
      reviewed_at = now()
  WHERE id = p_report_id
    AND status IN ('open', 'in_review')
  RETURNING target_deck_id INTO v_deck_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Open report not found.' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.ugc_moderation_actions (
    actor_id, action, target_deck_id, report_id, reason
  )
  VALUES (
    auth.uid(),
    CASE v_resolution
      WHEN 'resolved' THEN 'report_resolved'
      ELSE 'report_dismissed'
    END,
    v_deck_id,
    p_report_id,
    v_notes
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_suspend_author(
  p_user_id uuid,
  p_reason text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_reason text := nullif(btrim(p_reason), '');
BEGIN
  IF NOT public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'Moderator access required.' USING ERRCODE = '42501';
  END IF;
  IF p_user_id IS NULL OR p_user_id = auth.uid() THEN
    RAISE EXCEPTION 'Invalid suspension target.' USING ERRCODE = '22023';
  END IF;
  IF v_reason IS NULL OR char_length(v_reason) > 2000 THEN
    RAISE EXCEPTION 'A reason of 1-2000 characters is required.' USING ERRCODE = '22023';
  END IF;
  IF EXISTS (SELECT 1 FROM public.ugc_moderators AS m WHERE m.user_id = p_user_id) THEN
    RAISE EXCEPTION 'Moderator accounts cannot be suspended through this action.' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM auth.users AS u WHERE u.id = p_user_id) THEN
    RAISE EXCEPTION 'Account not found.' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.ugc_author_suspensions (
    user_id, reason, suspended_at, suspended_by, lifted_at, lifted_by, lifted_reason
  )
  VALUES (p_user_id, v_reason, now(), auth.uid(), NULL, NULL, NULL)
  ON CONFLICT (user_id) DO UPDATE
  SET reason = EXCLUDED.reason,
      suspended_at = EXCLUDED.suspended_at,
      suspended_by = EXCLUDED.suspended_by,
      lifted_at = NULL,
      lifted_by = NULL,
      lifted_reason = NULL;

  INSERT INTO public.ugc_moderation_actions (
    actor_id, action, target_user_id, reason
  )
  VALUES (auth.uid(), 'author_suspended', p_user_id, v_reason);
END;
$function$;

CREATE OR REPLACE FUNCTION public.ugc_restore_author(
  p_user_id uuid,
  p_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_reason text := nullif(btrim(p_reason), '');
BEGIN
  IF NOT public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'Moderator access required.' USING ERRCODE = '42501';
  END IF;

  UPDATE public.ugc_author_suspensions
  SET lifted_at = now(),
      lifted_by = auth.uid(),
      lifted_reason = v_reason
  WHERE user_id = p_user_id
    AND lifted_at IS NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Active suspension not found.' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.ugc_moderation_actions (
    actor_id, action, target_user_id, reason
  )
  VALUES (auth.uid(), 'author_restored', p_user_id, v_reason);
END;
$function$;

-- Keep the existing copy counter trigger functional. It runs with elevated
-- privileges and now uses a fixed search_path plus a schema-qualified target.
CREATE OR REPLACE FUNCTION public.update_copy_count()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
BEGIN
  UPDATE public.shared_decks
  SET copy_count = COALESCE(copy_count, 0) + 1
  WHERE id = NEW.deck_id;
  RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION public.update_copy_count() FROM PUBLIC, anon, authenticated;

-- Restrictive policies narrow any pre-existing permissive policies. We never
-- remove or rewrite the project's existing policies in this migration.
ALTER TABLE public.shared_decks ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS ugc_shared_decks_select_guard ON public.shared_decks;
CREATE POLICY ugc_shared_decks_select_guard
  ON public.shared_decks
  AS RESTRICTIVE
  FOR SELECT
  TO anon, authenticated
  USING (public.ugc_can_read_shared_deck(author_id, moderation_status));

-- This narrow permissive policy guarantees authors can read their own
-- pending/rejected status even if the existing public SELECT policy only
-- permits approved rows. The restrictive guard above still applies.
DROP POLICY IF EXISTS ugc_shared_decks_owner_select ON public.shared_decks;
CREATE POLICY ugc_shared_decks_owner_select
  ON public.shared_decks
  FOR SELECT
  TO authenticated
  USING (author_id = auth.uid() OR public.ugc_is_moderator());

-- Authors can update their own deck content; the restrictive guard and
-- BEFORE trigger still force edits back to pending and block technical fields.
-- Moderators also need a permissive path for their approved/rejected decisions.
DROP POLICY IF EXISTS ugc_shared_decks_owner_update ON public.shared_decks;
CREATE POLICY ugc_shared_decks_owner_update
  ON public.shared_decks
  FOR UPDATE
  TO authenticated
  USING (author_id = auth.uid() OR public.ugc_is_moderator())
  WITH CHECK (author_id = auth.uid() OR public.ugc_is_moderator());

DROP POLICY IF EXISTS ugc_shared_decks_insert_guard ON public.shared_decks;
CREATE POLICY ugc_shared_decks_insert_guard
  ON public.shared_decks
  AS RESTRICTIVE
  FOR INSERT
  TO authenticated
  WITH CHECK (
    author_id = auth.uid()
    AND moderation_status = 'pending'
    AND public.ugc_can_publish()
  );

DROP POLICY IF EXISTS ugc_shared_decks_update_guard ON public.shared_decks;
CREATE POLICY ugc_shared_decks_update_guard
  ON public.shared_decks
  AS RESTRICTIVE
  FOR UPDATE
  TO authenticated
  USING (author_id = auth.uid() OR public.ugc_is_moderator())
  WITH CHECK (
    public.ugc_is_moderator()
    OR (
      author_id = auth.uid()
      AND moderation_status = 'pending'
      AND public.ugc_can_publish()
    )
  );

DROP POLICY IF EXISTS ugc_shared_decks_delete_guard ON public.shared_decks;
CREATE POLICY ugc_shared_decks_delete_guard
  ON public.shared_decks
  AS RESTRICTIVE
  FOR DELETE
  TO authenticated
  USING (author_id = auth.uid() OR public.ugc_is_moderator());

ALTER TABLE public.deck_copies ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS ugc_deck_copies_select_guard ON public.deck_copies;
CREATE POLICY ugc_deck_copies_select_guard
  ON public.deck_copies
  AS RESTRICTIVE
  FOR SELECT
  TO authenticated
  USING (user_id = auth.uid() OR public.ugc_is_moderator());

DROP POLICY IF EXISTS ugc_deck_copies_insert_guard ON public.deck_copies;
CREATE POLICY ugc_deck_copies_insert_guard
  ON public.deck_copies
  AS RESTRICTIVE
  FOR INSERT
  TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.shared_decks AS sd
      WHERE sd.id::text = deck_copies.deck_id::text
        AND sd.author_id <> auth.uid()
        AND sd.moderation_status = 'approved'
        AND public.ugc_can_read_shared_deck(sd.author_id, sd.moderation_status)
    )
  );

REVOKE ALL ON FUNCTION public.ugc_is_moderator() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_can_publish() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_can_read_shared_deck(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_report_shared_deck(text, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_block_user(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_unblock_user(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_list_blocked_users() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_get_moderation_queue() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_get_moderation_reports() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_get_moderation_actions(integer) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_moderate_shared_deck(text, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_mark_report_in_review(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_resolve_deck_report(uuid, text, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_suspend_author(uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ugc_restore_author(uuid, text) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.ugc_is_moderator() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_can_read_shared_deck(uuid, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_can_publish() TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_report_shared_deck(text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_block_user(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_unblock_user(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_list_blocked_users() TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_get_moderation_queue() TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_get_moderation_reports() TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_get_moderation_actions(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_moderate_shared_deck(text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_mark_report_in_review(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_resolve_deck_report(uuid, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_suspend_author(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_restore_author(uuid, text) TO authenticated;

COMMIT;
