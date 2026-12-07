# FORM 19 — План переработки Фазы 1 для агента-имплементатора (Sol 6.2, High Effort): Отказ от 2.5D-сукна и полировка нативного DocumentViewer

**Дата:** 2026-12-06  
**Статус:** **Заменяет Фазу 1** в [FORM19_SOL62_IMPLEMENTATION_PLAN_2026-12-06.md](FORM19_SOL62_IMPLEMENTATION_PLAN_2026-12-06.md). Фазы 2 и 3 остаются без изменений и **строго запрещены к началу** до отдельного «ОК» владельца на **Owner Checkpoint 1**.  
**Автор:** Planning / Director Architect  
**Исполнитель:** Sol 6.2 (`High Effort`)

---

## §1. Решение владельца и жёсткие рамки

Владелец посмотрел скриншоты после первой попытки Фазы 1 и **категорически отклонил 2.5D-слой зелёного сукна (`TactileDeskLayer`)**:
- Он закрывал 64% атмосферного 3D-стола, лампы и приборов.
- Кнопки `SeatedStationController` (`layer = 6`) ложились **поверх** `TactileDeskLayer` (`layer = 5`), перекрывая текст `WATCHER`, `REGISTER TAPE` и `44-B · TO SPIKE`.
- Бланк `Form 19` сплющивался по вертикали, а кнопки со светлым текстом на светлом фоне бумаги были нечитаемыми.
- Перехват открытий сломал нативные тесты `DocumentViewer`.

**Требование владельца:** вернуться к нативному `DocumentViewer`, который уже нравился, полностью вычистить `TactileDeskLayer`, сохранить удачные 3D-правки стола и ритма смен, и сделать интерфейс немного удобнее и понятнее.

### Что категорически ЗАПРЕЩЕНО
- Возвращать в любом виде 2.5D-сукно, плавающий карточный стол или шейдер `working_baize.gdshader`.
- Добавлять в `TactileDeskLayer` / `DeskSheetWidget` какие-либо обёртки или альтернативы поверх 3D-стола.
- Делать `git reset`, `git checkout --`, `git stash`, `git clean`, `git add -A` или любые коммиты.
- Трогать 13 защищённых GLB и 34 клипа `town_npc_library.res`.
- Запускать `graphify`.
- Нарушать лимит `<= 1000` строк в любом скрипте `scripts/` или оставлять ошибки `gdlint`.
- Начинать Фазу 2 или Фазу 3 до явного «ОК» владельца после нового **Owner Checkpoint 1**.

### Что СОХРАНИТЬ без отката (уже работает хорошо)
1. **Чистый 3D-стол без гигантских баннеров:** `WatchTutorialCoach` и `DivisionAlert` удалены; `KeyRhythmIndicator` (`scripts/office/key_rhythm_indicator.gd`) показывает только компактную плашку ритма ключа внизу справа во время нажатия + 1.2 с чека.
2. **Физический штраф `Form 44-B` на штыре `BillSpike`:** `DispatcherCitationNotice` на `(-2.075, 0.764, -1.784)` — 4-составной розовый бланк с реальным отверстием `SpikeHole`, стопка `+1.8 mm` на штраф с веерным поворотом, без перекрытия `PreviousSheet`.
3. **Чистая доска перегона `TrackBlockBoard`:** перенесена на `(-1.925, 0.750, -1.97)`, `rotation.y = 0.16`, без дубликата `_citation_slip`; колышки остаются честной памяткой оператора и никогда не мутируют `WorldState`.
4. **Настольный штемпель `DeskFilingStamp`:** стоит на `(-1.20, 0.752, -1.96)` в виде `DESK`, подшивает копию и правку через ту же авторитетную `CopyCommitDesk.commit_option(...)` (при этом `[D]` тоже остаётся полностью рабочим).
5. **`TrainSheetLog` в Ночи 2+:** физический бланк на `(-1.94, 0.752, -1.62)`, записывает реальные сводки `WORK 14 WEST` / `14 IN`.
6. **Темп Ночи 1 и Ночи 2:** 3-слотовая Ночь 1 (`data/scenarios/a2_night_one.tres`: `baseline_train_17`, `attention_hold_freight`, `core_hook_water_watcher`, паузы `[6, 18, 22]`, `require_manual_ack = false`) и 5-слотовая Ночь 2 (`data/scenarios/a2_night_two.tres` с `WORK 14` и `I`/`K`).
7. **Нативный `DocumentViewer`:** единственный просмотрщик всех документов (`Form 19`, `PreviousSheet`, `TapeRegister`, `Form 44-B`, `TimetableCard`, `TrainSheetLog`).

