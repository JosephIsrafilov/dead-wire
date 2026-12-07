# FORM 19 — Автономный `/goal` план: `P2.3` (Шерифский офис и Каземат) + `P3` (Ядро кампании: Тетрадь `[J]`, Экономика `$4.00`, Онбординг Ночи 1)

> **Назначение документа:** единое самодостаточное техническое задание для длительного автономного прогона (`/goal`) по [`ACTIVE_ROADMAP.md`](./ACTIVE_ROADMAP.md) (`P2.3` + `P3.1` + `P3.2` + `P3.3`).
> **Опорные правила и библии:**
> - [`AGENTS.md`](../../../AGENTS.md)
> - [`docs/AGENT_RULES.md`](../../AGENT_RULES.md)
> - [`docs/plans/next/ACTIVE_ROADMAP.md`](./ACTIVE_ROADMAP.md)
> - [`docs/art/BLACK_CREEK_1890_VISUAL_PRODUCTION_BIBLE.md`](../../art/BLACK_CREEK_1890_VISUAL_PRODUCTION_BIBLE.md) (§5.3)
> - [`docs/design/FORM19_MASTER_CREATIVE_AND_CAST_BIBLE.md`](../../design/FORM19_MASTER_CREATIVE_AND_CAST_BIBLE.md) (§2–3)

---

## 1. Определение цели и критерий готовности (`Definition of Done`)

Агент последовательно, без пропуска этапов и без халтуры реализует и верифицирует два крупных блока:
1. **`P2.3` — 8-й входимый интерьер: Контора маршала и каменный каземат (`scenes/town/interiors/sheriff_office.tscn`)** за спиной Шерифа Гарри Буна + живой дневной вход/выход в `black_creek_exterior.tscn`.
2. **`P3` — Системное ядро кампании:**
   - **`P3.1`:** Тетрадь расследования `[J]` (`CaseNotebook`) с явным прогрессом по «Правилу трёх улик» (улица / люди / архив по каждому из 4 вопросов) + физическая **доска заметок (`CasePinBoard`)** на стене Комнаты № 4;
   - **`P3.2`:** Живая экономика `$4.00` к среде и развилка **«Аванс Стерлинга `$5.00`»** в `CampaignStateStore`, полезные покупки в городе (табак `15¢` у стойки салуна, чистое керосиновое масло `35¢` у лавки Миллера с реальным эффектом на `LampLife` ночью, аренда `$4.00` и расписка BC&W в Комнате № 4);
   - **`P3.3`:** Полировка онбординга Ночи 1 — 3-шаговый неблокирующий пролог путевого мастера Хэнка Миллера у южной двери (`hank_prologue_briefing.gd`), безошибочно читаемая визуальная линейка **`5 vs 7`** на ленте регистра (`tape_cadence_ruler.gd`, строго по чистым MARK/GAP-группам без текста!), литературная доводка реплики Фигуры за окном (`window_figure_staging.gd`) и сквозной оконный прогон `tools/first_night_playthrough.gd -- --capture`.

**Цель считается выполненной (`DONE`), ТОЛЬКО когда одновременно выполнены ВСЕ условия:**
- Завершены и отмечены `[x]` все 5 рубежей (`A`, `B`, `C`, `D`, `E`) в таблице трекера ниже;
- `Godot --headless --path . --import` завершается с кодом `0`;
- `.venv-tools\Scripts\gdlint.exe scripts/` выдаёт **строго `0` ошибок** (каждый `.gd` в `scripts/` ≤ 120 символов в строке и `< 1000` строк);
- Все **20 фокусных регрессионных сьютов** (см. Рубеж `E`) проходят с **`0 FAIL`**;
- Все **6 сцен** (`m1_office`, `black_creek_exterior`, `boarding_house_room`, `copper_mule_saloon`, `chapel_interior`, `sheriff_office`) проходят headless boot smoke без `SCRIPT ERROR` и `SHADER ERROR`;
- Оконный сквозной проход `tools/first_night_playthrough.gd -- --capture` проходит полностью (`0 FAIL`);
- `SHA-256` всех 5 защищённых `.glb` не изменился;
- В `.dream-loop/goal_p23_p3/review/` лежат и **просмотрены** 4 контакт-листа `1920×1080` (`01_sheriff_office.jpg`, `02_notebook_and_pinboard.jpg`, `03_economy_supplies_rent.jpg`, `04_night1_onboarding_and_figure.jpg`);
- Трекер в этом файле обновлён; **НЕ делались** `git commit`, `git reset/checkout/stash/clean/add -A`, экспорт или упаковка сборки.

---

## 2. Трекер прогресса (ОБЯЗАТЕЛЬНО обновлять после каждого рубежа)

> **Повторный визуальный чекпоинт — 2026-12-02.** Владелец лично осмотрел и полностью принял листы 01–05 и отдельный кадр `06_amendment_typed.png`. Замечания к A–D закрыты. Пять листов `1920×1080`, включая `05_chapel_door_and_matteo.jpg` (пониженная дверь снаружи и Отец Маттео днём), находятся в `.dream-loop/goal_p23_p3/review/`. Предыдущие четыре листа — `polish_before/review/`.

