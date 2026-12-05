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
5. Release compliance work is serialized in #133, #141, #134 and #135; #130 is merged. **UGC publication model changed on 5 Dec 2026:** no human pre-approval per deck. PR #151 is merged (`815d6c3`): explicit versioned Community Rules acceptance, limited deterministic server-side filter, immediate publication for passing new/materially edited decks, user reports, reciprocal blocks and moderator post-publication removal/suspension. Its migration `202612050004` has passed CI and transactional rollback verification but has **not** been applied to production. Production still has the previous DB behavior until a separately approved deployment; preserve the 50 existing approved decks. PR #153 is also merged (`d98e71d`): least-privilege profile query and migration are in main, but the production DDL has not been applied. The generic deck report is not a complete DSA Article 16 notice/decision-notification mechanism; #133 remains open for the formal notice path and remaining privacy/store decisions.
6. Offline profile startup, privacy policy/App Privacy inventory, community rules/contact, production profile data minimization (#141), account recovery/deletion and Wikimedia per-file attribution are explicit release gates. The base moderation schema is deployed; report-led publishing is merged in code but its follow-up migration is not yet deployed. Do not claim App Store readiness until production migrations, privacy/contact/response-process gates and real-device workflows pass.
7. Defer user-growth experiments, new learning formats, FSRS, AI features and analytics until the mobile release is stable. The legacy host-based AI suggestion button/bridge has been removed from the shared source; do not reintroduce it before a separate product decision and privacy review.

The canonical phased plan and current GitHub backlog are in `docs/PRODUCT_ROADMAP.md`. Issue #119 (typed-recall validation) is deferred because there are no external active users.

Do not reimplement features already present in `index.html`. The roadmap records the 2026-12-04 implementation baseline and the status/root cause of the failed #99 automation attempt; agents must re-check current `main` and GitHub Issue state before acting.



### Supabase Auth production settings (owner-confirmed, 5 Dec 2026)
- `Custom SMTP` is OFF; the owner reports that the built-in Supabase email service is used. Supabase currently restricts this built-in mailer to pre-authorized organization team addresses, 2 messages/hour per project and best-effort delivery without an SLA. Do not rely on it for end-user recovery emails.
- `Confirm email` is OFF; signup does not verify control of the supplied email address. The `Reset Password` template is default. No Auth settings were changed during the review.
- Auth Audit Log writes to Postgres are OFF; external Auth Audit Logs remain a separate storage path.
- Hosted Auth URL configuration currently has `Site URL = http://localhost:3000` and no `Redirect URLs`. Keep these values unchanged until #134 implements and tests browser and native recovery callbacks, then configure the minimum required allowlist.


### Privacy/release-gate reconciliation (5 Dec 2026)
- PRs #146–#150 are merged. PRs #148–#150 reconciled the trilingual privacy drafts, inventory, report-led UGC LIA and release readiness. The complete CI runs for #148 and #149 later passed after their merge-time emulator steps completed. PR #151 then merged the report-led publish/filter implementation (`815d6c3`); required CI run #47569972018 passed. PR #153 merged the profile least-privilege code/migration (`d98e71d`); required CI run #47573036957 passed, including Android emulator smoke test and profile contract test. Neither #151 nor #153 production migration has been applied.
- Hosted Supabase Auth settings are owner-confirmed and recorded in `docs/APP_STORE_PRIVACY_INVENTORY.md`. The built-in mailer cannot serve normal end-user password recovery under its current restrictions; #134 owns a reliable mail-delivery and callback design. Do not enable Confirm email or change URL allowlists before that flow is implemented and tested.
- The live Web3Forms feedback path from GitHub Pages to the configured recipient passed an owner-run smoke test on the Free plan. No paid upgrade or vendor contact is currently planned. The DPA's authorised subprocessor list is documented conservatively; account-level DPA presentation/acceptance and practical deletion/export remain open.
- The mandatory-DPO screening is preliminary and does not indicate a mandatory appointment on the currently inspected small-scale facts; voluntary appointment remains the controller's choice. Article 6 legal bases remain unapproved. The report-led UGC LIA draft applies EDPB Guidelines 1/2024 Version 2.0 (10 November 2026) and must not be relied on until the controller signs off the specific interest, field-level necessity, retention, human review/appeal and balancing safeguards.
- Apple's Guideline 1.2.1 risk assessment is documented; final App Store Connect age-rating answers and App Review classification remain open.


### Legitimate-interest assessment progress (5 Dec 2026)
- The inventory contains a draft LIA for report-led UGC safety, explicitly NOT APPROVED. It covers the limited automatic filter, user reports, reciprocal blocks, post-publication removal, suspensions and audit. Article 6(1)(f) must not be used until the controller signs off a specific interest, field-level necessity, retention, human review/appeal route and balancing test. PR #153 has prepared the profile least-privilege fix, but its production migration remains a separate release gate.
- The draft applies EDPB Guidelines 1/2024 Version 2.0 adopted 10 November 2026. A separate DSA Article 16 notice-and-action gap is documented: the existing generic report RPC does not collect every required formal notice field or guarantee receipt/decision notices. Apple 1.2 requires an effective pre-post filter method, reports with timely response, blocking and published contact; it does not prescribe human pre-approval of every deck. Google Play expects pre-upload terms acceptance and ongoing appropriate moderation. These requirements remain subject to testing and store review.
