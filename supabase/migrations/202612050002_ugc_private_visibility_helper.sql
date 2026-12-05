-- Keep the visibility predicate out of PostgREST's exposed public schema.
-- RLS still invokes this helper, but clients cannot call it as a public RPC.

BEGIN;

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC;
GRANT USAGE ON SCHEMA private TO anon, authenticated;

CREATE OR REPLACE FUNCTION private.ugc_can_read_shared_deck(
  p_author_id uuid,
  p_moderation_status text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, private, pg_temp
AS $function$
  SELECT public.ugc_can_read_shared_deck(p_author_id, p_moderation_status);
$function$;

REVOKE ALL ON FUNCTION private.ugc_can_read_shared_deck(uuid, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION private.ugc_can_read_shared_deck(uuid, text)
  TO anon, authenticated;

-- The public implementation remains available to other SECURITY DEFINER
-- routines owned by the database owner, but not as a caller-controlled RPC.
REVOKE ALL ON FUNCTION public.ugc_can_read_shared_deck(uuid, text)
  FROM PUBLIC, anon, authenticated;

DROP POLICY IF EXISTS ugc_shared_decks_select_guard ON public.shared_decks;
CREATE POLICY ugc_shared_decks_select_guard
  ON public.shared_decks
  AS RESTRICTIVE
  FOR SELECT
  TO anon, authenticated
  USING (private.ugc_can_read_shared_deck(author_id, moderation_status));

COMMIT;
