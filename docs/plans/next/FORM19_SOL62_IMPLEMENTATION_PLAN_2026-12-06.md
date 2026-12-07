# FORM 19 (dead-wire) — План реализации для агента-имплементатора (Sol 6.2 / High Effort)

> **Дата:** 2026-12-06  
> **Основа:** независимый аудит реального кода, сцен `.tscn`, ресурсов `.tres`, шейдеров и тестов (с исправлением ошибок и слепых зон черновика [`NEON_PLANNING_HANDOVER_2026-12-06.md`](./NEON_PLANNING_HANDOVER_2026-12-06.md)).  
> **Охват:** 3 строго изолированные фазы, покрывающие все 5 ключевых узлов игры:
> - **Фаза 1:** фикс штрафа `Form 44-B` на реальном `BillSpike`, пересборка ритма ночной смены и 2.5D «Рабочее сукно» (`TactileDeskLayer`) без чёрной шторы и с живым 3D-окном сверху.
> - **Фаза 2:** постоянная скелетная 3D-кисть правой руки (`OperatorHandDirector` поверх нетронутого контракта `WriterRig`) + телесный боди-хоррор (`GlassArmCramp`, непроизвольный стук `· — ·`, зажим на подлогах).
> - **Фаза 3:** единый модуль планировки `BlackCreekLayout`, декомпозиция `town_architecture_builder.gd` и компактный 4-ярусный генплан Блэк-Крика (`10.4 м` улица, сомкнутые кварталы, ручей на `x = 28.5` без конфликта с веткой `MJ`, тихая жилая терраса, Часовня на сосновом уступе `y = +4.5 м`).

---

## 0. Жёсткий протокол исполнения для Sol 6.2

Перед первой строкой кода прочти `AGENTS.md` и `docs/AGENT_RULES.md`. Следующие ограничения абсолютны:

1. **Защита рабочего дерева и ассетов:**
   - В рабочем дереве лежат незакоммиченные этапы `Stage A1–E2`. **ЗАПРЕЩЕНО** выполнять `git reset`, `git checkout --`, `git stash`, `git clean`, `git add -A`, `git commit -a`. Не коммитить без прямой команды владельца.
   - `13/13` защищённых `.glb` из `.dream-loop/goal_overhaul/sha256-before.csv` и `34/34` клипов в `assets/animations/town_npc_library.res` неприкосновенны.
   - `graphify` **никогда не запускать**.
2. **Строгая пофазность (STOP на Owner Checkpoint):**
   - Выполняй **ТОЛЬКО ОДНУ фазу за проход**. После завершения Фазы 1 (все тесты, `gdlint`, оконные `before/after` `1920×1080` просмотрены глазами) — **ОСТАНОВИСЬ** и сдай отчёт владельцу на русском языке. Не начинай Фазу 2 или 3 без явного «ОК» владельца.
3. **Потолок размера файлов и линтер (`gdlint scripts/` = `0` ошибок, 120 колонок, ≤ 1000 строк/файл):**
   - `scripts/office/m1_office_controller.gd` — **994/1000** (НЕ ДОБАВЛЯТЬ строки; делегировать в новые узлы/хелперы!).
   - `scripts/office/shift_director.gd` — **996/1000** (НЕ ДОБАВЛЯТЬ строки; новые правила выносить в `WireDispatchRules` / новые узлы!).
   - `scripts/town/town_architecture_builder.gd` — **945/1000** (ОБЯЗАТЕЛЬНО декомпозировать в Фазе 3 до `< 550` строк!).
   - `scripts/player/seated_station_controller.gd` — **941/1000** (не раздувать; интеграцию с `TactileDeskLayer` держать тонкой, ≤ 20 строк, либо через helper).
4. **Незыблемые архитектурные инварианты `FORM 19`:**
   - **4 слоя сигнала:** `TRUE SIGNAL → ELIAS PERCEPTION → WRITTEN TRANSCRIPT → PLAYER` никогда не схлопываются.
   - **Честная лента:** `TapeRegisterController` принимает **только** `MARK/GAP` из `MorseRuntimeScheduler.timing_event_started` (и ручные длительности ключа). Никогда не передавать в него текстовые строки сценария! Декодирование в линейке Морзе идёт строго через `AmericanMorseDecoder.decode_fed_snapshot(...)`.
   - **Контракт пера:** `WriterRig.advance_presentation(delta) -> float` тратит `delta` один раз (вход → движение → возврат остатка), пишет ≤ 1 глифа за тик; чернила ложатся строго по сигналу `glyph_contact`.
   - **Audio Fairness:** критический Морзе (`1.2–4.0 kHz`) всегда читаем; никаких стингеров, стуков пальцев, скрипов или звуков штампа поверх активного `scheduler.is_playing()`.
   - **`WorldState ≠ KnowledgeState`:** Слушатель никогда не трогает физические предметы; штифты на столе Элиаса никогда не изменяют объективное состояние путей в `WorldState`.
   - **Стоячий инвариант курсора:** `InteractionController.cursor_mode` может быть `true` **только** при `player.seated_station_mode == true`.
   - **`SubViewport` reparenting:** любые подписки на фокус окна `get_tree().root` вешаются в `_enter_tree()` и снимаются в `_exit_tree()`.
   - **Закон №1 ДНК `FORM 19`:** ноль «учебного тона» и баннеров-репетиторов голосом разработчика — только сухой казённый язык Блэк-Крик и Западной ж. д. 1890 года.
   - **Локализация и файлы:** 100% паритет `RU + EN` через `GameLocale.pick(ru, en)`; все `.gd`/`.tscn`/`.md`/`.tres` строго в `LF` (`\n`); после каждого нового `class_name` или ассета запускать `godot --headless --path . --import`; CC0 / Public Domain ассеты в приоритете с записью в `docs/third_party_assets.md`.
5. **Окружение Windows / PowerShell 5.1:**
   - Godot: `C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe`
   - В PowerShell 5.1 нет `&&` — связывать команды через `; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }`.
   - Оконные capture-инструменты запускать строго по одному и в реальном окне (не `--headless`).
   - Визуальная приёмка = открыть каждый PNG глазами и оценить по планке «минимум отлично».

---

## 1. Ключевые инженерные правки относительно черновика Карбона (почему план устроен именно так)

Прямая проверка кода выявила **5 ловушек**, которых не было в `NEON_PLANNING_HANDOVER_2026-12-06.md`:

