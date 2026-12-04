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

Current strategic focus (2026-12-04): prepare a stable, installable Android and iOS release before investing in promotion. The project is currently pre-launch, with no active users beyond the owner.

1. Mobile release-readiness audit and Capacitor foundation completed (Issue #121, PR #125). Android lockfile and native project have been generated and committed in the working PR for #122. CI has built the debug APK and successfully installed/launched it in an Android API 36 emulator. Physical-device testing remains pending because no Android phone is currently available.
2. Preserve existing cards, accounts, SRS behavior, local persistence, offline study and Supabase synchronization. Root `index.html` remains the single editable application source; `www/` and `android/app/src/main/assets/public/` are generated copies and must not be edited independently.
3. Finish Android verification in #122, including a real-device smoke test before public release; then generate/build and verify iOS in #123 on macOS/Xcode and a real iPhone; finally prepare stable release candidate #124.
4. For shared-app changes, preserve both GitHub Pages/browser behavior and Capacitor packaging. CI must use `npm ci`, run mobile build tests, sync the shared source into native platforms, and run regression tests.
5. Defer user-growth experiments, new learning formats, FSRS, AI features and analytics until the mobile release is stable.

The canonical phased plan and current GitHub backlog are in `docs/PRODUCT_ROADMAP.md`. Issue #119 (typed-recall validation) is deferred because there are no external active users.

Do not reimplement features already present in `index.html`. The roadmap records the 2026-12-04 implementation baseline and the status/root cause of the failed #99 automation attempt; agents must re-check current `main` and GitHub Issue state before acting.

