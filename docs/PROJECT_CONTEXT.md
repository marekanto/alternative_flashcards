# AltCards — project context

## Product
AltCards is a universal flashcard learning web app. Motto: **An alternative way to learn.**
It supports learning beyond languages through user-created decks, shared library decks and spaced repetition.

## Current implementation baseline
- Main application: single-file `index.html` (HTML/CSS/JavaScript), the single editable source of truth for web, Android and iOS.
- Capacitor packages a generated copy under `www/`; never maintain or edit a separate platform-specific copy of app UI or feature logic. Platform-specific capabilities must be isolated behind adapters with browser-safe fallbacks.
- Every shared-app change must preserve both GitHub Pages/browser behavior and the Capacitor packaging path; test both where applicable.
- Hosting: GitHub Pages.
- Backend: Supabase Auth and PostgreSQL.
- Local/offline state is held in browser storage; sync is handled by the `Sync` object.
- Styling variables include `--ac`, `--sf`, `--bg`, `--tx`, `--mu`, `--bd`.
- UI translations are held in `TR`; languages include Polish, English and Spanish.
- `S` is the main application state.

## Source snapshot used to tailor this pack
- Uploaded source: 1300 lines.
- SHA-256: `6459dc0b4aac6d6849ab6fab57e232d64aecbf962d5148e457c261e36e6c1e2b`.
- The repository's checked-out `main/index.html` at workflow runtime is authoritative.

## Confirmed symbols in the supplied source
- State / defaults: `S`, `defaults`, `save`, `newLimit`, `daily`, `ratings`.
- Study: `vStudy`, `start`, `grade`, `ans`, `undoAnswer`.
- XP: `getLevelInfo`, `getRank`, `computeStreak`, `Sync.logXp`.
- Deck/card management: `vCards`, `renderCards`, `dlist`, `addDeck`, `delDeck`, `editDeckName`, `editCard`, `delCard`, `parseCSV`, `importCSV`, `vAdd`, `addCard`.
- Library: `vLibrary`, `renderLibGroups`, `copyDeckAt`, `Sync.copyDeck`.
- Statistics: `vStats`, `bkp`, `rst`.
- Settings: `vSettings`, `saveSettings`.
- Feedback: `openFbx`, `closeFbx`, `submitFbx`.
- Backend: `Sync` object with auth, download/upload, XP logging, shared decks, sign-out and account deletion.

## Invariants
- Preserve existing SRS scheduling and queue behavior.
- Preserve XP calculations and daily-limit accounting.
- Preserve undo behavior.
- Preserve local persistence and Supabase synchronization.
- Preserve authentication, shared-deck behavior and account deletion.
- Do not change data structures or database interactions unless the task explicitly requests it and the sensitive-change workflow option is enabled.

## Product roadmap and agent handoff

The canonical product direction, phased roadmap, immediate backlog, known workflow failure and agent execution rules are maintained in **[`docs/PRODUCT_ROADMAP.md`](PRODUCT_ROADMAP.md)**.

All human and AI agents must read that document before proposing or implementing product work. It is the source of truth for product priorities; individual GitHub Issues remain the source of truth for the exact scope and acceptance criteria of each implementation task.

Current strategic focus (2026-12-05): prepare a stable, installable Android and iOS release before investing in promotion. The project is currently pre-launch, with no active users beyond the owner.

