"""
tests/smoke_test.py — AltCards
"""
from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "agent"))

from agent.patch_validator import SensitiveChangeNotApproved, changed_protected_areas, enforce_sensitive_guard  # noqa: E402
from agent.context_builder import build_context, MAX_CONTEXT_CHARS, TARGET_FILE  # noqa: E402
from agent.settings import MAX_OUTPUT_TOKENS  # noqa: E402

SOURCE = (ROOT / TARGET_FILE).read_text(encoding="utf-8")


def _assert(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def test_generic_xp_task_is_complete() -> None:
    task = "Sprawdź dlaczego XP nie zwiększa się i czy może być gubione"
    res = build_context(task, SOURCE)
    ctx = res["context"]

    _assert(res["chars"] <= MAX_CONTEXT_CHARS,
            f"kontekst przekracza limit: {res['chars']} > {MAX_CONTEXT_CHARS}")
    _assert(not res["missing"], f"brakują bloki: {res['missing']}")
    _assert(not res["over_limit"], f"pominięto: {res['over_limit']}")

    required = [
        "function getLevelInfo", "function getRank", "function render",
        "function vStudy", "function vStats",
        "function ans", "function undoAnswer", "function grade",
        "async startSession", "async download", "async logXp",
        "queueUpload", "async upload", "async checkBonuses",
        "const defaults", "const save", "try{S=JSON.parse",
        "lvl-display", "S.settings.xp", "get_leaderboard", "xp_logs",
    ]
    for token in required:
        _assert(token in ctx, f"brak w kontekście XP: {token!r}")

    _assert(
        "return { level: lvl, currentXp: tempXp, nextLevelXp: req };" in ctx,
        "getLevelInfo ucięty — brak `return`",
    )
    _assert(
        "Sync?.queueUpload" in ctx,
        "save() ucięty — brak queueUpload",
    )


def test_ranking_bonus_task() -> None:
    task = "Dlaczego bonus XP za top 3 w rankingu dziennym nie jest widoczny w levelu?"
    res = build_context(task, SOURCE)
    ctx = res["context"]
    for token in ("checkBonuses", "get_leaderboard", "logXp",
                  "S.settings.xp", "serverXp", "xp_logs"):
        _assert(token in ctx, f"brak w kontekście bonusu: {token!r}")
    _assert(res["chars"] <= MAX_CONTEXT_CHARS, "przekroczony limit znaków")


def test_typed_answer_auto_rating_wiring() -> None:
    from agent.context_builder import extract_named, extract_translation_entry

    normalize = extract_named(SOURCE, "normalizeTypedAnswer")
    edit_similarity = extract_named(SOURCE, "typedEditSimilarity")
    token_similarity = extract_named(SOURCE, "typedTokenSimilarity")
    compare = extract_named(SOURCE, "compareTypedAnswer")
    study = extract_named(SOURCE, "vStudy")
    for name, block in (
        ("normalizeTypedAnswer", normalize),
        ("typedEditSimilarity", edit_similarity),
        ("typedTokenSimilarity", token_similarity),
        ("compareTypedAnswer", compare),
        ("vStudy", study),
    ):
        _assert(block is not None, f"missing function: {name}")

    _assert(".normalize('NFKD')" in normalize and "replace(/\\p{M}/gu" in normalize,
            "typed answers must normalize Unicode accents")
    _assert("typedEditSimilarity(a,b)" in compare and "typedTokenSimilarity(a,b)" in compare,
            "comparison must combine character and token similarity")
    for threshold in ("score>=95?3", "score>=80?2", "score>=50?1:0"):
        _assert(threshold in compare, f"missing rating threshold: {threshold}")
    _assert("compareTypedAnswer(studyTypedText,c.back)" in study,
            "typed answers must be compared with the displayed/reversed card answer")
    _assert("typedRatingInfo" in study and "typedAssessment.rating===3" in study,
            "the automatic rating and highlighted button must be shown after reveal")

    empty = extract_translation_entry(SOURCE, "study.typedEmpty")
    hint = extract_translation_entry(SOURCE, "study.autoRatingHint")
    _assert(empty is not None and "Brak odpowiedzi" in empty,
            "empty typed answers must use a clear label, not a dash")
    for language in ("No answer provided", "Sin respuesta"):
        _assert(language in empty, f"empty-answer translation missing: {language}")
    _assert(hint is not None and "synonyms" in hint and "sinónimos" in hint,
            "the limitations of text matching must be explained in all locales")


def test_study_home_separates_due_reviews_and_new_cards() -> None:
    from agent.context_builder import extract_named, extract_translation_entry

    study = extract_named(SOURCE, "vStudy")
    _assert(study is not None, "vStudy source could not be extracted")
    for fragment in (
        "const reviewSessionSize = Math.min(rv, sessionSize);",
        "const newSessionSize = Math.max(0, sessionSize - reviewSessionSize);",
        "${reviewSessionSize}",
        "${newSessionSize}",
        "t('study.newCards')",
    ):
        _assert(fragment in study, f"study-home review/new-card split missing {fragment!r}")

    # The existing queue schedules reviews first and fills remaining capacity
    # with new cards. These examples verify the displayed session counts.
    examples = (
        (5, 8, 10, 5, 5),
        (8, 8, 5, 5, 0),
        (0, 4, 10, 0, 4),
        (5, 0, 3, 3, 0),
        (0, 0, 10, 0, 0),
    )
    for reviews, new_cards, remaining, expected_reviews, expected_new in examples:
        session_size = min(reviews + new_cards, remaining)
        shown_reviews = min(reviews, session_size)
        shown_new = max(0, session_size - shown_reviews)
        _assert((shown_reviews, shown_new) == (expected_reviews, expected_new),
                f"incorrect session counts for {(reviews, new_cards, remaining)}")

    new_label = extract_translation_entry(SOURCE, "study.newCards")
    _assert(new_label is not None, "study.newCards translation is missing")
    for language in ("nowe fiszki", "new cards", "tarjetas nuevas"):
        _assert(language in new_label, f"study.newCards missing locale value {language!r}")

    _assert("const sessionSize = Math.min(allDue.length, remaining);" in study,
            "the existing daily session cap must remain in place")
    _assert("startStandardSession()" in study and "startTypedRecallSession()" in study,
            "both existing study start modes must remain available")


def test_typed_recall_study_task_uses_narrow_study_context() -> None:
    from agent.context_builder import _classification_text_for_context, _is_study_mode_task

    task = """Add an optional typed-recall study mode.
The learner sees the same card prompt, types an answer, then explicitly reveals
the back to compare. Keep the existing review queue, ratings, XP and undo
behavior unchanged. It must work with reverse decks and contextual sentences.

## Do not change
- start, grade, ans, undoAnswer, SRS scheduling, XP accounting or Sync.
- Card persistence, account state or Supabase behavior.
"""
    classification = _classification_text_for_context(task).lower()
    _assert(_is_study_mode_task(classification),
            "typed-recall tasks must use the dedicated study-mode context route")

    result = build_context(task, SOURCE)
    _assert(result["ok"],
            f"study-mode context overflowed: missing={result['missing']} over={result['over_limit']}")
    for required in ("state_declaration", "render", "vStudy", "keydown_handler", "TR[sess.discover]", "TR[sess.again]"):
        _assert(required in result["included"], f"study-mode context missing {required}")
    for excluded in (
        "init_block", "defaults", "save", "vCards", "vSettings", "renderCards",
        "dlist", "editCard", "delCard", "Sync.download", "Sync.upload",
        "ans", "undoAnswer", "grade", "start", "vStats",
    ):
        _assert(excluded not in result["included"],
                f"study-mode context unnecessarily included {excluded}")
    _assert(result["over_limit"] == [], f"unexpected over-limit snippets: {result['over_limit']}")
    _assert(result["chars"] <= MAX_CONTEXT_CHARS,
            "typed-recall context exceeded the configured character budget")


def test_polish_scope_heading_excludes_restrictions_from_context_classification() -> None:
    from agent.context_builder import (
        _positive_scope_for_classification,
        _is_cards_task,
        _is_xp_task,
    )

    task = """AltCards: poprawna obsługa XP i bonusów offline

B1: Sync.logXp() powinno raportować powodzenie.
B2: Sync.init() nie powinno ustawiać pseudo-usera.

## Granice zmian
- Nie zmieniać SRS, kart, fiszek, limitów dziennych ani UI.
"""
    positive_scope = _positive_scope_for_classification(task).lower()
    _assert(_is_xp_task(positive_scope), "XP scope was lost after filtering")
    _assert(not _is_cards_task(positive_scope),
            "SRS/cards exclusions incorrectly activated card-management context")
    _assert("srs" not in positive_scope and "fiszek" not in positive_scope,
            "Polish scope exclusions remained in positive classification text")


def test_issue63_translation_literals_do_not_activate_card_context() -> None:
    from agent.context_builder import (
        _classification_text_for_context,
        _is_cards_task,
        _is_settings_task,
        _is_xp_task,
    )

    task = """vSettings: edycja dziennego celu (S.settings.dailyGoal) w index.html

## Expected behavior
OP1: dwa kafle w Ustawieniach — dzienny limit powtórek i dzienny cel.
OP2: saveSettings() zapisuje dzienny cel, z guardem na brak #glmt.
OP3: dodaj klucze TR przed FIND:
FIND: `'cards.title':{pl:'Talie',en:'Decks',es:'Mazos'},`

Nie zmieniaj:
- defaults, download, vStudy, ans, grade, undoAnswer, start, SRS, sync."""

    classification = _classification_text_for_context(task).lower()
    _assert(_is_settings_task(classification),
            "Issue #63 should route to Settings context")
    _assert(not _is_xp_task(classification),
            "the words 'Expected behavior' must not activate XP context")
    _assert(not _is_xp_task("expected behavior: edit daily goal"),
            "ordinary text containing the letters xp must not trigger XP routing")
    _assert(_is_xp_task("increase XP for each correct answer"),
            "the standalone XP acronym must still activate XP routing")
    _assert(_is_xp_task("S.settings.xp is persisted"),
            "the explicit settings.xp property must still activate XP routing")
    _assert(not _is_cards_task(classification),
            "translation display values must not activate card-management context")
    _assert("talie" not in classification and "decks" not in classification,
            "translation display values leaked into classification text")
    _assert(
        _is_cards_task(_classification_text_for_context("Fix " + chr(96) + "renderCards" + chr(96) + " handler").lower()),
        "standalone inline code symbols must remain available for task routing",
    )

    result = build_context(task, SOURCE)
    _assert(result["ok"],
            f"Settings context is incomplete: missing={result['missing']} over={result['over_limit']}")
    for token in ("function vSettings", "function saveSettings"):
        _assert(token in result["context"], f"Settings context missing {token}")
    _assert("TR[cards.title]" in result["included"],
            "the translation insertion anchor should remain available to the agent")
    _assert(not any(
        name in result["included"]
        for name in ("renderCards", "dlist", "delDeck", "shareDeck", "unshareDeck", "editCard")
    ), "Settings-only task must not load card-management dependencies")
    _assert(not any(
        name in result["included"] for name in ("vStudy", "vStats", "Sync.download", "Sync.upload", "Sync.checkBonuses")
    ), "Settings-only task must not load XP or Sync feature dependencies")
    _assert(result["over_limit"] == [],
            f"Issue #63 Settings context should fit without overflow: {result['over_limit']}")
    _assert(result["chars"] <= MAX_CONTEXT_CHARS,
            "Issue #63 Settings context exceeded the configured character budget")

def test_issue70_dialog_scroll_css() -> None:
    base_rule = ".mb { max-height: calc(100vh - 40px); overflow-y: auto; }"
    modern_viewport_override = ".mb { max-height: calc(100dvh - 40px); }"
    long_dialog_rule = ".mb.long { max-height: 80vh; overflow-y: auto; }"
    _assert(base_rule in SOURCE, "standard dialogs must have a 100vh cap and internal scrolling")
    _assert(long_dialog_rule in SOURCE, "the existing .mb.long rule must remain unchanged")
    _assert(modern_viewport_override in SOURCE, "the later 100dvh override is missing")
    _assert(SOURCE.index(base_rule) < SOURCE.index(long_dialog_rule) < SOURCE.index(modern_viewport_override),
            "dialog rules must preserve the base -> .mb.long -> later dvh override order")


def test_issue79_suggest_direction_and_empty_input() -> None:
    from agent.context_builder import extract_named, extract_translation_entry

    suggest = extract_named(SOURCE, "suggest")
    _assert(suggest is not None, "suggest() source could not be extracted")
    guard_box = suggest.index("if(!box) return;")
    guard_empty = suggest.index("if(!f){ box.innerHTML = ''; toast(t('add.sg.empty')); return; }")
    search_state = suggest.index("box.innerHTML = `<span class=\"mu\">${t('add.sg.search')}</span>`;")
    _assert(guard_box < guard_empty < search_state,
            "missing #sg and empty #fr must be handled before any request or search UI")
    _assert("if(!f) return;" not in suggest,
            "empty front input must not silently return")
    _assert("const rev = !!d?.reverse;" in suggest,
            "suggestion direction must follow the selected deck's reverse flag")
    _assert("`Słownik polsko-${ln.name.pl}. Hasło: „${f}”. Podaj do 4 tłumaczeń. JSON array stringów.`" in suggest,
            "reverse decks must retain Polish-to-foreign suggestions")
    _assert("`Słownik ${ln.name.pl}-polski. Hasło: „${f}”. Podaj do 4 polskich tłumaczeń. JSON array stringów.`" in suggest,
            "default decks must request Polish translations for foreign headwords")
    _assert("await nb.postMessage({q:f,lang:d.lang,rev})" in suggest,
            "the native bridge payload must include the additive reverse flag")
    _assert("await sm.json(prompt)" in suggest,
            "the non-native suggestion client must use the direction-aware prompt")
    _assert("k.value=k.value?k.value+', '+tn:tn" in suggest,
            "suggestion chips must continue appending to the back field")
    _assert("L[d?.lang]||L.es" in suggest,
            "the existing silent Spanish fallback must remain unchanged")
    _assert(suggest.count("catch(e)") == 1,
            "suggest() must retain its single catch block")

    empty_key = extract_translation_entry(SOURCE, "add.sg.empty")
    _assert(empty_key is not None, "add.sg.empty translation entry is missing")
    for language in ("pl:'Wpisz słowo'", "en:'Type a word'", "es:'Escribe una palabra'"):
        _assert(language in empty_key, f"add.sg.empty is missing locale value {language}")


def test_issue79_targeted_suggest_and_translation_context() -> None:
    from agent.context_builder import extract_named, extract_translation_entry

    suggest = extract_named(SOURCE, "suggest")
    translation = extract_translation_entry(SOURCE, "add.sg.unavailable")
    _assert(suggest is not None and "async function suggest()" in suggest,
            "targeted context must include the current async suggest() implementation")
    _assert(translation is not None and "Użyj PONS." in translation,
            "targeted context must include the existing unavailable translation anchor")
    result = build_context(
        "Honor reverse deck direction in add-card suggestions",
        SOURCE,
        extra_names=["suggest", "add.sg.unavailable"],
    )
    _assert(result["ok"],
            f"Issue #79 targeted context failed: missing={result['missing']} over={result['over_limit']}")
    _assert("expanded:suggest" in result["included"],
            "Issue #79 suggest() was not included in targeted context")
    _assert("expanded:TR:add.sg.unavailable" in result["included"],
            "Issue #79 translation entry was not included in targeted context")
    _assert("add.sg.unavailable" in result["context"] and "async function suggest()" in result["context"],
            "Issue #79 exact patch anchors are absent from recovered context")


def test_issue69_add_form_responsive_markup_and_css() -> None:
    from agent.context_builder import extract_named

    add_form = extract_named(SOURCE, "vAdd")
    _assert(add_form is not None, "vAdd source could not be extracted")
    grid_start = add_form.index('<div class="add-grid">')
    grid_end = add_form.index("</div>", grid_start)
    front = add_form.index('<textarea id="fr"', grid_start)
    back = add_form.index('<textarea id="bk"', front)
    suggest_row = add_form.index('<div class="row"', grid_end)
    suggestions = add_form.index('<div id="sg" class="chips"></div>', suggest_row)
    _assert(front < back < grid_end < suggest_row < suggestions,
            "front/back must share the grid; Suggest/PONS and #sg must remain below it")
    _assert('onchange="suggest()"' in add_form and 'oninput="plink()"' in add_form,
            "front-field suggest/plink handlers must remain unchanged")
    _assert('id="pl"' in add_form and 'id="sg"' in add_form,
            "PONS and Suggest containers must remain present")

    _assert("textarea { min-height: 90px; resize: vertical; }" in SOURCE,
            "the global textarea minimum height must stay unchanged")
    _assert(".add-grid{display:grid;grid-template-columns:1fr}" in SOURCE,
            "mobile add-grid must remain a single column")
    _assert("@media(min-width:700px){.add-grid{grid-template-columns:1fr 1fr;gap:12px}}" in SOURCE,
            "desktop add-grid must use equal columns and a 12px gap at 700px")
    _assert("padding: clamp(16px, 4vw, 32px); width: 100%; max-width: 600px; margin: 0 auto;" in SOURCE,
            "main padding clamp or 600px mobile base width is missing")
    _assert("@media(min-width:700px){main{max-width:960px}}" in SOURCE,
            "main must widen to 960px at 700px")

def test_login_task() -> None:
    task = "Usuń podtytuł na ekranie logowania i zmień tagline"
    res = build_context(task, SOURCE)
    ctx = res["context"]
    for token in ("function showLogin", "changeLoginLang",
                  "login.tagline", "login.subtitle"):
        _assert(token in ctx, f"brak w kontekście logowania: {token!r}")
    _assert(res["chars"] <= MAX_CONTEXT_CHARS, "przekroczony limit znaków")



def test_function_context_preserves_declaration_modifiers() -> None:
    """Named-function excerpts must include async/export/generator modifiers."""
    from agent.context_builder import extract_named

    samples = [
        ("async function shareDeck(id){ await sync(id); }", "shareDeck", "async function shareDeck"),
        ("export async function exportedTask(){ return 1; }", "exportedTask", "export async function exportedTask"),
        ("function* cardIterator(){ yield 1; }", "cardIterator", "function* cardIterator"),
    ]
    for source, name, prefix in samples:
        extracted = extract_named(source, name)
        _assert(extracted is not None and extracted.startswith(prefix),
                f"{name} declaration modifier was lost: {extracted!r}")

    actual = extract_named(SOURCE, "shareDeck")
    _assert(actual is not None and actual.startswith("async function shareDeck"),
            "current shareDeck context must preserve its async declaration")
    actual_unshare = extract_named(SOURCE, "unshareDeck")
    _assert(actual_unshare is not None and actual_unshare.startswith("async function unshareDeck"),
            "current unshareDeck context must preserve its async declaration")



def test_brace_matcher_handles_templates_and_nested() -> None:
    from agent.context_builder import _match_braces
    sample = 'function f(){ const x = `a${ {b:1}.b }c`; if(1){return 2} }'
    start = sample.index("{")
    end = _match_braces(sample, start)
    _assert(end is not None, "matcher zwrócił None")
    _assert(sample[start:end].endswith("}"), "matcher nie domknął")


def test_sensitive_guard_requires_explicit_approval() -> None:
    before = "const defaults={newLimit:50,xp:0};"
    after = "const defaults={newLimit:50,dailyGoal:20,xp:0};"
    try:
        enforce_sensitive_guard(before, after, False)
    except SensitiveChangeNotApproved as exc:
        _assert(exc.areas == ["defaults"],
                f"approval exception did not expose exact protected areas: {exc.areas}")
        _assert("actual source diff" in str(exc),
                "approval explanation must distinguish actual diff from task intent")
    else:
        raise AssertionError("protected defaults change passed without approval")

    enforce_sensitive_guard(before, after, True)

    # Appending HTML outside the script must not look like a saveSettings edit.
    closing_body = SOURCE.rfind("</body>")
    _assert(closing_body >= 0, "source HTML has no closing body tag")
    with_comment = (
        SOURCE[:closing_body]
        + "<!-- AltCards guard regression -->\n"
        + SOURCE[closing_body:]
    )
    changed = changed_protected_areas(SOURCE, with_comment)
    _assert(
        "saveSettings" not in changed,
        f"Trailing HTML comment falsely marked saveSettings as changed: {changed}",
    )


def test_validation_failure_refines_next_instruction() -> None:
    import orchestrator
    from unittest.mock import patch

    expected = "Narrowed instruction with exact correction"
    with patch.object(
        orchestrator,
        "refine_task",
        return_value={"ok": True, "refined_task": expected, "reasoning": "added validation feedback"},
    ) as mocked:
        actual = orchestrator._refine_after_failure(
            "original task", "previous instruction", "FIND text occurs 2 times",
            "(Patch rejected before a diff was created.)", 1,
        )
    _assert(actual == expected, "retry helper did not use the refined instruction")
    _assert(mocked.call_args.args[1] == [
        "Patch attempt 1 failed validation: FIND text occurs 2 times"
    ], "retry helper did not pass the validation error to the refiner")



def test_card_management_context_has_full_dependencies() -> None:
    task = """Przenieś akcje zarządzania taliami z Talie do Ustawień.

Zmiany w kodzie:
- Przerób dlist na wspólny renderer listy.
- Wyświetl listę w vCards i vSettings.
- Zachowaj obsługę shareDeck, unshareDeck i deckMenu.
- Zaktualizuj tut.g.decks i tut.g.settings.

Kryteria: po akcji save(); render(); obie listy są aktualne.

Nie zmieniaj
- SRS, XP, dzienny limit, undo, Sync, save/load, auth.
"""
    res = build_context(task, SOURCE)
    ctx = res["context"]
    _assert(res["ok"], f"kontekst talii niekompletny: missing={res['missing']} over={res['over_limit']}")
    for token in (
        "function vCards", "function vSettings", "function dlist",
        "function shareDeck", "function unshareDeck", "function deckMenu",
        "Sync.shareDeck(deck)", "Sync.unshareDeck(deck.sharedId)",
        "document.body.appendChild(m);", "'tut.g.decks':", "'tut.g.settings':",
    ):
        _assert(token in ctx, f"brak pełnej zależności w kontekście talii: {token!r}")
    _assert(not any(name in res["included"] for name in ("vStudy", "vStats", "ans", "undoAnswer", "grade")),
            "wykluczony XP/Undo nie powinien powodować dołączania kontekstu XP")
    _assert(res["chars"] <= MAX_CONTEXT_CHARS, "przekroczony limit kontekstu talii")


def test_agent_prompts_receive_complete_task() -> None:
    from unittest.mock import patch
    import code_agent
    import qa_agent

    task = "A" * 3900
    with patch.object(code_agent, "chat", return_value={"status": "need_context", "summary": "test"}) as code_chat:
        code_agent.propose(task, "source context")
        _assert(task in code_chat.call_args.args[1], "Code Agent task został obcięty")
        _assert(code_chat.call_args.kwargs["max_tokens"] == MAX_OUTPUT_TOKENS,
                "Code Agent must use the configured completion token budget")
    with patch.object(qa_agent, "chat", return_value={"verdict": "pass", "findings": []}) as qa_chat:
        qa_agent.review(task, "diff")
        _assert(task in qa_chat.call_args.args[1], "QA task został obcięty")
        _assert(qa_chat.call_args.kwargs["max_tokens"] >= 3000, "QA output cap is too low")
    _assert("already present in the supplied context" in code_agent.SYSTEM,
            "Code Agent must not re-request source already supplied")
    _assert("not task requirements" in code_agent.SYSTEM,
            "Code Agent must not treat out-of-scope task mentions as dependencies")
    _assert("Never request the bare TR dictionary" in code_agent.SYSTEM,
            "Code Agent must request translation entries individually, not the whole dictionary")
    _assert("Never rewrite a whole JavaScript function" in code_agent.SYSTEM,
            "Code Agent must prefer small fragment-level edits")
    _assert("smallest possible patch" in code_agent.SYSTEM,
            "Code Agent must use compact patch operations")
    _assert(code_chat.call_args.kwargs["max_tokens"] == MAX_OUTPUT_TOKENS,
            "Code Agent output budget must stay aligned with the project setting")

def test_context_builder_targeted_expansion() -> None:
    source = """
const outside = () => 1;
function shareDeck(id) {
  return Sync.shareDeck(id);
}
function unshareDeck(id) {
  return Sync.unshareDeck(id);
}
"""
    res = build_context("Change a small UI label", source, extra_names=["shareDeck", "unshareDeck"])
    _assert(res["ok"], f"targeted context should be complete: {res['missing']} {res['over_limit']}")
    _assert("expanded:shareDeck" in res["included"], "shareDeck expansion was not included")
    _assert("expanded:unshareDeck" in res["included"], "unshareDeck expansion was not included")
    _assert("return Sync.shareDeck(id);" in res["context"], "expanded function body is incomplete")


def test_context_builder_targeted_css_expansion() -> None:
    from agent.context_builder import extract_css_rule

    source = """<!doctype html>
<style>
main {
  padding: 20px;
  max-width: 600px;
}
@media (min-width: 700px) {
  main { max-width: 960px; }
}
.add-grid { display: grid; grid-template-columns: 1fr; }
.mb, #login .box { max-width: 420px; }
.mb.long { max-height: 80vh; overflow-y: auto; }
@media (max-width: 700px) {
  .mb.long { max-height: 70vh; }
}
</style>
<script>
function vAdd(v) {
  v.innerHTML = '<textarea id="fr" onchange="suggest()" oninput="plink()"></textarea>';
}
</script>
"""
    main_rules = extract_css_rule(source, "main")
    _assert(main_rules is not None and "max-width: 600px" in main_rules,
            "CSS selector main was not extracted")
    _assert("max-width: 960px" in main_rules,
            "CSS extractor should include matching rules inside media queries")
    _assert(extract_css_rule(source, ".add-grid") is not None,
            "class selectors must be supported")
    class_context = build_context(
        "Style the Add Card grid", source, extra_names=[".add-grid"]
    )
    _assert(class_context["ok"] and "expanded:css:.add-grid" in class_context["included"],
            "class selectors must be accepted by targeted context expansion")

    mb_rules = extract_css_rule(source, ".mb")
    _assert(mb_rules is not None and ".mb, #login .box" in mb_rules,
            "a simple selector inside a grouped CSS rule must return the full rule")
    mb_long_rules = extract_css_rule(source, ".mb.long")
    _assert(mb_long_rules is not None and "max-height: 80vh" in mb_long_rules
            and "max-height: 70vh" in mb_long_rules,
            "compound class selectors and their media-query rules must be extracted")
    dialog_context = build_context(
        "Cap the dialog height", source, extra_names=[".mb", ".mb.long"]
    )
    _assert(dialog_context["ok"]
            and "expanded:css:.mb" in dialog_context["included"]
            and "expanded:css:.mb.long" in dialog_context["included"],
            "grouped and compound CSS selectors must be available to targeted context expansion")

    _assert(extract_css_rule(source, "#fr") is None,
            "an HTML id without a corresponding CSS rule must not fabricate context")
    _assert(extract_css_rule(source, "main, body") is None,
            "selector lists supplied as a query must be rejected")
    _assert(extract_css_rule(source, ".mb, #login .box") is None,
            "model-supplied selector lists must be rejected")
    _assert(extract_css_rule(source, "main .mb") is None,
            "combinator selectors must be rejected")

    result = build_context(
        "Style: responsive two-column layout for Add Card front/back fields",
        source,
        extra_names=["vAdd", "main"],
    )
    _assert(result["ok"],
            f"targeted CSS context should be complete: {result['missing']} {result['over_limit']}")
    _assert("expanded:vAdd" in result["included"],
            "the Add form function was not included")
    _assert("expanded:css:main" in result["included"],
            "the main CSS rule was not included")
    _assert('onchange="suggest()" oninput="plink()"' in result["context"],
            "the current Add form field handlers should remain visible to the agent")


def test_issue70_context_recovery_finds_grouped_and_compound_rules() -> None:
    result = build_context(
        "Cap dialog height and add internal vertical scroll",
        SOURCE,
        extra_names=[".mb", ".mb.long"],
    )
    _assert(result["ok"],
            f"Issue #70 context recovery failed: missing={result['missing']} over={result['over_limit']}")
    _assert("expanded:css:.mb" in result["included"],
            "Issue #70 grouped .mb selector was not included")
    _assert("expanded:css:.mb.long" in result["included"],
            "Issue #70 compound .mb.long selector was not included")
    for token in (".mb, #login .box", ".mb.long { max-height: 80vh; overflow-y: auto; }"):
        _assert(token in result["context"],
                f"Issue #70 context is missing current-source token: {token}")


def test_issue69_context_recovery_finds_vadd_and_main_css() -> None:
    result = build_context(
        "Style: responsive two-column layout for Add Card front/back fields",
        SOURCE,
        extra_names=["vAdd", "main"],
    )
    _assert(result["ok"],
            f"Issue #69 context recovery failed: missing={result['missing']} over={result['over_limit']}")
    _assert("expanded:vAdd" in result["included"],
            "Issue #69 did not include the current vAdd implementation")
    _assert("expanded:css:main" in result["included"],
            "Issue #69 did not include the current main CSS rule")
    for token in ('id="fr"', 'id="bk"', 'onchange="suggest()"', 'oninput="plink()"',
                  "padding: clamp(16px, 4vw, 32px)", "max-width: 600px"):
        _assert(token in result["context"],
                f"Issue #69 context is missing current-source token: {token}")

def test_need_context_symbol_extraction() -> None:
    import orchestrator
    proposal = {
        "status": "need_context",
        "reason": "Need complete `shareDeck` and function unshareDeck source.",
        "missing_context": ["deckMenu"],
    }
    names = orchestrator._requested_context_names(proposal, "Move shareDeck actions")
    _assert(set(names) >= {"shareDeck", "unshareDeck", "deckMenu"}, f"missing symbols not extracted: {names}")

    css_proposal = {
        "status": "need_context",
        "reason": "Need the current `.mb` and `.mb.long` CSS rules to apply a safe dialog patch.",
        "missing_context": [".mb rule", ".mb.long rule"],
    }
    css_names = orchestrator._requested_context_names(css_proposal, "Cap dialog height")
    _assert(set(css_names) >= {".mb", ".mb.long"},
            f"CSS selectors were not recovered from need_context: {css_names}")
    css_context = build_context(
        "Cap dialog height",
        SOURCE,
        extra_names=css_names,
    )
    _assert(css_context["ok"] and "expanded:css:.mb" in css_context["included"]
            and "expanded:css:.mb.long" in css_context["included"],
            f"requested CSS context was not supplied to the agent: {css_context}")

    translation_proposal = {
        "status": "need_context",
        "reason": "Need current `suggest()` body and `add.sg.unavailable` translation entry.",
        "missing_context": ["suggest", "add.sg.unavailable"],
    }
    translation_names = orchestrator._requested_context_names(translation_proposal, "Fix suggestion hints")
    _assert(set(translation_names) >= {"suggest", "add.sg.unavailable"},
            f"translation entry key was not recovered from need_context: {translation_names}")
    translation_context = build_context(
        "Fix suggestion hints",
        SOURCE,
        extra_names=translation_names,
    )
    _assert(translation_context["ok"] and "expanded:suggest" in translation_context["included"]
            and "expanded:TR:add.sg.unavailable" in translation_context["included"],
            f"orchestrator did not deliver the requested translation context: {translation_context}")

    sync_method_proposal = {
        "status": "need_context",
        "reason": "Need current `Sync.checkChangelog` method source for a minimal patch.",
        "missing_context": ["Sync.checkChangelog"],
    }
    sync_method_names = orchestrator._requested_context_names(
        sync_method_proposal, "Fix changelog timer during onboarding"
    )
    _assert("Sync.checkChangelog" in sync_method_names,
            f"qualified Sync method was not extracted: {sync_method_names}")
    sync_method_context = build_context(
        "Fix changelog timer during onboarding", SOURCE,
        extra_names=sync_method_names,
    )
    _assert(sync_method_context["ok"],
            f"qualified Sync method context failed: {sync_method_context['missing']}")
    _assert("expanded:Sync.checkChangelog" in sync_method_context["included"],
            f"qualified Sync method context was not included: {sync_method_context['included']}")
    _assert("async checkChangelog()" in sync_method_context["context"],
            "qualified Sync context did not include the current async method body")
    _assert("translation:Sync.checkChangelog" not in sync_method_context["missing"],
            "qualified Sync method was incorrectly treated as a translation key")

    html_proposal = {
        "status": "need_context",
        "reason": "Need the exact source around the closing body tag.",
        "missing_context": ["closing </body> tag and adjacent literal HTML in index.html"],
    }
    html_names = orchestrator._requested_context_names(
        html_proposal, "Add a comment immediately before the closing </body> tag"
    )
    _assert(html_names == ["</body>"], f"HTML closing tag was not extracted cleanly: {html_names}")
    old_comment = "<!-- AltCards Repair Loop B validation 2026-11-23 -->"
    new_comment = "<!-- AltCards Repair Loop B validation complete 2026-11-23 -->"
    replace_task = f"Replace this HTML comment:\n{old_comment}\nwith:\n{new_comment}"
    comment_proposal = {
        "status": "need_context",
        "reason": "Target HTML comment is not present in supplied source excerpts",
        "missing_context": [],
    }
    comment_names = orchestrator._requested_context_names(comment_proposal, replace_task)
    _assert(old_comment in comment_names, f"Existing HTML comment was not extracted: {comment_names}")
    _assert(new_comment in comment_names, f"Replacement HTML comment was not extracted: {comment_names}")

    # Context expansion must retrieve the existing comment, while tolerating
    # the replacement comment not being present in source yet.
    comment_source = f"<html><body><main>Content</main>{old_comment}\n</body></html>"
    comment_context = build_context(
        "Replace an existing HTML comment",
        comment_source,
        extra_names=[old_comment, new_comment],
    )
    _assert(
        comment_context["ok"],
        f"Exact comment expansion should succeed: {comment_context['missing']} {comment_context['over_limit']}",
    )
    _assert(
        "expanded:html-comment" in comment_context["included"],
        "HTML comment context was not included",
    )
    _assert(
        old_comment in comment_context["context"],
        "Existing HTML comment is absent from expanded context",
    )


def test_need_context_does_not_promote_task_identifiers_to_dependencies() -> None:
    import orchestrator

    task = """Add a daily goal setting.
Problem context: it currently lives in defaults, is migrated in download(), and is read by vStudy().
Do not change: computeStreak, totalDue, todayDone, ans, grade, undoAnswer, Sync.download.
"""
    proposal = {
        "status": "need_context",
        "summary": "Need settings handlers",
        "reason": "Need complete vSettings and saveSettings source.",
        "missing_context": ["vSettings", "saveSettings", "TR"],
    }
    names = orchestrator._requested_context_names(proposal, task)
    _assert(names == ["vSettings", "saveSettings"],
            f"task mentions or the broad TR dictionary were incorrectly treated as missing dependencies: {names}")

    # Keep markup extraction from a task: this is distinct from scanning
    # every identifier in the requirements for source dependencies.
    old_comment = "<!-- Existing target comment -->"
    markup_task = f"Replace this comment with a new one:\n{old_comment}"
    markup_names = orchestrator._requested_context_names(
        {"status": "need_context", "missing_context": []}, markup_task
    )
    _assert(old_comment in markup_names,
            f"HTML comment target was lost while filtering task identifiers: {markup_names}")


def test_orchestrator_reprompts_when_requested_context_is_already_present() -> None:
    import tempfile
    from unittest.mock import patch
    import orchestrator

    with tempfile.TemporaryDirectory(prefix="altcards-context-already-present-") as td:
        root = pathlib.Path(td)
        target = root / "index.html"
        target.write_text("baseline source", encoding="utf-8")
        context = {"context": "BASE CONTEXT WITH vSettings and saveSettings", "chars": 44,
                   "included": ["base", "vSettings", "saveSettings"],
                   "missing": [], "over_limit": [], "ok": True}
        proposals = [
            {"status": "need_context", "summary": "Need settings handlers",
             "reason": "Need vSettings and saveSettings", "missing_context": ["vSettings", "saveSettings"]},
            {"status": "ready", "summary": "Updated setting", "operations": [{"find": "baseline", "replace": "updated"}]},
        ]

        def fake_run(args):
            if args[1:] == ["diff", "--name-only"]:
                return "index.html"
            if args[1:] == ["diff", "--", "index.html"]:
                return "diff --git a/index.html b/index.html\n-baseline\n+updated\n"
            raise AssertionError(f"Unexpected git command in test: {args}")

        with (
            patch.object(orchestrator, "ROOT", root),
            patch.object(orchestrator, "TARGET_FILE", "index.html"),
            patch.object(orchestrator, "check_clean_tree"),
            patch.object(orchestrator, "build_context", return_value=context),
            patch.object(orchestrator, "propose", side_effect=proposals) as code_agent,
            patch.object(orchestrator, "apply_operations", return_value="updated source"),
            patch.object(orchestrator, "enforce_sensitive_guard"),
            patch.object(orchestrator, "enforce_file_allowlist"),
            patch.object(orchestrator, "review", return_value={"verdict": "pass", "findings": []}),
            patch.object(orchestrator, "run", side_effect=fake_run),
        ):
            with patch.dict("os.environ", {"TASK": "Update a setting", "ALLOW_SENSITIVE_CHANGES": "false"}):
                orchestrator.main()

        _assert(code_agent.call_count == 2,
                "a redundant need_context response should get one bounded re-read")
        _assert("already present" in code_agent.call_args_list[1].args[0],
                "retry did not tell the Code Agent to inspect the supplied snippets")
        _assert(target.read_text(encoding="utf-8") == "updated source",
                "patch was not retained after the bounded context re-read")


def test_orchestrator_recovers_need_context() -> None:
    import tempfile
    from unittest.mock import patch
    import orchestrator

    with tempfile.TemporaryDirectory(prefix="altcards-context-recovery-") as td:
        root = pathlib.Path(td)
        target = root / "index.html"
        target.write_text("baseline source", encoding="utf-8")
        initial_context = {"context": "BASE CONTEXT", "chars": 12, "included": ["base"],
                           "missing": [], "over_limit": [], "ok": True}
        expanded_context = {"context": "EXPANDED CONTEXT WITH renderCards", "chars": 34,
                            "included": ["base", "expanded:renderCards"],
                            "missing": [], "over_limit": [], "ok": True}
        proposals = [
            {"status": "need_context", "summary": "Need complete renderer", "reason": "missing source",
             "missing_context": ["renderCards"], "operations": []},
            {"status": "ready", "summary": "Updated label", "operations": [{"find": "baseline", "replace": "updated"}]},
        ]

        def fake_run(args):
            if args[1:] == ["diff", "--name-only"]:
                return "index.html"
            if args[1:] == ["diff", "--", "index.html"]:
                return "diff --git a/index.html b/index.html\n-baseline\n+updated\n"
            raise AssertionError(f"Unexpected git command in test: {args}")

        with patch.object(orchestrator, "ROOT", root), \
             patch.object(orchestrator, "TARGET_FILE", "index.html"), \
             patch.object(orchestrator, "check_clean_tree"), \
             patch.object(orchestrator, "build_context", side_effect=[initial_context, expanded_context]) as context_builder, \
             patch.object(orchestrator, "propose", side_effect=proposals) as code_agent, \
             patch.object(orchestrator, "apply_operations", return_value="updated source"), \
             patch.object(orchestrator, "enforce_sensitive_guard"), \
             patch.object(orchestrator, "enforce_file_allowlist"), \
             patch.object(orchestrator, "review", return_value={"verdict": "pass", "findings": []}), \
             patch.object(orchestrator, "run", side_effect=fake_run):
            with patch.dict("os.environ", {"TASK": "Update a label", "ALLOW_SENSITIVE_CHANGES": "false"}):
                orchestrator.main()

        _assert(context_builder.call_count == 2, "orchestrator did not rebuild context")
        _assert(context_builder.call_args.kwargs.get("extra_names") == ["renderCards"],
                "orchestrator did not request the exact missing symbol")
        _assert(code_agent.call_count == 2, "Code Agent was not retried after context expansion")
        _assert("CONTEXT RECOVERY" in code_agent.call_args_list[1].args[0],
                "retried task did not explain the expanded context")
        _assert(code_agent.call_args_list[1].args[1] == expanded_context["context"],
                "retried Code Agent did not receive expanded source context")
        _assert(target.read_text(encoding="utf-8") == "updated source",
                "successful patch was not retained after independent QA")


def test_deepseek_retries_transient_http_errors() -> None:
    import io
    import json
    import urllib.error
    import deepseek_client
    from unittest.mock import patch

    class FakeResponse:
        def __enter__(self):
            return self
        def __exit__(self, *_args):
            return False
        def read(self):
            return json.dumps({
                "usage": {},
                "choices": [{"finish_reason": "stop", "message": {"content": "{\"ok\":true}"}}],
            }).encode("utf-8")

    transient = urllib.error.HTTPError(
        "https://api.deepseek.com/chat/completions", 429, "rate limited", {}, io.BytesIO(b"try later")
    )
    with patch.dict("os.environ", {"DEEPSEEK_API_KEY": "test-key"}), \
         patch.object(deepseek_client, "API_MAX_ATTEMPTS", 2), \
         patch.object(deepseek_client.urllib.request, "urlopen", side_effect=[transient, FakeResponse()]) as urlopen, \
         patch.object(deepseek_client.time, "sleep"):
        result = deepseek_client.chat("system", "user")
    _assert(result == {"ok": True}, f"unexpected retry result: {result}")
    _assert(urlopen.call_count == 2, "transient 429 response was not retried exactly once")


def test_maintenance_allowlist_and_workflow_guards() -> None:
    from agent import maintenance_agent
    _assert(maintenance_agent._allowed("agent/orchestrator.py"), "orchestrator must be repairable")
    _assert(maintenance_agent._allowed(".github/workflows/ai-issue.yml"), "issue workflow must be repairable")
    _assert(maintenance_agent._allowed(".github/workflows/ci.yml"), "CI workflow must be repairable")
    _assert(not maintenance_agent._allowed("index.html"), "product code must never be maintenance-editable")
    _assert(not maintenance_agent._allowed("requirements.txt"), "dependency changes must remain manual")
    _assert(not maintenance_agent._allowed("agent/maintenance_agent.py"), "maintenance agent must not self-modify")
    _assert(not maintenance_agent._allowed("agent/patch_validator.py"), "patch security validator must be read-only")
    _assert(not maintenance_agent._allowed("agent/qa_agent.py"), "independent QA prompt must be read-only")
    _assert(maintenance_agent.REVIEW_MODEL == "deepseek-v4-pro", "maintenance review must use the separate Pro model by default")
    original_chat = maintenance_agent.chat
    review_call = {}
    def fake_review_chat(system, user, **kwargs):
        review_call.update(kwargs)
        return {"verdict": "pass", "findings": []}
    maintenance_agent.chat = fake_review_chat
    try:
        maintenance_agent._independent_review("failure", "diff")
    finally:
        maintenance_agent.chat = original_chat
    _assert(review_call.get("model") == "deepseek-v4-pro", "review must use a different model than the Flash repair agent")
    _assert(review_call.get("thinking") == "enabled", "review must enable reasoning mode")
    valid = (ROOT / ".github/workflows/ai-issue.yml").read_text(encoding="utf-8")
    maintenance_agent._workflow_invariants(".github/workflows/ai-issue.yml", valid)
    issue_workflow = (ROOT / ".github/workflows/ai-issue.yml").read_text(encoding="utf-8")
    dev_workflow = (ROOT / ".github/workflows/ai-development.yml").read_text(encoding="utf-8")
    _assert("set -o pipefail\n          python -B agent/clarifier.py" in issue_workflow, "clarifier pipeline must propagate failures")
    _assert("set -o pipefail\n          python -B tests/smoke_test.py" in issue_workflow, "issue pre-smoke pipeline must propagate failures")
    _assert("set -o pipefail\n          python -B tests/smoke_test.py" in dev_workflow, "development pre-smoke pipeline must propagate failures")
    maintenance_agent._source_invariants("agent/orchestrator.py", (ROOT / "agent/orchestrator.py").read_text(encoding="utf-8"))
    maintenance_agent._source_invariants("agent/context_builder.py", (ROOT / "agent/context_builder.py").read_text(encoding="utf-8"))
    maintenance_agent._source_invariants("agent/deepseek_client.py", (ROOT / "agent/deepseek_client.py").read_text(encoding="utf-8"))
    maintenance_agent._source_invariants("agent/task_refiner.py", (ROOT / "agent/task_refiner.py").read_text(encoding="utf-8"))
    maintenance_agent._source_invariants("tests/smoke_test.py", (ROOT / "tests/smoke_test.py").read_text(encoding="utf-8"))
    dev_workflow = (ROOT / ".github/workflows/ai-development.yml").read_text(encoding="utf-8")
    maintenance_agent._workflow_invariants(".github/workflows/ai-development.yml", dev_workflow)
    ci_workflow = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
    maintenance_agent._workflow_invariants(".github/workflows/ci.yml", ci_workflow)
    _assert("pull-requests: write" not in ci_workflow, "PR CI workflow must stay read-only")
    permissions = maintenance_agent._permission_stanza(ci_workflow)
    safe_ci_edit = ci_workflow.replace("All workflow YAML and run-step shell syntax checks passed.",
                                       "All workflow YAML and run-step shell syntax checks passed; safe edit.")
    elevated_ci = ci_workflow.replace("  contents: read", "  contents: write", 1)
    _assert(permissions == maintenance_agent._permission_stanza(safe_ci_edit),
            "non-permission CI edit should preserve the permissions stanza")
    _assert(permissions != maintenance_agent._permission_stanza(elevated_ci),
            "permission escalation was not detected by stanza comparison")
    try:
        maintenance_agent._workflow_invariants(".github/workflows/ci.yml", ci_workflow.replace("python -B tests/smoke_test.py", "echo skipped"))
    except RuntimeError:
        pass
    else:
        raise AssertionError("CI workflow passed after its smoke test gate was removed")
    settings_source = (ROOT / "agent/settings.py").read_text(encoding="utf-8")
    _assert('MODEL = os.getenv("DEEPSEEK_MODEL", "deepseek-flash")' in settings_source,
            "default DeepSeek model is not a currently supported model ID")
    _assert("deepseek-chat" not in valid + dev_workflow,
            "workflow still references the retired deepseek-chat model ID")
    try:
        maintenance_agent._workflow_invariants(".github/workflows/ai-issue.yml", valid + "\n# --admin\n")
    except RuntimeError:
        pass
    else:
        raise AssertionError("workflow privilege escalation marker passed invariant check")


def test_truncation_is_not_infrastructure_failure() -> None:
    """finish_reason=length must never set maintenance_eligible=true."""
    import json
    import deepseek_client
    import orchestrator
    from unittest.mock import patch

    class TruncatedResponse:
        def __enter__(self):
            return self
        def __exit__(self, *_args):
            return False
        def read(self):
            return json.dumps({
                "usage": {"completion_tokens": 3500},
                "choices": [{"finish_reason": "length", "message": {"content": "{\"operations\":"}}],
            }).encode("utf-8")

    captured = {}

    def fake_write(maintenance_eligible, failure_class):
        captured["eligible"] = str(maintenance_eligible).lower()
        captured["class"] = failure_class

    with patch.dict("os.environ", {"DEEPSEEK_API_KEY": "test-key"}), \
         patch.object(deepseek_client, "API_MAX_ATTEMPTS", 1), \
         patch.object(deepseek_client, "TRUNCATION_RETRY_MAX", 0), \
         patch.object(deepseek_client.urllib.request, "urlopen", return_value=TruncatedResponse()), \
         patch.object(orchestrator, "_write_github_outputs", side_effect=fake_write), \
         patch.object(orchestrator, "_run_pipeline",
                      side_effect=deepseek_client.DeepSeekTruncationError("truncated")):
        try:
            orchestrator.main()
        except deepseek_client.DeepSeekTruncationError:
            pass
        else:
            raise AssertionError("truncation must propagate to the workflow")

    _assert(captured.get("eligible") == "false",
            f"truncation wrongly eligible for maintenance: {captured}")
    _assert(captured.get("class") == orchestrator.FAILURE_TRUNCATED_OUTPUT,
            f"truncation misclassified: {captured}")


def test_code_agent_truncation_retries_once() -> None:
    """A truncated Code Agent response triggers exactly one concise retry."""
    import json
    import deepseek_client
    from unittest.mock import patch

    class TruncatedResponse:
        def __enter__(self):
            return self
        def __exit__(self, *_args):
            return False
        def read(self):
            return json.dumps({
                "usage": {"completion_tokens": 3500},
                "choices": [{"finish_reason": "length", "message": {"content": "partial"}}],
            }).encode("utf-8")

    class CompleteResponse:
        def __enter__(self):
            return self
        def __exit__(self, *_args):
            return False
        def read(self):
            return json.dumps({
                "usage": {"completion_tokens": 900},
                "choices": [{"finish_reason": "stop", "message": {"content": "{\"status\":\"ready\"}"}}],
            }).encode("utf-8")

    with patch.dict("os.environ", {"DEEPSEEK_API_KEY": "test-key"}), \
         patch.object(deepseek_client, "API_MAX_ATTEMPTS", 1), \
         patch.object(deepseek_client, "TRUNCATION_RETRY_MAX", 1), \
         patch.object(deepseek_client.urllib.request, "urlopen",
                      side_effect=[TruncatedResponse(), CompleteResponse()]) as urlopen, \
         patch.object(deepseek_client.time, "sleep"):
        result = deepseek_client.chat("system", "user", max_tokens=3500, retry_on_truncation=True)

    _assert(result == {"status": "ready"}, f"retry did not recover: {result}")
    _assert(urlopen.call_count == 2, "truncation was not retried exactly once")


def test_truncation_retry_is_opt_in_only() -> None:
    """QA, refiner and maintenance calls must never retry on truncation."""
    import json
    import deepseek_client
    from unittest.mock import patch

    class TruncatedResponse:
        def __enter__(self):
            return self
        def __exit__(self, *_args):
            return False
        def read(self):
            return json.dumps({
                "usage": {"completion_tokens": 900},
                "choices": [{"finish_reason": "length", "message": {"content": "partial"}}],
            }).encode("utf-8")

    with patch.dict("os.environ", {"DEEPSEEK_API_KEY": "test-key"}), \
         patch.object(deepseek_client, "API_MAX_ATTEMPTS", 1), \
         patch.object(deepseek_client, "TRUNCATION_RETRY_MAX", 1), \
         patch.object(deepseek_client.urllib.request, "urlopen",
                      return_value=TruncatedResponse()) as urlopen, \
         patch.object(deepseek_client.time, "sleep"):
        try:
            deepseek_client.chat("system", "user", max_tokens=900)
        except deepseek_client.DeepSeekTruncationError:
            pass
        else:
            raise AssertionError("non-opt-in call must raise on truncation")

    _assert(urlopen.call_count == 1, "non-opt-in call performed an extra request")
    _assert(deepseek_client.TRUNCATION_RETRY_MAX <= 1,
            "truncation retry ceiling must stay at most 1")


def test_incomplete_response_never_modifies_file() -> None:
    """A truncated proposal must not reach apply_operations or the working tree."""
    import tempfile
    import orchestrator
    from unittest.mock import patch

    with tempfile.TemporaryDirectory(prefix="altcards-truncation-") as td:
        root = pathlib.Path(td)
        target = root / "index.html"
        baseline = "baseline source"
        target.write_text(baseline, encoding="utf-8")
        context = {"context": "BASE CONTEXT", "chars": 12, "included": ["base"],
                   "missing": [], "over_limit": [], "ok": True}

        with patch.object(orchestrator, "ROOT", root), \
             patch.object(orchestrator, "TARGET_FILE", "index.html"), \
             patch.object(orchestrator, "check_clean_tree"), \
             patch.object(orchestrator, "build_context", return_value=context), \
             patch.object(orchestrator, "propose",
                          side_effect=orchestrator.DeepSeekTruncationError("hit max_tokens")), \
             patch.object(orchestrator, "apply_operations") as apply_ops:
            with patch.dict("os.environ", {"TASK": "Update a label", "ALLOW_SENSITIVE_CHANGES": "false"}):
                try:
                    orchestrator.main()
                except orchestrator.DeepSeekTruncationError:
                    pass
                else:
                    raise AssertionError("truncation must abort the pipeline")

        _assert(apply_ops.call_count == 0, "truncated proposal reached the patch applicator")
        _assert(target.read_text(encoding="utf-8") == baseline,
                "truncated response modified the target file")


def test_infrastructure_error_still_eligible_for_maintenance() -> None:
    """A real DeepSeekInfrastructureError must keep the self-repair path open."""
    import orchestrator
    from unittest.mock import patch

    captured = {}

    def fake_write(maintenance_eligible, failure_class):
        captured["eligible"] = str(maintenance_eligible).lower()
        captured["class"] = failure_class

    with patch.object(orchestrator, "_write_github_outputs", side_effect=fake_write), \
         patch.object(orchestrator, "_run_pipeline",
                      side_effect=orchestrator.DeepSeekInfrastructureError("upstream 503")):
        try:
            orchestrator.main()
        except orchestrator.DeepSeekInfrastructureError:
            pass
        else:
            raise AssertionError("infrastructure error must propagate")

    _assert(captured.get("eligible") == "true",
            f"infrastructure failure lost maintenance eligibility: {captured}")
    _assert(captured.get("class") == orchestrator.FAILURE_INFRASTRUCTURE,
            f"infrastructure failure misclassified: {captured}")


def test_ordinary_qa_failure_is_not_eligible_for_maintenance() -> None:
    """A plain QA rejection must not start infrastructure self-repair."""
    import orchestrator
    from unittest.mock import patch

    captured = {}

    def fake_write(maintenance_eligible, failure_class):
        captured["eligible"] = str(maintenance_eligible).lower()
        captured["class"] = failure_class

    with patch.object(orchestrator, "_write_github_outputs", side_effect=fake_write), \
         patch.object(orchestrator, "_run_pipeline",
                      side_effect=RuntimeError("All 3 attempts failed. Last verdict: reject.")):
        try:
            orchestrator.main()
        except RuntimeError:
            pass
        else:
            raise AssertionError("QA failure must propagate")

    _assert(captured.get("eligible") == "false",
            f"QA failure wrongly eligible for maintenance: {captured}")
    _assert(captured.get("class") == orchestrator.FAILURE_NON_INFRASTRUCTURE,
            f"QA failure misclassified: {captured}")



def test_orchestrator_emits_approval_required_classification() -> None:
    import os
    import tempfile
    import orchestrator
    from unittest.mock import patch

    with tempfile.TemporaryDirectory(prefix="altcards-approval-output-") as td:
        output = pathlib.Path(td) / "github-output.txt"
        with patch.dict(os.environ, {"GITHUB_OUTPUT": str(output)}), \
             patch.object(orchestrator, "_run_pipeline",
                          side_effect=orchestrator.SensitiveChangeNotApproved(["sync"])):
            try:
                orchestrator.main()
            except orchestrator.SensitiveChangeNotApproved:
                pass
            else:
                raise AssertionError("protected change must stop the orchestrator")
        payload = output.read_text(encoding="utf-8")
        _assert("failure_class=approval_required" in payload,
                "protected change was not classified as approval_required")
        _assert("protected_areas=sync" in payload,
                "protected area was not exposed to the workflow")


def test_issue_queue_preserves_pending_items_when_blocked() -> None:
    from agent import maintenance_agent

    workflow = (ROOT / ".github/workflows/ai-issue.yml").read_text(encoding="utf-8")
    gate_start = workflow.index("- name: Verify issue is still the active queue item")
    gate_end = workflow.index("- name: Clarify", gate_start)
    gate = workflow[gate_start:gate_end]
    _assert("BLOCKER=" in gate and "OLDER_ACTIVE=" in gate,
            "queue worker must respect earlier blocked and active Issues")
    _assert("--add-label ai-queue --remove-label ai-task" in gate,
            "later active items must be durably demoted to ai-queue")
    failure_start = workflow.index("- name: Block failed issue and stop automatic retries")
    advance_start = workflow.index("- name: Advance queue", failure_start)
    failure = workflow[failure_start:advance_start]
    _assert("select(.number > $ISSUE_NUMBER)" in failure,
            "failure handling must preserve all later active items")
    _assert("approval_required" in failure and "protected_areas" in failure,
            "approval-required failures must report the actual protected scope")
    advance = workflow[advance_start:]
    _assert("BLOCKED=" in advance,
            "successful completion must not advance past an unresolved blocked Issue")
    _assert("ai-queue" in workflow,
            "the durable queue label is missing")
    maintenance_agent._workflow_invariants(".github/workflows/ai-issue.yml", workflow)


def test_issue_workflow_excludes_automation_comments() -> None:
    """PAT-authored workflow comments must not retrigger runs or inflate TASK."""
    workflow = (ROOT / ".github/workflows/ai-issue.yml").read_text(encoding="utf-8")
    failure = "❌ **Agent nie ukończył zadania. Kolejka została zatrzymana.**"
    clarification = "🤔 **Potrzebuję doprecyzowania**"
    success = "✅ **Gotowe**"
    approval = "Protected-change approval recorded by AltCards Orchestrator."
    revoked = "Protected-change approval revoked by AltCards Orchestrator."

    trigger = workflow.split("if: |", 1)[1].split("    env:", 1)[0]
    for prefix in (failure, clarification, success, approval, revoked):
        _assert(
            f"!startsWith(github.event.comment.body, '{prefix}')" in trigger,
            f"issue_comment trigger does not exclude workflow comment: {prefix!r}",
        )

    payload_builder = (ROOT / "agent/issue_payload.py").read_text(encoding="utf-8")
    for prefix in (failure, clarification, success, approval, revoked):
        _assert(
            f'"{prefix}"' in payload_builder,
            f"canonical TASK builder does not exclude workflow comment: {prefix!r}",
        )

    compose_calls = workflow.count(
        'python -B agent/issue_payload.py --issue-number "$ISSUE_NUMBER" --output /tmp/task.txt'
    )
    _assert(compose_calls == 2,
            "initial composition and recovery rebuild must use the same canonical TASK builder")




def test_pr_merge_requires_named_quality_gate_without_bypass() -> None:
    """The merge gate waits for checks and verifies the repo's quality gate."""
    workflow = (ROOT / ".github/workflows/ai-issue.yml").read_text(encoding="utf-8")
    start = workflow.index("- name: Commit + PR + auto-merge")
    end = workflow.index("- name: Close issue with summary", start)
    block = workflow[start:end]
    _assert('gh pr checks "$PR_URL" --watch --fail-fast' in block,
            "PR merge gate must wait for all reported checks")
    _assert('gh pr view "$PR_URL" --json headRefOid --jq .headRefOid' in block,
            "PR merge gate must inspect the exact head commit")
    _assert('repos/$GITHUB_REPOSITORY/commits/$HEAD_SHA/check-runs' in block,
            "PR merge gate must query check runs for the exact head commit")
    _assert("CHECK_RUN_COUNT=0" in block and "for i in $(seq 1 90)" in block,
            "PR merge gate must wait for GitHub to register the CI check run")
    _assert("Waiting for AltCards required quality gates to be registered" in block,
            "PR merge gate must provide feedback while waiting for check registration")
    _assert(block.index("CHECK_RUN_COUNT=0") < block.index('timeout 900s gh pr checks "$PR_URL" --watch --fail-fast'),
            "PR merge gate must wait for check registration before running gh pr checks")
    _assert('"AltCards required quality gates"' in block,
            "PR merge gate must require the repository quality check")
    _assert('gh pr merge "$PR_URL" --squash --delete-branch' in block,
            "PR merge must use the normal GitHub merge operation")
    check_commands = [line for line in block.splitlines() if "gh pr checks " in line and not line.lstrip().startswith("#")]
    merge_commands = [line for line in block.splitlines() if "gh pr merge " in line]
    _assert(len(check_commands) == 1 and "--required" not in check_commands[0],
            "PR merge gate must watch reported checks without relying on disabled required-check metadata")
    _assert(len(merge_commands) == 1 and "--admin" not in merge_commands[0],
            "PR merge must not bypass active repository rules")



def test_maintenance_gate_requires_explicit_output() -> None:
    """The issue workflow must gate self-repair on an explicit output, not failure()."""
    from agent import maintenance_agent
    workflow = (ROOT / ".github/workflows/ai-issue.yml").read_text(encoding="utf-8")
    start = workflow.index("- name: Self-repair automation infrastructure")
    end = workflow.index("- name: Commit and merge infrastructure repair")
    block = workflow[start:end]
    _assert("steps.agent.outputs.maintenance_eligible == 'true'" in block,
            "maintenance step is not gated on the explicit orchestrator output")
    condition = block.split("run:", 1)[0]
    _assert("failure()" not in condition,
            "maintenance step still contains a generic failure() fallback")
    maintenance_agent._workflow_invariants(".github/workflows/ai-issue.yml", workflow)


def test_issue_payload_filters_automation_comments_and_preserves_task_order() -> None:
    from agent.issue_payload import compose_task, filter_user_comments, task_fingerprint

    issue = {
        "title": "Protect last deck",
        "body": "The app must retain at least one deck.",
        "comments": [
            {"author": {"login": "alice"}, "body": "Keep the current confirmation."},
            {"author": {"login": "marekanto"}, "body": "Protected-change approval recorded by AltCards Orchestrator.\n\naudit"},
            {"author": {"login": "github-actions[bot]"}, "body": "workflow status"},
            {"author": {"login": "marekanto"}, "body": "✅ **Gotowe**\nautomatic summary"},
            {"author": {"login": "bob"}, "body": "Also preserve translations."},
        ],
    }
    expected = (
        "Protect last deck\n\nThe app must retain at least one deck.\n\n"
        "Keep the current confirmation.\n\n---\n\nAlso preserve translations."
    )
    _assert(compose_task(issue) == expected, "canonical TASK composition or comment filtering changed")
    _assert(len(filter_user_comments(issue["comments"])) == 2,
            "only actual user follow-up comments should remain")
    _assert(task_fingerprint(issue) == task_fingerprint(issue),
            "identical Issue payload must have a stable fingerprint")


def test_approval_fingerprint_binds_exact_task_and_scope() -> None:
    from agent.issue_payload import task_fingerprint
    from agent.approval import (
        approval_fingerprint, build_approval_comment, parse_approval_comment,
        scope_fingerprint,
    )

    issue = {"title": "Protect Sync", "body": "Keep offline sync safe.", "comments": []}
    task_sha = task_fingerprint(issue)
    scope = "Modify Sync.shareDeck error handling without changing its public contract."
    comment = build_approval_comment(task_sha, scope, "yes, approve this exact scope")
    record = parse_approval_comment(comment)
    _assert(record is not None, "fresh approval audit comment did not parse")
    _assert(record["task_sha256"] == task_sha, "approval does not bind to current TASK")
    _assert(record["scope_sha256"] == scope_fingerprint(scope), "approval does not bind to exact scope")
    _assert(record["approval_sha256"] == approval_fingerprint(task_sha, scope_fingerprint(scope)),
            "combined approval fingerprint is incorrect")
    altered = comment.replace("Modify Sync.shareDeck", "Modify Sync.unshareDeck")
    _assert(parse_approval_comment(altered) is None,
            "editing the visible approved scope must invalidate its fingerprint")


def test_approval_verifier_fails_closed() -> None:
    from agent.issue_payload import task_fingerprint
    from agent.approval import (
        APPROVAL_PREFIX, REVOCATION_PREFIX, build_approval_comment, evaluate_approval,
    )

    issue = {
        "title": "Protect Sync",
        "body": "Keep offline sync safe.",
        "labels": [{"name": "ai-sensitive-approved"}],
        "comments": [],
    }
    task_sha = task_fingerprint(issue)
    scope = "Modify Sync.shareDeck error handling without changing its public contract."
    audit = build_approval_comment(task_sha, scope, "yes, approve this exact scope")

    missing = evaluate_approval(issue, "marekanto")
    _assert(not missing["valid"] and missing["status"] == "missing_owner_approval",
            "approval label without owner audit must fail closed")

    issue["comments"] = [{
        "author": {"login": "marekanto"}, "body": audit,
        "createdAt": "2026-11-28T10:00:00Z",
    }]
    valid = evaluate_approval(issue, "marekanto", task_sha)
    _assert(valid["valid"] and valid["allow_sensitive"] and valid["status"] == "verified",
            f"matching owner approval should pass: {valid}")

    stale = dict(issue)
    stale["body"] = issue["body"] + " Added a new requirement."
    invalidated = evaluate_approval(stale, "marekanto")
    _assert(not invalidated["valid"] and invalidated["status"] == "task_fingerprint_mismatch",
            "a changed Issue must invalidate the previous approval")

    changed_snapshot = evaluate_approval(issue, "marekanto", "0" * 64)
    _assert(not changed_snapshot["valid"] and changed_snapshot["status"] == "task_changed",
            "the workflow must reject task drift after the TASK snapshot")

    removed = dict(issue)
    removed["labels"] = []
    removed_result = evaluate_approval(
        removed, "marekanto", task_sha, require_approval=True,
        expected_approval_sha=valid["approval_sha256"],
    )
    _assert(not removed_result["valid"] and removed_result["status"] == "approval_removed",
            "a previously verified approval must not disappear during a run")

    changed_scope_audit = build_approval_comment(
        task_sha, "Modify Sync.unshareDeck instead of Sync.shareDeck.", "yes, approve this exact scope"
    )
    changed_scope = dict(issue)
    changed_scope["comments"] = issue["comments"] + [{
        "author": {"login": "marekanto"}, "body": changed_scope_audit,
        "createdAt": "2026-11-28T10:00:30Z",
    }]
    changed_scope_result = evaluate_approval(
        changed_scope, "marekanto", task_sha, require_approval=True,
        expected_approval_sha=valid["approval_sha256"],
    )
    _assert(not changed_scope_result["valid"] and changed_scope_result["status"] == "approval_changed",
            "a new scope approval must not replace the approval used by an in-flight run")

    revoked = dict(issue)
    revoked["comments"] = issue["comments"] + [{
        "author": {"login": "marekanto"}, "body": REVOCATION_PREFIX + "\n\nReason: Scope withdrawn.",
        "createdAt": "2026-11-28T10:01:00Z",
    }]
    revoked_result = evaluate_approval(revoked, "marekanto")
    _assert(not revoked_result["valid"] and revoked_result["status"] == "revoked",
            "latest owner revocation must override a still-present label")

    forged = dict(issue)
    forged["comments"] = issue["comments"] + [{
        "author": {"login": "another-user"}, "body": REVOCATION_PREFIX,
        "createdAt": "2026-11-28T10:02:00Z",
    }]
    forged_result = evaluate_approval(forged, "marekanto")
    _assert(forged_result["valid"] and forged_result["allow_sensitive"],
            "a non-owner comment must not revoke the owner's approval")


def test_clarifier_uses_canonical_automation_comment_filter() -> None:
    import json
    from unittest.mock import patch
    from agent import clarifier

    issue_payload = {
        "title": "A task",
        "body": "Expected behavior.",
        "author": {"login": "alice"},
        "comments": [
            {"author": {"login": "alice"}, "body": "Please preserve translations."},
            {"author": {"login": "marekanto"}, "body": "Protected-change approval recorded by AltCards Orchestrator.\n\naudit"},
            {"author": {"login": "github-actions[bot]"}, "body": "bot status"},
        ],
    }
    with patch.object(clarifier, "gh", return_value=json.dumps(issue_payload)):
        fetched = clarifier.fetch_issue("123")
    _assert(fetched["comments"] == ["Please preserve translations."],
            f"Clarifier did not use canonical comment filtering: {fetched['comments']}")


def test_workflow_verifies_approval_before_agent_and_before_merge() -> None:
    from agent import maintenance_agent

    workflow = (ROOT / ".github/workflows/ai-issue.yml").read_text(encoding="utf-8")
    compose = workflow.index("- name: Compose TASK from issue")
    approval = workflow.index("- name: Verify sensitive approval fingerprint")
    run_agent = workflow.index("- name: Run agent")
    final_verify = workflow.index("- name: Verify task and approval unchanged before PR")
    merge = workflow.index("- name: Commit + PR + auto-merge")
    _assert(compose < approval < run_agent,
            "approval must be verified after canonical TASK composition and before Code Agent")
    _assert(final_verify < merge,
            "task and approval must be rechecked immediately before PR creation")
    _assert("steps.approval.outputs.allow_sensitive" in workflow,
            "protected-change permission must come from verified approval output")
    _assert("agent/issue_payload.py" in workflow and "agent/approval.py" in workflow,
            "workflow must use the canonical payload builder and fingerprint verifier")
    _assert("--expected-task-sha" in workflow,
            "workflow must compare the exact captured TASK fingerprint")
    _assert("--expected-approval-sha" in workflow and "--require-approval" in workflow,
            "retries and pre-PR checks must preserve the exact approval used at agent start")
    maintenance_agent._workflow_invariants(".github/workflows/ai-issue.yml", workflow)

def main() -> int:
    tests = [
        test_brace_matcher_handles_templates_and_nested,
        test_function_context_preserves_declaration_modifiers,
        test_sensitive_guard_requires_explicit_approval,
        test_orchestrator_emits_approval_required_classification,
        test_issue_queue_preserves_pending_items_when_blocked,
        test_validation_failure_refines_next_instruction,
        test_generic_xp_task_is_complete,
        test_ranking_bonus_task,
        test_study_home_separates_due_reviews_and_new_cards,
        test_typed_recall_study_task_uses_narrow_study_context,
        test_polish_scope_heading_excludes_restrictions_from_context_classification,
        test_issue63_translation_literals_do_not_activate_card_context,
        test_login_task,
        test_issue79_suggest_direction_and_empty_input,
        test_issue79_targeted_suggest_and_translation_context,
        test_issue70_dialog_scroll_css,
        test_card_management_context_has_full_dependencies,
        test_agent_prompts_receive_complete_task,
        test_context_builder_targeted_expansion,
        test_context_builder_targeted_css_expansion,
        test_issue70_context_recovery_finds_grouped_and_compound_rules,
        test_issue69_context_recovery_finds_vadd_and_main_css,
        test_issue69_add_form_responsive_markup_and_css,
        test_need_context_symbol_extraction,
        test_need_context_does_not_promote_task_identifiers_to_dependencies,
        test_orchestrator_reprompts_when_requested_context_is_already_present,
        test_orchestrator_recovers_need_context,
        test_deepseek_retries_transient_http_errors,
        test_maintenance_allowlist_and_workflow_guards,
        test_truncation_is_not_infrastructure_failure,
        test_code_agent_truncation_retries_once,
        test_truncation_retry_is_opt_in_only,
        test_incomplete_response_never_modifies_file,
        test_infrastructure_error_still_eligible_for_maintenance,
        test_ordinary_qa_failure_is_not_eligible_for_maintenance,
        test_issue_workflow_excludes_automation_comments,
        test_pr_merge_requires_named_quality_gate_without_bypass,
        test_maintenance_gate_requires_explicit_output,
        test_issue_payload_filters_automation_comments_and_preserves_task_order,
        test_approval_fingerprint_binds_exact_task_and_scope,
        test_approval_verifier_fails_closed,
        test_clarifier_uses_canonical_automation_comment_filter,
        test_workflow_verifies_approval_before_agent_and_before_merge,
    ]
    failed = 0
    for t in tests:
        try:
            t()
            print(f"PASS  {t.__name__}")
        except AssertionError as e:
            print(f"FAIL  {t.__name__}: {e}")
            failed += 1
    print(f"\n{len(tests) - failed}/{len(tests)} passed")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
