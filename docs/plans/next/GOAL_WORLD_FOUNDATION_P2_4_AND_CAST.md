# FORM 19 — Автономный `/goal` план: Фундамент мира Блэк-Крик, Салун, все 9 интерьеров (`P2.1 + P2.2 + P2.4`) и единый стандарт 3D-персонажей (`10 / 10`)

> **Назначение документа:** единое самодостаточное техническое задание для длительного автономного прогона (`/goal`), чтобы полностью отработать физический и визуальный фундамент Блэк-Крика (апрель 1890) **до** перехода к квестам Акта I и Ночам 2–3 (`P4`).
> **Опорные правила и библии:**
> - [`AGENTS.md`](../../../AGENTS.md)
> - [`docs/AGENT_RULES.md`](../../AGENT_RULES.md)
> - [`docs/plans/next/ACTIVE_ROADMAP.md`](./ACTIVE_ROADMAP.md)
> - [`docs/art/BLACK_CREEK_1890_VISUAL_PRODUCTION_BIBLE.md`](../../art/BLACK_CREEK_1890_VISUAL_PRODUCTION_BIBLE.md) (§1–§6)
> - [`docs/art/TRIPO_PSX_CAST_CATALOG_RU.md`](../../art/TRIPO_PSX_CAST_CATALOG_RU.md) (v2.1)
> - [`docs/design/FORM19_MASTER_CREATIVE_AND_CAST_BIBLE.md`](../../design/FORM19_MASTER_CREATIVE_AND_CAST_BIBLE.md)
> - [`docs/plans/SESSION_HANDOVER_2026-12-01.md`](../SESSION_HANDOVER_2026-12-01.md)

---

## 1. Определение цели и критерий готовности (`Definition of Done`)

Агент последовательно, без пропуска этапов и с обязательной покадровой сверкой `before / after`, доводит до живого игрового стандарта весь фундамент города:

1. **Рубеж A — Живой ремесленный слой Салуна «Медный Мул» (`P2.1`, завершение):**
   - Настольный спиннер **«Серебряная Шпора» (*The Silver Spur*)** на правом подиуме стойки, латунная клетка **Chuck-a-Luck** с 3 костями на круглом столе, настенное колесо **Big Six** в азартном алькове, живой музыкальный угол (ноты на пюпитре пианино, подсвечники и интерактивный **Symphonion** с мягким вальсом, приглушаемым в диалогах и Фаро), лёгкое качание/отзыв створок *batwing* и тёплое янтарное свечение витрин салуна со стороны Главной улицы в `DAY_CLEAR` и `DUSK`.
2. **Рубеж B — Входимые интерьеры № 6 и № 7 (`miller_mercantile.tscn` + `bcw_assay_office.tscn`):**
   - Лавка и Почта *Miller & Sons* + Контора `BC&W` и Пробирная по историческому канону Колорадо 1890 г., с живым дневным входом, чистыми точками возврата на крыльцо, PBR-текстурами `256×256 NEAREST`, MultiMesh-батчингом и 5 интерактивными точками в каждом помещении.
3. **Рубеж C — Входимые интерьеры № 8 и № 9 (`chronicle_print_shop.tscn` + `crane_clinic.tscn` — завершение `9 / 9` зданий):**
   - Типография *The Black Creek Chronicle* (печатный станок, кассы литер, сушка оттисков, расшатанная половица у пресса) + закрытая Врачебница д-ра Артура Крейна 1885 г. (пыльные лучи сквозь ставни, простыни на кушетке и кресле, аптечный шкаф, пробирки с рыжим осадком и Медкнига 1885 г. — Якорь № 1), открываемая по ключу Клары (`heard_clara_clinic_key`) или с Дня 3 при сохранении закрытого стука до этого момента.
4. **Рубеж D — Завершение 4-зонного экстерьера Главной улицы *RDR1 × RDR2* (`P2.2`):**
   - Аудит порогов/крылец всех 4 новых входимых фасадов (ступеньки, почтовые/промышленные детали у входов без плавающих мешей), визуальный шов *Annesburg × Strawberry* (деревянный водоотводный жёлоб и рыжий дренажный след `Yellow Boy` от ворот `MJ` к ручью), тёплый оконный свет в `DUSK` / `DAWN` у жилых и торговых зданий при тёмных ставнях врачебницы.
5. **Рубеж E — Персонажи и 30 fps анимации: перевод оставшихся 4 готовых моделей (`father_matteo`, `jed_mercer`, `hank_miller`, `arthur_sterling`) на единый стандарт (`10 / 10` живых 3D NPC):**
   - Вывод всех четырёх моделей, уже лежащих в `.dream-loop/npc_sources/tripo_bank/`, на принятый пайплайн **23 кости Humanoid UAL · `30 fps LINEAR` · узкие плечи 1890-х без `fix_silhouette`-раздувания «рамы» · плоские стопы на земле · пропы на `BoneAttachment3D` · живые RU/EN-диалоги «Живого кино»**:
     - **Отец Маттео** в `chapel_interior.tscn` (полный диалог `matteo_day1.tres` вместо однострочной реплики);
     - **Джед Мерсер** у депо днём (`jed_day1.tres`, блокнот депеш в руках);
     - **Хэнк Миллер** у путевого края депо днём (`hank_day1.tres`, латунный ж/д фонарь);
     - **Артур Стерлинг** в `bcw_assay_office.tscn` за столом ревизора (`sterling_day1.tres`, кожаная папка/реестр).