1. Mobile release-readiness audit and Capacitor foundation completed (Issue #121, PR #125). Android lockfile/native project and CI emulator launch are complete (Issue #122, PR #127); physical-device verification remains pending. Offline profile recovery was implemented and merged in PR #130; CI passed the Capacitor build, Android emulator launch and offline-profile contract test. Physical iPhone airplane-mode/reconnect retest remains pending.
2. Preserve existing cards, accounts, SRS behavior, local persistence, offline study and Supabase synchronization. Root `index.html` remains the single editable application source; `www/` and native `assets/public/` folders are generated copies and must not be edited independently.
3. iOS simulator implementation/verification (#123, PR #128) is complete and merged: Xcode 26.3 built the app and an iPhone Simulator installed/launched it. Physical iPhone verification and signing remain pending. Release-readiness work is now active in #124; `docs/RELEASE_READINESS.md` records verified evidence, app data flows, and outstanding gates. At least one real-device check per platform and full functional regression are still required before an RC.
4. For shared-app changes, preserve both GitHub Pages/browser behavior and Capacitor packaging. CI must use `npm ci`, run mobile build tests, sync the shared source into native platforms, and run regression tests.
5. Release compliance work is serialized in #133, #141, #134 and #135; #130 is merged. Full manual moderation retains the public library: new shared decks remain pending until server-side moderator approval; existing rows were preserved for review; reporting, reciprocal user blocking, moderator actions and audit history are enforced by Supabase RLS/RPCs. The base migration and two visibility-helper hardening migrations were applied to production on 2026-12-05. Owner moderator access, runtime checks and transactional smoke tests passed; all 50 existing shared decks were initially moved to `pending` and require manual review. #136 is complete. #132 moderation UI merged in PR #139 on 2026-12-05; approved-only public browsing, reports, reciprocal blocks, own submission statuses and moderator queue/report/audit actions are on main. UI contract tests and full CI runs #143/#144 passed. Production test-account and physical-device regression remain under #124. #133 is the only active child issue; privacy-policy/community-rule drafts and App Store inventory were merged in PR #140, verified Supabase/Web3Forms facts and the GDPR decision worksheet were added in PR #142, and the legacy AI suggestion bridge was removed in PR #143. Documents remain internal and unpublished pending owner/provider/legal decisions and remaining release checks. The owner has privately supplied and approved identity/address/contact values for the public policy; keep them out of the repository draft until publication. #141 is queued next to remediate the unconditional public profiles SELECT policy and broad column exposure before #134 and #135.
6. Offline profile startup, privacy policy/App Privacy inventory, community rules/contact, profile data minimization (#141), account recovery/deletion and Wikimedia per-file attribution are explicit release gates. The moderation database migration and in-app UI are already deployed; do not claim App Store readiness until the privacy/contact/response-process gates and real-device workflows pass.
7. Defer user-growth experiments, new learning formats, FSRS, AI features and analytics until the mobile release is stable. The legacy host-based AI suggestion button/bridge has been removed from the shared source; do not reintroduce it before a separate product decision and privacy review.

The canonical phased plan and current GitHub backlog are in `docs/PRODUCT_ROADMAP.md`. Issue #119 (typed-recall validation) is deferred because there are no external active users.

Do not reimplement features already present in `index.html`. The roadmap records the 2026-12-04 implementation baseline and the status/root cause of the failed #99 automation attempt; agents must re-check current `main` and GitHub Issue state before acting.



### Supabase Auth production settings (owner-confirmed, 5 Dec 2026)
- `Custom SMTP` is OFF; the owner reports that the built-in Supabase email service is used. Supabase currently restricts this built-in mailer to pre-authorized organization team addresses, 2 messages/hour per project and best-effort delivery without an SLA. Do not rely on it for end-user recovery emails.
- `Confirm email` is OFF; signup does not verify control of the supplied email address. The `Reset Password` template is default. No Auth settings were changed during the review.
- Auth Audit Log writes to Postgres are OFF; external Auth Audit Logs remain a separate storage path.
- Hosted Auth URL configuration currently has `Site URL = http://localhost:3000` and no `Redirect URLs`. Keep these values unchanged until #134 implements and tests browser and native recovery callbacks, then configure the minimum required allowlist.


### Privacy/release-gate reconciliation (5 Dec 2026)
- PR #146 and PR #147 are merged; both required CI runs passed. PR #148 reconciled the trilingual privacy drafts and inventory with owner-confirmed Auth/provider facts, and PR #149 added a draft LIA for manual UGC moderation (NOT APPROVED). Both latter PRs are documentation-only. Their web/Capacitor builds passed; their later Android APK/emulator steps were still in progress at merge, while the app/native source remained unchanged from the base fully validated by PR #147. Do not report those individual PR runs as full CI passes.
- Hosted Supabase Auth settings are owner-confirmed and recorded in `docs/APP_STORE_PRIVACY_INVENTORY.md`. The built-in mailer cannot serve normal end-user password recovery under its current restrictions; #134 owns a reliable mail-delivery and callback design. Do not enable Confirm email or change URL allowlists before that flow is implemented and tested.
- The live Web3Forms feedback path from GitHub Pages to the configured recipient passed an owner-run smoke test on the Free plan. No paid upgrade or vendor contact is currently planned. The DPA's authorised subprocessor list is documented conservatively; account-level DPA presentation/acceptance and practical deletion/export remain open.
- The mandatory-DPO screening is documented as preliminary and does not indicate a mandatory appointment on the currently inspected small-scale facts; voluntary appointment remains the controller's choice. Article 6 legal bases remain unapproved. The manual-moderation LIA draft applies EDPB Guidelines 1/2024 Version 2.0 (10 November 2026) and must not be relied on until the controller signs off interest, necessity, retention, review/appeal and balancing safeguards.
- Apple's Guideline 1.2.1 risk assessment is documented; final App Store Connect age-rating answers and App Review classification remain open.


### Legitimate-interest assessment progress (5 Dec 2026)
- The inventory now contains a draft LIA for manual UGC moderation, explicitly marked NOT APPROVED. It scopes only pre-publication deck review, reports, reciprocal blocks, publishing suspensions and moderation audit. The proposed safety/enforcement interest is plausible, but Article 6(1)(f) must not be used until the controller signs off a specific interest, field-level necessity, retention, human review/appeal route and balancing test.
- The draft applies EDPB Guidelines 1/2024 Version 2.0 adopted 10 November 2026 and keeps the separate Article 6(1)(b) account/sync, public-sharing, leaderboard, support and third-party feature purposes open for controller-specific assessment. No legal basis has been selected on the owner's behalf.