| Рубеж | Статус | Что сделано / проверено | Кадры `review/` | Логи / заметки |
| :--- | :--- | :--- | :--- | :--- |
| **A. `P2.3` Шерифский офис и Каземат (`sheriff_office.tscn`)** | `[x] DONE — 2026-12-02` | Дневной вход/выход, контора, каземат и 5 взаимодействий; 33 PASS в новом сьюте; линт и импорт exit 0. | `.dream-loop/goal_p23_p3/review/01_sheriff_office.jpg` (1920×1080) | Плакат переснят: заголовок 0,548 м на листе 0,630 м; 6 оконных кадров. |
| **B. `P3.1` Тетрадь `[J]` (3 опоры) + Доска в Комнате № 4** | `[x] DONE — 2026-12-02` | Четыре вопроса × три независимые опоры, улики и доска Комнаты № 4; GREEN 74 PASS, 0 FAIL. | `.dream-loop/goal_p23_p3/review/02_notebook_and_pinboard.jpg` (1920×1080) | Заголовки RU/EN измерены: самый широкий — 0,318 м на карточке 0,370 м. 4 оконных кадра. |
| **C. `P3.2` Экономика `$4.00`, Аванс `$5.00` и покупки в городе** | `[x] DONE — 2026-12-02` | Постой $4, отдельная подпись на аванс $5, табак/масло, JSON v1/v2, ночная лампа; 31 PASS, Фаро 128 PASS. Верхний HUD обновляется сразу после аванса и оплаты; припасы в [J] разделены точкой. | `.dream-loop/goal_p23_p3/review/03_economy_supplies_rent.jpg` (1920×1080) | Четыре оконных кадра; покупка ×2, чтение, подпись и постой прошли через E. Лист принят владельцем. |
| **D. `P3.3` Онбординг Ночи 1 (Хэнк, `5 vs 7`, Фигура, playthrough)** | `[x] DONE — 2026-12-02` | Без наложения реплик у двери; документы центрируются в 960×540, счётчик MARK/GAP [2][5] и подвал видны. После подшивки мысль о пере убирается, реплика у окна проверена. Нижний HUD разведен в RU/EN; 31 PASS в сьюте онбординга. | `.dream-loop/goal_p23_p3/review/04_night1_onboarding_and_figure.jpg` (1920×1080) | WATER: 114 PASS / 23 кадра; WATCHER: 111 PASS / 21 кадр, реплика Фигуры видима перед съёмкой. Замеры `DOC` в `m4_night1/route-polish-*.log`, RED в `polish_before/route-document-geometry.log`. |
| **E. Финальный гейт (20 сьютов, 6 smoke, SHA-256, итог)** | `[x] DONE — 2026-12-02` | 20/20 фокусных (1854 PASS) и 6/6 дополнительных сьютов (всего 2015 PASS); 6/6 загрузок без SCRIPT/SHADER ERROR; импорт и gdlint exit 0; SHA-256 5/5. Обычный оконный `--capture`: 109 PASS, 0 FAIL. Полный регресс: 145/186 сьютов, 41 сбой, 5190 PASS; `full-regression-polish-final.log`. | Все 5 листов 1920×1080 + `.dream-loop/goal_p23_p3/checks.txt` | Визуальная приёмка владельца подтверждена. Полный регресс остаётся отдельной задачей. Без экспорта, упаковки и коммитов. |

---

## 3. Глобальные инварианты, окружение и жёсткие ловушки

### 3.1 Инструменты Windows PowerShell 5.1
- **Цепочки команд:** НИКОГДА не используй `&&` (в PowerShell 5.1 не поддерживается) — разделяй через `; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }`.
- **Godot 4.7.1:** `& "C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"`
- **Python venv:** `.venv-tools\Scripts\python.exe`
- **Lint (`gdlint`):** `.venv-tools\Scripts\gdlint.exe scripts/` (обязательно `0` ошибок; тесты и тулы не линтить, только `scripts/`).
- **Импорт ассетов:** после добавления любого `.tscn`, `.tres`, текстуры или `class_name` обязательно запускай `--headless --path . --import`.

### 3.2 Запреты и защита моделей (Scope Lock)
- **Никогда не запускай `graphify`** в этом репозитории (прямое решение владельца).
- **Git:** запрещены `git reset`, `git checkout --`, `git stash`, `git clean`, `git add -A`, любые коммиты и правка чужих незакоммиченных файлов вне задачи.
- **Сборка:** не запускай экспорт и `package_windows_beta.py`.
- **Защищённые `.glb` (в начале сессии снять `Get-FileHash -Algorithm SHA256`, в конце сверить 1-в-1):**
  - `assets/models/npc/silas_vance.glb`
  - `assets/models/npc/clara_hargrove.glb`
  - `assets/models/town/hargrove_house_1890.glb`
  - `assets/models/town/chapel_steeple.glb`
  - `assets/models/town/stone_calaboose.glb`
  - *(Также не менять на диске `hargrove_room04_shell.glb` / `hargrove_room04_details.glb` / `miller_mercantile.glb`.)*

### 3.3 Критические бюджеты строк `gdlint` (макс. 1000 строк на файл!)
Несколько ключевых скриптов уже вплотную к потолку `1000` строк:
- `scripts/office/m1_office_controller.gd` — **994 / 1000 строк** → **ЗАПРЕЩЕНО добавлять туда строки!** Любую новую логику Ночи 1 оформляй отдельными дочерними узлами/скриптами (`scripts/office/hank_prologue_briefing.gd`, `scripts/telegraph/ui/tape_cadence_ruler.gd`).
- `scripts/town/copper_mule_saloon.gd` — **941 / 1000 строк** → вынеси табак/покупки у стойки в `scripts/town/saloon_counter_supplies.gd` (в `copper_mule_saloon.gd` максимум 3–5 строк подключения).
- `scripts/town/town_architecture_builder.gd` — **932 / 1000 строк** → изменения на крыльце Миллера выноси в отдельный хелпер (например `scripts/town/town_supply_stands.gd`).
- `scripts/town/black_creek_exterior.gd` — **899 / 1000 строк** → первым делом в Рубеже `A` вынеси большой `match id` из `door_knock_reply()` в `scripts/town/town_door_replies.gd`, оставив в `BlackCreekExteriorController` статическую обёртку `door_knock_reply(id, phase) -> String` (чтобы существующие тесты/вызовы не сломались!), и держи `black_creek_exterior.gd < 860` строк.

### 3.4 Архитектурные инварианты ядра
- **`WorldState` vs `KnowledgeState`:** улики, записи тетради, прочитанные документы, покупки игрока для расследования — ТОЛЬКО `KnowledgeState`. Единственное допустимое разделение: объективный факт взятия «Аванса Стерлинга `$5.00`» или оплаты ренты дополнительно фиксируется в `WorldState` отдельным явным ключом для суда/диалогов Стерлинга и Клары, не смешивая остальные улики.
- **`TapeRegisterController`:** подписывается ТОЛЬКО на `MorseRuntimeScheduler.timing_event_started` (чистые `MARK` / `GAP`). НЕ передавать туда текст телеграммы, НЕ трогать `_record` и `get_tape_display_text()`.
- **`InteractionController.cursor_mode`:** может быть `true` ТОЛЬКО при `player.seated_station_mode == true`.
- **Audio Fairness (GDD §7):** критический Морзе всегда чист — никаких стаингеров, фoley-стуков двери и голосовых баннеров Хэнка поверх активного приёма/передачи (`scheduler.is_playing()`).
- **The Listener (GDD §10):** никогда не трогает физические объекты; Фигура за окном существует только между взглядами.
- **Локализация и стиль 1890-х:** 100% RU + EN через `GameLocale.pick(ru, en)`; ноль современного сленга (сверяться со списком `BANNED` в `tests/town/block4_wave1_cast_test.gd:5`); кодировка **UTF-8 без BOM**, концы строк **LF**.

