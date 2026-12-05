-- End-to-end SQL smoke checks for the UGC moderation migration.
-- Run in Supabase SQL Editor after applying the migration.
-- Replace these placeholders with four disposable Auth user UUIDs and one
-- pending deck ID owned by TEST_USER_B_UUID. Do not use the owner's only
-- account as TEST_USER_A/B/C. TEST_MODERATOR_UUID may be the owner account.
-- The entire script is transactional and ends in ROLLBACK; no test changes persist.

BEGIN;

DO $fixture_check$
DECLARE
  v_user_a uuid := '<TEST_USER_A_UUID>'::uuid;
  v_user_b uuid := '<TEST_USER_B_UUID>'::uuid;
  v_user_c uuid := '<TEST_USER_C_UUID>'::uuid;
  v_moderator uuid := '<TEST_MODERATOR_UUID>'::uuid;
  v_deck_id text := '<TEST_PENDING_DECK_ID>';
BEGIN
  IF v_user_a = v_user_b OR v_user_a = v_user_c
     OR v_user_b = v_user_c OR v_user_a = v_moderator
     OR v_user_b = v_moderator OR v_user_c = v_moderator THEN
    RAISE EXCEPTION 'Use three distinct disposable users and a separate moderator account.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_user_a)
     OR NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_user_b)
     OR NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_user_c)
     OR NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_moderator) THEN
    RAISE EXCEPTION 'All four UUIDs must exist in auth.users.';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.shared_decks
    WHERE id::text = v_deck_id
      AND author_id = v_user_b
      AND moderation_status = 'pending'
  ) THEN
    RAISE EXCEPTION 'TEST_PENDING_DECK_ID must identify a pending deck owned by User B.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.deck_copies
    WHERE user_id = v_user_a AND deck_id::text = v_deck_id
  ) THEN
    RAISE EXCEPTION 'Use a fresh User A account with no prior copy of the test deck.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.ugc_deck_reports
    WHERE reporter_id = v_user_a
      AND target_deck_id = v_deck_id
      AND status IN ('open', 'in_review')
  ) THEN
    RAISE EXCEPTION 'User A already has an open report for the test deck; use a fresh deck or reporter.';
  END IF;
END;
$fixture_check$;

-- Temporarily grant the test moderator role. This is rolled back at the end.
INSERT INTO public.ugc_moderators (user_id)
VALUES ('<TEST_MODERATOR_UUID>'::uuid)
ON CONFLICT (user_id) DO NOTHING;

SELECT set_config('altcards.test_deck_id', '<TEST_PENDING_DECK_ID>', true);
SET LOCAL ROLE authenticated;

-- A normal user must not be able to read somebody else's pending deck or open
-- the moderator queue.
SELECT set_config('request.jwt.claim.sub', '<TEST_USER_A_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_USER_A_UUID>', 'role', 'authenticated')::text,
  true
);

DO $user_a_pending_checks$
DECLARE
  v_count bigint;
  v_denied boolean := false;
BEGIN
  IF public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'User A unexpectedly has moderator access.';
  END IF;
  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'A non-author must not read another author''s pending deck.';
  END IF;

  BEGIN
    PERFORM * FROM public.ugc_get_moderation_queue();
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := true;
  END;
  IF NOT v_denied THEN
    RAISE EXCEPTION 'A non-moderator unexpectedly read the moderation queue.';
  END IF;
END;
$user_a_pending_checks$;

-- The author can see their own pending deck, but cannot approve it directly.
SELECT set_config('request.jwt.claim.sub', '<TEST_USER_B_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_USER_B_UUID>', 'role', 'authenticated')::text,
  true
);

DO $author_checks$
DECLARE
  v_count bigint;
  v_status text;
  v_new_deck_id text;
BEGIN
  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'An author must be able to read their own pending deck.';
  END IF;

  -- Normal app submission fields should create a pending deck by default.
  INSERT INTO public.shared_decks (author_id, name, lang, cards)
  SELECT auth.uid(), sd.name || ' (moderation test)', sd.lang, sd.cards
  FROM public.shared_decks AS sd
  WHERE sd.id::text = current_setting('altcards.test_deck_id')
  RETURNING id::text INTO v_new_deck_id;
  IF v_new_deck_id IS NULL THEN
    RAISE EXCEPTION 'Pending shared-deck submission did not return an ID.';
  END IF;
  SELECT moderation_status INTO v_status
  FROM public.shared_decks WHERE id::text = v_new_deck_id;
  IF v_status <> 'pending' THEN
    RAISE EXCEPTION 'A new shared deck must default to pending, got %.', v_status;
  END IF;

  -- A client must not promote its own deck or forge moderator metadata.
  UPDATE public.shared_decks
  SET moderation_status = 'approved',
      moderated_at = now(),
      moderated_by = auth.uid(),
      moderation_reason = 'forged'
  WHERE id::text = v_new_deck_id;

  SELECT moderation_status INTO v_status
  FROM public.shared_decks WHERE id::text = v_new_deck_id;
  IF v_status <> 'pending' THEN
    RAISE EXCEPTION 'A normal user changed their own deck to approved.';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.shared_decks
    WHERE id::text = v_new_deck_id
      AND (moderated_at IS NOT NULL OR moderated_by IS NOT NULL
           OR moderation_reason IS NOT NULL)
  ) THEN
    RAISE EXCEPTION 'A normal user forged moderator metadata.';
  END IF;