| # | Что было в черновике | Реальный факт в коде | Архитектурное решение в этом плане |
|---|---|---|---|
| 1 | «Убрать `WatchTutorialCoach`» | `scripts/office/watch_tutorial_coach.gd` владеет ещё и живой шкалой удержания ключа `KeyRhythmPill` (`HoldMeterTrack`), а `dispatcher_citation_notice.gd` использует `WatchTutorialCoach.make_band()` и вешает свой верхний баннер `DivisionAlert` на `offset_top = 82`. | Выносим шкалу ключа в компактный `KeyRhythmIndicator` (виден **только** при нажатии ключа + `1.2 с` отклика). Убираем **оба** верхних баннера (`Lesson` + `DivisionAlert`) и мигающий `InstrumentAccent`. |
| 2 | «Накалывать штраф на `OrderSpike`» | В `scenes/style_tests/props/desk_setup.tscn` чугунный штырь `BillSpike` **уже замоделен** внутри `desk_details_static.res` (`tools/build_office_furniture_blender.py:295-296`) в мировых координатах **`(-2.075, 0.756, -1.784)`** — и сейчас его наглухо проглатывает `TrackBlockBoard` (`-2.063, 0.750, -1.831`)! | Освобождаем реальный `BillSpike` (двигаем `TrackBlockBoard` на чистое место), накалываем `Form 44-B` прямо на ось существующего штыря `(-2.075, 0.764+, -1.784)` и удаляем дубль `_citation_slip` с доски. |
| 3 | «Сделать штифты `TrackBlockBoard` влияющими на `WireDispatchRules.block_occupied`» | Деревянный штифт на столе **не может** физически убрать паровоз `WORK 14` с перегона (нарушение 1890 реализма и `WorldState ≠ KnowledgeState`). | Перехваты линии пишутся на бумажный `TrainSheetLog` на столе, а выставленный штифт `ЗАНЯТ` работает как **механический предохранитель оператора** на семафоре (тактильная страховка от случайного `CLEAR EAST` + отметка в разборе). |
| 4 | «2.5D-сукно» и «Живая 3D-рука» описаны порознь | Полноэкранный 2.5D-слой закроет и 3D-руку на ключе, и северное окно (убив GDD §3.2 — дискомфорт отвода взгляда от окна). | `TactileDeskLayer` открывается **без чёрной шторы** в нижней ~64% зоне экрана, оставляя **верхние ~36% (эркерное окно, стекло, двор, свет лампы)** живыми; `WindowObservationTarget` продолжает видеть окно, а при старте `RECEIVING` или `Space/ПКМ` сукно мгновенно уступает место 3D-руке. |
| 5 | «Сдвинуть ручей на `x ≈ +20..25`» | В `town_architecture_builder.gd:410,439-443` ворота `MJSpurGate` стоят в **`(21.0, 0, -26.0)`**, а пути ветки `MJ` идут через **`(24.0, 0, -33.0)`** — прямой ручей на `x = 24` перерезал бы ворота и рельсы `MJ`! Плюс координаты города захардкожены в 11 файлах. | Ставим `CREEK_X = 28.5` (сухо и чисто восточнее `MJSpurGate`, сток *Yellow Boy* идёт 5 м прямо в западный берег!), правим 1 точку ветки `MJ` `(24.0 → 21.8, -33.0)` и вводим единый `BlackCreekLayout` для всех 11 модулей. |

---

## 2. Пространственная карта рабочего стола (`M1Office` / `DeskSetup`, мировые координаты)

Стол `DeskSetup` стоит в `(-1.50, 0.0, -1.88)` с `rotation.y = PI`. Рабочая плоскость: **`X ∈ [-2.25, -0.75]`** (`1.50 м`), **`Z ∈ [-2.255, -1.505]`** (`0.75 м`), поверхность **`Y = 0.750`**. Стул `Chair` стоит в `(-1.50, 0.0, -1.11)`, оператор смотрит в `-Z` (на северное окно); при `VFOV = 68°` (16:9) горизонтальный полуугол `≈ 50.2°`, весь стол `[-2.25..-0.75]` попадает в кадр `DESK`.

Целевая раскладка **без единого пересечения AABB**:

| Узел / предмет | Старые координаты | Новые координаты (world) | Габарит `X × Z` | Примечание |
|---|---|---|---|---|
| `DispatchLedger` | `(-2.02, 0.752, -2.08)` | `(-2.10, 0.752, -2.10)` | `0.22 × 0.16` | Дальний левый угол, свободен |
| `OilLamp` (`DeskSetup` local `0.15, 0.75, 0.18`) | `(-1.65, 0.750, -2.06)` | *без изменений* | `⌀ 0.18` | Тёплая доминанта слева-сзади от пера |
| **`TrackBlockBoard`** | `(-2.063, 0.750, -1.831)` *(съедал штырь!)* | **`(-1.90, 0.750, -1.97)`**, `rot.y = +0.16` | `0.24 × 0.14` | Освещён лампой, `X ∈ [-2.02, -1.78]`, `Z ∈ [-2.04, -1.90]` — чисто от штыря, лампы и `PreviousSheet` |
| **`BillSpike` (существующий в `DeskDetails`)** | `(-2.075, 0.756, -1.784)` *(был скрыт доской)* | *геометрия не трогается* | `base ⌀ 0.088`, игла `y = 0.756..0.847` | Освобождён! Снова видим и кликабелен |
| **`DispatcherCitationNotice` (`Form 44-B`)** | `(-1.645, 0.7545, -1.805)` *(под `PreviousSheet`!)* | **`(-2.075, 0.764, -1.784)`** *(насажен на ось `BillSpike`!)* | `0.124 × 0.152` | Каждый следующий штраф: `y = 0.764 + i * 0.0018`, `rot.y = ±0.12 rad`, коллайдер выше базы штыря |
| `PreviousSheet` (`TranscriptPaper` + offset) | `(-1.650, 0.7525, -1.760)` | *без изменений* | `0.23 × 0.30` (`X: -1.765..-1.535`) | Зазор до `Form 44-B` ≥ `24 см`, до `TrackBlockBoard` ≥ `3 см` |
| `TranscriptPaper` (`CopyBoard`) | `(-1.38, 0.764, -1.79)` | *без изменений* | `0.262 × 0.336` (`X: -1.511..-1.249`) | Центр работы пера и `WriterRig` |
| `TrainSheetLog` *(новый, Ночь 2+)* | — | `(-1.90, 0.752, -1.61)` | `0.16 × 0.19` | Листок журнала перегона прямо перед штырём/доской (или открывается в `TactileDeskLayer`) |
| `Inkwell` (`DeskSetup` local `-0.32, 0.75, -0.20`) | `(-1.18, 0.750, -1.68)` | *без изменений* | `⌀ 0.064` | Справа спереди от бланка |
| **`DeskFilingStamp`** *(новый 3D-штамп на `DESK`)* | — *(раньше только справа на `[D]`)* | **`(-1.20, 0.752, -1.96)`** | `0.09 × 0.09` | Между `CopyBoard` (`-1.249`) и `Sounder` (`-1.07`) — 1 клик на `DESK` или перетаскивание в `TactileDeskLayer` |
| `Sounder` (`TelegraphStation`) | `(-1.07, 0.812, -2.02)` | *без изменений* | `0.23 × 0.29` | Правый задний сектор |
| `TelegraphKey` (`TelegraphStation`) | `(-1.08, 0.752, -1.78)` | *без изменений* | `0.14 × 0.18` | Правая рука на ключе |
| `KeyCodePlate` (из `TrackBlockBoard`) | `(-0.922, 0.750, -1.816)` | `(-0.90, 0.750, -1.84)` | `0.17 × 0.074` | Правая кромка стола |
| `TapeRegister` | `(-0.95, 0.751, -1.62)` | *без изменений* | `0.18 × 0.16` | Правый передний край |

> **Обязательный автотест раскладки:** расширить `_check_seated_desk` в `tests/office/stage_a2_tactical_shift_test.gd`, чтобы проверять: (a) попарное отсутствие 2D XZ-пересечения AABB у `TrackBlockBoard`, `DispatcherCitationNotice`, `PreviousSheet`, `TranscriptPaper`, `DeskFilingStamp`, `TelegraphKey`, `TapeRegister`; (b) точное попадание screen-space raycast из камеры `DESK` в каждый активный `Interactable` без окклюзии.

---

## 3. ФАЗА 1 — Ночная смена, Штраф на `BillSpike` и 2.5D «Рабочее сукно» (`TactileDeskLayer`)

**Что изменится для игрока:** пропадают навязчивые баннеры-учителя и баг с пропавшим под листом штрафом; Ночь 1 становится чистым, собранным вступлением с максимальным ударом хука `WATER/WATCHER` без искусственной беготни на `[D]`; Ночь 2 честно вводит перегон с бумажным журналом и штифтом-предохранителем; а работа с бланком, лентой, расписанием и правкой превращается в тактильный стол в духе *Papers, Please* × *Strange Horticulture* прямо под живым 3D-окном.

### Шаг 1.0 — BEFORE-кадры (до любых правок)
Снять базовые оконные `1920×1080` кадры и сохранить в `.dream-loop/phase1_desk_rework/before/`:
- `tools/room_overview_capture.gd` (сохранить копии `DESK`, `LEFT_SIGNAL`, `RIGHT_FILING`),
- `tools/stage_e2_capture.gd` (если присутствует в `tools/`) или мини-снимок сидячего `DESK` с активными `PreviousSheet` + `DispatcherCitationNotice` + открытым `DocumentViewer` на `Form 19` и на `TapeRegister`.

