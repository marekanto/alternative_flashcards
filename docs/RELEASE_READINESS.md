# AltCards release readiness

**Status:** Not ready for public release; release candidate not tagged  
**Last reviewed:** 2026-12-05  
**Baseline:** `main` after PR #153 (profile least-privilege code) and PR #151 (report-led publication code); both follow-up production migrations remain pending; reviewed 2026-12-05  
**Tracking issue:** [#124 — Prepare AltCards stable release candidate and app-store submission](https://github.com/marekanto/alternative_flashcards/issues/124)

This document separates what CI has actually demonstrated from behavior that still needs end-to-end or physical-device verification. A successful native build or simulator launch is not evidence that every app feature works on a phone.

## 1. Verified build evidence

| Area | Evidence | Result | What this does not prove |
|---|---|---|---|
| Shared mobile web bundle | `npm ci`, `npm run build:mobile`, `npm run test:mobile-build` on commit `91a1a015` | Pass | Full application behavior |
| Android | Debug APK built; installed, force-stopped, relaunched and process ID checked in API 36 / Pixel 7 Pro emulator; run [47431639207](https://github.com/marekanto/alternative_flashcards/actions/runs/47431639207) | Pass — launch smoke test | UI flows, persistence, offline operation, sync, physical Android behavior |
| iOS | Xcode 26.3 on macOS runner; Capacitor sync; unsigned Simulator build; installed and launched with `simctl`; run [47431639238](https://github.com/marekanto/alternative_flashcards/actions/runs/47431639238) | Pass — simulator smoke test | Full UI flows, physical iPhone behavior, signing or distribution build |
| Repository quality gates | Python smoke tests, typed-answer scoring, Python compilation and workflow YAML/shell validation in Android CI | Pass | Functional regression of all app workflows |

The iOS bootstrap selects the first available iPhone Simulator. Run #47431639238 recorded the selected device as **iPhone 16 Pro** in the `simctl bootstatus` output (UDID `47076EB9-5427-4D3A-85CA-454592ACB077`).

## 2. Release gates

| Gate | Current state | Required evidence / action |
|---|---|---|
| Shared source and Capacitor packaging | Pass | Keep root `index.html` as the only editable app source; generated `www/` and native `public/` folders remain build output |
| Android debug build and emulator launch | Pass, limited | Add real-device testing; current CI checks process launch only |
| iOS simulator build and launch | Pass, limited | Add real-iPhone testing; current CI does not exercise feature flows |
| Existing-account data preservation | Pending | Test with an existing account containing a non-empty deck; compare cards, progress, review dates and settings before/after install, upgrade and sync |
| Local persistence and restart | Pending | Force-close/reopen each app and verify decks, cards, SRS state, preferences and pending sync survive |
| Offline study and reconnect | Code mitigation merged; physical test pending | PR #130 caches the confirmed profile per account, skips remote profile/state downloads offline and retries after connectivity returns. Repeat the airplane-mode cold-start/edit/reconnect test on a physical iPhone and verify no data loss. |
| Authentication and recovery | Release blocker | Owner-verified Supabase settings (5 Dec 2026): Confirm email OFF; Custom SMTP OFF (default mailer only sends to pre-authorized team addresses, 2 emails/hour, best-effort); Reset Password template default; Site URL `http://localhost:3000`; Redirect URLs empty; Auth Audit Log database writes OFF (external Auth Audit Logs remain separate). Confirm email OFF does not verify ownership of signup addresses. The current `index.html` has no password-reset request/recovery handler, and native deep-link return routes are not configured. Do not enable confirmation or change production redirects until #134 implements and tests an email-delivery path and browser/iOS/Android recovery callbacks. See #134. |
| Import and export | Pending | Test CSV and TSV file import, pasted import, duplicates, quoted fields, clipboard backup and restore |
| Platform interactions | Pending | Keyboard/safe areas, Android Back, iOS suspend/resume, file picker, clipboard, speech synthesis and external links |
| Shared library and account deletion | Pending | Test sharing/copy/unshare with test accounts; test deletion only with a disposable account and verify backend cleanup |
| User-generated content moderation (Apple 1.2) | Release blocker | Base moderation schema/RLS/RPCs are deployed. PR #151 merged the report-led UI and migration: versioned Community Rules acceptance, limited deterministic server-side filtering, instant publication for passing new/materially edited decks, reports, reciprocal blocks and moderator removal/suspension. Required CI and transactional rollback verification passed, but migration `202612050004` is **not deployed to production**. Preserve existing approved decks. Before release, apply only after explicit approval and verify production acceptance/filter/publish/report/block/takedown behavior. The owner personally monitors the approved mailbox and has set an internal target of no more than 14 calendar days for acknowledgement and reasoned decision/redress; publish the contact route and test the process before release. |
| DSA notice-and-action | Release blocker | A separate public page (`dsa-notice.html`) is implemented in source, linked from the app feedback/contact dialog and included in the Capacitor build. It collects the Article 16(2) fields, including the narrow statutory contact-details exception, and reuses Web3Forms Free. The provider does not send an automatic receipt email; the owner must manually acknowledge notices when contact details are supplied and send a reasoned decision/redress. The owner-selected internal target is no more than 14 calendar days for acknowledgement and decision/redress; this is not a statutory DSA deadline and does not override action without undue delay or urgent triage. Keep this release blocker open until CI, public-form delivery, manual acknowledgement/decision and any required Article 17 statement-of-reasons workflow are operationally verified, and Articles 20/21 applicability is assessed. |
| Privacy policy and App Privacy | Release blocker | Internal trilingual drafts and source inventory are in `docs/PRIVACY_POLICY_DRAFT.md`, `docs/COMMUNITY_RULES.md` and `docs/APP_STORE_PRIVACY_INVENTORY.md` (PRs #140, #142, #144–#149). The draft report-led UGC LIA is explicitly NOT APPROVED. Do not publish until the controller approves each Art. 6 basis/LIA, selects retention, resolves provider/account checks, defines the owner's monitoring process (14-calendar-day internal acknowledgement/decision target), urgent triage and human review/appeal, implements a formal DSA Article 16 notice channel with acknowledgement/decision/redress, remediates profile visibility (#141), completes final age-rating/App Review notes and inspects the final signed iOS SDK/privacy report. Owner identity/contact remain private in the repo until publication. |
| Profile data exposure | Release blocker | PR #153 merged the app query narrowing and preflighted least-privilege migration. Production DDL is **not applied**. Keep #141 open until explicit owner approval, safe deployment, privilege/RLS verification and author/leaderboard/profile regression checks pass. | 
| Authentication recovery and deletion | Release blocker | PR #158 prepares an authenticated-only account-deletion RPC and safer local cleanup after server success; its migration is not deployed. Password reset, email confirmation, Capacitor deep links, SMTP configuration and disposable-account end-to-end deletion testing remain open in #134. |
| Wikimedia file attribution | Release blocker for Commons images | Complete #135: show and retain per-file author, source, credit and license details; legacy images must remain readable |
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
- **Profile:** nickname stored/read through the `profiles` table. Production RLS inspection found that `profiles` still has an unconditional public SELECT policy and anon/authenticated table SELECT grants, exposing `id`, `nickname` and `created_at`. PR #153 merged a migration to limit columns/rows and narrowed the app startup query, but production DDL is not yet applied; treat the live exposure as unresolved.
- **Learning state:** the app saves its full state locally under `localStorage` key `altcards-v1`. When signed in, the state is uploaded to and downloaded from Supabase `app_states`; this includes decks, cards, study history/progress and settings.
- **Synchronization metadata:** a local `altcards-unsynced-at` marker is used to track pending upload state.
- **XP and leaderboard:** XP events are written to `xp_logs`; the app calls `get_leaderboard` and displays nicknames and XP totals.
- **Shared decks:** when a user explicitly shares a deck, the app sends its name, language and card front/back/context/image URL data to `shared_decks`. Copy relationships are recorded through `deck_copies`.
- **Account deletion:** the app invokes the Supabase RPC `delete_user_account`, then signs out and removes the local `altcards-v1` state. Read-only inspection of the production function and foreign keys indicates profile, app state, XP, owned shared decks, copy relationships, blocks and target suspensions are deleted/cascaded; report/audit content can remain with linked user IDs set NULL. Copies already embedded in other users' `app_states` are not automatically deleted by the source-deck foreign key. This is schema-level evidence only; a disposable-account end-to-end test remains in #134.

### Optional third-party requests

- **Feedback:** an explicit feedback submission sends the message and the signed-in user's email (or the literal value `Anonim` when signed out) to Web3Forms.
- **Image search:** when the app searches for a card image, it sends the card front text and, as a fallback, card back text to Wikimedia Commons' API. Returned image URLs may be stored in the user's learning state.
- **Dictionary link:** when a user opens the PONS link from the add-card view, the card front text is included in the external query URL.
- **AI features:** the legacy suggestion button and host bridge were removed from root `index.html` in line with the roadmap's decision to defer AI features until after the initial mobile release. Current source has no AI model-provider request path and `package.json` declares no AI SDK. Recheck the final signed archives for undeclared SDKs or injected runtime code.
- **Packages:** `package.json` declares Capacitor 8.6.3, Supabase JS 2.120.0 and esbuild 0.28.2; no analytics, advertising or AI SDK is declared there. This is not a complete native archive or provider audit.
- **Apple SDK privacy:** Capacitor is on Apple's list of SDKs requiring a privacy manifest and signature. A repository search did not find an app-level `PrivacyInfo.xcprivacy`; inspect the final iOS archive and Xcode privacy report because the SDK may bundle its own manifest.

### Privacy and security verification still required

- Production database region confirmed as `eu-north-1`; this does not verify the locations of Auth services, logs, backups, support systems or provider subprocessors. Verify the full Supabase data-processing and transfer map.
- RLS is enabled on `app_states`, `profiles`, `xp_logs`, `shared_decks`, `deck_copies` and UGC tables. The `profiles` SELECT policy is `USING (true)` and anon/authenticated have SELECT privilege; publicly readable columns include profile ID, nickname and creation date. Remediate or document the minimum public exposure before launch.
- The current `delete_user_account()` function and FK actions were inspected. The expected cascade/nulling behavior is described in `docs/APP_STORE_PRIVACY_INVENTORY.md`; a disposable-user end-to-end test remains in #134.
- Confirm Web3Forms account/recipient, provider role, allowed domains, retention, location, subprocessors, transfer mechanism and abuse controls.
- Confirm Wikimedia request logs/retention and PONS transfer details; distinguish user-opened PONS navigation from app API calls.
- Identify the legal publisher/controller, address, DPO status if applicable, support contact, policy URL, legal basis per purpose and data-retention criteria.
- Decide retention/deletion treatment for moderation report details and audit history. Current schema retains report details after reporter ID is set NULL and retains audit rows with actor/target IDs detached.
- Complete the App Store privacy-label worksheet and review Capacitor's manifest/signature in the final iOS archive.
- Do not publish the drafts until all provider, legal and owner inputs are verified.

### Draft privacy and community documents (PR #140)

Internal trilingual drafts and an evidence-based App Store disclosure worksheet are in `docs/PRIVACY_POLICY_DRAFT.md`, `docs/COMMUNITY_RULES.md` and `docs/APP_STORE_PRIVACY_INVENTORY.md`. They remain **do not publish** while controller/legal decisions, provider terms/retention, and profile-table exposure remain unresolved. The legacy AI suggestion UI/host bridge has been removed because AI features are deferred until after the initial mobile release; the current source has no AI model-provider request path. Final signed-archive/SDK review remains part of the store privacy check. The source inventory records the observed production `profiles` public SELECT policy and schema-level account-deletion behavior, and distinguishes a user-opened PONS link from requests directly made by AltCards.

## 4. UGC moderation model and implementation plan

The release plan retains the public shared-deck library but no longer requires routine human pre-approval. The selected implementation is versioned Community Rules acceptance before first sharing, a limited server-side rules filter, immediate publication for passing decks, in-app reports, reciprocal blocks and moderator post-publication removal/suspension. The filter is not comprehensive and is not an AI classifier. Existing shared-deck rows and card data are preserved.

- #130: code merged in PR #130; account-scoped nickname cache, offline local workspace use and reconnect retry are covered by CI contract tests. Physical iPhone regression is still required.
- #131: code merged to main: migration, preflight, server-side RLS/RPCs and SQL verification.
- #136: production Supabase deployment and verification completed on 2026-12-05; the gate is passed and #132 UI implementation can proceed.
- #132: report/block/moderator UI was first merged in PR #139; the report-led UI and publication flow then merged in PR #151. Versioned rules acceptance, the limited server filter, immediate publication, reports, reciprocal blocks and moderator removal/suspension are in main. The PR #151 database migration is not yet deployed to production.
- #133: privacy-policy, community-rules and App Store inventory drafts were merged in PR #140. Verified findings and unresolved publisher/provider/retention inputs are recorded in `docs/APP_STORE_PRIVACY_INVENTORY.md`; the documents remain internal drafts, not published policies.
- #141: PR #153 merged the least-privilege app query and migration; production DDL remains pending owner approval and post-deploy verification. Do not close the release gate until profile startup, author display, unrelated-profile denial and leaderboard are verified.
- #134: verify password recovery, email confirmation/deep links and full account deletion.
- #135: persist and display per-file Wikimedia Commons attribution and license metadata.

No AI moderation provider, analytics, advertisements or new recurring service is introduced. The moderation database/RLS/RPC foundation and UI are on main. The owner has confirmed personal mailbox monitoring and a maximum 14-calendar-day internal target for acknowledgement and reasoned decision/redress; the public route and end-to-end process still need implementation and testing.

## 5. Manual regression checklist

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
13. With disposable accounts, verify explicit current-rules acceptance, automatic publication after a filter pass, server-side rejection of high-confidence prohibited patterns, a published deck report, moderator removal and no loss/change to pre-existing deck data.
14. Report a published deck, review/remove it as moderator, verify report resolution/audit history and reciprocal block/unblock; verify a normal user cannot read reports/audit or invoke moderator removal/suspension RPCs.
15. Block/unblock another creator and verify blocking is reciprocal (neither account can see/copy the other's public decks), unrelated users remain unaffected, and unblock restores visibility.
16. For a Wikimedia image, verify file-specific author/credit/license links are shown and survive app restart/offline review.

## 5. Release decision

Do not tag or submit a release candidate until all release-blocking rows above have evidence, the app ID and version are owner-approved, production privacy/support information is published, store assets are final, and signed release builds have been reviewed.

Do not start promotion experiments until the owner explicitly approves the release candidate. Keep the existing web application, SRS, authentication, persistence and Sync semantics unchanged unless a separately scoped and approved release-blocking fix is required.