6. **Рубеж F — Финальный гейт, пересъёмка 6 обзорных листов `1920×1080` и остановка на визуальной приёмке.**

**Цель считается выполненной (`DONE`), ТОЛЬКО когда одновременно выполнены ВСЕ условия:**
- Все 6 рубежей (`A`–`F`) отмечены `[x]` **после явного визуального одобрения владельца**;
- `Godot --headless --path . --import` завершается с кодом `0`;
- `.venv-tools\Scripts\gdlint.exe scripts/` выдаёт **строго `0` ошибок** (каждый `.gd` в `scripts/` ≤ `120` символов в строке и **`< 1000` строк**);
- Все **10 сцен** проходят headless boot smoke (`--quit-after 120`) с `0 SCRIPT ERROR` и `0 SHADER ERROR`:
  1. `scenes/office/m1_office.tscn`
  2. `scenes/town/black_creek_exterior.tscn`
  3. `scenes/town/interiors/boarding_house_room.tscn`
  4. `scenes/town/interiors/copper_mule_saloon.tscn`
  5. `scenes/town/interiors/chapel_interior.tscn`
  6. `scenes/town/interiors/sheriff_office.tscn`
  7. `scenes/town/interiors/miller_mercantile.tscn`
  8. `scenes/town/interiors/bcw_assay_office.tscn`
  9. `scenes/town/interiors/chronicle_print_shop.tscn`
  10. `scenes/town/interiors/crane_clinic.tscn`
- Все существующие городские, NPC, Фаро, экономические и M1-онбординг сьюты + 5 новых TDD-сьютов фундаментного плана проходят с **`0 FAIL`**;
- `SHA-256` всех **9 защищённых `.glb`** файлов совпадает 1-в-1;
- В `.dream-loop/goal_world_foundation/review/` лежат и перепроверены **6 обзорных листов `1920×1080`** (`01_saloon_craft.jpg` .. `06_cast_animations_motion.jpg`) + итоговая сводка `.dream-loop/goal_world_foundation/checks.txt`;
- Если инструмент предпросмотра не передаёт изображения агенту — **НЕ ставить `DONE` вслепую**: оставить статус `[~] РЕАЛИЗОВАН, ВИЗУАЛЬНАЯ ПРОВЕРКА ОТКРЫТА` и остановиться на визуальном чекпоинте;
- **НЕ делались** `git commit`, `git reset`, `git checkout --`, `git stash`, `git clean`, `git add -A`, экспорт и `.zip`-упаковка.

---

## 2. Трекер прогресса (ОБЯЗАТЕЛЬНО обновлять после каждого рубежа)

| Рубеж | Статус | Что сделано / проверено | Кадры `review/` | Логи / заметки |
| :--- | :--- | :--- | :--- | :--- |
| **A. `P2.1` Живой ремесленный слой Салуна** | `[x] DONE — 2026-12-02` | Шпора, Chuck-a-Luck, Big Six, ноты, Symphonion с приглушением и створки на петлях. 6/6 сьютов, 1180 PASS; импорт, линт и smoke exit 0. | `.dream-loop/goal_world_foundation/review/01_saloon_craft.jpg` | Первый проход: одинаковые камеры; 7 before и 7 after, 1920×1080. `a-*.log`. Версия после замечаний: Big Six смещено от абажура; кадр 03 переснят. |
| **B. `P2.4` Интерьеры № 6–7 (`miller_mercantile` + `bcw_assay_office`)** | `[x] DONE — 2026-12-02` | Дневной вход, 10 интеракций, покупка масла и возврат на проверенные крыльца. 6/6 сьютов, 1160 PASS; 2/2 smoke, импорт и линт exit 0. | `.dream-loop/goal_world_foundation/review/02_mercantile_and_assay.jpg` | `b-*.log`; 6 оконных кадров. Предпросмотр не передал изображение агенту. Версия после замечаний: латунная рамка HUD, заполненный задний стеллаж, тёмный сургуч и крупнее сейф. |
| **C. `P2.4` Интерьеры № 8–9 (`chronicle_print_shop` + `crane_clinic`)** | `[x] DONE — 2026-12-02` | Пресс с маховиком, подшивка, расшатанная половица; закрытая врачебница, пробы и медкнига P01/W. Проверены 10 лучей, ключ/День 3 и стук в 4 фазах. 5/5 сьютов, 206 PASS; 2/2 smoke, импорт и линт exit 0. | `.dream-loop/goal_world_foundation/review/03_chronicle_and_clinic.jpg` | `c-*.log`; 6 оконных кадров, включая открытую медкнигу. Версия после замечаний: открытая рама станка и новый ракурс 3/4. Принятые кадры врачебницы сохранены. |
| **D. `P2.2` Полировка 4 зон улицы *RDR1 × RDR2*** | `[x] DONE — 2026-12-02` | Оформлены четыре порога, непрерывный сток от MJ, свет фасадов на рассвете и в сумерках при тёмной врачебнице. 5/5 сьютов, 1096 PASS; линт и smoke exit 0. | `.dream-loop/goal_world_foundation/review/04_town_architecture_4zones.jpg` | `d-*.log`; 5 пар кадров с неизменными камерами. Владелец одобрил лист 04; после первой приёмки лист и улица не изменены. |
| **E. Персонажи и 30 fps анимации (`10 / 10` живой каст)** | `[x] DONE — 2026-12-02` | Четыре 23-костных рига, 4 пропа, 12 новых клипов 30 fps LINEAR и 4 ветвящихся диалога RU/EN. Прежние 25 клипов неизменны. 6/6 сьютов, 1458 PASS. | `.dream-loop/goal_world_foundation/review/05_cast_10_lineup_and_portraits.jpg` · `06_cast_animations_motion.jpg` | `e-*.log`; 8 ростовых/портретных и 12 кадров поз. Версия после замечаний: локальная коррекция атласов, посадка четырёх пропов, три высоты папки Стерлинга. Сьют каста: 141 PASS. |
| **F. Финальный гейт (10 smoke, регресс, SHA-256, чекпоинт)** | `[x] DONE — 2026-12-02` | После замечаний: 30/30 целевых сьютов, 2481 PASS; 10/10 smoke, 0 SCRIPT/SHADER ERROR; SHA-256 9/9; импорт и линт exit 0. | Все 6 листов `1920×1080` + `.dream-loop/goal_world_foundation/checks.txt` | Листы 01, 02, 03, 05, 06 пересняты. Лист 04 принят и сохранён. Владелец лично осмотрел и полностью принял все шесть итоговых листов (01–06) 2026-12-02. |