### Шаг 1A — Фикс штрафа `Form 44-B` на `BillSpike` + чистка баннеров
1. **`scenes/office/m1_office.tscn`:**
   - Перенести `TrackBlockBoard` в `position = Vector3(-1.90, 0.750, -1.97)`, `rotation = Vector3(0, 0.16, 0)`.
   - Перенести `DispatchLedger` в `position = Vector3(-2.10, 0.752, -2.10)`.
   - Перенести `DispatcherCitationNotice` в `position = Vector3(-2.075, 0.764, -1.784)`, `rotation = Vector3(0, 0.06, 0)`.
2. **`scripts/office/dispatcher_citation_notice.gd`:**
   - Полностью **удалить** верхний баннер `_alert` / `WatchTutorialCoach.make_band(...)` и зависимость от `WatchTutorialCoach` (шрифт `OldStandardTT-Bold.ttf` загружать напрямую константой `BOLD`).
   - Обновить `_build_form()` и `_receive()`:
     - Размер листа `SIZE := Vector3(0.124, 0.0014, 0.152)` (вписывается чисто на `BillSpike`, не достаёт до `PreviousSheet` и `TrackBlockBoard`).
     - Добавить тёмное проколотое отверстие `SpikeHole` в центре `(0, 0.0012, 0)` ровно вокруг иглы `BillSpike`.
     - При каждом новом штрафе (`_entries.size() >= 1`) создавать/наслаивать визуальную копию листка на высоте `y = 0.0018 * (idx)` с детерминированным разворотом `rot_y = deg_to_rad(-7.0 + (idx % 3) * 6.5)`; анимация посадки — **насаживание сверху вниз по игле** (`y: +0.09 → target_y` за `0.18 с`, `TRANS_CUBIC / EASE_OUT`) со звуком прокола/штампа `STAMP` (строго вне `wire_busy`, сохраняя Audio Fairness!).
     - Коллайдер `CitationNoticeInteractable` центрируется на стопке с высотой `0.036 м` (верх коллайдера `y ≈ 0.79`, приоритетно ловит курсор на штыре).
     - Метод `_read()`: если открыто рабочее сукно (`TactileDeskLayer`), поднимает/фокусирует карточку `Form 44-B` прямо на сукне; иначе открывает `TactileDeskLayer` сразу с фокусом на `Form 44-B` (с полным казённым разбором RU+EN).
     - Сообщение о новом штрафе без баннера: выставляет короткий 1-строчный статус в `DutyStrip` через сигнал `citation_spiked(count: int)` (никакого центрального попапа поверх окна!).
3. **`scripts/office/track_block_board.gd`:**
   - **Удалить** `_build_citation_slip()`, `_citation_slip`, `_citation_text` и подписку `rules.citation_reported.connect(_on_citation)` — на доске перегона больше нет дублирующего розового мусора.
   - Подогнать `KeyCodePlate` в `Vector3(-0.90, 0.750, -1.84)` (под карту §2).
4. **Разделение `WatchTutorialCoach` → удаление учителя + сохранение шкалы ключа:**
   - Создать **`scripts/office/key_rhythm_indicator.gd`** (`class_name KeyRhythmIndicator`, `extends CanvasLayer`, `layer = 7`): вынести сюда **только** компактный `KeyRhythmPill` (`HoldMeterTrack`, индикатор `· / —` и `✓ ОТПРАВЛЕНО: I / K`). Показывать его **только** пока `_sender.can_show_rhythm()` (активное нажатие ключа или `1.2 с` после декодирования).
   - Узел `WatchTutorialCoach` в `scenes/office/m1_office.tscn` заменить на `KeyRhythmIndicator` (либо, если какой-то тест всё ещё вызывает `get_node_or_null("WatchTutorialCoach")`, оставить `WatchTutorialCoach` полностью выключенным/удалить после обновления `stage_e1_shift_tutorial_and_citation_test.gd` — предпочтительно чисто заменить и переписать `stage_e1` на проверку отсутствия учительских баннеров и работы `KeyRhythmIndicator` + `Form 44-B` на `BillSpike`!).
   - Никакой мигающей «лампочки-указателя» `InstrumentAccent` и никаких `LESSONS`-попапов!

### Шаг 1B — Пересборка ритма Ночи 1 / Ночи 2, честные штифты и штамп на `DESK`
1. **Ночь 1 (`data/scenarios/a2_night_one.tres`) — чистый ритм (3 эталонные депеши):**
   - `scenarios = [m1_scenario_1_baseline.tres, m1_scenario_2_attention.tres, m1_scenario_3_core_hook.tres]`
   - `wait_seconds = PackedFloat32Array(6.0, 18.0, 22.0)` (достаточно тишины для *Ma* и окна, без 40-секундных дыр и без спешки).
   - `party_line_by_slot = {1: "DN RS 17 TIME AUD"}` (атмосферный фоновый обмен без механики занятого перегона; перехваты `WORK 14 WEST` и `14 IN` полностью уходят в Ночь 2!).
   - **`SilenceThree` и `ServiceShutterEvent` в `scenes/office/m1_office.tscn`:** ОБЯЗАТЕЛЬНО проверить `slot_index`! Сейчас в `m1_office.tscn:1076,1186` стоят `SilenceThree.slot_index = 4` и `ServiceShutterEvent.delivery_slot = 3` (под старые 5 слотов)! При 3 слотах Ночи 1 вернуть:
     - `ServiceShutterEvent.delivery_slot = 1` (под записку Миллера во 2-м ожидании перед Товарным № 71 или в слоте 2 перед хуком — проверить по `window_figure_staging.gd`!),
     - `SilenceThree.slot_index = 2` (перед главным хуком `core_hook_water_watcher`!).
2. **Ночь 2 (`data/scenarios/a2_night_two.tres` + `WireDispatchRules`):**
   - Оставить 5 слотов Ночи 2 (`n2_train_14_clear`, `a2_n2_work_block`, `a2_n2_mail_one`, `n2_bogus_mj_hold`, `n2_hook_dead_heard`) и перехваты `party_line_by_slot = {1: "RS DN WORK 14 WEST", 2: "DN RS 14 IN"}`.
   - В `scripts/office/wire_dispatch_rules.gd`:
     - Добавить флаг `require_manual_ack := false` (автоматически `false` в Ночи 1, `true` начиная с Ночи 2 — или полностью сделать отбой `I (· ·)` опциональной профессиональной дисциплиной с премией `+10¢` без таймера-ловушки `BC SLEEPING`, который искусственно замораживает переход слота! **Рекомендация:** убрать принудительную блокировку `hold_completed_slot` по `ACK_SECONDS = 12.0` в Ночи 1 — в Ночи 1 слот завершается сразу после штампа; в Ночи 2 отбой `I (· ·)` остаётся рабочей процедурой с мягким `ACK_SECONDS = 14.0`, о которой сухо указано в директиве Ночи 2 на столе).
     - Сократить `ALARM_SECONDS` с `5.0` до **`2.0`** (связь «ошибся на семафоре → сразу услышал тревогу линии и получил розовый `Form 44-B` на штырь»).
     - Добавить сигнал `party_line_logged(entry: Dictionary)` — при каждом `WORK 14 WEST` / `14 IN` (и `DN RS 17 TIME AUD`) добавляет запись `{time_str, raw_text, summary_ru, summary_en}` в новый **`scripts/office/train_sheet_log.gd`** (`class_name TrainSheetLog`, `extends Node3D`), лежащий на столе (и доступный как перетаскиваемый лист `BlockLogWidget` в `TactileDeskLayer`). **Память перегона больше никогда не теряется!**