---

## 4. Рубеж `A` — `P2.3`: Входимый Шерифский офис и каменный каземат (`sheriff_office.tscn`)

Перед сборкой проверь исторические прототипы горного Колорадо 1880–1890-х (*Silverton, Fairplay, Leadville, Creede*; решётки *Pauly Jail Building Co. / Van Dorn Iron Works* из склёпанных плоских стальных полос) и чертёж [`BLACK_CREEK_1890_VISUAL_PRODUCTION_BIBLE.md`](../../art/BLACK_CREEK_1890_VISUAL_PRODUCTION_BIBLE.md) §5.3.

### A.1 Защита существующих контрактов экстерьера
1. **`tests/town/door_knock_delay_test.gd` (строки 41–46):** в этом тесте `CampaignState` находится в ночной фазе (`PHASE_NIGHT`, НЕ `PHASE_DAY_TOWN`), и тест ожидает, что при активации `&"calaboose_door"` звучит ночной отказ через `DoorKnockSequence` без перехода сцены!
   - **Обязательное правило в `black_creek_exterior.gd`:**
     - При `phase == CampaignStateStore.PHASE_DAY_TOWN`: взаимодействие с `&"calaboose_door"` играет `DOOR_LATCH_SFX`, блокирует движение игрока и переходит через `SceneTransitionManager.go(get_tree(), SHERIFF_OFFICE_SCENE)` (`res://scenes/town/interiors/sheriff_office.tscn`).
     - При любой другой фазе (`PHASE_NIGHT`, `PHASE_NIGHT_APPROACH`, `PHASE_DAWN_WALK`, `PHASE_DUSK`): остаётся прежнее `_knock_at(&"calaboose_door", door_knock_reply(&"calaboose_door", phase))` (для `PHASE_NIGHT_APPROACH` можно при необходимости уточнить текст про закрытую контору, но для `PHASE_NIGHT` **обязательно сохранить точную EN-строку `"Iron bar thick as a wrist—thank heaven it's on this side of the cell."`** или не менять `calaboose_door` ветку в `door_knock_reply`!).
   - Подсказка двери на фасаде (в `town_architecture_builder.gd` или обновлении локали): днём `GameLocale.pick("Войти в контору маршала", "Enter Marshal's Office")` (внутри экстерьера проверяй фазу и обновляй текст подсказки `&"calaboose_door"`, как для живой фазы).
2. **Возврат на крыльцо маршала (`marshal_porch`):**
   - Выход из `sheriff_office.tscn` выставляет `campaign.pending_spawn_point = &"marshal_porch"` и переходит в `black_creek_exterior.tscn`.
   - В `black_creek_exterior.gd:_place_player_at_spawn()` обработать `&"marshal_porch"`:
     - поставить игрока на настил крыльца маршала в чистую точку **`Vector3(26.15, 0.31, 11.85)`** (проверь коллизии `MarshalOfficeShell` `Z <= 5.16 + 6 = 11.16`? В `town_architecture_builder.gd:710-716`: `jail` стоит на `(26, 0, 6)`, `MarshalOfficeShell` центр `Z = 6 + 2.55 = 8.55`, размер `5.22` → передняя стена `Z = 11.16`; `MarshalPorch` центр `Z = 6 + 5.89 = 11.89`, верх `Y = 0.30`; столбы на `X = 26 + [-2.48, 1.14, 2.48], Z = 12.51`; Шериф Бун стоит на `Vector3(24.80, 0.30, 12.25)` → точка `(26.15, 0.31, 11.85)` полностью свободна!).
     - Направить взгляд на юг к Главной улице: `player.aim_at(Vector3(25.0, 1.8, 24.0))`, сбросить `pending_spawn_point = &""`.
     - В `should_show_sunny_morning_thought()` подавить повторную утреннюю мысль при `pending_spawn_point == &"marshal_porch"` (аналогично `saloon_porch` и `chapel_porch`).
3. **НЕ сдвигать `SheriffBoone` и НЕ менять `stone_calaboose.glb`:** все лучи и проверки в `block4_wave1_cast_test.gd` и `black_creek_phase4_dressing_test.gd` обязаны остаться 100% зелёными.

### A.2 Сцена и 3D-архитектура `sheriff_office.tscn`
Построить по выверенному образцу `chapel_interior.tscn` + `chapel_interior.gd` + `chapel_furnishings.gd`:
- **Файлы:**
  - `scenes/town/interiors/sheriff_office.tscn` (корень `SheriffOffice` + `PSXPresentationHost` с `default_preset = &"SALOON_WARM"`, `WorldEnvironment`, `Player`, `DocumentViewer`, `PauseMenu`, `DawnWalkThoughts`, `CaseNotebookToast`).
  - `scripts/town/sheriff_office.gd` (`< 250` строк).
  - `scripts/town/sheriff_office_furnishings.gd` (`< 580` строк, все PBR-материалы `plank`/`mahogany`/`plaster`/`stone` с `TEXTURE_FILTER_NEAREST_WITH_MIPMAPS`, батчинг однотипных элементов в `MultiMeshInstance3D`).
