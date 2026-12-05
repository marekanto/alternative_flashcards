# AltCards — Product Roadmap and Agent Handoff

**Status:** Active product direction  
**Audience:** All human contributors, GitHub Actions coding agents, Open WebUI agents and future maintainers  
**Last reviewed:** 2026-12-05  
**Source of truth:** This document defines product direction and implementation priorities. GitHub Issues define the exact scope and acceptance criteria of individual changes.

## 1. Product vision

AltCards is a universal tool for remembering information about **any subject**.

It is for self-learners, students and professionals. It must not be positioned as a language-only app or as a full course/teaching platform.

**Core promise:** Help people remember information they choose to learn, over the long term, with as little friction as possible.

The current business/product stage is pre-launch: there are no active users beyond the owner. The immediate objective is not growth experiments or feature expansion. It is to prepare a stable, installable Android and iOS release that can later be promoted confidently.

## 2. Product principles

- Reliability and preservation of existing learning data take priority over adding features.
- **One shared application source across platforms:** root `index.html` remains the single source of truth for UI and product behavior on GitHub Pages, Android and iOS.
- Never maintain separate Android/iOS copies or platform-specific forks of application UI/feature logic. Capacitor's generated `www/` directory is build output, not a source to edit.
- Platform-specific capabilities must be isolated behind small adapters with browser-safe fallbacks. Ordinary UI and learning-feature changes belong in the shared app.
- Every change to `index.html` must preserve the browser/GitHub Pages path and the Capacitor packaging path; test both where applicable.
- Keep the existing web application and its single-file architecture unless the mobile assessment demonstrates a concrete reason to change it.
- Prefer a thin native shell around the existing web app over a rewrite.
- Preserve offline-first study and local persistence.
- Bundle runtime dependencies locally where required for reliable startup and offline behavior; do not introduce new runtime CDN dependencies.
- AI is optional; core study and review must work without model APIs or recurring inference costs.
- Do not add analytics, telemetry, external services or recurring costs without explicit approval.
- Support Polish, English and Spanish UI translations for all new user-facing strings.
- Do not treat promotion as the next step until the release candidate passes the agreed quality checklist.

## 3. Current product and technical baseline

The checked-out `main` branch is authoritative; agents must inspect current source before editing.

- Main application: single-file `index.html` with embedded HTML, CSS and JavaScript.
- Current hosting: GitHub Pages.
- Backend: Supabase Auth and PostgreSQL.
- Local/offline-first state and synchronization through the existing `Sync` object.
- UI translations: `TR` (Polish, English, Spanish).
- Core state: `S`.
- Existing features include user-created decks/cards, public/shared deck library and deck copying, CSV/TSV import, daily goal and new-card limits, study queue and spaced repetition, card exclusion, contextual sentence/cloze rendering, statistics, offline-first persistence and Supabase synchronization.
- The current page includes mobile viewport and Apple web-app metadata, but it does **not** currently include a web app manifest, service worker, or Capacitor configuration/package.
- The GitHub Pages root `index.html` still loads `@supabase/supabase-js` from jsDelivr. The Capacitor build copies the shared file into generated `www/` and replaces that script tag in the packaged copy with the locally bundled, pinned Supabase client; do not silently change authentication or sync behavior.
- The app uses browser `localStorage` for its main state and does not currently use IndexedDB.
- No native Android/iOS project or app-store release pipeline was found in the repository during the initial 2026-12-04 inspection.

Do not reimplement existing capabilities just because they appear in a future roadmap phase. Extend the current implementation where appropriate.

## 4. Roadmap and priorities

### P0 — Release-readiness audit (completed 2026-12-04)

Initial source-level assessment completed against current `main`. No production code was changed.

**Recommendation: use Capacitor as a thin wrapper**, subject to confirming build compatibility during #121. The existing app is a self-contained HTML/CSS/JavaScript page with responsive layout and no framework/build pipeline; a rewrite would add risk without a demonstrated need.

