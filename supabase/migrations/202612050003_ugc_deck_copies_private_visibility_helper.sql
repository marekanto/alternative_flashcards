-- Keep the deck-copy insert policy on the non-exposed visibility helper.

BEGIN;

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
        AND private.ugc_can_read_shared_deck(sd.author_id, sd.moderation_status)
    )
  );

COMMIT;