### Архитектурные инварианты (проверять при каждом изменении)
- 4 слоя сигнала (`true_message` / `elias_perception` / `written_transcript` / `PLAYER`) не смешиваются.
- `TapeRegisterController` хранит только `MARK`/`GAP`, никогда текст сценария.
- `WriterRig.advance_presentation(delta)` пишет максимум 1 глиф за тик презентации, чернила ложатся только на `glyph_contact`.
- Audio Fairness (никаких звуков поверх критического Морзе).
- `WorldState` и `KnowledgeState` разделены.
- `InteractionController.cursor_mode == true` только при `player.seated_station_mode == true`.
- Полный паритет **RU + EN** через `GameLocale.pick(ru, en)`.
- Холодный железнодорожный стиль 1890 года: без учительского тона, без квестовых стрелок, без спойлеров аномалии (`WATER` / `WATCHER`).

---

## §2. Точное стартовое состояние рабочего дерева (УЖЕ применено — проверить, НЕ откатывать!)

Перед передачей плана в рабочем дереве уже выполнены базовые чистки и 3 точечных багфикса. **Не откатывай их** — сначала проверь и убедись, что они проходят:

1. **Полностью удалены файлы 2.5D-сукна:**
   - Каталог `scripts/ui/tactile_desk/` целиком (`tactile_desk_layer.gd`, `desk_sheet_widget.gd`, `form19_sheet_widget.gd`, `tape_strip_widget.gd`, `desk_stamp_rail.gd`, `working_baize.gdshader` и их `.uid`).
   - `tests/ui/tactile_desk_workspace_test.gd` (+ `.uid`).
2. **Удалены ссылки на `TactileDeskLayer` / `_open_desk_sheet` в продакшен-скриптах и сцене:**
   - `scenes/office/m1_office.tscn` (удалены `ext_resource "tactile_desk"` и узел `TactileDeskLayer`).
   - `scripts/office/m1_office_controller.gd` (удалены вызовы `_open_desk_sheet(...)` в `_on_transcript_inspected`, `_on_previous_transcript_inspected`, `_on_tape_inspected`, удалён сам `_open_desk_sheet`, добавлен лаконичный хинт подшивки штемпелем на `AWAITING_COMMIT`).
   - `scripts/office/dispatcher_citation_notice.gd` (`_read()` открывает нативный `DocumentViewer`).
   - `scripts/office/timetable_card.gd` (`_on_interacted()` открывает нативный `DocumentViewer`).
   - `scripts/office/train_sheet_log.gd` (`DeskSheetWidget.BOLD` заменён на прямой `const BOLD := preload("res://assets/fonts/oldstandard/OldStandardTT-Bold.ttf")`, `_read()` открывает нативный `DocumentViewer`).
   - `scripts/ui/game_locale.gd` (убран `"TactileDeskLayer"` из `refresh_office_locale`).
   - `scripts/ui/pause_menu.gd` (убрана проверка `baize := office.get_node_or_null("TactileDeskLayer")`).
3. **`TinCup` в `scenes/office/m1_office.tscn`:**
   - Перемещён с `Vector3(-2.19, 0.75, -1.93)` на `Vector3(-2.15, 0.75, -1.95)` (устраняет выступ за край стола `x = -2.25`, ломавший `loose_prop_placement_test.gd`).
4. **Восстановлен контракт `TelegraphSessionController.can_submit_route()` (`scripts/telegraph/session/telegraph_session_controller.gd`):**
   - Возвращён к строгому `_state == State.AWAITING_ROUTE` вместо `[State.VERIFYING, State.AWAITING_ROUTE]`. Восстанавливает контракт `telegraph_session_controller_test.gd` («непрочитанный приказ всё ещё отклоняет маршрутизацию») и гарантирует, что игрок сначала открывает `Form 19` и видит карточку Приказа 44.
5. **Исправлено зависание `WireDispatchRules` при просрочке маршрута (`scripts/office/wire_dispatch_rules.gd`):**
   - В `hold_completed_slot()` и `advance()` проверка `_session.scheduler.is_playing()` заменена на `var service_playing := _caption_schedule != null and _session.scheduler.is_playing()`. Это не даёт старому напоминанию `CR CR` на проводе подвешивать `_completion_waiting = true` после просрочки маршрута (падение в `night_recovery_test.gd`).