3. **Честная роль штифтов `TrackBlockBoard` (без нарушения `WorldState ≠ KnowledgeState`):**
   - В `scripts/telegraph/ui/routing_board.gd`: при попытке выбрать `CLEAR EAST`, если на `TrackBlockBoard` хотя бы один штифт выставлен оператором в **`ЗАНЯТ`**, сделать тактильный **механический предохранитель**:
     - Первое нажатие `CLEAR EAST` даёт сухой металлический щелчок-упор и казённую строку на рычаге / статусе: *«Памятка перегона: ЗАНЯТ — нажмите повторно для принудительного открытия или снимите штифт»* (`"Block memo: OCCUPIED — press again to override or clear peg"`).
     - Повторное нажатие в течение `3.0 с` всё равно пропускает рычаг (игрок сохраняет полную агентность и может ошибиться!).
     - В `WireDispatchRules` НЕ трогать `block_occupied` от штифта (`WorldState` остаётся строго объективным!).
4. **Убираем искусственную карусель камер (`VERIFYING → [A]` и штамп прямо на `DESK`):**
   - **Разблокировка семафора без бюрократии:** в `scripts/telegraph/session/telegraph_session_controller.gd` (в `_enter_post_copy_state` и `submit_routing_decision`) разрешить принимать решение семафора `submit_routing_decision(...)` не только из `State.AWAITING_ROUTE`, но и напрямую из `State.VERIFYING` (когда `scenario.requires_routing == true`) — при этом `m1_office_controller.gd` / `routing_board.gd` включает рычаг `set_awaiting_route(new_state in [State.VERIFYING, State.AWAITING_ROUTE])` (если `scenario.requires_routing`). Чтение бланка остаётся свободным действием игрока, а не «невидимым замком на рычаг».
   - **Штамп на главном столе (`scripts/office/desk_filing_stamp.gd`, `class_name DeskFilingStamp`, `extends Node3D`):**
     - Небольшой латунно-ореховый ручной штемпель на штемпельной подушке в мировых координатах `(-1.20, 0.752, -1.96)` (карта §2).
     - В `State.AWAITING_COMMIT` клик по `DeskFilingStamp` на 3D-столе (или штамп в `TactileDeskLayer`) вызывает **единый авторитетный контракт `CopyCommitDesk`** (`commit_option(&"file_amended")` если есть правка `get_pending_correction()`, иначе `commit_option(&"file_as_copied")`) — вся логика B1 (`option_committed → session.submit_commit → commit_resolved → apply_commit_result → stamp_contact`) сохраняется на 100%, звук `ink_stamp_cc0.ogg` и оттиск ложатся строго по `stamp_contact`!
     - Правый стол `[D]` (`RIGHT_FILING`) больше не навязывается в каждой телеграмме (`SeatedHudCopy` в `AWAITING_COMMIT` больше не гонит на `[D]`, а пишет *«Копия не подшита — штемпель на столе» / «Copy unfiled — stamp at the desk»*). Правый стол сохраняет рабочие кнопки для обратной совместимости старых сцен/тестов и становится местом для архивных книг, справочников и печки.

### Шаг 1C — 2.5D «Рабочее сукно» (`TactileDeskLayer`) БЕЗ чёрной шторы
Создать модульную подсистему в новой папке `scripts/ui/tactile_desk/` (каждый файл ≤ 350 строк, 0 раздувания `document_viewer.gd` и `m1_office_controller.gd`):

1. **`scripts/ui/tactile_desk/tactile_desk_layer.gd`** (`class_name TactileDeskLayer`, `extends CanvasLayer`, `layer = 5`):
   - **Без чёрной шторы!** Вместо `Backdrop alpha = 0.72` в нижней `64%` экрана рисуется тёплый полупрозрачный край рабочего сукна (`top_margin ≈ 36%` высоты экрана **полностью прозрачен** и пропускает клики `MOUSE_FILTER_IGNORE` к окну/пустому фону!).
   - **Критично для хоррора (GDD §3.2):** в `M1OfficeController.is_world_view_blocked()` **НЕ** блокировать `WindowObservationTarget` целиком, когда открыто `TactileDeskLayer` — наоборот, пока открыто сукно, северное окно в верхних 36% кадра остаётся живым, свет лампы дышит поверх бумаг (`apply_wick_dimming`), а клик по верхней «оконной» полосе, `ПКМ` или `Esc` плавно опускает сукно за `0.14 с`!
   - **Авто-свёртывание для 3D-руки:** при переходе сессии в `State.RECEIVING` (начался живой приём и письмо 3D-рукой) или при уходе с `View.DESK` сукно мягко складывается вниз, освобождая обзор 3D-стола и 3D-руки.
   - **Прямой вход в сукно:** клик на `TranscriptPaper`, `PreviousSheet`, `TapeRegister`, `TimetableCard`, `TrainSheetLog` или `DispatcherCitationNotice` из сидячего `View.DESK` открывает `TactileDeskLayer` (поднимая кликнутый лист на передний план), а **НЕ** модальный тёмный `DocumentViewer`!
   - **Сохранность `DocumentViewer`:** для городских газет/книг/писем, а также для стоячего осмотра `Bookshelf`, `DutySheet` и `DawnEvidence` у двери продолжает работать обычный `DocumentViewer`.
   - **Память раскладки (`_saved_positions: Dictionary[StringName, Vector2]`):** сохраняет позиции всех карточек в пределах смены (с ограничением в рабочую зону `clamp_to_workspace`, адаптивным к ресайзу окна).
2. **`scripts/ui/tactile_desk/desk_sheet_widget.gd`** (`class_name DeskSheetWidget`, `extends Control`):
   - Базовый перетаскиваемый лист с тактильной физикой:
     - ЛКМ за любой участок листа (кроме внутренних кнопок/полей) → `move_to_front()`, плавный подъём `scale = 1.022`, мягкая тень смещения `(6, 10) px`, микро-наклон `rotation_degrees = clampf(grab_offset_x / width * 3.5, -2.0, 2.0)`, звук `sheet_slide.wav` (`bus = &"Foley"`, не поверх `scheduler.is_playing()`!).
     - Отпускание → возврат `scale = 1.0`, сохранение координаты, микро-стук бумаги.
     - Единое освещение фитилём `set_wick_tint(tint: Color)` + ограничение читаемости при `lamp.wick < OfficeSurvivalPressure.READABLE_WICK` (сохраняя механику керосиновой лампы!).
3. **5 специализированных карточек на сукне** (отдельные лёгкие скрипты/фабрики в `scripts/ui/tactile_desk/`):
   - **`form19_sheet_widget.gd` (`Form 19`):**
     - Бумага `form_night_copy.png`, почерк `elias_working.fnt` (`TranscriptPaper.layout_text(...)` — 1:1 паритет с 3D-листом).
     - Внизу листа — **прямая зона правки пером**: в `State.AWAITING_COMMIT` (если сценарий допускает `requires_correction`) клик по строке правки активирует `DeskAmendment` прямо на листе (перечёркивает старую строку и вписывает латинское исправление с поддержкой русской раскладки `_resolve_latin_keycode`, как в `desk_amendment.gd`!).
     - В правом нижнем углу — **область штемпеля (`StampDropZone`)**: принимает удар штемпелем, рисует мокрый чернильный оттиск (`ПОДШИТО / ИСПРАВЛЕНО`, `±4°`).
   - **`tape_strip_widget.gd` (Полоса ленты Морзе — главная фишка сверки!):**
     - Узкая горизонтальная перфорированная полоса бумаги, рисующая честные зубцы `MARK/GAP` последнего снимка `AmericanMorseDecoder.snapshot_latest_fed_strip(register, strip)` (никакого доступа к строкам сценария!).
     - **Свободно перетаскивается прямо поверх/под строку почерка на `Form 19`!**
     - Встроенная **латунная линейка-бегунок Морзе** прямо на полосе: `[Пробел]` или клик по бегунку пошагово (`+1 группа`) проявляет расшифровку `marks = letter` (звук `key_click.wav`), показывая итоговый счётчик групп по словам (`2 / 5` на `MJ WATER` прямо под 7 буквами `WATCHER`!).
   - **`order_card_widget.gd` (Ведомость / Приказ № 44 + Расписание):**
     - Работает на **всех** ночах (в Ночи 1 — Приказ № 44 и расписание поездов 17/71; в Ночи 2 — суточная директива о перегоне `DN—RS`, ветке `MJ` и `K`). Без тона репетитора — чистый казённый бланк 1890 года.
   - **`block_log_widget.gd` (Журнал перегона, Ночь 2+):**
     - Табличка времени и перехваченных сводок (`01:18 · RS→DN · WORK 14 WEST`) + текущее положение твоих штифтов `DN / RS` (можно видеть свою пометку прямо при сверке телеграммы).
   - **`citation_and_archive_widgets.gd` (`Form 44-B` и `PreviousSheet`):**
     - Розовый квиток ревизии с детальным казённым разбором штрафов и предыдущий лист; квиток можно сбросить на иконку штыря `OrderSpike` в левом углу сукна, чтобы убрать со стола (остаётся наколотым на 3D-штыре).
