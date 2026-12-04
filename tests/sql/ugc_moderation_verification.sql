-- Repeatable smoke checks for the UGC moderation migration.
-- Run in Supabase SQL Editor after the migration, with TEST_USER_A_UUID and
-- TEST_USER_B_UUID replaced by two disposable Auth user UUIDs.
-- Run as the SQL Editor/database owner. The transaction is rolled back.

BEGIN;

DO $identity_checks$
DECLARE
  v_user_a uuid := '<TEST_USER_A_UUID>'::uuid;
  v_user_b uuid := '<TEST_USER_B_UUID>'::uuid;
BEGIN
  IF v_user_a = v_user_b THEN
    RAISE EXCEPTION 'Use two different disposable Auth users.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_user_a)
     OR NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_user_b) THEN
    RAISE EXCEPTION 'Both test UUIDs must exist in auth.users.';
  END IF;
END;
$identity_checks$;

-- Simulate User A (not a moderator). The synthetic claim is local to this
-- transaction and does not create/change an Auth session.
SELECT set_config('request.jwt.claim.sub', '<TEST_USER_A_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_USER_A_UUID>', 'role', 'authenticated')::text,
  true
);

DO $user_a_checks$
DECLARE
  v_approved_visible boolean;
  v_pending_visible boolean;
BEGIN
  IF public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'User A must not have moderator access for this test.';
  END IF;
  IF NOT public.ugc_can_publish() THEN
    RAISE EXCEPTION 'User A should be able to publish before any suspension.';
  END IF;

  v_approved_visible := public.ugc_can_read_shared_deck(
    '<TEST_USER_B_UUID>'::uuid, 'approved'
  );
  v_pending_visible := public.ugc_can_read_shared_deck(
    '<TEST_USER_B_UUID>'::uuid, 'pending'
  );

  IF NOT v_approved_visible THEN
    RAISE EXCEPTION 'An unblocked, non-suspended approved deck should be visible.';
  END IF;
  IF v_pending_visible THEN
    RAISE EXCEPTION 'A non-author/non-moderator must not see pending content.';
  END IF;

  IF NOT public.ugc_can_read_shared_deck(
    '<TEST_USER_A_UUID>'::uuid, 'pending'
  ) THEN
    RAISE EXCEPTION 'An author must be able to see their own pending content.';
  END IF;
END;
$user_a_checks$;

-- Add a personal block and prove it affects only User A's view.
INSERT INTO public.ugc_user_blocks (blocker_id, blocked_user_id)
VALUES ('<TEST_USER_A_UUID>'::uuid, '<TEST_USER_B_UUID>'::uuid)
ON CONFLICT (blocker_id, blocked_user_id) DO NOTHING;

DO $block_checks$
BEGIN
  IF public.ugc_can_read_shared_deck('<TEST_USER_B_UUID>'::uuid, 'approved') THEN
    RAISE EXCEPTION 'A blocked creator must be hidden from the blocker.';
  END IF;
END;
$block_checks$;

-- Simulate User B. A block made by A must not hide B's own content or make
-- B a moderator. Reset both Supabase JWT claim settings before assertions.
SELECT set_config('request.jwt.claim.sub', '<TEST_USER_B_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_USER_B_UUID>', 'role', 'authenticated')::text,
  true
);

DO $user_b_checks$
BEGIN
  IF public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'User B must not have moderator access for this test.';
  END IF;
  IF NOT public.ugc_can_read_shared_deck('<TEST_USER_B_UUID>'::uuid, 'pending') THEN
    RAISE EXCEPTION 'A user must be able to see their own pending submission.';
  END IF;
END;
$user_b_checks$;

ROLLBACK;