---

## 3. Среда, инварианты и жёсткие ограничения

### 3.1 Инструменты Windows PowerShell 5.1
- **Цепочки команд:** НИКОГДА не используй `&&` (в PowerShell 5.1 запрещено) — соединяй шаги через `; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }`.
- **Godot 4.7.1:** `& "C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"`
- **Blender 5.2.2 LTS:** `& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"`
- **Python venv:** `.venv-tools\Scripts\python.exe`
- **Lint (`gdlint`):** `.venv-tools\Scripts\gdlint.exe scripts/` (обязательно `0` ошибок; тесты и тулы в `tests/`/`tools/` линтить не нужно).
- **Импорт ассетов:** после добавления или пересборки любого `.glb`, `.tscn`, `.tres`, текстуры или `class_name` обязательно выполняй `--headless --audio-driver Dummy --path . --import`.

### 3.2 Запреты, Scope Lock и защита моделей (`SHA-256`)
- **Никогда не запускай `graphify`** в этом проекте.
- **Git:** запрещены `git reset`, `git checkout --`, `git stash`, `git clean`, `git add -A`, любые коммиты и откат незакоммиченных изменений владельца.
- **Сборка:** не запускай экспорт и `tools/package_windows_beta.py`.
- **Пансион Харгроув (`hargrove_house_1890.glb`, `hargrove_common_1890.glb`, `boarding_house_room.tscn`)** — архитектура и свет приняты; не переделывать.
- **Защищённые 9 `.glb` (в начале сессии снять `Get-FileHash -Algorithm SHA256`, в конце сверить 1-в-1):**
  1. `assets/models/npc/silas_vance.glb`
  2. `assets/models/npc/clara_hargrove.glb`
  3. `assets/models/npc/old_amos.glb`
  4. `assets/models/npc/barnaby_flint.glb`
  5. `assets/models/npc/sheriff_boone.glb`
  6. `assets/models/npc/ruby_delacroix.glb`
  7. `assets/models/town/hargrove_house_1890.glb`
  8. `assets/models/town/chapel_steeple.glb`
  9. `assets/models/town/stone_calaboose.glb`

### 3.3 Бюджеты строк `gdlint` (строго `< 1000` строк на файл!)
Несколько ключевых скриптов уже вплотную к лимиту:
- `scripts/office/m1_office_controller.gd` (`994 / 1000`) — **НЕ ТРОГАТЬ.**
- `scripts/town/copper_mule_saloon.gd` (`944 / 1000`) — **НЕ раздувать!** Весь новый обвес Рубежа A выноси в новый хелпер `scripts/town/saloon_hall_props.gd`, оставив в `copper_mule_saloon.gd` одну строку подключения в `_ready()`.
- `scripts/town/town_architecture_builder.gd` (`939 / 1000`) — **НЕ раздувать!** Пороги/дренаж `Yellow Boy`/окна Рубежа D выноси в `scripts/town/town_exterior_foundation_polish.gd`, подключая 1–2 строками.
- `scripts/town/black_creek_exterior.gd` (`855 / 1000`) — **НЕ раздувать!** Маршрутизацию дневных дверей и спауны крылец выноси в `scripts/town/town_interior_doors.gd`, чтобы `black_creek_exterior.gd` оставался `< 870` строк.
- Все новые файлы `*_furnishings.gd` и контроллеры интерьеров держать в рамках `120–450` строк.

