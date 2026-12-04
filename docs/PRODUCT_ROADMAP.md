# AltCards — Product Roadmap and Agent Handoff

**Status:** Active product direction  
**Audience:** All human contributors, GitHub Actions coding agents, Open WebUI agents and future maintainers  
**Last reviewed:** 2026-12-04  
**Source of truth:** This document defines product direction and implementation priorities. GitHub Issues define the exact scope and acceptance criteria of individual changes.

## 1. Product vision

AltCards is a universal tool for remembering information about **any subject**.

It is for self-learners, students and professionals. It must not be positioned as a language-only app or as a full course/teaching platform.

**Core promise:** Help people remember information they choose to learn, over the long term, with as little friction as possible.

Product priorities, in order:

1. **Effective retention** — help users recall information and retain it over time.
2. **Ease of use** — make capturing information and starting a study session quick and straightforward.
3. **Universal applicability** — do not impose subject, language or profession restrictions.

The product is about remembering knowledge, not teaching complete subjects, solving complex problems or replacing courses, note-taking tools or general-purpose AI assistants.

## 2. Product principles

- A user should be able to start learning without having to author every card manually.
- Adding material should take less effort than studying it.
- Active recall and spaced repetition are the core learning mechanisms.
- Keep the learning flow focused: make it obvious what is due and what can be learned next.
- Prefer small, reliable improvements over broad rewrites or feature accumulation.
- AI is optional assistance for preparing content; core study and review must work without AI, external model APIs or recurring inference costs.
- Measure meaningful learning activity and retention proxies, not vanity metrics such as total cards created.
- Support Polish, English and Spanish UI translations for all new user-facing strings.

## 3. Current product and technical baseline

The checked-out `main` branch is authoritative; agents must inspect current source before editing.

- Main application: single-file `index.html` with embedded HTML, CSS and JavaScript.
- Hosting: GitHub Pages.
- Backend: Supabase Auth and PostgreSQL.
- Local/offline-first state and synchronization through the existing `Sync` object.
- UI translations: `TR` (Polish, English, Spanish).
- Core state: `S`.
- Existing features confirmed in the current code during the 2026-12-04 review:
  - user-created decks and cards;
  - public/shared deck library and deck copying;
  - CSV/TSV file import, including existing parser;
  - daily goal and new-card limit settings;
  - study queue and spaced-repetition scheduling;
  - card exclusion;
  - contextual sentence/cloze rendering for cards that already contain `contextSentence`;
  - statistics and progress views;
  - offline-first persistence and Supabase synchronization.

Do not reimplement existing capabilities just because they appear in a future roadmap phase. Extend the current implementation where appropriate.

## 4. Roadmap and priorities

### P0 — Make the existing capture-and-review loop reliable and frictionless

This is the immediate development focus.

1. **Bulk paste import**
   - Allow users to paste multiple tab-, semicolon- or comma-separated card rows directly into the existing import flow.
   - Reuse the current CSV/TSV parser and card creation defaults.
   - Preserve file-based import behavior.
   - Handle headers, blank/incomplete rows, duplicates and localized feedback safely.
   - Keep this change isolated from SRS scheduling, persistence and sync.

2. **Make contextual sentence cards authorable**
   - The study UI already renders optional `contextSentence` with a `{{target phrase}}` placeholder.
   - Expose this existing capability in add/edit forms.
   - Reuse the existing property; do not introduce a new schema or database field.
   - Allow clearing the optional context sentence.

3. **Make the daily learning action clear**
   - Review the current home/study screen and ensure users can easily distinguish due reviews from new cards.
   - The app already has daily-goal and new-limit concepts; inspect and reuse them rather than creating duplicate settings.
   - Do not silently change existing defaults or scheduling semantics.
   - Implemented in PR #113: the study home now shows the review and new cards that fit in the remaining daily session capacity, preserving the existing review-first order.

### P1 — Improve active recall without multiplying learning engines

1. **Typed recall mode**
   - Optional presentation mode: show the prompt, let the user type an answer, then reveal the existing answer.
   - After reveal, compare the entered text locally and propose one of the four existing ratings using transparent similarity thresholds.
   - Show the proposed rating and match percentage, but retain the four existing controls so the learner can override it.
   - Clearly explain that text similarity is not semantic understanding; valid synonyms and paraphrases may need manual rating.
   - Reuse the existing study queue and rating flow.
   - Do not persist temporary typed text or add a new card schema field.

