-- Secure the account-deletion RPC and bind it to an authenticated caller.
-- The function remains SECURITY DEFINER because it deletes from auth.users.

BEGIN;

DO $preflight$
BEGIN
  IF to_regprocedure('public.delete_user_account()') IS NULL THEN
    RAISE EXCEPTION 'Preflight failed: public.delete_user_account() does not exist.';
  END IF;

  IF to_regclass('public.app_states') IS NULL THEN
    RAISE EXCEPTION 'Preflight failed: public.app_states does not exist.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'app_states'
      AND column_name = 'user_id'
      AND data_type = 'uuid'
  ) THEN
    RAISE EXCEPTION 'Preflight failed: public.app_states.user_id must be uuid.';
  END IF;

  IF to_regclass('auth.users') IS NULL OR NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'auth'
      AND table_name = 'users'
      AND column_name = 'id'
      AND data_type = 'uuid'
  ) THEN
    RAISE EXCEPTION 'Preflight failed: auth.users.id must be uuid.';
  END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION public.delete_user_account()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth, pg_temp
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_deleted_users integer := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required to delete an account.'
      USING ERRCODE = '42501';
  END IF;

  DELETE FROM public.app_states
  WHERE user_id = v_user_id;

  DELETE FROM auth.users
  WHERE id = v_user_id;

  GET DIAGNOSTICS v_deleted_users = ROW_COUNT;

  IF v_deleted_users <> 1 THEN
    RAISE EXCEPTION 'Account deletion did not find exactly one authenticated user.'
      USING ERRCODE = 'P0002';
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.delete_user_account()
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.delete_user_account()
  TO authenticated;

COMMIT;
