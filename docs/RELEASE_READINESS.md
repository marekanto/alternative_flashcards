# AltCards release readiness

**Status:** Not ready for public release; release candidate not tagged  
**Last reviewed:** 2026-12-04  
**Baseline:** `main` at `e78cd3c8f17a16e9973339f5ed858115c004a48d` (includes PR #128)  
**Tracking issue:** [#124 — Prepare AltCards stable release candidate and app-store submission](https://github.com/marekanto/alternative_flashcards/issues/124)

This document separates what CI has actually demonstrated from behavior that still needs end-to-end or physical-device verification. A successful native build or simulator launch is not evidence that every app feature works on a phone.

## 1. Verified build evidence

| Area | Evidence | Result | What this does not prove |
|---|---|---|---|
| Shared mobile web bundle | `npm ci`, `npm run build:mobile`, `npm run test:mobile-build` on commit `91a1a015` | Pass | Full application behavior |
| Android | Debug APK built; installed, force-stopped, relaunched and process ID checked in API 36 / Pixel 7 Pro emulator; run [47431639207](https://github.com/marekanto/alternative_flashcards/actions/runs/47431639207) | Pass — launch smoke test | UI flows, persistence, offline operation, sync, physical Android behavior |
| iOS | Xcode 26.3 on macOS runner; Capacitor sync; unsigned Simulator build; installed and launched with `simctl`; run [47431639238](https://github.com/marekanto/alternative_flashcards/actions/runs/47431639238) | Pass — simulator smoke test | Full UI flows, physical iPhone behavior, signing or distribution build |
| Repository quality gates | Python smoke tests, typed-answer scoring, Python compilation and workflow YAML/shell validation in Android CI | Pass | Functional regression of all app workflows |

The iOS bootstrap currently selects the first available iPhone simulator and logs its UDID, but not the simulator model name. Record the device name in a future run before treating the model as part of formal test evidence.

## 2. Release gates

| Gate | Current state | Required evidence / action |
|---|---|---|
| Shared source and Capacitor packaging | Pass | Keep root `index.html` as the only editable app source; generated `www/` and native `public/` folders remain build output |
| Android debug build and emulator launch | Pass, limited | Add real-device testing; current CI checks process launch only |
| iOS simulator build and launch | Pass, limited | Add real-iPhone testing; current CI does not exercise feature flows |
| Existing-account data preservation | Pending | Test with an existing account containing a non-empty deck; compare cards, progress, review dates and settings before/after install, upgrade and sync |
| Local persistence and restart | Pending | Force-close/reopen each app and verify decks, cards, SRS state, preferences and pending sync survive |
| Offline study and reconnect | Pending | Cold start offline after prior sign-in; study and edit locally; reconnect; verify sync and conflict/error handling without data loss |
| Authentication and recovery | Release blocker | Verify email confirmation and password recovery links from both mobile platforms. The current source uses email/password sign-up and sign-in; no explicit auth redirect/deep-link configuration or password-reset flow was found in `index.html` |
| Import and export | Pending | Test CSV and TSV file import, pasted import, duplicates, quoted fields, clipboard backup and restore |
| Platform interactions | Pending | Keyboard/safe areas, Android Back, iOS suspend/resume, file picker, clipboard, speech synthesis and external links |
| Shared library and account deletion | Pending | Test sharing/copy/unshare with test accounts; test deletion only with a disposable account and verify backend cleanup |
| Physical Android test | Blocked by device availability | Owner or tester needs to complete the Android device checklist |
| Physical iPhone test | Pending | Owner or tester needs to complete the iPhone device checklist |
| App identifiers | Owner confirmation required | Confirm `com.marekanto.altcards` for both stores before signing or submission |
| Versioning | Decision required | Android currently has `versionName "1.0"` / `versionCode 1`; iOS has `MARKETING_VERSION = 1.0` / `CURRENT_PROJECT_VERSION = 1`; npm package metadata is `0.1.0`. Define the first store version and the source of truth before creating a release tag |
| Store artwork | Not ready | Current Capacitor icon and splash assets are placeholders; replace with approved AltCards artwork and prepare store screenshots |
| Privacy and support | Not ready | Publish a privacy policy and support/contact destination after owner confirms legal/contact details and provider settings |
| Signing and store delivery | Not ready | Configure Apple signing/provisioning and Google Play release signing; produce and validate signed release artifacts |
| Rollback/recovery | Pending | Document a safe rollback path and verify backup/restore before release |

## 3. Data and external-service inventory for privacy disclosures

This is a source-code inventory, not a legal policy. Confirm actual Supabase project settings, database policies, processor terms, retention and deletion behavior before publishing a privacy statement.

### Account and learning data

- **Authentication:** email/password registration and sign-in through Supabase Auth.
- **Profile:** nickname stored/read through the `profiles` table.
- **Learning state:** the app saves its full state locally under `localStorage` key `altcards-v1`. When signed in, the state is uploaded to and downloaded from Supabase `app_states`; this includes decks, cards, study history/progress and settings.
- **Synchronization metadata:** a local `altcards-unsynced-at` marker is used to track pending upload state.
- **XP and leaderboard:** XP events are written to `xp_logs`; the app calls `get_leaderboard` and displays nicknames and XP totals.
- **Shared decks:** when a user explicitly shares a deck, the app sends its name, language and card front/back/context/image URL data to `shared_decks`. Copy relationships are recorded through `deck_copies`.
- **Account deletion:** the app invokes the Supabase RPC `delete_user_account`, then signs out and removes the local `altcards-v1` state. Backend cascade/deletion behavior has not been independently verified.

### Optional third-party requests

- **Feedback:** an explicit feedback submission sends the message and the signed-in user's email (or the literal value `Anonim` when signed out) to Web3Forms.
- **Image search:** when the app searches for a card image, it sends the card front text and, as a fallback, card back text to Wikimedia Commons' API. Returned image URLs may be stored in the user's learning state.
- **Dictionary link:** when a user opens the PONS link from the add-card view, the card front text is included in the external query URL.
- **AI suggestion bridge:** the source contains optional host-provided bridges (`window.webkit.messageHandlers.tr` or `window.claude`). Verify whether either bridge is present in the shipped web/native environment and identify its provider/data flow before claiming that no AI processing occurs.
- No analytics or advertising SDK is declared in the inspected `package.json`; confirm the final native projects and store build configuration do not add one.

### Privacy and security verification still required

- Confirm Supabase region, Auth settings, email confirmation, password recovery, RLS policies and access rules for `app_states`, `profiles`, `xp_logs`, `shared_decks` and `deck_copies`.
- Confirm the exact deletion behavior of `delete_user_account`, including Auth identity, profile, learning state, XP records and shared content; establish what happens to decks copied by other users.
- Confirm Web3Forms configuration, permitted domains, retention and abuse controls.
- Identify the legal publisher/controller, support contact, privacy-policy URL and the exact store disclosures required for each platform.
- Do not publish a privacy policy based on assumptions about provider retention, location, legal basis or deletion guarantees.

## 4. Manual regression checklist

Run on both platforms with a pre-existing account containing a non-empty deck. Record OS version, device model, app version/build, account type (test account only; never record passwords), steps, expected result, actual result and evidence.

1. Install cleanly, sign in, close the app fully, relaunch and verify all local data and progress.
2. Upgrade from the previous installed build and verify that no decks, cards, review history or settings are lost.
3. Enable airplane mode after a successful sign-in; cold start, study, add/edit a card, restart, then reconnect and verify sync.
4. Check a sync failure/retry and a conflict between two clients; confirm that no newer local or server state is silently discarded.
5. Exercise review scheduling, ratings, daily limit, undo and daily progress without changing expected SRS behavior.
6. Import CSV and TSV files and pasted content, including headers, quoted delimiters, newlines, duplicate fronts and malformed rows.
7. Copy a backup to clipboard, restore it, and verify decks/cards/progress; do this first with a disposable test dataset.
8. Test speech, image lookup, PONS/external links and feedback while online and offline.
9. Test keyboard visibility, safe areas, orientation, Android Back, iOS suspend/resume and file-picker behavior.
10. Test shared-deck publish/copy/unshare using disposable accounts.
11. Test account deletion using a disposable account and verify the backend result; never use the owner's only account as the deletion test.
12. Verify email confirmation and recovery links open a usable app/browser flow and return the user to the correct account state.

## 5. Release decision

Do not tag or submit a release candidate until all release-blocking rows above have evidence, the app ID and version are owner-approved, production privacy/support information is published, store assets are final, and signed release builds have been reviewed.

Do not start promotion experiments until the owner explicitly approves the release candidate. Keep the existing web application, SRS, authentication, persistence and Sync semantics unchanged unless a separately scoped and approved release-blocking fix is required.