**Confirmed findings**
- `index.html` already includes mobile viewport settings, `viewport-fit=cover`, safe-area padding, Apple web-app metadata and responsive layouts.
- No `package.json`, Capacitor config, web app manifest, service worker, native Android/iOS project, or app-store workflow exists.
- The app loads `@supabase/supabase-js@2` from jsDelivr at runtime. This is a startup/offline dependency and must be bundled locally and version-pinned before native release. Preserve the existing Supabase client API and auth/sync semantics.
- Main learning state is stored in `localStorage` under `altcards-v1`; there is no IndexedDB use. Native WebView persistence must be tested across app restarts and upgrades.
- Authentication currently uses Supabase email/password sign-up/sign-in, `auth.getSession()` and `onAuthStateChange`; no explicit `redirectTo` / `emailRedirectTo` configuration or OAuth flow was found. Confirm Supabase redirect/deep-link behavior for email confirmation and password recovery before store release.
- The app uses browser capabilities that need device verification: file input for CSV/TSV import, Clipboard API for backup, Web Speech API for text-to-speech, and external links.
- Network-dependent features include Supabase, Web3Forms feedback submission and Wikimedia Commons image search. Core study should remain available offline; these optional features need clear failure handling when offline.
- Existing code has no explicit `visibilitychange`, `pagehide` or `beforeunload` lifecycle handlers. Verify pending sync and persistence when the OS suspends or terminates the app.
- Current CI runs Python smoke tests and a typed-answer test, but does not build or test a mobile package.

**Prioritized risks**
1. **Release blocker:** runtime Supabase JS CDN dependency; package it locally and verify offline cold start.
2. **Release blocker:** confirm Supabase email confirmation/password recovery redirect behavior inside Android/iOS WebViews.
3. **Release blocker:** prove `localStorage` data survives force-close/restart and app upgrade; verify no data loss.
4. **Should fix:** validate file import, clipboard backup/restore and external link behavior on both platforms.
5. **Should fix:** validate speech synthesis, keyboard appearance, safe areas, Android back navigation and iOS app lifecycle.
6. **Should fix:** provide production app identifiers, icons, splash screens, privacy disclosures, support details and signing/build documentation.
7. **Later:** add a service worker/PWA enhancements only if they provide a concrete web-install or offline-caching benefit; they are not prerequisites for a Capacitor package.

**Device test checklist**
- Android: install/launch, force-close/relaunch, airplane-mode cold start and study, create/edit cards offline, reconnect and sync, sign in/out, email confirmation/recovery, CSV/TSV import, clipboard backup/restore, speech, keyboard/safe areas, back navigation, external links.
- iOS: repeat the same flows on a real iPhone; additionally verify WebView storage persistence, app suspension/resume, keyboard safe areas, file picker and universal/deep-link behavior.
- For both platforms, test with a pre-existing account and non-empty deck to verify data preservation.

**Build prerequisites**
- Android: Android Studio, Android SDK and Gradle toolchain.
- iOS: macOS with a supported Xcode version, iOS SDK, signing identity and provisioning profile. A real iPhone is required for meaningful device verification.
- Keep the existing GitHub Pages deployment working alongside the native packaging path.

The detailed implementation work is tracked in #121–#124. This audit did not authorize changes to protected state, SRS, authentication, persistence or Sync code.

### P1 — Establish the mobile build foundation (completed 2026-12-04; PR #125)

- Added Capacitor 8.6.3 configuration and exact-pinned Node dependencies.
- Kept the existing web application as the source of truth; no frontend framework or rewrite.
- Added a build script that creates generated `www/` assets and bundles Supabase JS locally for native packaging. The original root `index.html` remains unchanged for GitHub Pages.
- Added CI build/test coverage and setup instructions in README.
- No changes to protected state, SRS, authentication, persistence or Sync code.
- Generated `package-lock.json` and the Android native project are handled in PR #127 as part of #122. CI now uses locked installs with `npm ci`, syncs the shared web bundle into the committed native project, builds a debug APK and launches it in an Android API 36 emulator.
- The iOS native project has not yet been generated. No physical Android/iOS device testing is claimed.

### P1 — Android build foundation and emulator smoke test (completed 2026-12-04; PR #127)

