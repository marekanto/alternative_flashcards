-- Restrict direct profile reads to self and currently visible shared-deck authors.
-- This migration preserves existing profile rows and all write policies.
BEGIN;

DO $preflight$
DECLARE
  v_profiles_rls boolean;
  v_shared_decks_rls boolean;
BEGIN
  IF to_regclass('public.profiles') IS NULL OR to_regclass('public.shared_decks') IS NULL THEN
    RAISE EXCEPTION 'Expected public.profiles and public.shared_decks tables.';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'profiles'
      AND column_name = 'id' AND data_type = 'uuid'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'profiles'
      AND column_name = 'nickname' AND data_type = 'text'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'profiles'
      AND column_name = 'created_at' AND data_type = 'timestamp with time zone'
  ) THEN
    RAISE EXCEPTION 'public.profiles schema differs from the verified AltCards contract.';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'shared_decks'
      AND column_name = 'author_id' AND data_type = 'uuid'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'shared_decks'
      AND column_name = 'moderation_status' AND data_type = 'text'
  ) THEN
    RAISE EXCEPTION 'public.shared_decks schema differs from the verified AltCards contract.';
  END IF;

  SELECT c.relrowsecurity INTO v_profiles_rls
  FROM pg_class AS c WHERE c.oid = 'public.profiles'::regclass;
  SELECT c.relrowsecurity INTO v_shared_decks_rls
  FROM pg_class AS c WHERE c.oid = 'public.shared_decks'::regclass;

  IF v_profiles_rls IS DISTINCT FROM true OR v_shared_decks_rls IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'RLS must be enabled on profiles and shared_decks before applying this migration.';
  END IF;

  IF to_regprocedure('private.ugc_can_read_shared_deck(uuid,text)') IS NULL THEN
    RAISE EXCEPTION 'Expected private.ugc_can_read_shared_deck(uuid,text) helper is missing.';
  END IF;
END;
$preflight$;

-- Revoke table-wide and any legacy per-column SELECT grants. Column-level
-- grants are then restored only for the two fields used by the application.
REVOKE SELECT ON TABLE public.profiles FROM PUBLIC, anon, authenticated;
REVOKE SELECT (id, nickname, created_at) ON TABLE public.profiles
  FROM PUBLIC, anon, authenticated;
GRANT SELECT (id, nickname) ON TABLE public.profiles TO anon, authenticated;

DROP POLICY IF EXISTS "Public profiles are viewable by everyone" ON public.profiles;
DROP POLICY IF EXISTS profiles_select_own ON public.profiles;
DROP POLICY IF EXISTS profiles_select_visible_deck_authors ON public.profiles;

CREATE POLICY profiles_select_own
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING ((SELECT auth.uid()) = id);

-- The shared_decks subquery is itself subject to shared_decks RLS. The
-- explicit visibility helper keeps this contract tied to approved status,
-- creator suspension and reciprocal blocks, including anonymous viewers.
CREATE POLICY profiles_select_visible_deck_authors
  ON public.profiles
  FOR SELECT
  TO anon, authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.shared_decks AS sd
      WHERE sd.author_id = profiles.id
        AND sd.moderation_status = 'approved'
        AND private.ugc_can_read_shared_deck(sd.author_id, sd.moderation_status)
    )
  );

COMMIT;