### 3.4 Контракты ядра, звука, освещения и дверей
- **`WorldState` vs `KnowledgeState`:** все осмотренные книги/отчёты/зацепки в интерьерах и диалогах записываются ТОЛЬКО в `KnowledgeState`, никогда в `WorldState`.
- **`InteractionController.cursor_mode`:** `true` только при `player.seated_station_mode == true`.
- **Локализация и эпоха 1890-х:** 100% двуязычность RU + EN через `GameLocale.pick(ru, en)`; ноль современного сленга (строго сверять по `BANNED` в `tests/town/block4_wave1_cast_test.gd:5`); UTF-8 без BOM, концы строк `LF`.
- **Рендер-бюджет интерьеров:** максимум **2** источника света с `shadow_enabled = true` на помещение; на стекле/мелких деталях `cast_shadow = SHADOW_CASTING_SETTING_OFF`; однотипные мелкие объекты батчить в `MultiMeshInstance3D`; PBR-текстуры с `TEXTURE_FILTER_NEAREST_WITH_MIPMAPS`; никаких «белых квадратиков» с голым `Label3D` (все печатные формы/вывески/наклейки через PNG-атласы и `PeriodPrintSurface`).
- **Контракт стука дверей (`tests/town/door_knock_delay_test.gd`):**
  - Двери `&"mercantile_door"`, `&"assay_door"`, `&"chronicle_door"` открывают соответствующие сцены интерьеров **ТОЛЬКО** при `campaign.phase == CampaignStateStore.PHASE_DAY_TOWN`. Во всех остальных фазах (`PHASE_NIGHT`, `PHASE_NIGHT_APPROACH`, `PHASE_DAWN_WALK`, `PHASE_DUSK`) обязан срабатывать прежний пространственный стук `TownDoorReplies.get_reply(id, phase)` без перехода сцены!
  - Дверь `&"clinic_door"` открывает `crane_clinic.tscn` **ТОЛЬКО** при `campaign.phase == CampaignStateStore.PHASE_DAY_TOWN` и наличии доступа (`knowledge.knows(&"heard_clara_clinic_key")` или `campaign.day_index >= 3`); иначе звучит прежний стук про закрытую с ноября 1885 г. врачебницу (`"Никто не откликается... с ноября восемьдесят пятого..."`).
- **Аудит лицензий:** при добавлении/изменении скачанных материалов или шрифтов обязательно обновлять `docs/third_party_assets.md`.

---

## 4. Рубеж `A` — `P2.1`: Завершение живого ремесленного слоя Салуна «Медный Мул»

1. **Захват baseline (`before`):** до любых изменений в зале снять 6 оконных кадров `1920×1080` в `.dream-loop/goal_world_foundation/before/saloon/` с фиксированными камерами: подиум «Серебряной Шпоры», круглый стол `Chuck-a-Luck`, азартный альков, угол пианино + `Symphonion`, дверной проём *batwing* и вид фасада салуна с Главной улицы (`DAY_CLEAR` + `DUSK`).
2. **Создать `scripts/town/saloon_hall_props.gd`** (≤ 400 строк) и подключить одной строкой в `copper_mule_saloon.gd`:
   - **«Серебряная Шпора» (*The Silver Spur Bar Spinner*)** точно на подготовленном подиуме `Silver Spur mount` (`Vector3(4.18, 1.14, 3.75)`): корпус из красного дерева/ореха, латунное вертикальное колесо со спицами и секторами, деревянная ручка спуска сбоку и верхний указатель-флажок (`Interactable` — прокрутка колеса с сухой механической трещоткой на шине `Foley` + информативная реплика; не перекрывает стойку табака и стаканы `SaloonBarService`).
   - **Chuck-a-Luck** на круглом зелёном сукне (`Vector3(-3.58, 0.87, -0.89)`): латунная проволочная клетка-"песочные часы" в поворотной скобе + 3 костяных кубика + печатная табличка разметки `1–6` под клеткой (`Interactable` — короткий осмотр правила игры).
   - **Колесо Big Six** на западной стене азартного алькова (`x ≈ -5.24`, аккуратно разведено по `z`/`y` с рамками `Silver Spur broadside` и `Imported beers broadside`, без пересечений).
   - **Живой музыкальный угол (`Vector3(-2.9, 0, 5.93)` + тумба `Symphonion` `Vector3(-1.68, 0.48, 5.97)`):** печатный нотный лист на пюпитре, пара латунных подсвечников с крошечными фитильками (`cast_shadow = OFF`) и резная шкатулка *Symphonion* с металлическим диском и `Interactable` (вкл/выкл негромкого периода 1890-х механического вальса через существующий сэмпл или мягкий процедурный тембр на `Ambience`, автоматически затухает на время диалога и Фаро).
   - **Движение створок *batwing* и порог:** лёгкое дыхание сквозняка на створках дверей-бабочек (`±3–4°` синусоида по оси петель, `DoorwayBarrier` сохранён на месте) + проверка тёплой глубины входа/витрин с улицы в `DAY_CLEAR` и `DUSK`.
   - **Сохранить бюджеты `tests/town/copper_mule_saloon_stability_test.gd`:** не добавлять `PCSS`/лишние `SpotLight` с тенями, не ломать Фаро Руби и бар Сайласа.