### Шаг 0 — Базовая проверка текущего состояния
Перед правками выполни в PowerShell 5.1:
```powershell
Select-String -Path scripts\**\*.gd, scenes\**\*.tscn -Pattern "TactileDeskLayer|DeskSheetWidget|working_baize|desk_stamp_rail|form19_sheet_widget|tape_strip_widget" -ErrorAction SilentlyContinue
$G = "godot"
& $G --headless --path . --import; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $G --headless --audio-driver Dummy --path . --quit-after 120 res://scenes/office/m1_office.tscn; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $G --headless --audio-driver Dummy --path . --script tests/office/loose_prop_placement_test.gd; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $G --headless --audio-driver Dummy --path . --script tests/telegraph/telegraph_session_controller_test.gd; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $G --headless --audio-driver Dummy --path . --script tests/integration/night_recovery_test.gd; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $G --headless --audio-driver Dummy --path . --script tests/office/misroute_wire_test.gd; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $G --headless --audio-driver Dummy --path . --script tests/office/filed_reply_wire_test.gd; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $G --headless --audio-driver Dummy --path . --script tests/office/stage_a1_room_tension_test.gd; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $G --headless --audio-driver Dummy --path . --script tests/integration/player_feedback_test.gd; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
```
*Примечание:* Если `loose_prop_placement_test.gd` пожалуется на рельеф или AABB `TinCup` в `(-2.15, 0.75, -1.95)`, подстрой координаты в безопасном коридоре `x ∈ [-2.16 .. -2.13], z ∈ [-1.96 .. -1.93]` и повтори тест.

---

## §3. Шаг 1 — Деликатное улучшение нативного `DocumentViewer` и `DeskCompanionCard`

Сохраняем родной пергамент и тёмно-ореховый/латунный стиль `DocumentViewer`, делая чтение и работу с `Form 19` понятнее в два точных шага:

### 1.1 Мягкое затемнение `Backdrop` (`0.72 → 0.56`)
- **`scenes/ui/document_viewer.tscn`** (строка 34): заменить `color = Color(0.03, 0.025, 0.02, 0.72)` на `color = Color(0.03, 0.025, 0.02, 0.56)`.
- **`scripts/ui/document_viewer.gd`** (`_animate_in`, строка ~667): заменить `tween.tween_property(backdrop, "color:a", 0.72, open_duration)` на `tween.tween_property(backdrop, "color:a", 0.56, open_duration)`.
- **Зачем:** тёплый кабинет с керосиновой лампой и ночным окном слегка дышит за листом бумаги, текст при этом остаётся контрастным, а `DocumentViewer` (`layer = 10`) полностью перекрывает кнопки `SeatedStationController` (`layer = 6`) без каких-либо наложений.

### 1.2 Тёмно-ореховая панель действий `FormActionBar` на бланке `Form 19`
**Файлы:** `scripts/ui/desk_companion_card.gd`, `scripts/ui/document_viewer.gd`, при необходимости укорочение хинта в `scripts/office/m1_office_controller.gd`.

1. **Визуальный стиль (НИКАКОГО светлого текста на светлой бумаге!):**
   - В `DeskCompanionCard` добавить метод `_ensure_form_actions()`, создающий на `_viewer` контейнер `HBoxContainer` с именем `"FormActionBar"` (`visible = false`, `add_theme_constant_override("separation", 12)`).
   - Вынести создание стиля тёмно-ореховой кнопки в общий helper (напр. `static func _walnut_button(...)`), чтобы `MorseCardToggleButton` и обе новые кнопки использовали **один и тот же стиль** без дублирования кода:
     - `PAPER_FONT` (`OldStandardTT-Regular.ttf`), `font_size = 15`.
     - `font_color = Color(0.95, 0.89, 0.74, 0.98)`, `font_hover_color = Color(1.0, 0.96, 0.84, 1.0)`.
     - `StyleBoxFlat` normal: `bg_color = Color(0.08, 0.06, 0.04, 0.94)`, `border_color = Color(0.84, 0.69, 0.42, 0.86)`, `border_width = 1`, `content_margin_left/right = 14`, `content_margin_top/bottom = 5`.
     - hover / pressed: `bg_color = Color(0.15, 0.11, 0.07, 0.96)`, `border_color = Color(0.96, 0.82, 0.50, 0.98)`.
     - `focus_mode = Control.FOCUS_NONE`, `mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND`.