2. **Additional recall formats, only after validating typed recall**
   - Consider cloze completion and multiple choice as presentation modes over existing card content.
   - Do not create separate decks, independent scheduling engines or duplicated progress models for each mode.
   - Prioritize modes that improve retrieval practice without adding excessive UI complexity.
   - Validate the existing typed-recall mode with real learners before committing to another recall format; see [Issue #119](https://github.com/marekanto/alternative_flashcards/issues/119).

### P1/P2 — Improve content discovery and reuse

1. Build on the existing public/shared deck library rather than starting a second library.
2. Improve search, categorization and quality signals only when real user behavior demonstrates a need.
3. Encourage sharing/reuse of high-quality decks.
4. Do not make a large, centrally authored content catalogue a prerequisite for the product to be useful.

### P2 — Better visibility into learning and retention

- Show due reviews, new cards and learning activity clearly.
- Track useful measures such as active study days, recall ratings, review completion and time spent where reliable.
- Explain that card mastery and predicted retention are estimates, not direct measurements of human memory.
- Avoid vanity dashboards and gamification that distract from remembering.

### P2 — Future candidate: evaluate FSRS (deferred; not in active backlog)

The current implementation uses a custom SM-2-like scheduler in `grade()` with per-card `ease`, `int` (whole days), `reps`, `lapses` and absolute `due` timestamp. `start()` builds a review-first queue from due cards. `ans()` records daily aggregate ratings and activity, but there is no per-card review history.

**Audit completed 2026-12-04 — migration is not ready.**

Findings:
- Per-card scheduling state is stored in the `S.cards` records in `localStorage` key `altcards-v1`; the whole state object is uploaded to and downloaded from Supabase `app_states`.
- `S.ratings` stores only daily counts for Again / Hard / Good / Easy. `S.log` and `S.daily` are also aggregates. They do not identify which card received a rating or when an individual review happened.
- Existing cards therefore do not have enough data to replay their review history, optimize FSRS parameters or reconstruct a truthful FSRS memory state. Copying `int` into an FSRS stability field or deriving history from daily totals would be an approximation, not a valid migration.
- The current `undoAnswer()` restores a card snapshot and aggregate counters, but there is no per-card event to reverse.
- The scheduler and its callers (`start`, `grade`, `ans`, `undoAnswer`) are protected by the deterministic patch guard. The state/save/Sync paths are protected too; changes require exact owner approval under `agent/PROTECTED_CHANGE_POLICY.md`.
- The app is a static, offline-first single-file application. A runtime CDN dependency would compromise offline use; any FSRS library must be pinned and bundled or otherwise available offline.

**Decision (2026-12-04): deferred.** FSRS is not an active product priority and no implementation work is authorized or scheduled. Keep this audit as technical reference only. If FSRS is reconsidered later, first revisit the value against actual product needs, then decide separately whether per-card review events and a shadow evaluation justify their complexity. Do not replace the current scheduler or fabricate historical events/states for legacy cards.

Reference material reviewed:
- [ts-fsrs quick start](https://open-spaced-repetition.github.io/ts-fsrs/guide/quick-start)
- [ts-fsrs migration guide](https://open-spaced-repetition.github.io/ts-fsrs/guide/migration)
- [ts-fsrs scheduler overview](https://open-spaced-repetition.github.io/ts-fsrs/guide/scheduler/)

Do not modify the production scheduler, review queue, card scheduling fields or protected functions as part of unrelated UI/content tasks. A production FSRS migration requires a separate decision and explicit owner approval.

### P2 — AI-assisted content preparation

Only after the non-AI capture and review experience is solid:
- optionally generate draft cards from pasted notes or text;
- let the user review, edit and approve generated cards before import;
- keep model calls optional and cost-controlled;
- retain manual creation and CSV/paste import as reliable fallbacks;
- do not make study/review dependent on an AI API.

## 5. Immediate GitHub backlog (state as of 2026-12-04)

| Issue | Scope | Current state | Notes |
|---|---|---|---|
| #99 | Bulk paste import | Closed; PR #102 merged | Paste-based CSV/TSV import is implemented. |
| #100 | Add contextual sentences when creating cards | Closed; PR #105 merged | Add form and `addCard()` save the existing `contextSentence` property with localized help. |
| #101 | Optional typed-recall mode | Closed; PR #107 merged | Typed entry, explicit reveal and comparison with the existing card answer use the current review session. |
| #104 | Edit/remove contextual sentences on existing cards | Closed; PR #109 merged | Existing contextual sentences can be edited or cleared without changing the card schema. |
| #110 | Suggest an SRS rating from typed answers | Closed; PR #111 merged | Offline text similarity proposes Again / Hard / Good / Easy; the user can override it. |
| #112 | Separate due-review and new-card counts | Closed; PR #113 merged | Study home shows the review and new cards that fit the remaining daily session capacity. |
| #119 | Validate typed recall with learners | Open; not started | Gather real-user feedback before deciding whether to improve typed recall or add cloze/multiple-choice formats. No code changes in this validation task. |

Issue links:
- https://github.com/marekanto/alternative_flashcards/issues/99
- https://github.com/marekanto/alternative_flashcards/issues/100
- https://github.com/marekanto/alternative_flashcards/issues/101
- https://github.com/marekanto/alternative_flashcards/issues/104
- https://github.com/marekanto/alternative_flashcards/issues/110
- https://github.com/marekanto/alternative_flashcards/issues/112
- https://github.com/marekanto/alternative_flashcards/issues/119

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