4. **`desk_stamp_rail.gd` (Правая выдвижная штемпельная колодка в духе *Papers, Please*):**
   - Появляется у правого края сукна в `State.AWAITING_COMMIT`: латунная рукоятка штемпеля (`ПОДШИТЬ ПОДЛИННИК` / если есть правка пером — автоматически `ПОДШИТЬ ПРАВКУ` + явный выбор обеих опций, чтобы игрок всегда мог осознанно подшить *подлинник* даже после пробы пера!).
   - Клик или перетаскивание штемпеля на `StampDropZone` бланка `Form 19` запускает `CopyCommitDesk.commit_option(...)` → анимация удара `0.16 с` → мокрый оттиск + `ink_stamp_cc0.ogg`.

### Проверки и STOP: Owner Checkpoint 1
1. **TDD-тесты (написать и прогнать зелёными):**
   - Обновить/расширить `tests/office/stage_e1_shift_tutorial_and_citation_test.gd`: проверить отсутствие учительских баннеров, работу `KeyRhythmIndicator`, посадку `Form 44-B` на ось `BillSpike (-2.075, -1.784)`, стекирование 2-го штрафа на `+1.8 мм` без наложения на `PreviousSheet`, удаление `_citation_slip` из `TrackBlockBoard`.
   - Обновить `tests/office/stage_a2_tactical_shift_test.gd`: 3 слота Ночи 1 (`baseline_train_17`, `attention_hold_freight`, `core_hook_water_watcher`), 5 слотов Ночи 2 с `WORK 14` и `TrainSheetLog`, непересечение AABB всего стола, screen-space raycast всех целевых предметов `DESK`, предохранитель штифта в `RoutingBoard` при сохранности `not _world.has_fact(BLOCK_FACT)`.
   - Новый сьют `tests/ui/tactile_desk_workspace_test.gd`: открытие `TactileDeskLayer` без чёрной шторы (верхние 36% свободны), Z-подъём при перетаскивании, сохранение раскладки, наложение честной `TapeStripWidget` (проверка: получает только `MARK/GAP` snapshot), пошаговая линейка `[Space]`, прямая правка пером + штамп через авторитет `CopyCommitDesk`, авто-свёртывание при `RECEIVING`, ненарушенный `DocumentViewer` в городе, паритет RU+EN.
   - Обновить маршрутные скрипты `tools/production_evidence_capture.gd` и `tools/first_night_playthrough.gd`, чтобы они тестировали новый бесшовный поток (`DESK → [A] → DESK stamp`).
2. **Обязательные гейты:**
   - `.venv-tools\Scripts\gdlint.exe scripts/` → `0` ошибок; проверить `m1_office_controller.gd ≤ 1000`, `shift_director.gd ≤ 1000`, `seated_station_controller.gd ≤ 1000`.
   - `godot --headless --path . --import` → exit `0`.
   - `godot --headless --audio-driver Dummy --path . --quit-after 120 res://scenes/office/m1_office.tscn` → exit `0`, 0 `SCRIPT ERROR`.
   - Фокусные сьюты: `stage_e1`, `stage_a2`, `tactile_desk_workspace`, `desk_amendment`, `copy_commit_desk`, `route_acceptance`, `route_authority`, `shift_director`, `document_viewer`, `phase2_hybrid_flow`.
3. **Оконные `1920×1080` AFTER-кадры** в `.dream-loop/phase1_desk_rework/after/` (просмотреть глазами каждый!):
   - `01_desk_clean_spike_and_blockboard.png` (вид `DESK` с `PreviousSheet` + наколотым `Form 44-B` на `BillSpike` + чистым `TrackBlockBoard` + `DeskFilingStamp`),
   - `02_tactile_desk_tape_over_watcher_ru.png` (2.5D сукно: `Form 19` с `WATCHER`, прямо под ним подтащенная лента Морзе с открытой линейкой `W A T E R`, слева Приказ № 44, **сверху живое ночное окно и лампа**!),
   - `03_tactile_desk_stamp_and_citation_en.png` (EN-версия с мокрым оттиском штампа и открытым розовым квитком `44-B`).
4. **STOP:** показать `before/after` и результаты проверок владельцу. Ждать «ОК» перед Фазой 2!

---

## 4. ФАЗА 2 — Живая правая рука Элиаса (`OperatorHandDirector` + скелетная PSX-кисть)

**Что изменится для игрока:** пластилиновая исчезающая кисть заменяется выразительной, анатомически честной скелетной правой рукой телеграфиста 1890 года, которая **постоянно живёт в кадре `DESK`**, реально жмёт эбонитовую головку ключа, пишет пером, ставит штамп, сжимается в судороге «стеклянной руки» и сама предательски выстукивает `· — ·` в тишине перед сигналом.

### Шаг 2.0 — BEFORE-кадры
Снять и сохранить в `.dream-loop/phase2_operator_hand/before/`:
- `tools/hand_turntable_capture.gd`
- `tools/writing_evidence_capture.gd`
- Скриншот `DESK` в `WAITING` (где сейчас пустой стол без руки) и при `KEYING`.

### Шаг 2A — Новый PSX-ассет правой руки и рукава (Blender 5.2.2)
1. **Источник геометрии (CC0 first!):**
   - Сначала проверить открытые CC0-источники (Poly Haven / Sketchfab CC0 / Quaternius базовую мужскую кисть) или выполнить чистую анатомическую ретопологию в Blender 5.2.2 (`tools/build_operator_hand_psx_v2.py`) — если использована CC0-база, обязательно внести источник в `docs/third_party_assets.md`.
2. **Строгие техтребования под планку «минимум отлично»:**
   - **Полигонаж:** `650–950` треугольников (кисть + 5 сочленённых пальцев с костяшками и ногтевыми фалангами + запястье + отдельный накрахмаленный манжет с пуговицей + суконный рукав предплечья).
   - **Скелет (`Skeleton3D`, единый `.glb` в `assets/models/operator/operator_right_hand_v2.glb`):**
     - Кости: `shoulder_root → upper_arm → forearm → wrist → palm`, далее 5 цепочек пальцев (`thumb_1/2/3`, `index_1/2/3`, `middle_1/2/3`, `ring_1/2`, `pinky_1/2`) + attachment-кость **`pen_socket`** в триподном хвате между большим/указательным/средним пальцами (все кости с чистым `roll`, без скручивания рукава).
   - **Анимации / базовые позы (`30 fps LINEAR` или Blend-позы в клипах библиотеки `operator_hand_poses.res`):**
     - `idle_at_key` — кисть расслаблена на ребре ладони рядом с ключом, пальцы мягко полусогнуты;
     - `key_press` — указательный и средний пальцы ложатся на купол эбонитовой кнопки ключа и продавливают её на `-6 мм`;
     - `pen_grip` — точный триподный хват пера (остриё `Pen/Nib` строго совпадает с локальной точкой контакта `WriterRig`!);
     - `stamp_grip` — захват грушевидной рукоятки штемпеля сверху;
     - `cramp_claw` — спазматическое сведение сухожилий и подрагивание пальцев над ключом (`GlassArmCramp`);
     - `tap_finger` — изолированный тонкий удар подушечки указательного пальца по сукну/дереву (для ритма `· — ·`).
   - **Текстура и шейдеры:**
     - Единый атлас `256×256 NEAREST` (`assets/models/operator/operator_hand_v2_atlas_256.png`) + запечённый Cycles Vertex Color AO (`vertex_color_is_srgb = true`).
     - Визуальные детали: сухощавая кожа с костяшками и тыльными жилами, тёмные въевшиеся железистые чернила на внутренней стороне среднего и кончике указательного пальцев, вытертый кремовый хлопковый манжет с перламутровой пуговицей, тёмно-угольное сукно рукава с `SPECULAR_DISABLED` и `material_overlay = arm_into_dark.gdshader`.
     - **Критическая ловушка из `HANDOVER.md` §6 #16:** все меши руки строго на **`layers = 2`**, чтобы декали/тени не пачкали лист.