2. **Две кнопки в `FormActionBar` (видны ТОЛЬКО при `doc_id == "transcript_paper"`):**
   - **`FormTapeButton`**: текст `GameLocale.pick("[T] Лента регистра", "[T] Register Tape")`.
     - Условие показа: `doc_id == DocumentViewer.HAND_DOC_ID`, `not copy_incomplete`, и на `TapeRegisterController` есть протянутые знаки (`register != null and not register.get_fed_record().is_empty()`).
     - Действие (`trigger_form_tape()`): вызвать `office._on_tape_inspected(register.get_tape_text_for_viewer())` — мгновенный переход в нативный просмотрщик ленты `tape_register` (только `MARK/GAP` + линейка `[Space]`). Никакого автоматического декода, никакой утечки `true_message`.
   - **`FormPenButton`**: текст `GameLocale.pick("[P] Взять перо для правки", "[P] Pick Up Pen to Amend")`.
     - Условие показа: `doc_id == DocumentViewer.HAND_DOC_ID`, `not copy_incomplete`, у `office` есть `DeskAmendment` и `pen.can_amend() == true` (сидит за столом, `AWAITING_COMMIT`, бланк допускает правку, света лампы достаточно).
     - Действие (`trigger_form_pen()`): вызвать `_viewer.close_document()`, затем `pen.begin()`, чтобы 3D-рука Элиаса положила перо на реальный 3D-бланк. **Никаких спойлеров** на кнопке (`WATER`/`WATCHER`/«расхождение» запрещены).
   - Показывать `_form_action_bar` только если хотя бы одна из двух кнопок `visible == true`.
3. **Строгая математика вёрстки (чтобы не сломать `night1_papers_please_clarity_test.gd` и не обрезаться на `960×540` и `1920×1080` при `text_scale` `1.2` и `1.5`):**
   - `CopyReadingFooterBacking` сидит в самом низу на `y = area.y - 52` (высота `40`).
   - Когда `FormActionBar` видим:
     - Разместить `_form_action_bar` ровно по размеру содержимого (`_form_action_bar.size = _form_action_bar.get_combined_minimum_size()`), строго по центру по X (`(area.x - bar_size.x) * 0.5`), и на высоте `y = area.y - 52.0 - 8.0 - bar_size.y` (при высоте кнопки ~30–32 px это `y ≈ area.y - 90..92`, зазор до футера `>= 8 px`).
     - В `DocumentViewer._present_copy()` и `DeskCompanionCard.present_copy_companion()` определять доступный низ до действий:
       - `var bottom_y := _form_action_bar.position.y - 8.0` когда `FormActionBar` видим, иначе `area.y - 60.0`.
       - Использовать `top_y := 16.0` (когда `FormActionBar` видим) и `max_h := maxf(220.0, bottom_y - top_y)`, чтобы `TranscriptSheet` (включая `Ink` и `AmendmentInk`) и `CopyCompanionPanel` целиком помещались строго **выше** `FormActionBar` с зазором не менее `4–8 px`!
       - Если `CopyCompanionPanel` скрыт (например, слот 2 `MJ WATCHER`), в `_present_copy()` гарантировать, что `copy.position.x = (area.x - copy.size.x) * 0.5`, а `copy.size` масштабируется под `max_h` с сохранением пропорции `ratio = 0.23 / 0.3` (`base_height = minf(bottom_y - 24.0, 620.0)` при видимом баре).
     - Проверить все инварианты:
       - Слот 0 (`BC TRAIN 17`): `TranscriptSheet` слева, `CopyCompanionPanel` справа — не пересекаются, оба выше `FormActionBar`, `FormActionBar` выше `CopyReadingFooterBacking`.
       - Слот 2 (`MJ WATCHER`): `CopyCompanionPanel` скрыт, `TranscriptSheet` строго отцентрирован по X (`is_equal_approx(a.get_center().x, area.get_center().x)`), `Ink` полностью внутри `TranscriptSheet` и выше `FormActionBar` и футера.
       - Экран `tape_register`: **НИЧЕГО не менять и не добавлять туда кнопок** — `night1_papers_please_clarity_test.gd:163-223` проверяет точное центрирование панели ленты и линейки.
       - `CopyCompanionPanel` **оставлять под `SeatedHudCopy.teaches_booked_traffic(office)`**, чтобы Ночь 1 слот 2 (`MJ WATCHER`) не получал спойлеров и Ночь 2 оставалась без подсказок (`night2_systemic_horror_test.gd:43`).
