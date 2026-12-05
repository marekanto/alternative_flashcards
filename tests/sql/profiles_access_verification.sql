-- Read-only/transactional verification after applying 202612050005_profiles_least_privilege.
-- Run as postgres in SQL Editor. Replace the UUID placeholders with disposable
-- test accounts and prepare one approved author, one pending author, one
-- rejected author, one unrelated account, and a viewer. Do not use the owner's
-- only account. The block test calls the existing RPC inside a transaction
-- and rolls it back.
--
-- Expected policy: profiles_select_visible_deck_authors exposes only authors with an approved, currently visible deck.
-- Expected privilege matrix: anon/authenticated can select id,nickname only;
-- neither role has table-wide SELECT or access to created_at.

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

-- Anonymous users can resolve an author with an approved public deck, but
-- cannot enumerate an unrelated account.
BEGIN;
SET LOCAL ROLE anon;
SELECT set_config('request.jwt.claim.sub', '', true);
SELECT count(*) = 1 AS anon_can_read_approved_author
FROM public.profiles WHERE id = '<TEST_APPROVED_AUTHOR_UUID>'::uuid;
SELECT count(*) = 0 AS anon_cannot_read_unrelated_profile
FROM public.profiles WHERE id = '<TEST_UNRELATED_UUID>'::uuid;
ROLLBACK;

-- A profile owner can always read their own nickname even if their own
-- submission is pending. The owner can also inspect their own submission.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '<TEST_PENDING_AUTHOR_UUID>', true);
SELECT count(*) = 1 AS owner_can_read_own_profile
FROM public.profiles WHERE id = '<TEST_PENDING_AUTHOR_UUID>'::uuid;
SELECT count(*) = 1 AS owner_can_read_own_pending_submission
FROM public.shared_decks
WHERE author_id = '<TEST_PENDING_AUTHOR_UUID>'::uuid
  AND moderation_status = 'pending';
ROLLBACK;

-- The same owner rule applies to a rejected submission.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '<TEST_REJECTED_AUTHOR_UUID>', true);
SELECT count(*) = 1 AS owner_can_read_profile_with_rejected_submission
FROM public.profiles WHERE id = '<TEST_REJECTED_AUTHOR_UUID>'::uuid;
SELECT count(*) = 1 AS owner_can_read_own_rejected_submission
FROM public.shared_decks
WHERE author_id = '<TEST_REJECTED_AUTHOR_UUID>'::uuid
  AND moderation_status = 'rejected';
ROLLBACK;

-- A viewer can resolve an approved visible author, but not an unrelated
-- profile. A reciprocal block hides the author's profile in both directions;
-- the unrelated profile remains hidden. The block is rolled back.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '<TEST_VIEWER_UUID>', true);
SELECT count(*) = 1 AS viewer_can_read_visible_approved_author
FROM public.profiles WHERE id = '<TEST_APPROVED_AUTHOR_UUID>'::uuid;
SELECT count(*) = 0 AS viewer_cannot_enumerate_unrelated_profile
FROM public.profiles WHERE id = '<TEST_UNRELATED_UUID>'::uuid;
SELECT public.ugc_block_user('<TEST_APPROVED_AUTHOR_UUID>'::uuid);
SELECT count(*) = 0 AS viewer_cannot_read_blocked_author_profile
FROM public.profiles WHERE id = '<TEST_APPROVED_AUTHOR_UUID>'::uuid;

SELECT set_config('request.jwt.claim.sub', '<TEST_APPROVED_AUTHOR_UUID>', true);
SELECT count(*) = 0 AS blocked_author_cannot_read_viewer_profile
FROM public.profiles WHERE id = '<TEST_VIEWER_UUID>'::uuid;
ROLLBACK;