### Шаг 2B — `OperatorHandDirector` поверх нетронутого `WriterRig`
Создать **`scripts/telegraph/ui/operator_hand_director.gd`** (`class_name OperatorHandDirector`, `extends Node3D`, дочерний узел `M1Office`, **не добавлять код в `m1_office_controller.gd`**!):
1. **Неприкосновенность `WriterRig`:**
   - `WriterRig.advance_presentation(delta) -> float` и сигнал `glyph_contact` остаются **100% неизменными** (все тесты `writer_hand_test.gd` и `writer_rig_space_test.gd` проходят без правок контракта!).
   - В `WriterRig` добавляется только чистый флаг `keep_visible_via_director: bool = false` (по умолчанию `false` для изолированных тестов `WriterRig`; `OperatorHandDirector` выставляет `true` в живом офисе) и чтение текущей цели `hand_target_world_transform`.
2. **Машина состояний `OperatorHandDirector.HandState`:**
   - `HIDDEN` — игрок стоит, или смотрит не на `DESK`, или `TactileDeskLayer` открыт (рука мягко опускается за нижнюю кромку за `0.15 с`).
   - `IDLE_AT_KEY` — дефолтное живое состояние за `DESK`: рука лежит у ключа Bunnell `TelegraphKey`, лёгкое дыхание (`0.22 Гц`) и микро-смена опоры; `RestingPen` лежит у чернильницы.
   - `KEYING` — при `TelegraphKey.key_touched` / `OperatorKeySender._is_keying` рука плавно переходит в `key_press` за `0.06 с` и синхронно продавливает ключ.
   - `WRITING_DELEGATED` — при `RECEIVING / COPYING / DeskAmendment.writing`: плавный переход (`0.16 с`) к `pen_grip`, `RestingPen` скрыт (перо в `pen_socket`), трансформ кисти следует 1:1 за `WriterRig` (2-звенный IK локтя продолжает работать!).
     - **Подложные слова:** когда активный сценарий имеет `true_message != written_transcript` (например `WATER → WATCHER`, `DEAD → HEARD`) и `WriterRig` пишет расходящийся участок слова, примешиваем `+0.35` к `cramp_claw` (напряжённые костяшки + более крутой наклон пера `+7°`).
   - `STAMPING` / `SPIKING` — при `DeskFilingStamp` (`stamp_contact`) или посадке квитка на `BillSpike`: короткая дуга (`0.24 с`) к точке удара и возврат в `IDLE_AT_KEY`.
   - `UNCONSCIOUS_TAP` — **боди-хоррор «своя рука — чужая»:**
     - Условие: `IDLE_AT_KEY`, `TensionDirector.menace >= 0.45` (конец Ночи 1 и вся Ночь 2+), `ShiftDirector` в `Phase.WAITING`, провод молчит (`not scheduler.is_playing()` — строго Audio Fairness!), курсор не двигается > `2.0 с`.
     - Действие: указательный палец сам отбивает **`· — ·`** (`0.00 с`, `0.22 с`, `0.58 с`) по краю стола с тихим натуральным ногтевым стуком (`bus = &"Foley"`, `-22 dB`, реальный CC0 wood-tap сэмпл — без `sin()`!). Любое движение мыши > `18 px` или клавиша мгновенно прерывает серию и замирает пальцы.
3. **Телесный `GlassArmCramp` (`scripts/office/glass_arm_cramp.gd`):**
   - Экспортировать `get_cramp_visual_intensity() -> float` (`0.0` в Ночи 1; в Ночи 2+ зависит от `get_hand_steadiness_bonus()` и `menace`, **плюс усиливается `+0.25`, если игрок выпил ржавой воды из колодца**).
   - Во время задержки нажатия ключа (`cramp_delay_seconds > 0`) `OperatorHandDirector` подмешивает позу `cramp_claw` + высокочастотную дрожь сухожилий прямо над головкой ключа: игрок **видит**, как кисть свело, и **видит** наглядное облегчение после табака Миллера / эликсира Флинта!

### Проверки и STOP: Owner Checkpoint 2
1. **TDD-тесты:**
   - Существующие `tests/telegraph/writer_hand_test.gd` и `tests/telegraph/writer_rig_space_test.gd` — 100% PASS без ослабления ассертов.
   - Новый сьют `tests/telegraph/operator_hand_director_test.gd`: проверка всех переходов `HIDDEN ↔ IDLE_AT_KEY ↔ KEYING ↔ WRITING_DELEGATED ↔ STAMPING`, скрытия при открытом `TactileDeskLayer`, `UNCONSCIOUS_TAP` только при свободной линии (Audio Fairness!) и мгновенного прерывания от ввода, связи `GlassArmCramp` с визуальной интенсивностью спазма и средствами (табак/эликсир/вода из колодца), проверки `layers == 2` и отсутствия самопересечений пальцев.
2. **Оконная визуальная приёмка (`1920×1080`, просмотреть глазами!):**
   - `tools/hand_turntable_capture.gd` (турнтейбл новой кисти в 4 ракурсах + крупный план пальцев/чернил/манжета),
   - `tools/writing_evidence_capture.gd` (хват пера на `Form 19`),
   - Серия кадров движения (12 кадров `30 fps`) перехода `IDLE_AT_KEY → KEYING → WRITING → CRAMP_CLAW → UNCONSCIOUS_TAP` в `.dream-loop/phase2_operator_hand/after/`.
3. **Гейты:** `gdlint scripts/` = `0`, `--import` exit `0`, boot smoke exit `0`, фокусные сьюты 100% PASS.
4. **STOP:** показать `before/after` турнтейбла, крупные планы кисти и кадры переходов владельцу. Ждать «ОК» перед Фазой 3!

---

## 5. ФАЗА 3 — Компактный 4-ярусный генплан Блэк-Крика (`BlackCreekLayout`)

**Что изменится для игрока:** вместо 18-метрового плоского коричневого пустыря с разбросанными коробками Блэк-Крик превращается в плотный, кинематографичный горный городок Колорадо 1890 года в духе *Creede / Silverton × RDR2 Valentine & Strawberry* — с прямой видовой осью от крыльца Депо к Салуну, сомкнутыми кварталами, ручьём с рыжим стоком *Yellow Boy* прямо между деловым центром и тихой жилой террасой, и белой колокольней Часовни Св. Иуды на высоком сосновом уступе (без переделки готовых `.glb` интерьеров и зданий!).

### Шаг 3.0 — BEFORE-кадры
Снять базовые оконные `1920×1080` кадры текущего города в `.dream-loop/phase3_town_masterplan/before/`:
- Аэроснимки с севера и юга (аналоги `aerial_north.png`, `aerial_south.png`),
- 6 наземных видов от игрока: (1) взгляд с южного крыльца Депо на город, (2) Главная улица с запада на восток, (3) Главная улица с востока на запад (силуэт Часовни), (4) Площадь у колодца и `BC&W`, (5) вид через мост на жилую террасу Пансиона, (6) взгляд от Пансиона назад на мост и Салун.