4. **Интеграция ввода, тинта и анимаций:**
   - Добавить `_form_action_bar` (и при открытии его кнопки) в `DeskCompanionCard.point_inside_companions(pos)` — **критично**, иначе левый клик по кнопке закроет `DocumentViewer` как «клик вне листа» в `DocumentViewer._unhandled_input`!
   - Добавить `_form_action_bar` в `DeskCompanionCard.apply_tint(tint)`, `hide_all()` и в `DocumentViewer._fade_companions(...)`.
   - В `DocumentViewer._input(event)` при `_is_open and _current_doc_id == HAND_DOC_ID`:
     - При нажатии non-echo `KEY_T` (или `physical_keycode == KEY_T`), если `trigger_form_tape()` вернул `true`, вызвать `get_viewport().set_input_as_handled()` и `return`.
     - При нажатии non-echo `KEY_P` (или `physical_keycode == KEY_P`), если `trigger_form_pen()` вернул `true`, вызвать `get_viewport().set_input_as_handled()` и `return`.
   - На `DocumentViewer` добавить публичные обёртки `get_form_action_bar() -> HBoxContainer`, `trigger_form_tape() -> bool`, `trigger_form_pen() -> bool` для чистоты API и тестов.
   - Следить за числом строк: `document_viewer.gd` сейчас ~819 строк, `desk_companion_card.gd` ~379 строк (запас большой, всё равно держи методы короткими и чистыми).
5. **Проверка футера в `m1_office_controller.gd` (`_on_transcript_inspected`):**
   - Проверь, чтобы при `960 px` ширины строка `CopyReadingFooter` в RU и EN не обрезалась и не наезжала на края экрана (сейчас в `_on_transcript_inspected` для `VERIFYING` без роутинга стоит `Check the tape beside the key` — оставь кратко или замени на `GameLocale.pick("  ·  Сверьте с лентой [T]", "  ·  Check tape [T]")` только в `VERIFYING`, а в `AWAITING_COMMIT` — `Подшейте копию штемпелем` / `Stamp and file copy at the desk`, не превышая `1000` строк!).

---

## §4. Шаг 2 — Обновление тестов и новый фокусный тест

### 2.1 `tests/office/desk_amendment_test.gd` (строки 78–87)
Вернуть проверку чтения правки на нативный `office.document_viewer`:
- После `office._on_transcript_inspected(paper.get_display_text())`:
  - `office.document_viewer.is_open()` и `office.document_viewer.get_current_doc_id() == "transcript_paper"`.
  - `(office.document_viewer.get_node("TranscriptSheet/AmendmentInk") as Label).text.strip_edges() == "WATER"`.
  - `not session._commit_resolved`.
- Закрыть `office.document_viewer.close_document()`, дождаться/проверить переоткрытие `office._on_transcript_inspected(paper.get_display_text())`: правка `"WATER"` и `amendment.get_strike_count() > 0` сохраняются, затем `office.document_viewer.close_document()`.

### 2.2 `tests/office/stage_e1_shift_tutorial_and_citation_test.gd`
- Строки 59 и 130: перед `_session.submit_routing_decision("CLEAR EAST")` вызвать `_session.mark_transcript_verified()` (так как `can_submit_route()` снова требует прочтения бланка), и обновить текст ассерта на строке 60 на `"Train 14 routes after inspection"`.
- Строки 109–126: заменить проверки `TactileDeskLayer` на нативный `DocumentViewer`:
  - `target.interact()` открывает `_office.document_viewer` с `get_current_doc_id() == DispatcherCitationNotice.DOC_ID`.
  - Проверить прозрачность подложки `(_office.document_viewer.get_node("Backdrop") as ColorRect).color.a <= 0.60`.
  - Для `language in ["en", "ru"]`: выставить язык, ` _office.refresh_locale()`, переоткрыть штраф (`target.interact()`), подождать `await process_frame`, проверить, что `_office.document_viewer.body_label.text` содержит `"WORK 14 WEST"`, `"— · — (K)"`, `"−50¢"`, а полоса прокрутки `body_label.get_v_scroll_bar()` позволяет пролистать до конца и сохраняет `bar.value` через 2 кадра. Затем закрыть `_office.document_viewer.close_document()`.