3. **TDD и кадры:**
   - Написать `tests/town/saloon_craft_foundation_test.gd` (монтаж всех 4 узлов без наложения коллизий, отсутствие новых shadow lights, запуск и пауза *Symphonion*, взаимодействие со «Серебряной Шпорой» и *Chuck-a-Luck* в RU + EN).
   - Переснять 6 оконных кадров `after` теми же камерами и склеить лист `.dream-loop/goal_world_foundation/review/01_saloon_craft.jpg` (`1920×1080`).

---

## 5. Рубеж `B` — `P2.4`: Входимые интерьеры № 6 и № 7 (`miller_mercantile.tscn` и `bcw_assay_office.tscn`)

Перед сборкой создай чистый маршрутизатор `scripts/town/town_interior_doors.gd`, вынеся туда из `black_creek_exterior.gd` переход в дневные интерьеры и точные проверенные точки возврата на крыльца (проверь, что ни одна точка не стоит внутри `StaticBody3D` коллизий фасадов или крыльцовых опор):
- `&"mercantile_porch"` → рядом с входом `MillerMercantile` (`(-18, 0, 41)`), чистая точка на переднем настиле **`Vector3(-18.0, 0.31, 33.85)`** взгляд на север к улице (заведомо в стороне от `MillerOilStand` на `(-21.21, 0.30, 33.74)` и двери `z ≈ 34.99`);
- `&"assay_porch"` → у входа `CompanyAssayOffice` (`(+14, 0, 8)`), точка на северном тротуаре **`Vector3(14.0, 0.31, 13.85)`** взгляд на юг;
- `&"chronicle_porch"` → у входа `ChroniclePrintShop` (`(-13, 0, 8.5)`), точка на северном тротуаре **`Vector3(-13.0, 0.31, 14.05)`** взгляд на юг;
- `&"clinic_porch"` → у входа `CraneClinic` (`(+15, 0, 40.5)`), точка на крыльце **`Vector3(15.0, 0.31, 34.75)`** взгляд на север.
- Обнови `should_show_sunny_morning_thought()` и `_returned_from_interior` в `black_creek_exterior.gd` через общий список крылец в `town_interior_doors.gd`, чтобы выход из любого нового интерьера не перезапускал утреннюю мысль.

Построй оба интерьера по выверенному образцу [sheriff_office.tscn](../../../scenes/town/interiors/sheriff_office.tscn) и [sheriff_office.gd](../../../scripts/town/sheriff_office.gd) (`PSXPresentationHost` с `SALOON_WARM`, `WorldEnvironment`, `Player`, `DocumentViewer`, `PauseMenu`, `DawnWalkThoughts`, `CaseNotebookToast`, клавиша `[J]`, RU + EN, `wood_saloon`/`stone` теги шагов, ≤ 2 shadow lights, MultiMesh, `256×256 NEAREST` PBR):

### B.1 Интерьер № 6 — Лавка и Почта *Miller & Sons* (`miller_mercantile.tscn`)
- **Файлы:** `scenes/town/interiors/miller_mercantile.tscn`, `scripts/town/miller_mercantile.gd`, `scripts/town/miller_mercantile_furnishings.gd`, плюс `.tres` документы в `data/town/` (`miller_supply_ledger.tres`, `miller_postal_notice.tres`).
- **Объём (`7.6 × 10.0 × 3.4 м`):**
  - Передняя стена с широкой витриной и косым дневным светом на деревянный пол (`SALOON_WARM`, 1 теневой дневной `SpotLight3D` + 1 теневая керосинка на прилавке; без пересвета);
  - **Зона лавки (запад и центр):** длинный прилавок с медными чашечными весами и кассой, за ним стеллажи с консервными банками, тюками ткани, стеклянными банками леденцов (`MultiMesh`), мешками муки/кофе и бочками у порога; сбоку чугунная печь с трубой;
  - **Зона почты *U.S. Post Office* (восток/угол):** перегородка-окошко с латунной решёткой, деревянный шкаф с ячейками сортировки писем `A–Z`, мешок почты `U.S. MAIL` и почтовый штемпель;
  - **Выкладка чистого керосина (`35¢`):** на прилавке канистры с табличкой — покупка работает через тот же `CampaignState.purchase_supply(&"clean_lamp_oil", 35, ...)` с живым обновлением HUD и фактом `&"bought_clean_lamp_oil"`, что и стенд на крыльце!
- **Минимум 5 интерактивных точек:** Торговая книга лавки Миллера, Почтовая стойка расписания и посылок из Пайнкреста/Денвера, Прилавок чистого масла (`35¢`), Доска объявлений лавки, Выход на крыльцо (`&"mercantile_porch"`).

### B.2 Интерьер № 7 — Контора `BC&W` и Пробирная (`bcw_assay_office.tscn`)
- **Файлы:** `scenes/town/interiors/bcw_assay_office.tscn`, `scripts/town/bcw_assay_office.gd`, `scripts/town/bcw_assay_furnishings.gd`, плюс `.tres` документы (`assay_water_report_1885.tres`, `paymaster_wage_ledger.tres`).
- **Объём (`6.8 × 9.4 × 3.6 м`):**
  - Холодный корпоративный контраст против деревянной лавки: кирпичные пилястры (`brick_albedo`), тёмный ореховый вайнскот, высокие арочные фасадные окна;
  - **Передний зал:** деревянная барьерная решётка и кассовое окно кассира (**`PAYMASTER · WAGES`**) + тяжёлый чугунный сейф компании *Hall's Safe & Lock* + вывешенная на стене цветная **Карта участка 1885 г. и ветки `MJ`**;
  - **Пробирная (ассайерский стол):** аналитические весы под стеклянным колпаком, тигли, образцы руды и пронумерованные склянки пробы воды из штрека № 4 с рыжим осадком;
  - **Кабинет ревизора (задняя часть, место Артура Стерлинга для Рубежа E):** массивный ореховый стол, запечатанный графин привозной родниковой воды, конторские бланки аванса `$5.00` и зелёная суконная лампа.