- `package-lock.json` is committed; CI uses `npm ci`.
- The Capacitor Android project is committed under `android/`. Generated build output and copied web assets are excluded from Git.
- CI builds a debug APK using Java 21 / Gradle and launches it in an Android API 36 emulator. The complete CI quality suite passed on 2026-12-04; PR #127 was merged.
- The emulator smoke test confirms APK installation and app-process launch. It does not validate all app workflows or prove behavior on physical hardware.
- A physical Android phone is not currently available. Real-device verification remains pending; before public release, arrange a smoke test with the owner's device or a tester's device.
- Keep the shared-source contract: root `index.html` remains the single editable app source for GitHub Pages, Android and iOS. CI runs `npm run build:mobile`, tests the generated bundle and uses `npx cap sync android`; do not maintain a separate copy of the app.
- For future shared app changes, preserve browser/GitHub Pages behavior and validate both the web smoke-test and Capacitor packaging paths.
- Remaining Android release work includes device-level flows: data persistence across force-close/restart, offline study, Supabase sign-in/sync and recovery, keyboard/safe areas, Android back navigation, CSV/TSV import, clipboard backup/restore, speech and external links.
- The app ID `com.marekanto.altcards` is provisional and must be owner-confirmed before store submission. Default Capacitor launcher/splash assets are build placeholders, not approved store artwork.
- Fix only release-blocking issues; keep web behavior intact.

### P1 — iOS implementation and simulator verification (completed 2026-12-04; PR #128 merged)

- The Capacitor iOS native project is committed under `ios/`; the root `index.html` remains the only editable application source.
- CI on macOS with Xcode 26.3 completed Capacitor sync, unsigned iOS Simulator build, install and launch.
- The final PR head also passed the shared mobile bundle tests and all Android CI quality gates.
- The temporary bundle identifier is `com.marekanto.altcards`; owner confirmation is still required before store submission.
- Physical iPhone testing, signing/provisioning and store readiness are not claimed. Full app workflows remain in the release checklist.

### P1 — Stable release candidate (active; Issue #124)

- The initial release-readiness evidence and data-flow inventory are recorded in `docs/RELEASE_READINESS.md`.
- Android and iOS simulator builds/launch smoke tests pass, but neither proves complete app workflows or physical-device behavior.
- Physical Android and iPhone tests, existing-account/data-preservation regression, offline/sync/authentication recovery, import/export, platform interactions and account deletion still require evidence.
- Confirm the app identifiers, release version, privacy/support details, store artwork, metadata, signing and recovery plan.
- Do not tag or submit an RC, and do not start promotion experiments, until release-blocking checks pass and the owner approves the RC.
- No new learning features unless required to fix a verified release blocker.

### P1 — App Store privacy and user-generated content compliance (active; Issues #130–#135, #141)

The owner retains the public shared-deck library but has changed the publication model: no routine human pre-approval. Decks publish after explicit rules acceptance and a limited server-side rules filter; reporting, blocking, post-publication removal and author suspension remain.

#### Moderation model

- **Publication:** new and materially edited decks are checked by a limited deterministic server-side filter. If they pass, they become public immediately; there is no human approval queue. The filter is not comprehensive and does not use AI or an external provider.
- **Existing content:** preserve every shared-deck row and card payload. The current production read-only check shows 50 decks already `approved`, 50 `deck_approved` audit actions, 8 copies and 4 profiles. The follow-up instant-publish migration does not bulk-reset existing rows.
- **Content filtering:** the server-side deterministic filter is the before-post safeguard. It screens a narrow set of obvious unsafe markup/high-confidence prohibited patterns and is not comprehensive. Keep it server-enforced; never rely on a client-only word filter or UI flag.
- **Reporting:** signed-in users can report a published deck with a structured reason and optional details. Reports are private, persisted server-side and handled by a moderator, who can remove the content and record an outcome. The current generic report form does not yet satisfy every formal DSA Article 16 notice field or decision-notification requirement.
- **User blocking:** blocking is reciprocal within the public library: if A blocks B, neither A nor B can see or copy the other's public decks, while unrelated users remain unaffected. The behavior is enforced by server-side policies/functions, not only by hiding a button.
- **Moderator operations:** moderator identity is stored server-side. The moderator UI is report-led: review/resolve/dismiss reports, remove reported public decks, suspend/restore authors and inspect the audit history. There is no routine pending-approval queue. Non-moderators are denied by the database even if they call RPCs directly.
- **Community rules and contact:** require explicit, versioned acceptance before a user's first upload; publish clear rules for public decks, intellectual property, harassment, reporting and takedown. The owner has supplied and approved the legal business identity, address and privacy/support contact privately; insert the values into the public policy at publication (do not copy them into the internal repository draft). Confirm monitored coverage and a practical response target before public launch.
- **Privacy:** disclose the actual data processed by Supabase, Web3Forms, Wikimedia Commons and user-opened PONS links. Confirm provider settings, regions, retention and deletion behavior before stating them as facts.
- **No new paid moderation processor:** no AI moderation SaaS, analytics, ads or other new recurring service is authorized.