### 2.3 `tests/office/night1_papers_please_clarity_test.gd`
- Строка 89: заменить `three.slot_index == 4` на `three.slot_index == 2` (под фактическое значение в `scenes/office/m1_office.tscn:1084` для 3-слотовой Ночи 1).
- Строки 127 и 155: заменить `office.shift_director._slot_index = 4` на `office.shift_director._slot_index = 2` (слот аномалии в 3-слотовой Ночи 1).
- *(Строку 118 `SeatedHudCopy.step_rail(4, PHASE.CALLING, 5)` не трогать — это чистый unit-тест 5-слотового рельса.)*

### 2.4 Новый фокусный тест `tests/ui/document_viewer_form19_actions_test.gd`
Создать `extends SceneTree` тест, который:
1. Поднимает `m1_office.tscn` в `OfficeFrame`, прогоняет на `960×540` и `1920×1080`, при `text_scale` `1.2` и `1.5`, в `"ru"` и `"en"`.
2. **Слот 0 (`BC TRAIN 17 ON TIME EAST`, `VERIFYING`):** при протянутой ленте открытие `Form 19` показывает `CopyCompanionPanel` справа от `TranscriptSheet`, показывает `FormTapeButton`, скрывает `FormPenButton`; прямоугольники `TranscriptSheet`, `CopyCompanionPanel`, `FormActionBar` и `CopyReadingFooterBacking` не пересекаются и не выходят за `view_rect`.
3. **Слот 2 (`MJ WATCHER`, `AWAITING_COMMIT`, оператор сидит, лампа `1.0`, лента с `MJ WATER`):** `CopyCompanionPanel` скрыт, `TranscriptSheet` отцентрирован по X (`absf(a.get_center().x - area.get_center().x) <= 2.0`), видны обе кнопки `[T]` и `[P]`, ноль пересечений, на кнопках и в `Ink` нет спойлера `"WATER"` / `"ВОДА"`.
4. **Переключение на ленту `[T]`:** клик (или `KEY_T`) открывает `document_viewer.get_current_doc_id() == "tape_register"`, где 7 нажатий `KEY_SPACE` доводят линейку до `2 / 5` без изменения логики `TapeRegisterController`.
5. **Переход к перу `[P]`:** повторное открытие `Form 19` и нажатие `KEY_P` (а также клик по `FormPenButton`) закрывает `DocumentViewer` и запускает `DeskAmendment.writing == true`.

После создания файла выполнить `--import`, чтобы сгенерировать `.uid`!

---

## §5. Шаг 3 — Обновление capture-скриптов под нативный `DocumentViewer`

### 3.1 `tools/production_evidence_capture.gd` (строки 144–153)
- Заменить `var baize := office.get_node("TactileDeskLayer") as TactileDeskLayer` на проверки `office.document_viewer`:
  - Клик по `paper.get_interactable()` открывает `office.document_viewer.is_open()` (`get_current_doc_id() == "transcript_paper"`).
  - `_press_action("ui_cancel")` закрывает `office.document_viewer` (`await _wait_until(func() -> bool: return not office.document_viewer.is_open() and not office.document_viewer.is_putting_down(), 120)`).
- Оставить подшивку на `DESK` через `DeskFilingStamp` (`stamp.target`).

### 3.2 `tools/first_night_playthrough.gd` (строки 202–290)
- Убрать все упоминания `TactileDeskLayer`:
  - На проверке `Form 19`: `check(office.document_viewer.is_open() and office.document_viewer.get_current_doc_id() == "transcript_paper", "Transcript opens the native DocumentViewer")`, дождаться `await _wait_doc_settled()`, снять `04_transcript_%d`, затем `_raw_key(KEY_ESCAPE)` и дождаться закрытия `DocumentViewer`.
  - На проверке ленты регистра: клик по `register.get_interactable()` открывает `office.document_viewer.get_current_doc_id() == "tape_register"`, 7 нажатий `KEY_SPACE` → `get_tape_morse_revealed_count() == 7` и `RulerResult.text.contains("2 / 5")`, снять `02_tape_cadence` (если `checkpoint`), затем `_raw_key(KEY_ESCAPE)` закрывает ленту.
  - На ветке правки (`branch != "watcher" and branch != "lapsed"`): открыть `Form 19` кликом по `transcript_paper.get_interactable()`, нажать `KEY_P` (реальная сквозная проверка новой кнопки `[P]`!), проверить `pen.writing and not office.copy_commit_desk.has_committed()`, напечатать `WATER`/`WAITER`, нажать `KEY_ENTER`, дождаться `not pen.writing`, снять `06_amendment_typed`.
  - На подшивке: закрыть `DocumentViewer`, если открыт, и кликнуть `DeskFilingStamp/StampInteractable` на `DESK` (`StampInteractable` сам выбирает `file_as_copied` при пустой правке или `file_amended` при вписанном слове). Проверить `get_selected_action_id() == expected_action`.