END;
$author_checks$;

-- Only the moderator can approve, review reports, suspend or restore.
SELECT set_config('request.jwt.claim.sub', '<TEST_MODERATOR_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_MODERATOR_UUID>', 'role', 'authenticated')::text,
  true
);

DO $moderator_approval$
DECLARE
  v_count bigint;
BEGIN
  IF NOT public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'The test moderator role was not recognized.';
  END IF;

  PERFORM public.ugc_moderate_shared_deck(
    current_setting('altcards.test_deck_id'), 'approved', NULL
  );

  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id')
    AND moderation_status = 'approved';
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Moderator approval did not change the deck status.';
  END IF;
END;
$moderator_approval$;

-- Editing an approved deck by its author must return it to pending so changed
-- material receives a fresh review before public visibility.
SELECT set_config('request.jwt.claim.sub', '<TEST_USER_B_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_USER_B_UUID>', 'role', 'authenticated')::text,
  true
);

DO $edited_deck_requeue$
DECLARE
  v_status text;
BEGIN
  UPDATE public.shared_decks
  SET name = name || ' (edited)'
  WHERE id::text = current_setting('altcards.test_deck_id');

  SELECT moderation_status INTO v_status
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');

  IF v_status <> 'pending' THEN
    RAISE EXCEPTION 'An author edit must send previously approved content back to pending.';
  END IF;
END;
$edited_deck_requeue$;

SELECT set_config('request.jwt.claim.sub', '<TEST_MODERATOR_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_MODERATOR_UUID>', 'role', 'authenticated')::text,
  true
);
SELECT public.ugc_moderate_shared_deck(
  current_setting('altcards.test_deck_id'), 'approved', NULL
);

-- Approved content is visible to an unblocked user; a personal block hides it
-- only from the blocker and stops that user's server-side copy relationship.
SELECT set_config('request.jwt.claim.sub', '<TEST_USER_A_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_USER_A_UUID>', 'role', 'authenticated')::text,
  true
);

DO $block_report_checks$
DECLARE
  v_count bigint;
  v_report_id uuid;
  v_deck_id_type regtype;
  v_copy_count_before integer;
BEGIN
  SELECT a.atttypid::regtype INTO v_deck_id_type
  FROM pg_attribute AS a
  WHERE a.attrelid = 'public.deck_copies'::regclass
    AND a.attname = 'deck_id'
    AND NOT a.attisdropped;
  IF v_deck_id_type IS NULL THEN
    RAISE EXCEPTION 'deck_copies.deck_id column type not found.';
  END IF;

  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Approved unblocked content should be visible.';
  END IF;

  v_report_id := public.ugc_report_shared_deck(
    current_setting('altcards.test_deck_id'), 'other', 'Automated moderation smoke test'
  );
  IF v_report_id IS NULL THEN
    RAISE EXCEPTION 'Report RPC did not return a report ID.';
  END IF;
  PERFORM public.ugc_block_user('<TEST_USER_B_UUID>'::uuid);

  -- The block is reciprocal: B must also stop seeing A's public decks.
  PERFORM set_config('request.jwt.claim.sub', '<TEST_USER_B_UUID>', true);
  PERFORM set_config(
    'request.jwt.claims',
    jsonb_build_object('sub', '<TEST_USER_B_UUID>', 'role', 'authenticated')::text,
    true
  );
  IF private.ugc_can_read_shared_deck('<TEST_USER_A_UUID>'::uuid, 'approved') THEN
    RAISE EXCEPTION 'A blocked user must not see the blocker''s public decks.';
  END IF;
  PERFORM set_config('request.jwt.claim.sub', '<TEST_USER_A_UUID>', true);
  PERFORM set_config(
    'request.jwt.claims',
    jsonb_build_object('sub', '<TEST_USER_A_UUID>', 'role', 'authenticated')::text,
    true
  );

  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'A blocked creator must be hidden from the blocker''s library.';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.ugc_list_blocked_users()
    WHERE blocked_user_id = '<TEST_USER_B_UUID>'::uuid
  ) THEN
    RAISE EXCEPTION 'Blocked-user list did not return the caller''s block.';
  END IF;

  BEGIN
    EXECUTE format(
      'INSERT INTO public.deck_copies (user_id, deck_id) VALUES ($1, $2::%s)',
      v_deck_id_type
    ) USING auth.uid(), current_setting('altcards.test_deck_id');
    GET DIAGNOSTICS v_count = ROW_COUNT;
  EXCEPTION WHEN insufficient_privilege THEN
    v_count := 0;
  END;
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'A blocked creator deck unexpectedly allowed a copy relationship.';
  END IF;

  PERFORM public.ugc_unblock_user('<TEST_USER_B_UUID>'::uuid);
  SELECT copy_count INTO v_copy_count_before
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');

  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Unblocking should restore visibility.';
  END IF;

  EXECUTE format(
    'INSERT INTO public.deck_copies (user_id, deck_id) VALUES ($1, $2::%s)',
    v_deck_id_type
  ) USING auth.uid(), current_setting('altcards.test_deck_id');
  GET DIAGNOSTICS v_count = ROW_COUNT;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'An unblocked approved deck should allow a copy relationship.';
  END IF;
  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id')
    AND copy_count = v_copy_count_before + 1;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Copy counter trigger did not increment copy_count after copying an approved deck.';
  END IF;
  DELETE FROM public.deck_copies
  WHERE user_id = auth.uid()
    AND deck_id::text = current_setting('altcards.test_deck_id');