- **Габариты и 2 чётко разделённые зоны (`5.4 × 9.2 × 3.3 м`):**
  - **Зона 1 — Передняя контора (`Z = -4.6 .. +0.4`, пол сосновый `&"wood_saloon"`):**
    - Стены: вертикальная вагонка нижней трети (`1.15 м`) + потёртая белёная штукатурка с пятнами сырости, следы грязи от переднего порога к решётке.
    - Передняя стена (`Z = -4.6`): дубовая полустеклянная входная дверь по центру + **2 узких вертикальных окна `2×2` с железными прутьями**, уличная диорама за окном + 2 косых луча дневного солнца и пыль (в оконном режиме).
    - Центр: дубовый стол-конторка маршала с ячейками, зелёная подложка, латунная звезда, оловянная кружка, связка ключей от камер, чернильница, тёплая настольная керосиновая лампа (**`cast_shadow = ON`**, одна из максимум 2 теневых ламп) и деревянный стул.
    - Западная стена (`X = -2.55`): деревянная **оружейная стойка** с 2 винтовками типа Винчестер, перехваченная **тяжёлой плоской стальной планкой и толстым навесным замком**; рядом висят наручники на гвозде и **доска `WANTED · NOTICES`** с фактурной листовкой (без голого белого квадрата!).
    - Восточная стена (`X = +2.55`): **чугунная печка-буржуйка** (`assets/models/stove_v1/stove_static.res`) с трубой и жестяным кофейником + поленница + **дубовый картотечный шкаф окружного архива** с чуть приоткрытым ящиком «1885».
  - **Зона 2 — Каменный каземат *Stone Calaboose* (`Z = +0.4 .. +4.6`, пол каменный `&"stone"`):**
    - Каменная перемычка/арка с перегородкой из **склёпанных плоских стальных полос (`riveted strap-iron lattice`, стиль *Pauly Jail*)** и решетчатой дверью с засовом между двумя камерами (западная и восточная).
    - В камерах: грубые гранитные стены, цепные откидные койки с соломенными тюфяками, деревянный табурет, жестяные вёдра, 11 мелко нацарапанных меловых чёрточек на камне стены (счёт горняков/дней) и 2 высоко посаженные узкие каменные бойницы (`Y ~ 2.35 м`) с решётками и прохладным небесно-серым светом (`MultiMesh` без лишних теней).
    - **Динамика по дням (`CampaignState.day_index`):**
      - `day_index >= 2`: в западной камере на табурете появляются жестяная миска и ложка («суп Клары» для просыхающего Амоса);
      - `day_index >= 5`: на углу стола Буна появляется разорванная надвое повестка Стерлинга.
  - **Проходы и коллизии:** дверь `>= 1.1 м`, проход от двери вокруг стола к решётке `>= 1.4 м`, шаги на пороге и передней части конторы дают `wood_saloon`, за решёткой (или на каменном крыле) `stone`.

### A.3 Пять интерактивных объектов + выход (RU + EN, `KnowledgeState` only!)
1. **`InquestDrawer1885` («Осмотреть окружной акт дознания 1885 г.» / «Inspect 1885 County Inquest File»):**
   - Ресурс `data/town/inquest_1885_file.tres` (14–16 окт. 1885, штрек № 4, 11 погибших; правление `BC&W` списало на сырой порох; внизу карандашная пометка Буна: *подшитый листок `Form 19` нёс инициалы **`E.C.`**, а не **`J.C.`** Джозефа Коула; оригиналы телеграфных лент изъяты ревизором компании*).
   - Учит `&"inspected_boone_inquest_1885"` в `KnowledgeState`.
2. **`WantedBoard` («Прочесть ориентировку WANTED» / «Read Wanted Circular»):**
   - Ресурс `data/town/wanted_rourke_bill.tres` (окружная ориентировка из Денвера/Арапахо на картёжника **Калеба Рурка**: жульничество на Фаро с подпиленной раздаточной коробкой, примета — алый шёлковый платок и потайной карман пыльника, замечен на ветке `BC&W`).
   - Учит `&"read_rourke_wanted_bill"`.
