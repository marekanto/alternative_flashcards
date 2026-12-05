-- AltCards UGC: publish after a deterministic safety filter and explicit rules acceptance.
-- This removes the human pre-publication approval gate. Existing approved decks
-- remain unchanged; no bulk status change is performed.
BEGIN;

DO $preflight$
BEGIN
  IF to_regclass('public.shared_decks') IS NULL
     OR to_regclass('public.ugc_author_suspensions') IS NULL
     OR to_regclass('public.ugc_moderators') IS NULL THEN
    RAISE EXCEPTION 'UGC publish migration stopped: expected shared-deck moderation tables are missing.';
  END IF;
  IF to_regclass('public.ugc_community_acceptances') IS NOT NULL THEN
    RAISE EXCEPTION 'UGC publish migration stopped: community acceptance table already exists; inspect the schema first.';
  END IF;
END;
$preflight$;

CREATE TABLE public.ugc_community_acceptances (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  policy_version text NOT NULL,
  accepted_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ugc_community_acceptances_version_check
    CHECK (policy_version = 'v1.0-2026-12-05')
);

ALTER TABLE public.ugc_community_acceptances ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.ugc_community_acceptances FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.ugc_accept_community_rules(p_policy_version text)
RETURNS timestamptz
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_accepted_at timestamptz;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;
  IF p_policy_version IS DISTINCT FROM 'v1.0-2026-12-05' THEN
    RAISE EXCEPTION 'Unsupported community-rules version.' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.ugc_community_acceptances (user_id, policy_version, accepted_at)
  VALUES (v_user_id, p_policy_version, now())
  ON CONFLICT (user_id)
  DO UPDATE SET
    policy_version = EXCLUDED.policy_version,
    accepted_at = EXCLUDED.accepted_at
  RETURNING accepted_at INTO v_accepted_at;

  RETURN v_accepted_at;
END;
$function$;