- **Важно про зависание слота 1 из прошлого лога (`playthrough_last.log`):** там окно потеряло системный фокус во время длинного ожидания, `PauseMenu._paused_for_focus` поставил игру на паузу, пока `Time.get_ticks_msec()` в `_until_call()` шёл дальше. Запускать все оконные скрипты **строго по одному, не забирая фокус окна**.

### 3.3 `tools/stage_e2_capture.gd`
- Изменить `FOLDER` на `"res://.dream-loop/phase1_desk_rework/after_native"`.
- Убрать `TactileDeskLayer`.
- Добавить `_session.mark_transcript_verified()` перед `_session.submit_routing_decision("HOLD")` (так как `can_submit_route()` снова требует прочтения `Form 19`).
- Снять **5 полноценных 1920×1080 кадров**:
  1. `01_desk_clean_spike_and_blockboard_ru.png` — 3D-стол RU: `Form 44-B` на `BillSpike`, `TrackBlockBoard` в свете лампы, `TinCup` уверенно на столе, `DeskFilingStamp` справа от лампы, предыдущий бланк рядом со штырём, никаких лишних баннеров.
  2. `02_form19_order44_slot0_ru.png` — Слот 0 (`BC TRAIN 17 ON TIME EAST`, `VERIFYING`, лента протянута): нативный `DocumentViewer` показывает `Form 19` + `Order 44` рядом, мягкий фон `0.56`, внизу ореховая кнопка `[T] Лента регистра`.
  3. `03_form19_watcher_actions_ru.png` — Слот 2 (`MJ WATCHER`, `AWAITING_COMMIT`, лента протянута): нативный `DocumentViewer`, бланк строго по центру, внизу обе ореховые кнопки `[T] Лента регистра` и `[P] Взять перо для правки` над футером.
  4. `04_tape_morse_ruler_ru.png` — Вызванная по `[T]` нативная `tape_register` после 7× `Space` с открытой линейкой `2 / 5`.
  5. `05_citation_form44b_en.png` — Розовая `Form 44-B` (`dispatcher_citation`), открытая в нативном `DocumentViewer` на английском языке.

---

## §6. Гейты приёмки и обязательная визуальная проверка (Windows PowerShell 5.1)

Выполнять строго последовательно (в PowerShell 5.1 нет `&&`, использовать `; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }`):

```powershell
# Godot на PATH (`godot`) — либо явный путь к бинарнику Godot 4.7.1:
$GODOT = "godot"

# 1. Lint + проверка лимита <= 1000 строк на scripts/
.venv-tools\Scripts\gdlint.exe scripts/; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Get-ChildItem -Path scripts -Recurse -Filter *.gd | ForEach-Object { $c = (Get-Content $_.FullName).Count; if ($c -gt 1000) { throw "$($_.FullName): $c lines > 1000" } }

# 2. Import + Boot Smoke (строго 0 SCRIPT ERROR / Parse Error)
& $GODOT --headless --path . --import; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $GODOT --headless --audio-driver Dummy --path . --quit-after 120 res://scenes/office/m1_office.tscn; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# 3. Все 19 фокусных сьютов (ВСЕ должны вернуть exit 0)
$suites = @(
  "tests/office/loose_prop_placement_test.gd",
  "tests/office/stage_a1_room_tension_test.gd",
  "tests/office/stage_a2_tactical_shift_test.gd",
  "tests/office/stage_e1_shift_tutorial_and_citation_test.gd",
  "tests/office/desk_amendment_test.gd",
  "tests/office/night1_papers_please_clarity_test.gd",
  "tests/office/night2_systemic_horror_test.gd",
  "tests/office/misroute_wire_test.gd",
  "tests/office/filed_reply_wire_test.gd",
  "tests/office/station_clock_pace_test.gd",
  "tests/office/phase2_hybrid_flow_test.gd",
  "tests/office/shift_director_test.gd",
  "tests/integration/night_recovery_test.gd",
  "tests/integration/player_feedback_test.gd",
  "tests/telegraph/telegraph_session_controller_test.gd",
  "tests/telegraph/copy_commit_desk_test.gd",
  "tests/ui/document_resize_test.gd",
  "tests/ui/tape_layout_test.gd",
  "tests/ui/document_viewer_form19_actions_test.gd"
)
foreach ($s in $suites) {
  Write-Host "=== Running $s ==="
  & $GODOT --headless --audio-driver Dummy --path . --script $s
  if ($LASTEXITCODE -ne 0) { throw "FAILED: $s (exit $LASTEXITCODE)" }
}

# 4. Оконные прогоны (СТРОГО по одному, без --headless, окно в фокусе!)
& $GODOT --path . --script tools/stage_e2_capture.gd; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $GODOT --path . --script tools/production_evidence_capture.gd; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $GODOT --path . --script tools/first_night_playthrough.gd -- --capture; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
```