#### Execution sequence

1. **#130 — Offline profile recovery (code merged in PR #130).** Cache the signed-in user's nickname per account, distinguish network failure from a missing profile, use an existing local workspace without remote downloads while offline, and retry after connectivity returns. The full Android CI gate passed, including Capacitor build/APK emulator smoke test and the offline-profile contract test. Physical iPhone airplane-mode/reconnect verification remains pending.
2. **#131 — Moderation database foundation (code merged and live deployment complete).** The base migration adds moderation state, RLS/RPCs, preflight, SQL verification and deployment/rollback instructions. Production deployment and moderator bootstrap completed on 2026-12-05. Two follow-up migrations harden visibility helpers. The current read-only production check found 50 approved decks, 50 approval audit actions, 8 copies and 4 profiles. The instant-publish follow-up migration `202612050004` merged in PR #151 (`815d6c3`) after required CI and transactional rollback verification; it has not been deployed to production and does not bulk-update existing rows.
3. **#136 — Apply and verify moderation in Supabase (completed 2026-12-05).** The live migration, moderator grant, runtime authorization checks and transactional smoke tests passed. The deployment gate is complete; #132 can proceed.
4. **#132 — Moderation UI (merged in PR #139).** The shared `index.html` implements the public catalogue, author submission statuses, reporting, reciprocal block/unblock, community rules/support entry point and moderator report/audit actions via the #131 server RPCs. PR #151 merged the report-led UI and follow-up database migration; required CI and transactional rollback verification passed. Production migration and post-deploy smoke checks remain pending.
5. **#133 — Privacy and community documents.** Trilingual privacy-policy/community-rule drafts and the App Store data inventory are in main; provider facts and the report-led UGC LIA were reconciled in PRs #142–#150. PR #151 merged report-led instant publication and PR #153 merged the profile least-privilege code/migration. Keep #133 open for production migration evidence, controller legal-basis/LIA and retention decisions, provider/account checks, monitored report response/contact coverage, formal DSA Article 16 notice/decision/redress flow, Apple 1.2/1.2.1 assessment, and final public-page/store disclosures. The owner has privately approved the legal business identity/address/contact; insert values only into the public version at publication. Do not publish internal drafts yet.
6. **#141 — Restrict public profile reads.** PR #153 has merged the narrowed app query, migration, contract test and verification SQL. The remaining work is a separately approved production deployment followed by privilege/RLS verification and profile/author/leaderboard regression checks; do not treat the code merge as live remediation.
7. **#134 — Account lifecycle.** Implement and verify password recovery, email confirmation/deep links and complete account deletion using disposable test accounts. Preserve the owner's existing account and its data.
8. **#135 — Wikimedia attribution.** Store and display file-specific author/credit, source and license metadata from Commons extmetadata. Preserve compatibility with cards containing only the legacy imageUrl.

#### Moderation release gates

- The migration is applied to the production Supabase project only after its schema assumptions, RLS behavior and rollback have been reviewed.
- At least one real owner/moderator identity is explicitly bootstrapped; the migration must not hard-code an email or user UUID.
- Verify a user must accept the current Community Rules before upload; valid submissions publish automatically after the server-side filter; blocked test content is not stored; no human approval is required.
- Verify reporting, report privacy, post-publication removal/audit history, block/unblock and blocked-content filtering with disposable accounts.
- Verify non-moderators cannot read reports/audit data or use moderator removal/suspension RPCs.
- Publish community rules and a monitored contact; define report response and the separate Article 16 formal notice channel with acknowledgement, decision and redress.
- Re-test existing decks, copy/unshare flows, account deletion, offline study and synchronization on web and mobile.
- Do not claim Apple Guideline 1.2 compliance until the server filter is deployed and tested, report/block/takedown work, contact and timely response are operational, and App Review requirements have been checked. The filter is limited and App Review may require adjustments.

### P1 — Publish and promote

Only after Android and iOS release criteria are met:
- Publish to Google Play and Apple App Store, subject to account and review requirements.
- Prepare a simple landing page and clear product positioning.
- Start with small, low-cost promotion experiments and learn from actual installs and repeat usage.
- Add analytics only after a separate privacy-conscious decision and explicit approval.
- Revisit onboarding, ready-made decks and product discovery based on actual user feedback.

### Deferred product/technical work