REVOKE ALL ON FUNCTION public.ugc_accept_community_rules(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_accept_community_rules(text) TO authenticated;

CREATE SCHEMA IF NOT EXISTS private;

CREATE OR REPLACE FUNCTION private.ugc_deck_submission_filter_reason(
  p_name text,
  p_lang text,
  p_cards jsonb
)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_content text;
BEGIN
  IF p_name IS NULL OR btrim(p_name) = ''
     OR p_cards IS NULL
     OR jsonb_typeof(p_cards) IS DISTINCT FROM 'array'
     OR jsonb_array_length(p_cards) = 0 THEN
    RETURN 'invalid_payload';
  END IF;

  SELECT lower(
    coalesce(p_name, '') || ' ' ||
    coalesce(p_lang, '') || ' ' ||
    coalesce(string_agg(
      concat_ws(' ',
        element->>'front',
        element->>'back',
        element->>'contextSentence',
        element->>'imageUrl'
      ),
      ' '
    ), '')
  )
  INTO v_content
  FROM jsonb_array_elements(p_cards) AS e(element);

  -- Reject executable markup and active URL schemes before a public deck is stored.
  IF v_content ~* '(<[[:space:]]*script|<[[:space:]]*iframe|javascript[[:space:]]*:|data[[:space:]]*:[[:space:]]*text/html|on[a-z0-9_]+[[:space:]]*=)' THEN
    RETURN 'unsafe_markup';
  END IF;

  -- High-confidence rule-based screening for explicit sexual material and direct threats.
  -- This is deliberately local and deterministic; it is not an AI classifier and
  -- cannot detect every violation. Reports and human response remain necessary.
  IF v_content ~* '(^|[^[:alnum:]_])(pornography|pornographic|child[[:space:]]+porn|child[[:space:]]+pornography|pornografia|pornográfico|pornografico|porno|pornografia[[:space:]]+dziecięca|pornografia[[:space:]]+dziecieca|wykorzystywanie[[:space:]]+seksualne[[:space:]]+dzieci|abuso[[:space:]]+sexual[[:space:]]+infantil|explotación[[:space:]]+sexual[[:space:]]+infantil)([^[:alnum:]_]|$)' THEN
    RETURN 'explicit_sexual_content';
  END IF;

  IF v_content ~* '(^|[^[:alnum:]_])(kill[[:space:]]+yourself|go[[:space:]]+kill[[:space:]]+yourself|i[[:space:]]+will[[:space:]]+kill[[:space:]]+you|i''ll[[:space:]]+kill[[:space:]]+you|i[[:space:]]+am[[:space:]]+going[[:space:]]+to[[:space:]]+kill[[:space:]]+you|zabij[[:space:]]+się|zabij[[:space:]]+sie|zabiję[[:space:]]+cię|zabije[[:space:]]+cie|voy[[:space:]]+a[[:space:]]+matarte|te[[:space:]]+voy[[:space:]]+a[[:space:]]+matar|suicídate|suicidate)([^[:alnum:]_]|$)' THEN
    RETURN 'direct_threat';
  END IF;

  RETURN NULL;
END;
$function$;

REVOKE ALL ON FUNCTION private.ugc_deck_submission_filter_reason(text, text, jsonb) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.ugc_can_publish()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
  SELECT auth.uid() IS NOT NULL
     AND EXISTS (
       SELECT 1
       FROM public.ugc_community_acceptances AS a
       WHERE a.user_id = auth.uid()
         AND a.policy_version = 'v1.0-2026-12-05'
     )
     AND NOT EXISTS (
       SELECT 1
       FROM public.ugc_author_suspensions AS s
       WHERE s.user_id = auth.uid()
         AND s.lifted_at IS NULL
     );
$function$;

REVOKE ALL ON FUNCTION public.ugc_can_publish() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ugc_can_publish() TO authenticated;

ALTER TABLE public.shared_decks
  ALTER COLUMN moderation_status SET DEFAULT 'approved';

CREATE OR REPLACE FUNCTION public.ugc_enforce_shared_deck_moderation()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_filter_reason text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF NEW.author_id IS DISTINCT FROM auth.uid() THEN
      RAISE EXCEPTION 'You may only publish decks for your own account.' USING ERRCODE = '42501';
    END IF;
    IF NOT public.ugc_can_publish() THEN
      RAISE EXCEPTION 'Accept the current Community Rules and ensure your publishing access is active before sharing.' USING ERRCODE = '42501';
    END IF;

    v_filter_reason := private.ugc_deck_submission_filter_reason(NEW.name, NEW.lang, NEW.cards);
    IF v_filter_reason IS NOT NULL THEN
      RAISE EXCEPTION 'UGC_FILTER_BLOCKED'
        USING ERRCODE = '22023',
              DETAIL = 'The deck did not pass the automated Community Rules screening.';
    END IF;

    NEW.moderation_status := 'approved';
    NEW.moderation_submitted_at := now();
    NEW.moderated_at := NULL;
    NEW.moderated_by := NULL;
    NEW.moderation_reason := NULL;
    RETURN NEW;
  END IF;

  -- Moderator actions (remove/restore/suspension) are issued through protected RPCs.
  IF public.ugc_is_moderator() THEN
    RETURN NEW;
  END IF;

  IF NEW.author_id IS DISTINCT FROM OLD.author_id THEN
    RAISE EXCEPTION 'A shared deck author cannot be changed.' USING ERRCODE = '42501';
  END IF;

  -- The existing on_deck_copied trigger increments copy_count through a
  -- nested UPDATE. Permit that counter-only write and nothing else.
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

  IF NEW.id IS DISTINCT FROM OLD.id
     OR NEW.created_at IS DISTINCT FROM OLD.created_at
     OR NEW.copy_count IS DISTINCT FROM OLD.copy_count THEN
    RAISE EXCEPTION 'Only a deck title, language, and card content may be edited.' USING ERRCODE = '42501';
  END IF;

  IF NEW.name IS DISTINCT FROM OLD.name
     OR NEW.lang IS DISTINCT FROM OLD.lang
     OR NEW.cards::text IS DISTINCT FROM OLD.cards::text THEN
    IF NOT public.ugc_can_publish() THEN
      RAISE EXCEPTION 'Accept the current Community Rules and ensure your publishing access is active before editing a shared deck.' USING ERRCODE = '42501';
    END IF;

    v_filter_reason := private.ugc_deck_submission_filter_reason(NEW.name, NEW.lang, NEW.cards);
    IF v_filter_reason IS NOT NULL THEN
      RAISE EXCEPTION 'UGC_FILTER_BLOCKED'
        USING ERRCODE = '22023',
              DETAIL = 'The deck did not pass the automated Community Rules screening.';
    END IF;

    -- Edits to a public deck remain public if the deterministic filter passes.
    NEW.moderation_status := OLD.moderation_status;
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

DROP POLICY IF EXISTS ugc_shared_decks_insert_guard ON public.shared_decks;
CREATE POLICY ugc_shared_decks_insert_guard
  ON public.shared_decks
  AS RESTRICTIVE
  FOR INSERT
  TO authenticated
  WITH CHECK (
    author_id = auth.uid()
    AND moderation_status = 'approved'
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
      AND moderation_status = 'approved'
      AND public.ugc_can_publish()
    )
  );

COMMENT ON TABLE public.ugc_community_acceptances IS
  'Private acceptance record for the published AltCards Community Rules version; no direct client table access.';

COMMENT ON FUNCTION public.ugc_accept_community_rules(text) IS
  'Records explicit acceptance of the current Community Rules version before a user publishes a public deck.';

COMMENT ON FUNCTION private.ugc_deck_submission_filter_reason(text, text, jsonb) IS
  'Deterministic, local pre-publication safety screening; not a comprehensive or AI content-moderation service.';

COMMIT;
