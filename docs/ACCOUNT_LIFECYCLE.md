# AltCards — account lifecycle operations

**Status (7 December 2026):** implementation work for password recovery, email confirmation and mobile deep links is in the feature branch `feat/auth-recovery-deep-links`. It is not yet merged or end-to-end tested. PR #158 hardens the account-deletion RPC and improves client cleanup after a successful deletion. Its database migration is **not deployed to production**. No production Auth setting, SMTP configuration, DNS record or account has been changed.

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

## Email confirmation and password recovery — implementation in progress

The feature branch `feat/auth-recovery-deep-links` adds:

- Supabase Auth `flowType: 'pkce'` with explicit code exchange after browser redirects and native deep links. Automatic URL detection is disabled so the app registers its auth listener before processing the one-time authorization code.
- A localized “Forgot password?” action using `resetPasswordForEmail`, a localized new-password form triggered by `PASSWORD_RECOVERY`, and `updateUser({ password })` with minimum-length and confirmation checks.
- `emailRedirectTo` for signup is deliberately guarded by `EMAIL_CONFIRMATION_REDIRECT_ENABLED`, currently `false` because production Confirm Email is off and the redirect allowlist is empty. Turn this code flag on only after SMTP delivery, Confirm Email and exact redirect allowlist configuration are approved. Password recovery uses `redirectTo`; its email delivery remains unavailable until SMTP and the exact allowlist are configured. The web return address is derived from the app's current origin and pathname: the currently deployed GitHub Pages path is `https://marekanto.github.io/alternative_flashcards/`; after the custom domain is connected, this naturally becomes `https://getaltcards.com/`.
- Capacitor `@capacitor/app` 8.1.2, a bundled native bridge, cold-start `getLaunchUrl()` handling and warm `appUrlOpen` handling for the validated `altcards://auth/callback` URI. Android and iOS both register the `altcards` scheme.
- Callback code is exchanged once through the same Supabase client and PKCE verifier; codes from unrelated URLs are ignored. Invalid/expired callbacks show an actionable error.

**Not yet verified:** PR CI, signup confirmation, recovery request, password update, re-login and expired/invalid links on web, Android and iOS. Repository implementation does not prove that the configured Auth settings or email delivery are operational.

Required before this gate can be closed:

1. Select and configure a working custom SMTP provider in the Supabase Dashboard. Do not put SMTP credentials in Git, app source or this document.
2. Keep the production Auth settings unchanged until the PR is merged and a delivery provider has been selected. Then manually set the web Site URL to the approved primary web origin and add the exact current web return URL, the future `https://getaltcards.com/` return URL when that domain is serving the app, and `altcards://auth/callback` to the Redirect URL allowlist. Do not add broad wildcard redirects.
3. Enable email confirmation only after SMTP and redirect allowlist are configured and the owner approves the change.
4. Test signup confirmation, recovery request, email link, password update, re-login and expired/invalid link handling on web, Android and iOS using disposable accounts.
5. Record the approved exact URLs and a screenshot/export of Auth settings without exposing secrets.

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
