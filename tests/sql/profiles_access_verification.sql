-- Read-only verification after applying 202612050005_profiles_least_privilege.
-- Run as postgres in the Supabase SQL Editor. Replace the UUID placeholders
-- with disposable test accounts before running the role-simulation sections.
--
-- Expected: anon/authenticated have no table-wide SELECT, can select id and
-- nickname only; created_at is not selectable. RLS returns only self and
-- authors with currently visible approved shared decks.

SELECT
  has_table_privilege('anon', 'public.profiles', 'SELECT') AS anon_table_select,
  has_table_privilege('authenticated', 'public.profiles', 'SELECT') AS authenticated_table_select,
  has_column_privilege('anon', 'public.profiles', 'id', 'SELECT') AS anon_id_select,
  has_column_privilege('anon', 'public.profiles', 'nickname', 'SELECT') AS anon_nickname_select,
  has_column_privilege('anon', 'public.profiles', 'created_at', 'SELECT') AS anon_created_at_select,
  has_column_privilege('authenticated', 'public.profiles', 'created_at', 'SELECT') AS authenticated_created_at_select;

SELECT policyname, roles, qual
FROM pg_policies
WHERE schemaname = 'public' AND tablename = 'profiles'
ORDER BY policyname;

-- Anonymous library visibility: must return only profiles that author at
-- least one approved deck visible to an anonymous viewer.
BEGIN;
SET LOCAL ROLE anon;
SELECT count(*) AS anon_visible_profile_count
FROM public.profiles;
SELECT count(*) AS anon_created_at_accessible
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'profiles'
  AND column_name = 'created_at'
  AND has_column_privilege('anon', 'public.profiles', column_name, 'SELECT');
ROLLBACK;

-- Authenticated-owner and viewer/block cases must be checked with disposable
-- accounts A (author), B (viewer), and C (unrelated). Set JWT subject before
-- each query; each section is read-only and runs in its own transaction.
-- Verify A sees own profile; B sees A only while A has an approved deck
-- visible to B; B cannot see A after either side blocks the other; C remains
-- unaffected; pending/rejected decks do not expose their authors' profiles
-- to unrelated viewers. Own pending/rejected submission remains visible to
-- its authenticated owner through profiles_select_own.

BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '<TEST_USER_A_UUID>', true);
SELECT id, nickname FROM public.profiles WHERE id = '<TEST_USER_A_UUID>'::uuid;
ROLLBACK;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '<TEST_USER_B_UUID>', true);
SELECT id, nickname FROM public.profiles
WHERE id IN ('<TEST_USER_A_UUID>'::uuid, '<TEST_USER_C_UUID>'::uuid);
ROLLBACK;