- Typed-recall user validation and additional recall formats: deferred until there are external users. Issue #119 was closed as not planned for the pre-launch phase.
- FSRS: deferred; not in the active backlog. Keep the existing scheduler unchanged.
- AI-assisted content preparation, catalogue expansion and advanced analytics: deferred until after a stable release and evidence of user demand.

## 5. Immediate GitHub backlog (state as of 2026-12-05)

| Issue | Scope | Current state | Notes |
|---|---|---|---|
| #99 | Bulk paste import | Closed; PR #102 merged | Implemented. |
| #100 | Add contextual sentences when creating cards | Closed; PR #105 merged | Implemented. |
| #101 | Optional typed-recall mode | Closed; PR #107 merged | Implemented; further validation deferred. |
| #104 | Edit/remove contextual sentences on existing cards | Closed; PR #109 merged | Implemented. |
| #110 | Suggest an SRS rating from typed answers | Closed; PR #111 merged | Implemented; further validation deferred. |
| #112 | Separate due-review and new-card counts | Closed; PR #113 merged | Implemented. |
| #119 | Validate typed recall with learners | Closed; not planned | Revisit after external users exist. |
| #120 | Audit mobile release readiness and Capacitor feasibility | Closed; completed | Source-level assessment recorded above; no production code changes. |
| #121 | Add minimal Capacitor build foundation | Closed; PR #125 merged | Capacitor packaging uses the existing shared web application; root `index.html` remains unchanged. |
| #122 | Build and verify Android app | Closed; completed in PR #127 | Lockfile and Android project committed; CI build + Android API 36 emulator install/launch passed. Physical-device and deeper workflow tests remain release-checklist items. |
| #123 | Build and verify iOS app | Closed; PR #128 merged | Xcode 26.3 build and iPhone Simulator install/launch passed; physical iPhone and signing remain pending. |
| #124 | Release candidate and store readiness | Active | Umbrella release gate; includes the six compliance and reliability tasks below. No RC until all release blockers are closed. |
| #130 | Offline profile recovery | Code merged; PR #130 | Account-scoped nickname cache, offline local workspace path and online retry; CI passed. Physical iPhone retest remains pending. |
| #131 | Server-side UGC moderation schema/RLS/RPCs | Base migrations live; report-led follow-up merged, production deploy pending | PR #151 migration `202612050004` adds versioned rules acceptance and filtered instant publication without bulk row changes. CI and transactional rollback verification passed; production apply and smoke test remain pending. |
| #132 | In-app report/block/moderator workflows | Report-led UI merged in PR #151 | Public catalogue, versioned rules acceptance, report/block flows, own submissions and moderator report/audit/removal/suspension actions. Required CI passed; production DB migration and post-deploy verification remain pending. |
| #136 | Apply and verify UGC moderation migration in Supabase | Completed 2026-12-05 | Live preflight, migration apply, moderator grant, authorization checks and transactional smoke tests passed. |
| #133 | Privacy policy, community rules and App Store data disclosures | Active; documentation and code dependencies reconciled through PR #153 | Internal trilingual drafts and report-led LIA. Remains blocked by production migrations #151/#153, Article 6/LIA and retention decisions, provider/account checks, monitored contact/response, formal DSA Article 16 notice and decision/redress path, age-rating/1.2.1, and final store/public disclosures. |
| #141 | Restrict public profile reads | Code/migration merged in PR #153; production deployment pending | The app query now selects only `id,nickname`; migration restricts direct reads to own profile and currently visible approved-deck authors. Production still has broad grants/policy until explicit deployment and verification. |
| #134 | Authentication recovery and account deletion | Queued | Supabase email/deep-link flow and disposable-account deletion verification. |
| #135 | Wikimedia Commons attribution metadata | Queued | File-level author/source/license information, preserved offline with each card. |

Issue links:
- https://github.com/marekanto/alternative_flashcards/issues/99
- https://github.com/marekanto/alternative_flashcards/issues/100
- https://github.com/marekanto/alternative_flashcards/issues/101
- https://github.com/marekanto/alternative_flashcards/issues/104
- https://github.com/marekanto/alternative_flashcards/issues/110
- https://github.com/marekanto/alternative_flashcards/issues/112
- https://github.com/marekanto/alternative_flashcards/issues/119
- https://github.com/marekanto/alternative_flashcards/issues/120
- https://github.com/marekanto/alternative_flashcards/issues/121
- https://github.com/marekanto/alternative_flashcards/issues/122
- https://github.com/marekanto/alternative_flashcards/issues/123
- https://github.com/marekanto/alternative_flashcards/issues/124
- https://github.com/marekanto/alternative_flashcards/issues/130
- https://github.com/marekanto/alternative_flashcards/issues/131
- https://github.com/marekanto/alternative_flashcards/issues/132
- https://github.com/marekanto/alternative_flashcards/issues/133
- https://github.com/marekanto/alternative_flashcards/issues/141
- https://github.com/marekanto/alternative_flashcards/issues/134
- https://github.com/marekanto/alternative_flashcards/issues/135
- https://github.com/marekanto/alternative_flashcards/issues/136