### Шаг 3A — Декомпозиция и единый источник истины `BlackCreekLayout`
1. Создать **`scripts/town/black_creek_layout.gd`** (`class_name BlackCreekLayout`, `extends RefCounted`):
   - Хранит **все** координаты планировки, из которых читают все 11 зависимых скриптов (больше никаких захардкоженных «магических» `Vector3` в разных файлах!).
   - Ключевые константы новой компактной планировки (математически проверены на непересечение всех реальных габаритов `.glb` из `town_architecture_builder.gd` и чистоту от ветки `MJ`!):
     - **Ось и ширина улицы:**
       - `NORTH_BOARDWALK_Z := 15.2` (ширина `2.6 м` → южная кромка `16.5`),
       - `SOUTH_BOARDWALK_Z := 28.2` (ширина `2.6 м` → северная кромка `26.9`),
       - **`AVENUE_Z := 21.7`**, **`AVENUE_HALF_WIDTH := 5.2`** → проезжая часть ровно **`10.4 м`** (вместо `18.0 м`!).
       - **`DEPOT_APPROACH_X := -1.6`** (ось южной двери Депо, бьющая точно в фасад Салуна «Медный Мул»!).
     - **Северный коммерческий ряд (Ярус 2, лицом на `+Z`, проулки `1.2–1.3 м` закрыты заборами/поленницами/бочками):**
       - `KowalskiBlacksmith` (`10.4 × 8.45`): `Vector3(-19.2, 0.0, 9.6)` (`X ∈ [-24.4, -14.0]`)
       - `ChroniclePrintShop` (`6.0 × 8.54`): `Vector3(-9.7, 0.0, 9.3)` (`X ∈ [-12.7, -6.7]`)
       - *Станционный переулок `Depot Approach` (`X ∈ [-6.7, +2.8]`):* обрамлён станционным забором, фонарями и дощатым переходом от крыльца Депо `(-1.6, -4.2)` прямо на перекрёсток!
       - `CompanyAssayOffice` (`BC&W`, `9.0 × 9.04`): `Vector3(7.3, 0.0, 9.0)` (`X ∈ [2.8, 11.8]`)
       - `StoneCalaboose / MarshalOffice` (`5.6 × 9.7`): `Vector3(15.8, 0.0, 7.6)` (`X ∈ [13.0, 18.6]`)
     - **Южный коммерческий ряд (Ярус 2, лицом на `-Z`):**
       - `MillerMercantile` (`10.0 × 12.64`): `Vector3(-13.8, 0.0, 36.8)` (`X ∈ [-18.8, -8.8]`)
       - *Узкий проулок `1.2 м` (`X ∈ [-8.8, -7.6]`)* — ящики, бочки, забор, коновязь.
       - `CopperMuleSaloon` (`12.0 × 14.04`): `Vector3(-1.6, 0.0, 37.9)` (`X ∈ [-7.6, +4.4]`) — **центральная доминанта прямо напротив выхода из Депо!**
       - *Городская площадь у моста (`X ∈ [4.4, 21.5]`):*
         - `TownWell`: `Vector3(5.8, 0.0, 18.2)`
         - `Guidepost`: `Vector3(4.8, 0.0, 26.0)`
         - `FlintWagon`: `Vector3(11.6, 0.0, 25.4)`, `rot.y = 0.28`
         - `HorseTrough`: `Vector3(15.6, 0.0, 27.0)`
     - **Ручей Блэк-Крик и Деревянный мост (граница между центром и жилой террасой):**
       - **`CREEK_X := 28.5`** (русло `X ∈ [24.5, 32.5]`, **безопасно восточнее `MJSpurGate (21.0, -26.0)`**; 4-ю точку ветки `MJ` подвинуть на `2.2 м` западнее: `(24.0, -33.0) → (21.8, -33.0)`).
       - `TimberCreekBridge`: `Vector3(28.5, 0.0, 21.8)` (рампы `X ∈ [22.13, 34.87]` — чистый зазор `3.5 м` от Конторы Маршала!).
       - Сток *Yellow Boy* (`DRAIN_POINTS`): 4–5 точек напрямую от ворот `MJ (21.5, 0.06, -25.8)` под уклон на юго-восток прямо в западный берег ручья `(25.4, -0.11, -21.0)`!
     - **Ярус 3 — Тихая жилая терраса за мостом (`X ≥ 35.0`, плавный земляной подъём `y = 0.0 → 0.55 м` от восточной рампы моста `X ∈ [34.5, 37.5]`):**
       - `HargroveBoardingHouse` (`7.9 × 8.6`): `Vector3(39.5, 0.55, 34.5)` (`X ∈ [35.55, 43.45]`) — сразу за мостом, с огороженным штакетником двором, лавочкой и Кларой на качалке, смотрящей на мост и огни улицы! Короткая атмосферная рассветная дорога домой (~15 сек от Депо).
       - `CraneClinic` (`8.0 × 9.04`): `Vector3(49.5, 0.55, 34.5)` (`X ∈ [45.5, 53.5]`) — чуть глубже в тихих соснах в конце жилой аллеи, заперта на цепь (ориентация `.glb` сохранена без разворота!).
     - **Ярус 4 — Сосновый уступ Часовни Св. Иуды (Юго-Запад):**
       - **`CHAPEL_ORIGIN := Vector3(-34.0, 4.5, 34.5)`** (колокольня на высоте `~14.5 м` замыкает западную перспективу улицы с любой точки города!).
       - Каменная подпорная стенка + проходимая каменная тропа-лестница от `(-23.0, 0.30, 29.0)` до площадки у калитки `(-34.0, 4.5, 29.5)` (уклон `~19°`, реальные ступени/пандус с `step_height <= 0.28 м`, тэг поверхности `&"stone"` — 100% проходимо капсулой `PlayerController`!).
2. **Декомпозиция `town_architecture_builder.gd` (`945` → `< 550` строк):**
   - Вынести строители в отдельные модули:
     - `scripts/town/town_creek_and_bridge_builder.gd` (ручей на `CREEK_X`, берега, мост, камни-переходы, триггер воды, рампа на жилую террасу `y = 0.55`),
     - `scripts/town/town_commercial_blocks_builder.gd` (северный и южный сомкнутые кварталы + заполнение узких проулков `1.2–1.3 м`: штакетники, бочки, поленницы, дровники, козырьки, чтобы нигде не просвечивала пустая долина!),
     - `scripts/town/town_chapel_terrace_builder.gd` (поднятый сосновый уступ `y = +4.5 м`, каменная стенка, проходимая лестница-тропа, ели на склоне вокруг апсиды).