- **Минимум 5 интерактивных точек:** Отчёт пробирной 1885 г. по руде и воде, Настенная карта участка, Журнал кассира (тарифы смен `$1.75` и заметка о вычетах), Сейф компании (реплика Элиаса), Выход на тротуар (`&"assay_porch"`).

- **TDD и кадры:** `tests/town/mercantile_and_assay_test.gd` (загрузка обеих сцен, 5/5 лучей и документов в RU/EN, покупка масла в лавке синхронизирует HUD, вход/выход с главной улицы без поломки `door_knock_delay_test.gd`) + 6-кадровый лист `.dream-loop/goal_world_foundation/review/02_mercantile_and_assay.jpg` (`1920×1080`).

---

## 6. Рубеж `C` — `P2.4`: Входимые интерьеры № 8 и № 9 (`chronicle_print_shop.tscn` и `crane_clinic.tscn` — завершение `9 / 9`)

### C.1 Интерьер № 8 — Типография *The Black Creek Chronicle* (`chronicle_print_shop.tscn`)
- **Файлы:** `scenes/town/interiors/chronicle_print_shop.tscn`, `scripts/town/chronicle_print_shop.gd`, `scripts/town/chronicle_print_furnishings.gd`, `.tres` документы (`chronicle_archive_oct1885.tres`, `bellamy_editorial_notes.tres`).
- **Объём (`5.4 × 8.8 × 3.2 м`):**
  - Вытянутый зал с охотничье-зелёными наличниками витрины, пятнами типографской краски у пресса, наклонные шрифт-кассы с металлическими ячейками (`MultiMesh`), натянутые под балками верёвки с висящими пробными листами газеты, бочонок краски с валиком, захламлённый стол редактора с козырьком и **видимая слегка приподнятая сосновая половица рядом со станком** (физический задел под Якорь № 2 Акта II, без преждевременного спойлера текста гранки).
- **Минимум 5 интерактивных точек:** Ручной печатный станок, Архивная подшивка *Chronicle* (октябрь 1885 г.), Заметки редактора Беллами, Осмотр расшатанной половицы у пресса, Выход на тротуар (`&"chronicle_porch"`).

### C.2 Интерьер № 9 — Закрытая Врачебница д-ра Артура Крейна (`crane_clinic.tscn`)
- **Файлы:** `scenes/town/interiors/crane_clinic.tscn`, `scripts/town/crane_clinic.gd`, `scripts/town/crane_clinic_furnishings.gd`, `.tres` документ (`crane_medical_casebook_1885.tres`).
- **Объём (`6.4 × 8.2 × 3.1 м`):**
  - Тихий полумрак 1885 г.: косые узкие полосы пыльного дневного света сквозь полузакрытые ставни (`GPUParticles3D` пылинки только вне headless; максимум 2 теневых света), белые полотняные чехлы-простыни на смотровой кушетке и кресле, ореховый аптечный шкаф с кобальтовыми/янтарными склянками (`MultiMesh`), эмалированный умывальник и лоток, дубовый стол Артура Крейна с остановившимися часами, **пробирки 1885 г. с рыжим медным осадком** и **Медкнига 1885 г. (Якорь № 1)**.
- **Доступ и 5 интерактивных точек:**
  - До `heard_clara_clinic_key` (и до Дня 3) вход с улицы отвечает прежним стуком про 1885 год; при наличии доступа открывается внутрь.
  - Внутри: Медкнига д-ра Крейна 1885 г. (запись о симптомах шахтёров `P01/W` — судороги и тяжёлый привкус воды), Склянки анализа воды 1885 г., Аптечный шкаф, Накрытый чехлом смотровой стол, Выход на крыльцо (`&"clinic_porch"`).

- **TDD и кадры:** `tests/town/chronicle_and_clinic_test.gd` (обе сцены, все интеракции, блокировка врачебницы без ключа Клары до Дня 3 и открытие с ключом/Днём 3, сохранение `door_knock_delay_test.gd`) + 6-кадровый лист `.dream-loop/goal_world_foundation/review/03_chronicle_and_clinic.jpg` (`1920×1080`).

---

## 7. Рубеж `D` — `P2.2`: Завершение 4-зонной архитектуры и атмосферы Главной улицы *RDR1 × RDR2*

