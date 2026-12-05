-- AltCards report-led instant publishing verification.
-- Replace all four UUID placeholders with three disposable non-moderator Auth
-- users (A/B/C) and the existing owner moderator. The entire test rolls back.
-- Never use the owner's account as one of A/B/C; do not delete any account.
BEGIN;

DO $preflight$
DECLARE
  v_a uuid := '<TEST_USER_A_UUID>'::uuid;
  v_b uuid := '<TEST_USER_B_UUID>'::uuid;
  v_c uuid := '<TEST_USER_C_UUID>'::uuid;
  v_moderator uuid := '<TEST_MODERATOR_UUID>'::uuid;
BEGIN
  IF v_a = v_b OR v_a = v_c OR v_a = v_moderator
     OR v_b = v_c OR v_b = v_moderator OR v_c = v_moderator THEN
    RAISE EXCEPTION 'Use three distinct disposable users and a separate moderator account.';
  END IF;
  IF (SELECT count(*) FROM auth.users WHERE id IN (v_a, v_b, v_c, v_moderator)) <> 4 THEN
    RAISE EXCEPTION 'All four fixture Auth users must exist.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.ugc_moderators WHERE user_id = v_moderator) THEN
    RAISE EXCEPTION 'TEST_MODERATOR_UUID must be an existing moderator.';
  END IF;
END;
$preflight$;

SET LOCAL ROLE authenticated;

DO $no_acceptance$
DECLARE
  v_id text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '<TEST_USER_B_UUID>', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub','<TEST_USER_B_UUID>','role','authenticated')::text, true);

  IF public.ugc_can_publish() THEN
    RAISE EXCEPTION 'A user without the current rules acceptance must not be allowed to publish.';
  END IF;

  BEGIN
    INSERT INTO public.shared_decks (author_id, name, lang, cards)
    VALUES (
      auth.uid(),
      'UGC test - must not publish without acceptance',
      'en',
      jsonb_build_array(jsonb_build_object('front','hello','back','hola'))
    )
    RETURNING id::text INTO v_id;
    RAISE EXCEPTION 'A user without rules acceptance unexpectedly published a deck.';
  EXCEPTION
    WHEN insufficient_privilege THEN
      NULL;
  END;
END;
$no_acceptance$;

DO $publish_checks$
DECLARE
  v_deck_id text;
  v_status text;
  v_before_count bigint;
  v_after_count bigint;
  v_filter_message text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '<TEST_USER_B_UUID>', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub','<TEST_USER_B_UUID>','role','authenticated')::text, true);

  SELECT count(*) INTO v_before_count FROM public.shared_decks;

  PERFORM public.ugc_accept_community_rules('v1.0-2026-12-05');
  IF NOT public.ugc_can_publish() THEN
    RAISE EXCEPTION 'Rules acceptance was not recorded for the author.';
  END IF;

  INSERT INTO public.shared_decks (author_id, name, lang, cards, moderation_status)
  VALUES (
    auth.uid(),
    'UGC instant publish test',
    'en',
    jsonb_build_array(jsonb_build_object('front','hello','back','hola')),
    'pending'
  )
  RETURNING id::text INTO v_deck_id;

  SELECT moderation_status INTO v_status
  FROM public.shared_decks WHERE id::text = v_deck_id;

  IF v_status <> 'approved' THEN
    RAISE EXCEPTION 'A valid submission must be published immediately; got status %.', v_status;
  END IF;

  -- Client-supplied status is not authoritative; the trigger sets approved.
  BEGIN
    UPDATE public.shared_decks
    SET moderation_status = 'removed', moderated_by = auth.uid()
    WHERE id::text = v_deck_id;
  EXCEPTION
    WHEN insufficient_privilege THEN
      NULL;
  END;

  SELECT moderation_status INTO v_status
  FROM public.shared_decks WHERE id::text = v_deck_id;
  IF v_status <> 'approved' THEN
    RAISE EXCEPTION 'A normal author changed server-controlled moderation status.';
  END IF;

  -- A material edit is screened but remains public when it passes.
  UPDATE public.shared_decks
  SET name = 'UGC instant publish test edited'
  WHERE id::text = v_deck_id;

  SELECT moderation_status INTO v_status
  FROM public.shared_decks WHERE id::text = v_deck_id;
  IF v_status <> 'approved' THEN
    RAISE EXCEPTION 'A valid edit should remain public, got status %.', v_status;
  END IF;

  -- High-confidence prohibited text must be rejected before insertion.
  BEGIN
    INSERT INTO public.shared_decks (author_id, name, lang, cards)
    VALUES (
      auth.uid(),
      'Filter negative test',
      'en',
      jsonb_build_array(jsonb_build_object('front','pornography','back','prohibited test term'))
    );
    RAISE EXCEPTION 'The deterministic filter did not reject a high-confidence prohibited test string.';
  EXCEPTION
    WHEN SQLSTATE '22023' THEN
      GET STACKED DIAGNOSTICS v_filter_message = MESSAGE_TEXT;
      IF v_filter_message NOT LIKE 'UGC_FILTER_BLOCKED%' THEN
        RAISE EXCEPTION 'Unexpected filter error: %', v_filter_message;
      END IF;
  END;

  SELECT count(*) INTO v_after_count FROM public.shared_decks;
  IF v_after_count <> v_before_count + 1 THEN
    RAISE EXCEPTION 'Only the valid published test deck should have been stored.';
  END IF;

  PERFORM set_config('altcards.test_deck_id', v_deck_id, true);
END;
$publish_checks$;