### Шаг 3B — Полный чеклист синхронизации всех 11 связанных файлов
Каждый файл переводится на чтение констант из `BlackCreekLayout`:
1. `scripts/town/town_interior_doors.gd` — обновить все 7 `PORCHES` (позиции возврата и взгляда игрока ровно перед новыми дверями, включая поднятую Часовню `y = 4.5` и Клинику `y = 0.55`!).
2. `scripts/town/black_creek_exterior.gd` — обновить спавны `boarding_house_porch` (`y = 0.55 + 0.48`), `night_arrival` (вход в компактный город с видом на Депо и Салун), `depot_south` (взгляд строго по оси `DEPOT_APPROACH_X = -1.6` на Салун!).
3. `scripts/town/black_creek_town_cast.gd` — пересчитать позиции Амоса (у нового колодца `5.8, 18.2`), Флинта (у колодца в День 1 / у повозки `11.6, 25.4` в День 2+), Шерифа Буна (на крыльце новой Конторы Маршала `15.8, 7.6`), Клары (в кресле-качалке на новом крыльце Пансиона `39.5, 0.55, 34.5` — обязательно синхронизировать `clara_rock_pivot`!).
4. `scripts/town/black_creek_depot_cast.gd` — проверить Джеда у Депо (привязан к `DEPOT_ORIGIN`, остаётся на месте).
5. `scripts/town/street_life_director.gd` — брать `WELL` и `WAGON` из `BlackCreekLayout`.
6. `scripts/town/black_creek_street_dressing.gd` — перестроить `HITCH_CENTERS`, `build_creek_banks` (под `CREEK_X = 28.5`), 2 коротких естественных мостка через `10.4 м` улицу (убрать сетку длинных 15.5-метровых линеек!), лавочку у Пансиона (`y = 0.55`), `verge` и `workyards`.
7. `scripts/town/black_creek_street_signs.gd` — перенести `Guidepost` (`4.8, 0, 26.0`, проверить направления стрелок: Депо назад/север, Салун влево/запад, Пансион вправо/восток за мост, Типография влево-север!) и `NewspaperStand` (к фасаду новой `ChroniclePrintShop` на `X ≈ -7.8, Z ≈ 14.8`).
8. `scripts/town/town_exterior_foundation_polish.gd` — привязать все 4 `_thresholds` (Миллер, `BC&W`, *Chronicle*, Клиника `y = 0.55`) и `DRAIN_POINTS` к `BlackCreekLayout`.
9. `scripts/town/black_creek_telegraph_lines.gd` — обновить `POLE_Z = 16.4` (вдоль нового северного тротуара) и `POLE_X` с учётом компактного западного края и моста, проверить отсутствие врезаний в крыши/навесы!
10. `scripts/town/black_creek_hillside.gd` — сдвинуть вырез ручья в `_grade` и `_foothill_cover` с `47.0` на `BlackCreekLayout.CREEK_X` (`28.5`), добавить мягкое плато под уступом Часовни `(-34.0, 4.5, 34.5)` без щелей и висячих юбок.
11. `materials/shaders/black_creek_ground.gdshader` + `scripts/audio/footstep_surface_paint.gd` + `scripts/town/black_creek_road_ends.gd`:
    - Прокидывать `avenue_z`, `avenue_half_width`, `depot_approach_x`, `creek_x`, `trough_end_x` параметрами из `BlackCreekLayout` в шейдер грунта (чтобы колеи, грязная дорога, переулок от Депо и рыжий сток *Yellow Boy* ложились пиксель в пиксель!).
    - Обновить `FootstepSurfacePaint.avenue_surface()` под `BlackCreekLayout.AVENUE_Z` и `AVENUE_HALF_WIDTH` (чтобы мокрая глина колеи хлюпала ровно на визуальных колеях!).
    - Поджать `WorldBounds` (`West = -46`, `East = +59`) и шлагбаумы в `black_creek_road_ends.gd` (`-45.0` и `+57.0` днём, `-22.0` и `+22.0` в ночном интро).

### Проверки и STOP: Owner Checkpoint 3
1. **Тесты проходимости и паритета (обязательно зелёные!):**
   - `tests/town/m2a_street_traversal_test.gd` — проверить проход капсулой игрока по мосту в обе стороны (`CREEK_X = 28.5`), вход/выход через ВСЕ 8 дверей (`PORCHES`), **подъём и спуск по каменной лестнице на уступ Часовни (`y = 4.5 м`)** без застревания, и переход на жилую террасу Пансиона (`y = 0.55 м`).
   - `tests/town/black_creek_phase4_dressing_test.gd`, `tests/town/m2a_dawn_lodging_flow_test.gd`, `tests/town/stage_c_town_progression_test.gd`, `tests/town/stage_d1_pacing_and_commute_test.gd`, `tests/audio/footstep_surface_test.gd`.
   - Новый контрактный тест `tests/town/black_creek_compact_layout_test.gd`: проверка нулевых пересечений зданий/моста/`MJSpurGate`, ширины улицы `10.0–11.0 м`, высоты Часовни `≥ 4.0 м`, видимой линии прямой видимости (raycast без препятствий!) от южного крыльца Депо до фасада Салуна и Колодца, и синхронности позиций всех 4 уличных NPC + Джеда с новыми крыльцами/колодцем.
2. **Оконные `1920×1080` AFTER-кадры** в `.dream-loop/phase3_town_masterplan/after/` (те же 8 камер, что в BEFORE — просмотреть глазами каждый!):
   - `01_aerial_north.png`, `02_aerial_south.png`,
   - `03_depot_porch_sightline.png` (из Депо видно Салун и Колодец!),
   - `04_main_street_west_to_east.png` (плотный коридор `10.4 м`, нет дыр между зданиями),
   - `05_main_street_east_to_west_chapel.png` (белая колокольня Часовни на высоком уступе замыкает улицу!),
   - `06_plaza_well_bcw_marshal.png`,
   - `07_bridge_to_boarding_terrace.png` (мост, ручей, *Yellow Boy* на севере, уютный Пансион за мостом),
   - `08_boarding_porch_back_to_town.png` (Клара на качалке, мост и огни торговой улицы).
3. **Гейты:** `gdlint scripts/` = `0`, `town_architecture_builder.gd < 600` строк, `--import` exit `0`, boot smoke `black_creek_exterior.tscn` + `boarding_house_room.tscn` + `copper_mule_saloon.tscn` exit `0` / 0 `SCRIPT ERROR`.
4. **STOP:** сдать полный пакет `before/after` и цифр владельцу.

---

## 6. Команды верификации (Windows PowerShell 5.1) и условия остановки

```powershell
$GODOT = "C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"

# 1. Линт и контроль лимита 1000 строк
.venv-tools\Scripts\gdlint.exe scripts/; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# 2. Обновление class cache после новых class_name / .glb / .png / .tres
& $GODOT --headless --path . --import; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# 3. Boot smoke ключевых сцен (требуется exit 0 и 0 SCRIPT ERROR)
& $GODOT --headless --audio-driver Dummy --path . --quit-after 120 res://scenes/office/m1_office.tscn
& $GODOT --headless --audio-driver Dummy --path . --quit-after 120 res://scenes/town/black_creek_exterior.tscn

# 4. Фокусный запуск любого сьюта
& $GODOT --headless --audio-driver Dummy --path . --script tests\office\stage_a2_tactical_shift_test.gd

# 5. Полная регрессия (в Git Bash перед финальной сдачей фазы)
# GODOT_BIN="/c/Users/YUSIF/Desktop/Godot_v4.7.1-stable_win64.exe/Godot_v4.7.1-stable_win64_console.exe" bash tools/run_all_tests.sh
```

### Условия немедленной остановки и возврата к владельцу (`Re-plan / Stop if`)
Остановись и спроси владельца вместо импровизации, если:
1. Любой из 3 перегруженных скриптов (`m1_office_controller.gd`, `shift_director.gd`, `town_architecture_builder.gd`) упирается в 1000 строк без очевидной чистой декомпозиции.
2. Попытка сохранить `TactileDeskLayer` без чёрной шторы вызывает конфликт перехвата ввода с `SeatedStationController` / `InteractionController.cursor_mode` (особенно после Alt-Tab или стоячего режима).
3. Новая скелетная кисть Фазы 2 не дотягивает на крупных кадрах `1920×1080` до планки «минимум отлично» (угловатые пальцы, вывернутые суставы, пережатое запястье, грязь на альбедо) — переделывать корень в Blender, не протаскивать «лишь бы было».
4. В Фазе 3 любое готовое `.glb` здание или `creek_bridge_trough.glb` неожиданно требует пересборки самой 3D-модели или конфликтует по габаритам с новой сеткой `BlackCreekLayout` — зафиксировать точный замер и согласовать сдвиг до продолжения.
5. Сдвигаются контрольные суммы защищённых `.glb` из `.dream-loop/goal_overhaul/sha256-before.csv` или появляется хотя бы 1 неожиданный `SCRIPT ERROR` в boot smoke.