1. **Захват baseline (`before`):** до правок улицы снять 4 фиксированных кадра `1920×1080` в `.dream-loop/goal_world_foundation/before/street/` (общий вид Главной улицы, пороги Миллера/BC&W/Типографии/Врачебницы, угол ворот `MJ` и ручья, вид улицы в сумерках `PRESET_DUSK`).
2. **Создать `scripts/town/town_exterior_foundation_polish.gd`** (≤ 320 строк) и смонтировать в `town_architecture_builder.gd` без нарушения лимита 1000 строк:
   - **Пороги и витрины 4 новых входимых зданий:** почтовый ящик/весы у крыльца Миллера, латунная дощечка и чугунный скребок у Конторы `BC&W`, газетная стойка у Типографии, запылённые ступени и цепная табличка у Врачебницы; сверить стыки дверей и ступеней (ноль парения и клиппинга).
   - **Шов *Annesburg × Strawberry* (`MJ` → Ручей):** собрать деревянный водоотводный жёлоб и визуальный рыжий осадок `Yellow Boy` на земле от участка за воротами `MJ` к северному обрезу ручья (`Vector3(21..44, ..., -26..-22)`), чтобы игрок глазами считывал путь загрязнения воды.
   - **Сумерки и рассвет (`DUSK` / `DAWN`):** проверить и донастроить подсветку фасадных окон активных зданий (`Салун`, `Лавка Миллера`, `Контора BC&W`, `Типография`, `Шерифский офис`, `Пансион Харгроув`) через `town_oil_flame`, оставив `CraneClinic` мёртвой и тёмной.
   - **Защита старых контрактов:** не сдвигать столбы, провода, вывески и точку Шерифа Буна; сохранить 100% зелёными `black_creek_phase4_dressing_test.gd` и `m2a_street_traversal_test.gd`.
3. **TDD и кадры:** `tests/town/town_exterior_foundation_test.gd` + 6-кадровый `before / after` лист `.dream-loop/goal_world_foundation/review/04_town_architecture_4zones.jpg` (`1920×1080`).

---

## 8. Рубеж `E` — Персонажи и 30 fps анимации: перевод оставшихся 4 моделей (`father_matteo`, `jed_mercer`, `hank_miller`, `arthur_sterling`) на единый стандарт (`10 / 10`)

> **Важное правило:** 6 уже принятых моделей (`silas_vance`, `clara_hargrove`, `old_amos`, `barnaby_flint`, `sheriff_boone`, `ruby_delacroix`) **НЕ ТРОГАТЬ** (проверены SHA-256). В работе — строго 4 модели, чьи 2K исходники уже лежат в `.dream-loop/npc_sources/tripo_bank/` (`father_matteo`, `jed`, `hank`, `sterling`).

1. **Глаза, статический A-pose FBX и 23-костный Humanoid UAL авто-риг (без «огромной рамы»):**
   - Экспортировать статические A-pose FBX для `father_matteo`, `jed`, `hank`, `sterling` из `tools/build_psx_npc_v3.py --export-static-fbx` (проверив и восстановив ясные глаза/белки у `hank` и `sterling`, а также незатенённость глаз у `jed` и `father_matteo`, чтобы не было пустых чёрных глазниц).
   - Добавить точные замеры `RIG_HINTS` для всех четырёх фигур в `tools/autorig_psx_npc_ual.py` и собрать новые `.glb` на 23 костях `DEF-*`:
     - **Критично против «огромной рамы»:** `retarget/bone_map = ual_rigify_bone_map.tres`, **`fix_silhouette` отключён**, `shoulder_x` снят строго по узкому анатомическому плечу 1890-х;
     - `neck`/`head` `bone_roll == 0.0`, подошвы строго на `Z_min == 0.0`, ≤ 1800 треугольников, `256×256 NEAREST` Bayer-атлас, запечённый vertex AO.
   - Настроить `.glb.import` через `tools/configure_npc_humanoid_imports.gd` с сохранением существующих UID (`father_matteo.glb.import`, `jed_mercer.glb.import`, `hank_miller.glb.import`, `arthur_sterling.glb.import`).
2. **4 физических пропа на `BoneAttachment3D` (`tools/build_npc_props_glb.py` → `assets/models/props/npc/`):**
   - `prop_matteo_breviary.glb` — небольшой чёрный кожаный требник с латунным тиснением креста (`LeftHand`);
   - `prop_jed_pad.glb` — тонкий телеграфный блокнот депеш с карандашом (`LeftHand`);
   - `prop_hank_lantern.glb` — латунный ж/д обходной фонарь со стеклянной колбой (`LeftHand`);
   - `prop_sterling_folio.glb` — тёмная кожаная папка-реестр с латунной застёжкой (`LeftHand`).
3. **12 новых авторских клипов `30 fps LINEAR` в `tools/build_ual_signature_clips.py` → `assets/animations/town_npc_library.res`:**
   - Сохранить все 12 принятых именных клипов для Флинта, Амоса, Буна и Руби без изменений, и добавить по 3 именных клипа (`idle_prop`, `talk_nod`, `react_tell`, 30 fps `INTERPOLATION_LINEAR`, заземлённые стопы, естественные узкие плечи вдоль рёбер, чистый хват пропа) для каждого из 4 героев:
     - `matteo_idle`, `matteo_talk`, `matteo_prime_count` (держит требник, в `react_tell` тихо отсчитывает пальцами правой руки простые числа);
     - `jed_idle`, `jed_talk`, `jed_nervous_glance` (держит блокнот, нервно поглядывает в сторону двери депо);
     - `hank_idle`, `hank_talk`, `hank_lantern_check` (уверенно держит фонарь, в `react_tell` слегка приподнимает его на уровень груди);
     - `sterling_idle`, `sterling_talk`, `sterling_austere_tilt` (прямая холодная осанка, папка у бока, едва заметный оценивающий наклон головы).