END;
$block_report_checks$;

-- A third user is not affected by User A's personal block.
SELECT set_config('request.jwt.claim.sub', '<TEST_USER_C_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_USER_C_UUID>', 'role', 'authenticated')::text,
  true
);

DO $other_viewer_checks$
DECLARE
  v_count bigint;
BEGIN
  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'A personal block must not hide the creator from unrelated users.';
  END IF;
END;
$other_viewer_checks$;

-- Moderator report review, audit history and global author suspension.
SELECT set_config('request.jwt.claim.sub', '<TEST_MODERATOR_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_MODERATOR_UUID>', 'role', 'authenticated')::text,
  true
);

DO $moderator_audit_checks$
DECLARE
  v_report_id uuid;
  v_count bigint;
BEGIN
  SELECT report_id INTO v_report_id
  FROM public.ugc_get_moderation_reports()
  WHERE deck_id = current_setting('altcards.test_deck_id')
  LIMIT 1;
  IF v_report_id IS NULL THEN
    RAISE EXCEPTION 'Moderator report queue did not return the test report.';
  END IF;

  SELECT count(*) INTO v_count
  FROM public.ugc_get_moderation_actions(100)
  WHERE action = 'deck_approved'
    AND target_deck_id = current_setting('altcards.test_deck_id');
  IF v_count < 1 THEN
    RAISE EXCEPTION 'Moderator audit history did not record deck approval.';
  END IF;

  PERFORM public.ugc_mark_report_in_review(v_report_id, 'Moderator started review');
  IF NOT EXISTS (
    SELECT 1 FROM public.ugc_get_moderation_reports()
    WHERE report_id = v_report_id AND report_status = 'in_review'
  ) THEN
    RAISE EXCEPTION 'Report did not transition to in_review.';
  END IF;
  PERFORM public.ugc_resolve_deck_report(v_report_id, 'resolved', 'Smoke test complete');
  PERFORM public.ugc_suspend_author('<TEST_USER_B_UUID>'::uuid, 'Automated moderation smoke test');
END;
$moderator_audit_checks$;

SELECT set_config('request.jwt.claim.sub', '<TEST_USER_B_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_USER_B_UUID>', 'role', 'authenticated')::text,
  true
);

DO $suspension_checks$
DECLARE
  v_count bigint;
BEGIN
  IF public.ugc_can_publish() THEN
    RAISE EXCEPTION 'Suspended author must not be allowed to publish.';
  END IF;

  BEGIN
    INSERT INTO public.shared_decks (author_id, name, lang, cards)
    SELECT auth.uid(), sd.name || ' (suspension test)', sd.lang, sd.cards
    FROM public.shared_decks AS sd
    WHERE sd.id::text = current_setting('altcards.test_deck_id');
    RAISE EXCEPTION 'A suspended author unexpectedly published a new deck.';
  EXCEPTION WHEN insufficient_privilege THEN
    NULL;
  END;

  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'An author should still be able to see their own suspended deck status.';
  END IF;
END;
$suspension_checks$;

SELECT set_config('request.jwt.claim.sub', '<TEST_USER_A_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_USER_A_UUID>', 'role', 'authenticated')::text,
  true
);

DO $public_suspension_checks$
DECLARE
  v_count bigint;
BEGIN
  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'Moderator suspension must hide the creator''s public content from others.';
  END IF;
END;
$public_suspension_checks$;

SELECT set_config('request.jwt.claim.sub', '<TEST_MODERATOR_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_MODERATOR_UUID>', 'role', 'authenticated')::text,
  true
);
SELECT public.ugc_restore_author('<TEST_USER_B_UUID>'::uuid, 'Smoke test restore');

SELECT set_config('request.jwt.claim.sub', '<TEST_USER_A_UUID>', true);
SELECT set_config(
  'request.jwt.claims',
  jsonb_build_object('sub', '<TEST_USER_A_UUID>', 'role', 'authenticated')::text,
  true
);

DO $restore_checks$
DECLARE
  v_count bigint;
BEGIN
  SELECT count(*) INTO v_count
  FROM public.shared_decks
  WHERE id::text = current_setting('altcards.test_deck_id');
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Restoring the author should restore approved deck visibility.';
  END IF;
END;
$restore_checks$;

-- Roll back moderator grant, test report, block, suspension, audit rows and deck.
ROLLBACK;