### Обязательная визуальная приёмка ВСЕХ 5 кадров 1920×1080
Просмотри каждый из 5 PNG в `.dream-loop/phase1_desk_rework/after_native/` глазами (и, если встроенный просмотрщик изображений не отрисует их, обязательно прогони `.venv-tools\Scripts\python.exe tools\vision_check.py --all .dream-loop\phase1_desk_rework\after_native "Check 1890 aesthetic, zero overlapping UI controls, crisp button contrast, centered layouts, no clipped text, and clean 3D desk props."`):
- **`01_desk_clean_spike_and_blockboard_ru.png`**: нет лишних баннеров, `Form 44-B` аккуратно наколот на `BillSpike`, `TrackBlockBoard` в свете лампы, `TinCup` уверенно на столе, `DeskFilingStamp` на месте.
- **`02_form19_order44_slot0_ru.png`**: нативный `Form 19` + `Order 44` рядом, тёплый фон просвечивает с мягкостью `0.56`, ореховая кнопка `[T] Лента регистра` контрастна, ничто не наползает на `CopyReadingFooterBacking` или кнопки `SeatedStationController`.
- **`03_form19_watcher_actions_ru.png`**: нативный `Form 19` (`MJ WATCHER`) отцентрирован, обе ореховые кнопки `[T]` и `[P]` аккуратно над футером, читаемы, ноль спойлеров.
- **`04_tape_morse_ruler_ru.png`**: нативная лента регистра + линейка `2 / 5` без обрезаний.
- **`05_citation_form44b_en.png`**: розовый штраф `Form 44-B` в нативном `DocumentViewer` на английском языке, чистая типографика, без перекрытий.

При **любом** визуальном дефекте — исправить, перепрогнать lint + тесты + `stage_e2_capture.gd` и пересмотреть кадры **до** отчёта владельцу.

### Проверка нетронутости защищённых ассетов
Убедиться по `git status --short -- assets/models/town assets/models/npc`, что ни один защищённый GLB или `town_npc_library.res` не изменился.

### Остановка на Owner Checkpoint 1
После прохождения всех гейтов и визуальной проверки **остановиться**, показать владельцу отчёт на русском языке со ссылками на кадры до/после и точными результатами прогонов. **Фазы 2 и 3 не начинать.**

---

## §7. Условия немедленной остановки (Stop Conditions)

Остановиться и сообщить владельцу (без догадок и обходных костылей), если:
1. `--import` или boot smoke `m1_office.tscn` выдает хотя бы одну `SCRIPT ERROR` / `Parse Error`.
2. Любой из 19 перечисленных фокусных тестов или оконных прогонов падает после 1 целенаправленного исправления.
3. При `text_scale = 1.5` на `960×540` `FormActionBar` + `TranscriptSheet` + `CopyCompanionPanel` + `CopyReadingFooterBacking` не удаётся уложить без обрезки или пересечения.
4. `first_night_playthrough.gd -- --capture` при сохранённом фокусе окна всё равно не дожидается слота 1 — снять точную телеметрию `_phase` / `_slot_index` / `_wire_idle()` и остановиться.
5. Любой скрипт в `scripts/` превышает `1000` строк.