3. **`MarshalDeskBlotter` («Пролистать дежурный журнал маршала» / «Read Marshal's Desk Log»):**
   - Ресурс `data/town/boone_desk_log.tres` (записи за апрель 1890 г.: Амос опять орал у колодца про стук; жалоба Стерлинга на ночных бродяг у забора `MJ` с отказом Буна ставить караул за счёт округа; короткая записка Буна про «непонятную посылку от 1885 года»).
   - Учит `&"read_boone_desk_log"`.
4. **`LockedGunRack` («Осмотреть запертую оружейную стойку» / «Inspect Locked Gun Rack»):**
   - Однократное изучение `&"inspected_boone_gun_rack"` + мысль Элиаса (*«Два винчестера перехвачены стальной полосой и висячим замком. Бун держит порох сухим, но не на скорую руку»*).
5. **`CalabooseGate` («Осмотреть решётку каземата» / «Inspect Calaboose Grating»):**
   - Проигрывает лёгкий металлический звук решётки/засова (в оконном режиме), показывает дневную мысль (в День 1 — про пустые камеры и клёпаную сталь; в День 2 — про миску супа Клары для Амоса; в День 5+ — про нацарапанные 11 чёрточек).
6. **`SheriffExit` («Выйти на Главную улицу» / «Step Out to Main Street»):**
   - Ставит `pending_spawn_point = &"marshal_porch"` и уходит в `black_creek_exterior.tscn`.
- Подключить `[J]` (`CaseNotebook`), `PauseMenu`, `DocumentViewer`, `CaseNotebookToast`, `DawnWalkThoughts`, `refresh_locale()`, `is_world_view_blocked()`.

### A.4 Проверка Рубежа `A`
- Написать `tests/town/sheriff_office_test.gd` (дневной вход из `black_creek_exterior.tscn` в `sheriff_office.tscn`, наличие 2 зон и проход от входа к решётке, 5 интерактивов + выход, `KnowledgeState` без утечки в `WorldState`, смена локали RU/EN, возврат на `marshal_porch` без застревания).
- Снять 6 оконных `1920×1080` кадров в `.dream-loop/goal_p23_p3/m1_sheriff/` (фасадная дверь с подсказкой, общий вид конторы с печкой/столом, доска `WANTED` и запертая оружейка, взгляд через клёпаную решётку в каземат, открытый акт 1885 г. в `DocumentViewer`, возврат на крыльцо мимо Буна), собрать `.dream-loop/goal_p23_p3/review/01_sheriff_office.jpg` и **осмотреть глазами**.
- Обновить трекер Рубежа `A`.

---

## 5. Рубеж `B` — `P3.1`: Тетрадь `[J]` по «Правилу трёх улик» и Доска заметок в Комнате № 4

### B.1 Расширение `scripts/ui/case_notebook.gd` (и при необходимости `scripts/ui/case_notebook_copy.gd`)
1. **Не сломать старые контракты (`tests/town/block2_notebook_and_economy_test.gd`):**
   - Заголовки секций строго содержат `"I."`, `"II."`, `"III."`, `"IV."`.
   - Сохраняется вывод `P01/W`, `WATER`, `$4.00`, а `BoardingHouseRoomController.build_case_notebook_text(knowledge, campaign)` продолжает делегировать в `CaseNotebook.build_text(knowledge, campaign)`.
   - `CaseNotebook.is_clue_fact(fact_id)` остаётся строгим фильтром настоящих улик и продолжает отвергать бытовые флаги (`seen_day1_morning_thought`, `met_silas_day1`, `met_amos_day1`).
2. **Внедрить таксономию «Правила трёх улик» (*Three Clue Rule*):**
   - Для каждого из 4 вопросов определить 3 независимые опоры (пути получения истины):
     - **`PILLAR_STREET`** (улица и бытовые следы),
     - **`PILLAR_PEOPLE`** (живые разговоры: Сайлас, Руби, Амос, Флинт, Бун, Клара),
     - **`PILLAR_ARCHIVE`** (документы и ночные якоря: лента/подшивка Ночи 1, записка со двора, акт Буна 1885 г., книга погребений 1885 г., книга пансиона, ориентировка/сводки).
   - Добавить в `CaseNotebook` чистые статические методы:
     - `get_question_progress(knowledge: KnowledgeStateStore) -> Array[Dictionary]` — для вопросов `1..4` возвращает `{"index": int, "pillars_found": int, "pillars_total": 3, "clues_found": int, "complete": bool}`;
     - `get_total_clues_found(knowledge: KnowledgeStateStore) -> int`.
   - В текстовом заголовке каждого раздела в `build_text()` показывать аккуратный не-спойлерный счётчик опор:
     - RU: `[0/3 опор]` / `[2/3 опоры]` / `[3/3 — нить сведена]`;
     - EN: `[0/3 threads]` / `[2/3 threads]` / `[3/3 — thread clear]`.
3. **Зарегистрировать в `CLUE_FACTS` и секциях все новые факты из `P2.3`, `P3.2` и Ночи 1:**
   - Вопрос I (Вода и рука): добавить `&"bought_pipe_tobacco"`, `&"bought_clean_lamp_oil"`.
   - Вопрос II (Мать `P01/W` и отец): добавить экономическую нить про долг/срок у Клары (`&"paid_clara_rent"`, `&"took_sterling_advance"` — чтобы игрок видел живой контекст давления BC&W и Харгроув).
   - Вопрос III (Кто подписал `Form 19`): добавить **`&"inspected_boone_inquest_1885"`** (`E.C.` вместо `J.C.`), **`&"read_rourke_wanted_bill"`**, **`&"read_boone_desk_log"`**.
   - Вопрос IV (Откуда стук `· — ·` и что за окном): добавить **`&"read_brakeman_clearance_slip"`** (записка тормозного Миллера про человека без фонаря у 4-й версты и заземление линии `MJ`).
4. **Адаптивный блок `ДНЕВНЫЕ НИТИ` (`_open_leads_block()`):** показывать не более 4 актуальных зацепок, включая посещение Конторы маршала (если не осмотрен акт 1885 г.) и Часовни Св. Иуды (если не открыта книга погребений).

### B.2 Физическая доска заметок `CasePinBoard` в Комнате № 4 (`scripts/town/boarding_room_builder.gd`)
- Смонтировать кодом прямо на пустом простенке западной/северной стены рядом со столом Элиаса (`CasePinBoard` — простая деревянная пробковая доска с рамкой, НЕ меняя `.glb`-файлы пансиона и НЕ перекрывая календарь, дверь, кровать и проход игрока!).
- Разместить на доске 4 состаренные карточки-заметки (Вопросы I–IV) с тонкими красными/охристыми нитями к центральной кнопке `P01/W`:
  - карточки физически меняют вид/добавляют отмеченные пометки (заметные взглядом по мере открытия опор в `CaseNotebook.get_question_progress(knowledge)` — публичный метод `refresh_pinboard(knowledge)` обновляет доску при входе в комнату и после чтения улик!).
- Повесить `Interactable` («Осмотреть доску расследования [J]» / «Inspect Investigation Board [J]»), который открывает `CaseNotebook` в `DocumentViewer` и переводит `[J]` в живую физическую опору мира.

### B.3 Проверка Рубежа `B`
- Расширить `tests/town/block2_notebook_and_economy_test.gd`:
  - проверка `CaseNotebook.get_question_progress()` и счётчиков 3 опор,
  - все новые факты из Шерифского офиса и Ночи 1 попадают в нужные разделы I–IV и не утекают в `WorldState`,
  - `[J]` открывает `CaseNotebook` в `sheriff_office.tscn` (наряду с улицей, пансионом и салуном),
  - `CasePinBoard` присутствует в `boarding_house_room.tscn`, корректно обновляет визуальные карточки по числу опор и открывает тетрадь по взаимодействию.
- Снять 4 оконных `1920×1080` кадра (пустая доска в Комнате № 4 до улик, доска с карточками/нитями после улик, страница `[J]`-тетради с `3/3` опорами в RU и EN) → `.dream-loop/goal_p23_p3/review/02_notebook_and_pinboard.jpg` и **осмотреть глазами**.
- Обновить трекер Рубежа `B`.

---

## 6. Рубеж `C` — `P3.2`: Экономика `$4.00`, «Аванс Стерлинга `$5.00`» и Покупки в городе

### C.1 Расширение `scripts/state/campaign_state_store.gd` (сохранение v2 с обратной совместимостью v1)
1. **Не менять базовые ценовые константы, защищённые тестами:**
   - `STARTING_WALLET_CENTS = 150`, `BASE_SHIFT_WAGE_CENTS = 175`, `CLEAN_SHIFT_BONUS_CENTS = 25`, `CITATION_PENALTY_CENTS = 25`, `MIN_SHIFT_WAGE_CENTS = 100`, `MAX_SHIFT_WAGE_CENTS = 200`, `RENT_DUE_CENTS = 400`.
2. **Добавить константы и состояние кампании:**
   - `STERLING_ADVANCE_CENTS: int = 500`
   - `CLEAN_LAMP_OIL_PRICE_CENTS: int = 35`
   - `TOBACCO_POUCH_PRICE_CENTS: int = 15`
   - `FLINT_TONIC_PRICE_CENTS: int = 25`
   - Поля состояния (сброс в `reset_for_new_game()` и сохранение/загрузка JSON v2 + дефолты при чтении v1):
     - `rent_paid: bool = false`
     - `rent_paid_via_sterling: bool = false`
     - `sterling_advance_taken: bool = false`
     - `shift_wages_history: Array[int] = []` (добавлять заработок в `begin_dawn_from_shift()`)
   - **Методы:**
     - `can_afford_rent() -> bool` (`not rent_paid and wallet_cents >= RENT_DUE_CENTS`)
     - `get_rent_shortfall_cents() -> int` (`maxi(0, RENT_DUE_CENTS - wallet_cents)` если `not rent_paid`, иначе `0`)
     - `pay_clara_rent(world: WorldStateStore = null, knowledge: KnowledgeStateStore = null) -> bool`: если `rent_paid` или `wallet_cents < RENT_DUE_CENTS` → `false`; списывает `$4.00`, ставит `rent_paid = true`, `rent_paid_via_sterling = sterling_advance_taken`, повышает `npc_trust[&"clara_hargrove"]` на `+1`, фиксирует `world.set_fact(&"clara_rent_paid", true)` и `knowledge.learn(&"paid_clara_rent")`.
     - `accept_sterling_advance(world: WorldStateStore = null, knowledge: KnowledgeStateStore = null) -> bool`: однократно начисляет `+500¢`, ставит `sterling_advance_taken = true`, пишет объективный факт `world.set_fact(&"took_sterling_advance", true)` и субъективный `knowledge.learn(&"took_sterling_advance")`.
     - `purchase_supply(item_id: StringName, price_cents: int, knowledge: KnowledgeStateStore = null, clue_fact: StringName = &"") -> StringName`: возвращает `&"already_owned"`, `&"no_funds"` или `&"bought"` (строгая целочисленная арифметика центов + `add_pocket_item(item_id)` + `knowledge.learn(clue_fact)`).
     - `get_hand_steadiness_bonus() -> int`: возвращает `1` за `&"flint_tonic"` и `1` за `&"pipe_tobacco"` (используется дальше в Ночах 2–6 при спазмах руки).

### C.2 Полезные покупки Дней 1–2 в городе (чтобы игроку было на что тратить доллары до среды!)
1. **Табак для трубки (`15¢`, `&"pipe_tobacco"`) в салуне «Медный Мул» (`scripts/town/saloon_counter_supplies.gd`):**
   - Монтируется на левом краю барной стойки (рядом с медной плевательницей, не перекрывая стойку Сайласа и стол Фаро; бюджет салуна в `faro_gambling_test.gd` строго сохраняется: `MultiMeshInstance3D >= 14` и `MeshInstance3D < 320`!).
   - Деревянная банка табака и пачка махорочной бумаги: наведение показывает `Куплен: Табак` (неактивно после покупки) или `[E] Купить кисет табака (15¢)` / `[E] Buy Pipe Tobacco Pouch (15¢)`.
   - При покупке через `CampaignState.purchase_supply(&"pipe_tobacco", 15, knowledge, &"bought_pipe_tobacco")` — срабатывает `SFX_CHIP`/`WOOD_KNOCK`, мысль Элиаса о табаке от ночной дрожи.
2. **Чистое керосиновое масло (`35¢`, `&"clean_lamp_oil"`) на крыльце лавки *Miller & Sons* (`scripts/town/town_supply_stands.gd`):**
   - Монтируется аккуратно на деревянном крыльце лавки Миллера у бочек (без изменения `miller_mercantile.glb`!): ящик со штампом `COAL OIL · BC&W`, 2 жестяные канистры и табличка расчёта `35¢`.
   - Днём (`PHASE_DAY_TOWN`) позволяет купить чистое ламповое масло (`35¢`, факт `&"bought_clean_lamp_oil"`). Вне дневной фазы при осмотре отвечает короткой мыслью, что канистры заперты под брезентом.
3. **Реальная ночная отдача в `scripts/office/lamp_life.gd`:**
   - В `_ready()` проверить `CampaignState.has_pocket_item(&"clean_lamp_oil")` (с безопасной проверкой `get_node_or_null("/root/CampaignState")`): при наличии чистого масла коэффициент расхода фитиля мягче (`burn_rate_scale = 0.72` вместо `1.0`, чуть меньше копоти/дрожания), а в отсутствие масла (дефолт во всех существующих юнит-тестах типа `lamp_draft_test.gd`!) поведение остаётся **абсолютно 100% прежним**.

### C.3 Развилка среды (`$4.00` Клары vs `$5.00` Аванс Стерлинга) в Комнате № 4 (`boarding_house_room.gd` + `boarding_room_builder.gd`)
1. В Комнате № 4 (и через `DocumentViewer`) на столе/комоде:
   - **`PayRentEnvelope`** (видна, когда `day_index >= BoardingHouseRoomController.RENT_DAY` и `not campaign.rent_paid`):
     - если денег `>= $4.00`: `[E] Оставить аренду Кларе ($4.00)` → вызывает `campaign.pay_clara_rent(world, knowledge)`, играет шелест бумаги/монет, прячет конверт и показывает тёплую мысль Элиаса;
     - если денег `< $4.00`: `[E] Оставить аренду ($4.00 — не хватает %s)` → показывает мысль с точной нехваткой центов.
   - **`SterlingAdvanceSlip`** (видна у двери/стола, когда `day_index >= BoardingHouseRoomController.RENT_DAY` and `not campaign.rent_paid` and `not campaign.sterling_advance_taken` and `not campaign.can_afford_rent()`):
     - открывает `DocumentViewer` с условиями расписки ревизора Артура Стерлинга (`BC&W`: аванс `$5.00` сейчас под подпись лояльности компании в воскресной сверке; кнопка/выбор или повторное нажатие `[Y]` / `[E]` на бланке — при этом чётко сделать **отдельную интерактивную зону подписи или выбор через `DocumentViewer` / простую подтверждающую клавишу `[Enter]` / повторное `[E]`** только когда открыта именно эта расписка, **не ломая обычное закрытие остальных документов!** Простейший чистый путь без усложнения `DocumentViewer`: два интерактива на столе рядом — `Подписать расписку Стерлинга (+$5.00)` или `Прочесть расписку Стерлинга` + `Подписать (+$5.00)`).
2. **`build_landlady_note_text()` и `CaseNotebook`:**
   - В `boarding_house_room.gd:build_landlady_note_text()` добавлять строку об оплате ТОЛЬКО когда `campaign != null and campaign.rent_paid == true` (когда `rent_paid == false` — текст 100% совпадает с текущим, чтобы `room_calendar_and_note_test.gd` оставался полностью зелёным!).
   - В `CaseNotebook.build_text()` красиво показывать статус постоя (`Оплачено $4.00` / `Стерлинг: долг $5.00` / `Не хватает ...`) и купленные вещи (`Эликсир Флинта`, `Чистое масло 35¢`, `Табак 15¢`).

### C.4 Проверка Рубежа `C`
- Написать `tests/town/campaign_economy_p3_test.gd`:
  - сценарий экономного игрока (День 1–2 тратит умеренно → к Среде `>= $4.00` → платит Кларе, `rent_paid == true`, аванс не берёт);
  - сценарий расточительного игрока (покупает эликсир `25¢`, табак `15¢`, чистое масло `35¢`, проигрывает в Фаро → к Среде `< $4.00` → расписка Стерлинга активна → берёт `$5.00` → платит Кларе с флагом `rent_paid_via_sterling == true` и `WorldState` фактом `took_sterling_advance`);
  - JSON save/load v2 (и обратная совместимость с v1);
  - `LampLife` с `clean_lamp_oil` vs без него;
  - бюджет мешей салуна (`MultiMesh >= 14`, `MeshInstance < 320`) в `faro_gambling_test.gd` не нарушен!
- Снять 4 оконных `1920×1080` кадра (табак у стойки салуна, ящик с маслом у лавки Миллера, конверт аренды/расписка в Комнате № 4, обновлённый карман и статус в `[J]`-тетради) → `.dream-loop/goal_p23_p3/review/03_economy_supplies_rent.jpg` и **осмотреть глазами**.
- Обновить трекер Рубежа `C`.

---

## 7. Рубеж `D` — `P3.3`: Онбординг Ночи 1 (Хэнк у двери, `5 vs 7` на ленте и сквозной проход)

### D.1 Неблокирующий 3-тактный пролог Хэнка Миллера у южной двери (`scripts/office/hank_prologue_briefing.gd`)
- Смонтировать как дочерний узел `HankPrologueBriefing` прямо в `scenes/office/m1_office.tscn` (**НИ ОДНОЙ новой строки в `m1_office_controller.gd`!**).
- **Поведение:**
  - Запускается только на первой смене (`campaign.day_index <= 1`), в фазе `PRE_SHIFT`, сразу после завершения `ShiftArrival` (в headless без явного вызова в тестах — тихо пропускается, чтобы не ломать существующие М1-тесты).
  - Мягкий двойной стук (`board_door.wav`, `-12 dB`) + тёплый отсвет фонаря у щели `SouthDoor` + неблокирующий уличный баннер (по образцу `ServiceShutterEvent`, отдельный `CanvasLayer`), 3 короткие 1890-е реплики (~3.8–4.5 с каждая) живым языком путевого мастера Хэнка Миллера:
    1. *«Эй, Крейн! Это Хэнк со двора. Не забудь про три вещи на этой будке: семафор слева — для живых поездов.»*
    2. *«Бумажная лента у ключа бьёт в точности те же точки и тире, что слышит клопфер — её не обманешь.»*
    3. *«Правую стопку подшивай сразу как сверишь ленту и перо внизу листа. Вернусь к полуночи со сводкой!»* *(связывает игрока с будущим приходом Миллера в `ServiceShutterEvent`)*.
  - **Жёсткие инварианты:**
    - НИКОГДА не блокирует `WASD`, посадку или рейкасты;
    - МГНОВЕННО затухает и убирает свет/баннер при `ShiftDirector.shift_opened`, открытии `DocumentViewer` или если по проводу пошёл живой сигнал (`scheduler.is_playing()` — строгий GDD §7).
  - Вынести публичный метод `trigger_for_test()` + флаг `completed` для автотеста и `first_night_playthrough.gd`.

### D.2 Наглядная сверка ленты `5 vs 7` без знания Морзе (`scripts/telegraph/ui/tape_cadence_ruler.gd` + `scripts/ui/document_viewer.gd` + `scripts/office/night_guidance_controller.gd`)
1. **Святой инвариант `TapeRegisterController`:**
   - `TapeRegisterController` по-прежнему не знает ни одной буквы текста и никогда к нему не прикасается.
2. **Новый чистый хелпер `scripts/telegraph/ui/tape_cadence_ruler.gd` (`TapeCadenceRuler`):**
   - Работает ТОЛЬКО через существующий чистый метод `TapeRegisterController.count_word_groups(events)` (`MARK/GAP`-границы слов и букв, никакой текстовой расшифровки!).
   - Формирует для последней видимой полосы ленты сверхчитаемую механическую линейку-счётчик с рамкой в верхней части `tape_register` (или в заметном заголовке внутри `DocumentViewer`), например:
     - RU: `СЧЁТЧИК ГРУПП ЗНАКОВ (ПОСЛЕДНЯЯ ПОЛОСА):  [ 2 ]   [ 5 ]  знаков на ленте`
     - EN: `MECHANICAL MARK-GROUP COUNTER (LATEST STRIP):  [ 2 ]   [ 5 ]  groups on tape`
   - Благодаря этому любой новичок, видящий на своём бланке `MJ WATCHER` (`2` + `7` букв), при подъёме ленты **за 1 секунду глазами видит расхождение `[ 2 ] [ 5 ]` против `WATCHER (7)`** без единого спойлера и не читая Морзе!
3. **Фикс моноширинного выравнивания ленты в RU (`scripts/ui/document_viewer.gd`):**
   - Проверить отображение `tape_register` в русском языке (`document_viewer.gd:104-106` раньше ставил `PAPER_FONT` ради кириллицы заголовка, из-за чего точки `·`, тире `—` и пробелы-промежутки в самой ленте плыли по ширине!).
   - Сделать аккуратное решение без поломки существующих тестов (`tape_layout_test.gd`, `document_text_scale_test.gd`, `document_viewer_test.gd` — прочитать их предварительно, чтобы не задеть ожидание шрифта!): убедиться, что `·` / `—` / пробелы читаются чётко, с хорошим межсимвольным контрастом и визуально на 100% понятны в `1920×1080`.
4. **Реакция в `NightGuidanceController` + `data/night_guidance/m1_guidance.tres`:**
   - При закрытии `tape_register` на `slot == 2`, пока сессия ждёт подшивки (`AWAITING_COMMIT`) и слово ещё не исправлено, выводить одноразовую тихую мысль Элиаса (с проверкой GDD §7, что провод свободен):
     - RU: *«Пять знаков на бумажной ленте... а моя рука вывела семь. Перо для правки внизу бланка.»*
     - EN: *«Five mark groups on the paper strip... yet my hand wrote seven letters. The amendment pen sits at the foot of the sheet.»*

### D.3 Речевая доводка Фигуры за окном и живой прогон Ночи 1
- В `scripts/office/window_figure_staging.gd:148` заменить современное слово `"Блять..."` на аутентичный ужас 1890-х (проверить все тесты, включая `window_figure_uncanny_test.gd`, чтобы проверялась только непустота и отличие Stage B от Stage A, без жёсткой привязки к старой строке):
  - RU: `"Господи Боже... кто стоит прямо за стеклом?!"`
  - EN: `"Merciful God... who is standing pressed right against the glass?!"`
- Запустить оконный сквозной сценарий:
  `Godot --path . --script tools/first_night_playthrough.gd -- --capture`
  и убедиться, что весь проход Ночи 1 до рассвета проходит без единого сбоя (`0 FAIL`).

### D.4 Проверка Рубежа `D`
- Написать `tests/office/night1_onboarding_p3_test.gd`:
  - `HankPrologueBriefing` не блокирует движение/рейкаст и мгновенно замолкает при открытии линии (`open_line`), открытии документа или запуске Морзе (`Audio Fairness`);
  - `TapeCadenceRuler` при записи чистого `MJ WATER` (MARK/GAP) выдаёт `[ 2 ] [ 5 ]`, не имея доступа ни к одной строке сценария;
  - `WindowFigureStaging` не содержит современных слов из списка `BANNED`.
- Снять 5 оконных `1920×1080` кадров в `.dream-loop/goal_p23_p3/m4_night1/` (пролог Хэнка у южной двери, лента регистра `[ 2 ] [ 5 ]` против копии `MJ WATCHER`, реакция Элиаса, Фигура за окном Ночи 1, лист передачи смены на рассвете) → `.dream-loop/goal_p23_p3/review/04_night1_onboarding_and_figure.jpg` и **осмотреть глазами**.
- Обновить трекер Рубежа `D`.

---

## 8. Рубеж `E` — Финальный интеграционный гейт и отчёт

Выполнить строго по списку после завершения `A–D`:
1. `Godot --headless --path . --import` (exit `0`).
2. `.venv-tools\Scripts\gdlint.exe scripts/` (**0 ошибок**) + проверка числа строк во всех изменённых/новых файлах `scripts/` (строго `< 1000` строк!).
3. Прогнать **все 20 фокусных сьютов (`0 FAIL` в каждом)** и сохранить сводку в `.dream-loop/goal_p23_p3/checks.txt`:
   - `tests/town/sheriff_office_test.gd` *(новый)*
   - `tests/town/campaign_economy_p3_test.gd` *(новый)*
   - `tests/office/night1_onboarding_p3_test.gd` *(новый)*
   - `tests/town/block2_notebook_and_economy_test.gd`
   - `tests/town/chapel_interior_test.gd`
   - `tests/town/chapel_access_test.gd`
   - `tests/town/black_creek_chapel_test.gd`
   - `tests/town/door_knock_delay_test.gd`
   - `tests/town/creek_escape_test.gd`
   - `tests/town/room_calendar_and_note_test.gd`
   - `tests/town/block4_wave1_cast_test.gd`
   - `tests/town/block4_5_living_cast_test.gd`
   - `tests/town/black_creek_phase4_dressing_test.gd`
   - `tests/town/faro_gambling_test.gd`
   - `tests/town/m2a_street_traversal_test.gd`
   - `tests/events/window_figure_uncanny_test.gd`
   - `tests/audio/fairness_gate_test.gd`
   - `tests/telegraph/tape_register_test.gd`
   - `tests/office/lamp_draft_test.gd`
   - `tests/guidance/night_guidance_test.gd`
4. Прогнать **6 headless boot smoke** (`--quit-after 120`, `0 SCRIPT ERROR` и `0 SHADER ERROR`):
   - `res://scenes/office/m1_office.tscn`
   - `res://scenes/town/black_creek_exterior.tscn`
   - `res://scenes/town/interiors/boarding_house_room.tscn`
   - `res://scenes/town/interiors/copper_mule_saloon.tscn`
   - `res://scenes/town/interiors/chapel_interior.tscn`
   - `res://scenes/town/interiors/sheriff_office.tscn`
5. Оконный сквозной проход Ночи 1: `tools/first_night_playthrough.gd -- --capture` (`0 FAIL`).
6. Сверить `SHA-256` всех 5 защищённых `.glb` с исходными значениями.
7. Обновить трекер в `docs/plans/next/GOAL_P2_3_SHERIFF_AND_P3_CORE.md` (все 5 строк → `[x] DONE`), **остановиться без коммита и без сборки архива** и выдать владельцу честный итоговый отчёт на русском с кликабельными `file:///` ссылками на все 4 обзорных листа и `.dream-loop/goal_p23_p3/checks.txt`.