-- Other users can see a published deck and can report it, but cannot access
-- the private report table or moderation RPCs.
DO $viewer_checks$
DECLARE
  v_deck_id text := current_setting('altcards.test_deck_id');
  v_report_id uuid;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '<TEST_USER_A_UUID>', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub','<TEST_USER_A_UUID>','role','authenticated')::text, true);

  IF NOT EXISTS (SELECT 1 FROM public.shared_decks WHERE id::text = v_deck_id) THEN
    RAISE EXCEPTION 'A published deck should be visible to an unblocked viewer.';
  END IF;
  IF public.ugc_is_moderator() THEN
    RAISE EXCEPTION 'A regular user unexpectedly has moderator privileges.';
  END IF;

  BEGIN
    PERFORM public.ugc_get_moderation_reports();
    RAISE EXCEPTION 'A non-moderator unexpectedly accessed the report queue.';
  EXCEPTION WHEN insufficient_privilege THEN
    NULL;
  END;

  v_report_id := public.ugc_report_shared_deck(v_deck_id, 'spam', 'Disposable report-led publish test.');
  IF v_report_id IS NULL THEN
    RAISE EXCEPTION 'The report RPC did not return a report ID.';
  END IF;
  PERFORM set_config('altcards.test_report_id', v_report_id::text, true);

  IF has_table_privilege('authenticated', 'public.ugc_deck_reports', 'SELECT') THEN
    RAISE EXCEPTION 'Authenticated users must not have direct report-table SELECT access.';
  END IF;
END;
$viewer_checks$;

-- A personal reciprocal block hides content in both directions but does not
-- affect an unrelated viewer.
DO $block_checks$
DECLARE
  v_deck_id text := current_setting('altcards.test_deck_id');
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '<TEST_USER_A_UUID>', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub','<TEST_USER_A_UUID>','role','authenticated')::text, true);
  PERFORM public.ugc_block_user('<TEST_USER_B_UUID>'::uuid);

  IF private.ugc_can_read_shared_deck('<TEST_USER_B_UUID>'::uuid, 'approved') THEN
    RAISE EXCEPTION 'User A should not see User B content after blocking.';
  END IF;

  PERFORM set_config('request.jwt.claim.sub', '<TEST_USER_C_UUID>', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub','<TEST_USER_C_UUID>','role','authenticated')::text, true);

  IF NOT private.ugc_can_read_shared_deck('<TEST_USER_B_UUID>'::uuid, 'approved') THEN
    RAISE EXCEPTION 'An unrelated viewer should still see the public deck.';
  END IF;
END;
$block_checks$;

-- The existing moderator can remove a published deck, resolve the report and
-- record the audit action. No test row or state is retained after ROLLBACK.
DO $moderation_checks$
DECLARE
  v_deck_id text := current_setting('altcards.test_deck_id');
  v_report_id uuid := current_setting('altcards.test_report_id')::uuid;
  v_status text;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '<TEST_MODERATOR_UUID>', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub','<TEST_MODERATOR_UUID>','role','authenticated')::text, true);

  PERFORM public.ugc_moderate_shared_deck(v_deck_id, 'removed', 'Disposable test removal.');
  PERFORM public.ugc_resolve_deck_report(v_report_id, 'resolved', 'Disposable verification completed.');

  SELECT moderation_status INTO v_status
  FROM public.shared_decks WHERE id::text = v_deck_id;
  IF v_status <> 'removed' THEN
    RAISE EXCEPTION 'Moderator removal did not hide the published test deck.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.ugc_get_moderation_actions(100) AS action_row
    WHERE action_row.report_id = v_report_id
      AND action_row.action = 'report_resolved'
  ) THEN
    RAISE EXCEPTION 'Moderator report resolution was not written to the moderator-only audit RPC.';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.ugc_get_moderation_actions(100) AS action_row
    WHERE action_row.target_deck_id = v_deck_id
      AND action_row.action = 'deck_removed'
  ) THEN
    RAISE EXCEPTION 'Deck removal was not written to the moderator-only audit RPC.';
  END IF;
END;
$moderation_checks$;

-- Global suspension prevents publishing and editing even for users who have
-- accepted the currently published rules version.
DO $suspension_checks$
DECLARE
  v_blocked boolean := false;
BEGIN
  PERFORM set_config('request.jwt.claim.sub', '<TEST_MODERATOR_UUID>', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub','<TEST_MODERATOR_UUID>','role','authenticated')::text, true);
  PERFORM public.ugc_suspend_author('<TEST_USER_B_UUID>'::uuid, 'Disposable suspension test.');

  PERFORM set_config('request.jwt.claim.sub', '<TEST_USER_B_UUID>', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub','<TEST_USER_B_UUID>','role','authenticated')::text, true);
  IF public.ugc_can_publish() THEN
    RAISE EXCEPTION 'A suspended author must not be allowed to publish.';
  END IF;
  BEGIN
    INSERT INTO public.shared_decks (author_id, name, lang, cards)
    VALUES (
      auth.uid(),
      'Suspension filter test',
      'en',
      jsonb_build_array(jsonb_build_object('front','good','back','bueno'))
    );
  EXCEPTION WHEN insufficient_privilege THEN
    v_blocked := true;
  END;
  IF NOT v_blocked THEN
    RAISE EXCEPTION 'A suspended author unexpectedly inserted a public deck.';
  END IF;

  PERFORM set_config('request.jwt.claim.sub', '<TEST_MODERATOR_UUID>', true);
  PERFORM set_config('request.jwt.claims',
    jsonb_build_object('sub','<TEST_MODERATOR_UUID>','role','authenticated')::text, true);
  PERFORM public.ugc_restore_author('<TEST_USER_B_UUID>'::uuid, 'End of disposable suspension test.');
END;
$suspension_checks$;

ROLLBACK;