4. **Размещение в живых сценах и двуязычные диалоги «Живого кино» (RU + EN, 1890-е, ноль `BANNED`):**
   - **Отец Маттео (`chapel_interior.tscn` + `data/dialogue/matteo_day1.tres`):** обновить сцену часовни до `LivingCinemaDirector` + `LivingCinemaHud` (`father_matteo_chapel.gd` использует `town_npc_library.res`, `matteo_*` клипы и `prop_matteo_breviary.glb`; в диалоге — 11 свечей, отсчёт простых чисел и разговор без спойлера Акта III).
   - **Джед Мерсер (`jed_day1.tres`) и Хэнк Миллер (`hank_day1.tres`) на улице днём (`PHASE_DAY_TOWN`):**
     - **Ловушка теста `block4_wave1_cast_test.gd:59`:** этот сьют проверяет `BlackCreekTownCast.get_child_count() == 4`. Чтобы не ломать существующий контракт и не ослаблять ассерты, размести дневных Джеда (у двери/крыльца депо) и Хэнка (у путевого прохода рядом со стрелкой) через отдельный соседний контроллер `BlackCreekDepotCast` (`scripts/town/black_creek_depot_cast.gd`), привязанный к тем же `LivingCinemaDirector` и `LivingCinemaHud`!
   - **Артур Стерлинг (`bcw_assay_office.tscn` + `data/dialogue/sterling_day1.tres`):** разместить за столом ревизора в Конторе `BC&W`, с холодным деловым диалогом про тариф `$1.75`, закрытую ветку `MJ` и сдержанный тон компании.
5. **TDD и 2 обзорных листа:**
   - Написать `tests/town/world_foundation_cast_test.gd` (проверка 23 костей, `neck`/`head` roll `0.0`, наличие всех 12 новых клипов `30 fps LINEAR` в `town_npc_library.res`, стопы у пола, ширина плеч без раздувания, крепление всех 4 пропов, досягаемость лучами в часовне/на улице/в конторе `BC&W`, уникальные `topic_key` и отсутствие `BANNED` слов в `matteo_day1`, `jed_day1`, `hank_day1`, `sterling_day1`).
   - Снять два обзорных листа `1920×1080`:
     - `.dream-loop/goal_world_foundation/review/05_cast_10_lineup_and_portraits.jpg` — ростовые и портретные кадры Маттео, Джеда, Хэнка и Стерлинга в их реальных сценах и свете (проверка плеч, глаз, кистей, стоп и пропов);
     - `.dream-loop/goal_world_foundation/review/06_cast_animations_motion.jpg` — раскадровки ключевых фаз (`idle_prop` / `talk_nod` / `react_tell`) для всех 4 персонажей, доказывающие плавность 30 fps, отсутствие провалов кистей и плавающих пропов.

---

## 9. Рубеж `F` — Финальный гейт верификации и честный визуальный чекпоинт

Выполнить в PowerShell 5.1 (без `&&`, строго после финальной правки кода и ассетов):

```powershell
$GODOT = "C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"
$LINT = ".venv-tools\Scripts\gdlint.exe"

& $GODOT --headless --audio-driver Dummy --path . --import
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& $LINT scripts/
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
```

1. **Бюджет строк:** проверить в PowerShell, что каждый `.gd` в `scripts/` имеет `< 1000` строк.
2. **10 / 10 Headless Boot Smokes** (`--headless --audio-driver Dummy --path . --quit-after 120 <scene>`): все 10 сцен `exit 0`, **0 `SCRIPT ERROR`**, **0 `SHADER ERROR`**.
3. **Полный целевой регресс (`0 FAIL`):**
   - Все 20 фокусных сьютов P2.3/P3;
   - `tests/npc/psx_npc_pipeline_test.gd` (Сайлас);
   - `tests/dialogue/living_cinema_dialogue_test.gd`;
   - `tests/town/copper_mule_saloon_stability_test.gd`;
   - `tests/town/saloon_bar_service_test.gd`;
   - `tests/town/m2a_dawn_lodging_flow_test.gd`;
   - 5 новых фундаментных сьютов:
     - `tests/town/saloon_craft_foundation_test.gd`
     - `tests/town/mercantile_and_assay_test.gd`
     - `tests/town/chronicle_and_clinic_test.gd`
     - `tests/town/town_exterior_foundation_test.gd`
     - `tests/town/world_foundation_cast_test.gd`
4. **Сверка `SHA-256`** всех 9 защищённых `.glb`.
5. **Оконная пересъёмка `tools/world_foundation_capture.gd`** (только с окном; проверка всех 6 листов `1920×1080` в `.dream-loop/goal_world_foundation/review/` и сохранение `.dream-loop/goal_world_foundation/checks.txt`).
6. **Остановка на визуальном чекпоинте:** обновить §2 трекера, приложить кликабельные `file:///` ссылки на все 6 листов `review/`, `checks.txt` и честно запросить визуальную приёмку владельца. **НЕ коммитить, НЕ экспортировать, НЕ собирать `.zip`.**
