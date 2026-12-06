# AltCards — account lifecycle operations

**Status (6 December 2026):** this is an implementation note, not evidence that recovery or account deletion is fully operational. The repository change in PR #158 hardens the account-deletion RPC and improves client cleanup after a successful deletion. Its database migration is **not deployed to production**. Password recovery, email confirmation and mobile deep-link handling remain incomplete.

## Production Auth settings — owner-confirmed read-only review

The following settings were checked in Supabase Dashboard on 5 December 2026. No setting was changed:

| Setting | Observed value |
|---|---|
| Custom SMTP | OFF |
| Confirm email | OFF |
| Reset Password template | Default |
| Site URL | `http://localhost:3000` |
| Redirect URLs | Empty |
| Auth Audit Log writes to Postgres | OFF |

The built-in Supabase mailer is not suitable for public account recovery/confirmation: it is limited to pre-authorised team addresses, a small project-level hourly cap and best-effort delivery without an SLA. A working custom SMTP provider is required before public confirmation/reset flows can be end-to-end tested. No provider has been selected or approved, and no credentials/settings may be added to the repository.

Official guidance:
- Supabase custom SMTP: https://supabase.com/docs/guides/auth/auth-smtp
- Supabase redirect URL configuration: https://supabase.com/docs/guides/auth/redirect-urls
- Supabase password reset: https://supabase.com/docs/guides/auth/passwords

## Account deletion RPC

Production read-only inspection on 6 December 2026 found:

- `public.delete_user_account()` exists and is `SECURITY DEFINER`.
- Its current body deletes `public.app_states` rows for `auth.uid()`, then deletes the matching `auth.users` row.
- EXECUTE grants currently include `PUBLIC`, `anon`, `authenticated`, `service_role` and `postgres`. Only signed-in `authenticated` clients need to call this function from the app.
- A call without an authenticated user has a NULL `auth.uid()` and matches no rows in the current body, but allowing anon/PUBLIC execution is unnecessary.

PR #158 adds a migration that:
- preflights the existing function and required UUID columns;
- keeps the same `void` RPC contract and deletion order;
- rejects a NULL `auth.uid()` with SQLSTATE 42501;
- sets a fixed `search_path` for the SECURITY DEFINER function;
- revokes execution from PUBLIC, anon, service_role and authenticated before granting it back only to authenticated.

**Production state:** the migration has not been applied. Do not treat the grant change as live until the owner separately approves and applies the migration, then rechecks function definition and EXECUTE grants from production.

## Client deletion behavior

The app already presents an explicit irreversible-delete confirmation. PR #158 changes the completion path so:

- if the server RPC returns an error, the app leaves the current session, profile cache and `altcards-v1` local learning state intact and shows an actionable error;
- after the RPC succeeds, the app clears the account-scoped profile cache and local learning state, then attempts a local-only Supabase sign-out. Local cleanup is not skipped just because best-effort token/session cleanup subsequently reports an error;
- the app does not intentionally delete local learning data before the server confirms the deletion.

This improves the client failure boundary but does not replace an end-to-end deletion test.

## Data ownership and deletion outcome

Current production FK inspection indicates:

- the deleted account's profile, app state, XP records, owned shared decks, deck-copy relationships, blocks, target suspensions and moderator grant are deleted/cascaded;
- report reporter IDs and moderation audit actor/target IDs are set to NULL, while report and audit rows may remain under the approved retention schedule;
- deleting a source shared deck removes its `deck_copies` relationships;
- card payloads already copied into another user's independent `app_states` are not automatically removed by source-deck deletion.

The last point is a product/controller decision still required in #134: determine whether a source deck's deletion should also invalidate or remove copied cards from other users' independent learning data, and how copyright/illegal-content takedowns differ from voluntary source deletion. Do not silently expand the deletion RPC to modify other users' learning state without that decision.

## Email confirmation and password recovery — still pending

The app currently has no password-reset request UI/handler, no explicit `PASSWORD_RECOVERY` state handling and no configured native return route for email links. Signup calls Supabase `signUp({ email, password })` without an explicit `emailRedirectTo` route. The native projects do not currently expose a completed AltCards auth callback flow.

Required before this gate can be closed:

1. Select and configure a working custom SMTP provider in the Supabase Dashboard. Do not put SMTP credentials in Git, app source or this document.
2. Agree the exact production web callback and native callback scheme. The current Supabase Site URL/Redirect URLs are unsuitable and empty; no production redirect allowlist change has been made.
3. Implement PKCE callback handling for browser and Capacitor iOS/Android, including cold-start URL and in-app URL-open events, and handle `PASSWORD_RECOVERY` before presenting a password-update form.
4. Implement a localized “Forgot password?” request and usable confirmation/reset return states.
5. Test signup confirmation, recovery request, email link, password update, re-login and expired/invalid link handling on web, Android and iOS.
6. Only after the code path and test destinations are ready, update Supabase Site URL and Redirect URL allowlist manually in Dashboard. Record the approved exact URLs and a screenshot/export of settings without exposing secrets.

## Required disposable-account deletion test

Use a disposable test account that has no privileged moderator role and no unique user data. Never use the owner's only account.

Before deletion, record (counts/IDs only in the test log) a non-empty profile, app state, XP data and a shared deck with a copied-deck relationship. Then:

1. Call the deletion flow while signed in and confirm the irreversible action.
2. Verify the Auth user is gone and the app-state/profile/XP/owned-deck/copy/block/suspension/moderator rows follow the intended FK behavior.
3. Verify report and audit records retain/null identifiers as intended under the retention schedule.
4. Verify another account's independent learning state remains intact; separately test/document the approved copied-card/takedown outcome.
5. Simulate an RPC rejection and verify the original test account remains signed in with local profile and `altcards-v1` data untouched.
6. Re-run the test on browser, Android and iOS using disposable accounts.

Production Auth settings and function grants must be rechecked after any approved migration. Do not close #134 until the recovery, confirmation and deletion acceptance criteria are evidenced.