### Automation failures and fixes

- **#99 generation failure (run #177):** the Code Agent hard-coded 5,000 output tokens while the project setting was 8,000. Fixed by using `MAX_OUTPUT_TOKENS` in commit `f18bbab`.
- **#99 PR finalization race (run #180):** the workflow queried PR checks before GitHub registered the first check run. Fixed in PR #103 (merged as `914ef01`) by waiting for the named quality gate to register on the exact PR head SHA before watching checks.
- **#100 oversized combined task:** the original add+edit task reached the 8,000-token completion ceiling. It was split: add flow #100 (PR #105, merged as `9fa0c29`) and edit/remove flow #104.
- **#101 context overflow (run #191):** smoke tests passed, but the context builder routed typed-recall work to the broad card-management context because the Issue mentioned cards, XP and undo as invariants. This included unrelated deck/settings handlers and exceeded the 32,000-character ceiling before DeepSeek was called. Fixed in PR #106 (merged as `4c40682`): study-mode tasks now receive a focused, bounded context with the read-only state declaration, `render()`, `vStudy()`, the keyboard handler and only translations referenced by the study renderer. The hard context limit and fail-closed behavior remain unchanged. The typed-recall feature itself was subsequently completed in PR #107.

## 6. Agent execution rules

1. Read this roadmap, `docs/PROJECT_CONTEXT.md`, `docs/ARCHITECTURE.md`, `docs/RULES.md` and `agent/PROTECTED_CHANGE_POLICY.md` before planning product changes.
2. Read the current `main` source and relevant tests. Repository source always overrides stale snippets, old prompts and previous chat summaries.
3. Work on one active product Issue at a time. Use `ai-task` for the active item and `ai-queue` for later items. Do not activate multiple tasks concurrently.
4. Keep Issues small enough for the configured model context and output limits. If a task repeatedly truncates, stop and split/narrow it; do not retry the same oversized prompt indefinitely.
5. The Issue body is the implementation contract. If scope or acceptance criteria need to change, update the Issue before running the agent.
6. Make minimal, localized changes. Do not replace the complete `index.html`.
7. Run smoke tests before and after the patch, plus relevant targeted tests. Do not claim runtime behavior is verified by static checks alone.
8. Inspect the actual diff and confirm it matches the Issue exactly before PR creation.
9. Respect the deterministic protected-change guard and the approval process. Do not infer that a change is safe merely because the Issue says UI-only.
10. Preserve current users' data, offline behavior, authentication, synchronization, shared decks, XP, daily limits and review history.
11. Do not add dependencies, telemetry, external services or API costs unless the Issue explicitly authorizes them.
12. Update this roadmap or the project context when product direction, implementation baseline or backlog priorities materially change.
13. **Cross-platform source rule:** keep `index.html` as the one editable app source. Do not edit generated `www/` as a separate implementation. For shared-app changes, validate both browser/GitHub Pages and Capacitor build paths; isolate platform-specific APIs behind adapters with browser fallbacks.

## 7. Non-goals for the current phase

- Rewriting the app in React/Vue or introducing a frontend framework.
- Replacing Supabase or the current offline-first architecture.
- Building a full course platform, tutoring chatbot or complex problem-solving environment.
- Making AI mandatory for card creation or study.
- Building a large content marketplace before validating repeat usage.
- Migrating the SRS algorithm before a separate technical evaluation and migration plan.
- Adding multiple independent learning engines or separate progress systems.

## 8. Definition of progress

The product is moving in the right direction when:
- a new user can add or import useful material quickly;
- the app makes the next learning action obvious;
- users return to complete reviews over multiple weeks;
- users report that they remember more with less preparation effort;
- the app remains reliable offline and across synchronization;
- new features do not compromise existing cards, accounts or review history.
