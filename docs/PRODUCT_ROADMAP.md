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

### P1 — Improve active recall without multiplying learning engines

1. **Typed recall mode**
   - Optional presentation mode: show the prompt, let the user type an answer, then reveal the existing answer.
   - The learner continues to self-rate recall using the existing rating controls.
   - Do not auto-grade arbitrary free-text answers as correct/incorrect.
   - Reuse the existing study queue and rating flow.
   - Do not persist temporary typed text or add a new card schema field.

2. **Additional recall formats, only after validating typed recall**
   - Consider cloze completion and multiple choice as presentation modes over existing card content.
   - Do not create separate decks, independent scheduling engines or duplicated progress models for each mode.
   - Prioritize modes that improve retrieval practice without adding excessive UI complexity.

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

### P2 — Evaluate scheduling improvements (FSRS candidate)

The current implementation uses a simpler, SM-2-like scheduling model with card fields such as `ease`, `int`, `reps`, `lapses` and `due`.

FSRS may improve scheduling quality, but it is **an evaluation item, not an approved immediate migration**.

Before proposing implementation:
- audit the current scheduler and all callers;
- document how current card scheduling fields are persisted and synced;
- assess migration/backward compatibility and rollback;
- define a test corpus and compare scheduling behavior;
- identify any protected functions or state changes;
- create a dedicated Issue with explicit migration scope and acceptance criteria.

Do not modify the scheduler, review queue, card data model or protected functions as part of unrelated UI/content tasks.

### P2 — AI-assisted content preparation

Only after the non-AI capture and review experience is solid:
- optionally generate draft cards from pasted notes or text;
- let the user review, edit and approve generated cards before import;
- keep model calls optional and cost-controlled;
- retain manual creation and CSV/paste import as reliable fallbacks;
- do not make study/review dependent on an AI API.

## 5. Immediate GitHub backlog (state as of 2026-12-04)

These Issues were created to represent the first implementation steps:

| Issue | Scope | Observed state | Notes |
|---|---|---|---|
| #99 | Bulk paste import | Closed; PR #102 merged | The Code Agent's hard-coded 5,000-token cap was fixed by using `MAX_OUTPUT_TOKENS`. The second run generated the paste-import UI/function/translations, passed 41/41 smoke tests and passed the PR quality gate. PR #102 was merged as `98db0c1`. The automation then failed only because it queried checks before GitHub had registered the first PR check run. A separate workflow fix is in PR for review. |
| #100 | Add contextual sentences when creating cards | Closed; PR #105 merged | Add form and `addCard()` now save the existing `contextSentence` property with localized help. |
| #101 | Optional typed-recall mode | Open, `ai-blocked` | Run #191 stopped before DeepSeek: context routing incorrectly selected full card-management context and exceeded 32,000 characters. A narrow study-mode context route is being added and tested in PR #106 before this Issue is re-queued. |
| #104 | Edit/remove contextual sentences on existing cards | Open, `ai-queue` | Split from #100; depends on the `add.contextSentence` key now merged in PR #105. Planned after the typed-recall work. |

Issue links:
- https://github.com/marekanto/alternative_flashcards/issues/99
- https://github.com/marekanto/alternative_flashcards/issues/100
- https://github.com/marekanto/alternative_flashcards/issues/101

The #99 automation failures had two distinct causes:
1. **Generation failure (run #177):** the Code Agent used a hard-coded 5,000-token cap although `agent/settings.py` defined an 8,000-token project cap. Both generations were truncated. Fixed in commit `0616905` / `f18bbab`: the Code Agent now passes `MAX_OUTPUT_TOKENS`, and the smoke test asserts the configured budget is used.
2. **PR finalization race (run #180):** the agent created PR #102 successfully, all 41 smoke tests passed, and the PR check `AltCards required quality gates` completed successfully. However, the workflow called `gh pr checks --watch` before GitHub had registered the first check run. The command exited with `no checks reported`; the check run appeared two seconds later and passed. PR #102 was subsequently merged after manual verification of the exact PR head and successful quality gate.

The workflow race was fixed in PR #103 (merged as `914ef01`). The merge step now waits up to 7.5 minutes for the named quality check to be registered on the exact PR head SHA, then watches all reported checks and still requires the named quality gate to succeed. It does not bypass branch protection. The fix is covered by `tests/smoke_test.py`; PR CI passed. With this fix merged, #100 is now the next active task and #101 remains queued.



The original #101 typed-recall run (#191) failed before the Code Agent was called. The smoke tests passed (41/41), but `build_context()` marked the generated context over budget at 32,000 characters. The Issue mentioned "typed recall", cards, XP and undo invariants; routing classified it as ordinary card management, which pulled in `vCards`, `vSettings`, deck handlers and unrelated translations. This was a context-selection bug, not a DeepSeek failure and not an application-code patch failure.

PR #106 adds a dedicated study-mode context route. It includes only the protected state declaration as read-only context, `render()`, `vStudy()`, and translations already consumed by that renderer. It intentionally excludes card-management, settings, XP/Sync, SRS and answer-handler implementation blocks. The PR adds a smoke test with the same typed-recall/card/XP wording to prevent regression. Do not re-queue #101 until PR #106 passes CI and merges.

The original #100 combined task also exceeded the output ceiling:
- The Code Agent's first response reached the configured 8,000-token completion limit.
- The concise truncation retry also reached 8,000 tokens.
- The workflow's separate retry after truncation again reached 8,000 tokens.
- No patch, working-tree change or PR was produced.
- The issue combined two separable UI flows (new-card creation and existing-card editing), so it has been split into #100 (create) and #104 (edit/remove). #100 is active; #104 is queued and explicitly depends on #100's translation key.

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
