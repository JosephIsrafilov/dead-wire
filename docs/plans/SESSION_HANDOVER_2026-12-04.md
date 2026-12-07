# FORM 19 (dead-wire) — Session Handover (2026-12-04)

> **Статус на конец сессии (2026-12-04):**
> - **Роль сессии:** Архитектор / Планировщик + полный кодовый и визуальный ревью результата внешнего агента (`6.2 Sol high effort`).
> - **В рабочем дереве (НЕ ЗАКОММИЧЕНО):** реализованы этапы **Stage A1**, **Stage A2**, **Stage B**, **Stage C**. **НИКОГДА не делать `git reset`, `git checkout --`, `git stash`, `git clean`, `git add -A`.** Все незакоммиченные правки и артефакты сохраняются как есть.
> - **Следующий шаг по команде владельца:** последовательно передать внешнему агенту (или выполнить) этапы **`Stage D1` → `Stage D2` → `Stage D3`** ниже (устранение челночной беготни и старт смены через кровать, переработка вёрстки и приборов стола оператора, де-пластификация Салуна и живое геймплейное открытие замков в городе).

---

## 1. Проверенные метрики рабочего дерева

- **Линтер:** `.venv-tools/Scripts/gdlint.exe scripts/` — **`0` ошибок** (`Success: no problems found`).
- **Ограничение 1000 строк на файл:** **`0` нарушений** (`shift_director.gd` — `996`, `m1_office_controller.gd` — `994`, `black_creek_exterior.gd` — `840`).
- **Новые фокусные сьюты (логи внешнего агента и проверка кода):**
  - `tests/office/stage_a1_room_tension_test.gd` — **26 PASS / 0 FAIL** ([`.dream-loop/stage_a1/stage_a1_room_tension.log`](../../.dream-loop/stage_a1/stage_a1_room_tension.log))
  - `tests/office/stage_a2_tactical_shift_test.gd` — **158 PASS / 0 FAIL** ([`.dream-loop/stage_c/stage_a2_tactical_shift_test.log`](../../.dream-loop/stage_c/stage_a2_tactical_shift_test.log))
  - `tests/town/saloon_lively_gameplay_test.gd` — **48 PASS / 0 FAIL** ([`.dream-loop/stage_b/saloon_lively_gameplay_test.log`](../../.dream-loop/stage_b/saloon_lively_gameplay_test.log))
  - `tests/town/stage_c_town_progression_test.gd` — **27 PASS / 0 FAIL** ([`.dream-loop/stage_c/stage_c_town_progression_test.log`](../../.dream-loop/stage_c/stage_c_town_progression_test.log))
- **Инварианты архитектуры:**
  - Все новые морзянки валидны строго в пределах 25 символов `data/morse/m1_american_morse_alphabet.tres`.
  - Разделение `WorldState` vs `KnowledgeState` и честная механика телеграфной ленты (`TapeRegisterController`, только `MARK/GAP`) не нарушены.
  - Известный исторический долг по полному прогону (до этой сессии): `stage_a1/full-regression-recheck.txt` (`159/195`, 36 прежних падающих сьютов) и `stage_a2/test-summary.txt` (`79/93`, 14 падающих сьютов в `tests/office` и `tests/telegraph` — требуется учитывать при будущей стабилизации).

---

## 2. Что работает хорошо в Stage A1–C

- **Stage A1 ([`scripts/office/office_survival_pressure.gd`](../../scripts/office/office_survival_pressure.gd)):**
  - Порог чтения бланка и работы с пером правки при низком фитиле лампы (`READABLE_WICK = 0.42`).
  - Охлаждение печки (`COLD_HEAT = 0.50`) замедляет телеграфный ключ и добавляет дрожь пера; кисет табака режет холодную задержку вдвое (`×0.5`), подброс угля сразу возвращает тепло (`1.15`).
  - `TensionDirector` и `ShepardWireDrone` активированы уже в Ночь 1 со слота `1`, фигура за окном реально давит на менталку при игнорировании и разряжается при взгляде сквозь приглушённое стекло.
- **Stage A2 ([`scripts/office/wire_dispatch_rules.gd`](../../scripts/office/wire_dispatch_rules.gd), [`scripts/office/dispatch_watch_data.gd`](../../scripts/office/dispatch_watch_data.gd), [`data/scenarios/a2_night_one.tres`](../../data/scenarios/a2_night_one.tres), [`data/scenarios/a2_night_two.tres`](../../data/scenarios/a2_night_two.tres)):**
  - 5 слотов за смену, перехват чужих сводок (`RS DN WORK 14 WEST` / `DN RS 14 IN`) меняет реальную занятость однопутного перегона.
  - Ручной запрос `K` (`— · —`) на свободном проводе разоблачает подлог с мёртвой ветки `MJ`; ручной отбой `I` (`· ·`) за `12` с подтверждает подшивку; неверный выпуск поезда даёт тревогу и штраф `−25¢` через `5` с.
- **Stage B ([`scripts/town/saloon_wager_games.gd`](../../scripts/town/saloon_wager_games.gd), [`scripts/town/saloon_bar_service.gd`](../../scripts/town/saloon_bar_service.gd)):**
  - Ставки по `5¢` на `SilverSpur` (колесо с жетонами и выплатами до `20¢`) и `ChuckALuck` (клетка с 3 костями и реальными гранями); кошелёк синхронизирован с HUD и сейвом.
  - Виски на глотке даёт `saloon_warmth_day` (успокаивает старт Ночи 2: `menace = 0.06` вместо `0.24`) + `saloon_found_courage` (открывает прямые вопросы Сайласу и Руби); кофе за `5¢` снимает задержку ключа `0.14` с.
  - Покупка круга залом за `20¢` повышает доверие Хэнка и Джеда и даёт слух.
- **Stage C ([`scripts/town/town_interior_doors.gd`](../../scripts/town/town_interior_doors.gd), [`scripts/ui/case_notebook.gd`](../../scripts/ui/case_notebook.gd), [`scripts/town/street_life_director.gd`](../../scripts/town/street_life_director.gd)):**
  - Двери `chronicle_door` и `mercantile_door` заперты на День 1 (`day_index >= 2`), не ведут в пустые заглушки.
  - Уличные перебранки Амоса и Флинта у колодца и реакция Джеда, Буна и Стерлинга на реальные проступки Ночи 1 (`train_17_held_in_error` / `freight_cleared_in_error` / чистая смена).

---

## 3. Дефекты, выявленные на кадрах `1920×1080` и в коде («почему пластмассово и тупо»)

1. **Клоны NPC одновременно в трёх местах и сломанные позы в Салуне (Stage B):**
   - [`black_creek_depot_cast.gd`](../../scripts/town/black_creek_depot_cast.gd) спавнит `JedMercer` и `HankMiller` у депо **одновременно** с [`saloon_lively_hall.gd`](../../scripts/town/saloon_lively_hall.gd), где сидят `HallHank` и `HallJed`, **и одновременно** с текстом на `depot_door` в [`black_creek_exterior.gd`](../../scripts/town/black_creek_exterior.gd#L515-L518) (*«В конторе сейчас дневной сменщик Джед Мерсер»*).
   - На [`.dream-loop/stage_b/after/05_hank.png`](../../.dream-loop/stage_b/after/05_hank.png) Хэнк сидит **лицом в стену спиной к залу**, не поворачивает голову к игроку и навсегда повторяет одну строку.
   - На [`.dream-loop/stage_b/after/06_jed.png`](../../.dream-loop/stage_b/after/06_jed.png) обе руки Джеда **утонули внутри деревянной столешницы**, а рядом стоит примитивный нетекстурированный бежевый `CylinderMesh` вместо кружки.

2. **Сломанная геометрия стола и обрезанная вёрстка (Stage A2):**
   - На [`.dream-loop/stage_a2/after/01_operator_desk.png`](../../.dream-loop/stage_a2/after/01_operator_desk.png) и [`03_seated_view_ru.png`](../../.dream-loop/stage_a2/after/03_seated_view_ru.png):
     - Огромная плоская доска `TrackBlockBoard` ([`scripts/office/track_block_board.gd`](../../scripts/office/track_block_board.gd)) врезается углом в `OrderSpike`, её плоский текст не читается с кресла `DESK`, а при штрафе `_on_citation` скрывает заголовок прибора ради красного плавающего текста.
     - Табличка `KeyCodePlate` наползла на угол зелёного сукна и **полностью обрезана нижним краем экрана `1920×1080` в виде `DESK`**.
     - На правом настенном бланке `TimetableCard` ([`scripts/office/timetable_card.gd`](../../scripts/office/timetable_card.gd#L43-L50)) новые русские строки вылезли за правую границу бумаги на стены и перечёркиваются линиями бланка.

3. **Двойные наложенные субтитры `DawnWalkThoughts` и просвечивание UI (Stage B + C):**
   - На [`.dream-loop/stage_c/after/02_miller.png`](../../.dream-loop/stage_c/after/02_miller.png) две плашки налезли друг на друга (`StreetLifeDirector` создаёт отдельный `DawnWalkThoughts` поверх `black_creek_exterior.gd`).
   - В салуне создано **три** отдельных `DawnWalkThoughts` (`saloon_counter_supplies.gd`, `saloon_hall_props.gd`, `saloon_lively_hall.gd`): на [`04_faro.png`](../../.dream-loop/stage_b/after/04_faro.png) текст Джеда просвечивает сквозь интерфейс Фаро, а на [`03_chuck.png`](../../.dream-loop/stage_b/after/03_chuck.png) плашка результата перекрывает клетки `1–6` на сукне.

4. **Программистские пропы и тугой UX ставок (Stage B + C):**
   - Канистры масла у Миллера на [`02_miller.png`](../../.dream-loop/stage_c/after/02_miller.png) ([`town_supply_stands.gd`](../../scripts/town/town_supply_stands.gd)) выглядят как два голых серых куба, а подпись обрезается столбом крыльца; табличка под `BigSix` светится ядовито-жёлтым `UNSHADED` прямоугольником.
   - В `ChuckALuck` выбор числа сделан цикличным перебором `1→6` одной кнопкой вместо прямого клика по клеткам на сукне.

5. **Мёртвые флаги расследования (Stage C):**
   - [`sheriff_office.gd`](../../scripts/town/sheriff_office.gd#L117) проверяет `boone_inquest_authorized`, а [`bcw_assay_office.gd`](../../scripts/town/bcw_assay_office.gd#L58-L62) — `sterling_books_authorized` и `sterling_distracted`. Ни один диалог или объект в игре их не выдаёт (проверены в тесте только искусственным `knowledge.learn`).

---

## 4. Причина жалобы «заебало туда-сюда бегать постоянно»

1. После каждой смены `ShiftEndCard` принудительно отправляет игрока на западный край улицы (`x = -10.5`) в `PHASE_DAWN_WALK`, чтобы брести по пустой 140-метровой улице до Пансиона на востоке (`x = +30`), загружаться в комнату, кликать кровать и грузиться обратно на улицу.
2. Главный абсурд в `PHASE_DAY_TOWN`: когда игрок заканчивает дела у Салуна или Депо на западе и хочет начать Ночь 2, `depot_door` в [`black_creek_exterior.gd`](../../scripts/town/black_creek_exterior.gd#L510-L518) его **не пускает** (*«Свой стол ждёт к полуночи»*). Приходится бежать обратно через весь город на восток в Пансион и нажимать на **кровать** в [`boarding_house_room.gd`](../../scripts/town/boarding_house_room.gd#L347), где к тому же захардкожено `day_index == 1` (на Днях 2+ сломано!).
3. Скорость ходьбы занижена: `move_speed = 1.35` в помещениях и `outdoor_walk_speed = 2.65` на улице.

---

## 5. Готовые промпты для запуска в следующей сессии (`Stage D1 → D2 → D3`)

Передавать внешнему агенту по одному (после каждого этапа проверять кадры `1920×1080` и логи).

### ПРОМПТ 1 из 3 — Этап D1 (Убрать беготню туда-сюда и ускорить шаг)

```markdown
# ROLE & CONTEXT — FORM 19 (dead-wire) — STAGE D1: ANTI-COMMUTE LOOP & SNAPPY MOVEMENT PACE

First read `AGENTS.md` and `docs/AGENT_RULES.md`. Keep all architecture invariants (`WorldState` vs `KnowledgeState`, honest `TapeRegisterController`, `InteractionController.cursor_mode` standing invariant, RU + EN parity via `GameLocale.pick(ru, en)`, `gdlint scripts/` 0 errors, < 1000 lines per file). Never run `graphify`, never revert uncommitted changes, and never touch protected `.glb` models or `town_npc_library.res`.

## PROBLEM TO SOLVE
Playtesting revealed severe commute fatigue ("back-and-forth walking simulator"):
1. After a night shift, the player is forced every single time to walk the entire empty street from the West Depot (`x ≈ -10.5`) to the East Boarding House (`x ≈ +30`), load into Room #4, sleep, and load back out to walk West again.
2. Worse: during `PHASE_DAY_TOWN`, when the player finishes daytime business near the Depot or Saloon and wants to start the next Night Watch, `depot_door` in `scripts/town/black_creek_exterior.gd` refuses entry ("My night desk waits until midnight"), forcing the player to run ALL THE WAY BACK EAST to `boarding_house_room.tscn` and click the BED just to teleport back West into `m1_office.tscn`!
3. Walking speed (`move_speed = 1.35` indoors, `outdoor_walk_speed = 2.65` outdoors) feels sluggish across the saloon, office, and street.

## EXACT IMPLEMENTATION REQUIREMENTS

### 1. Start Next Watch Directly from Depot Door (No Backtracking to Boarding House!)
- In `scripts/town/black_creek_exterior.gd` and `scripts/town/town_architecture_builder.gd` (or wherever `depot_door` prompt/interaction is resolved):
  - During `CampaignStateStore.PHASE_DAY_TOWN` (when `day_index >= 1`), interacting with `depot_door` MUST allow the player to relieve Jed Mercer and begin the next night watch right there, instead of dead-ending with a knock thought!
  - To prevent accidental one-click misclicks while exploring, implement a clean two-step diegetic confirmation OR a clear prompt:
    - Prompt on `depot_door` during `PHASE_DAY_TOWN`: `GameLocale.pick("Заступить на ночную смену (дождаться 23:00)", "Report for Night Watch (Wait till 11:00 P.M.)")`.
    - First press (if not armed within the last 6 seconds): plays a short thought `GameLocale.pick("Джед собирает дневные бланки. Нажмите [E] ещё раз, чтобы заступить на ночную смену.", "Jed is squaring the day sheets. Press [E] again to begin your night watch.")` and updates the prompt to `GameLocale.pick("Подтвердить: начать ночную смену", "Confirm: Begin Night Watch")` for 6 seconds.
    - Second press within 6 seconds: calls `campaign.start_next_night_shift(_world(), _knowledge())`, sets `IntroCard.spare_next_card = true`, `ShiftArrival.arrived_from_town = true`, plays `DOOR_LATCH_SFX` + brief fade card (`НОЧЬ %d · 23:00` / `NIGHT %d · 11:00 P.M.`), and transitions cleanly to `res://scenes/office/m1_office.tscn`.
  - Also keep `boarding_house_room.gd` bed sleep-to-next-watch working (and fix `boarding_house_room.gd` lines 347 & 402 so `begin_next_night_watch` works for `campaign.day_index >= 1`, not hardcoded `== 1`!).

### 2. Optional Direct Rest-to-Noon on `ShiftEndCard` (Skip Redundant Empty Dawn Walk When Desired)
- In `scripts/ui/shift_end_card.gd` (and `scenes/ui/shift_end_card.tscn` if needed, or created dynamically alongside `dawn_button`):
  - Keep `dawn_button` (`"Выйти на рассвет (Блэк-Крик)"` / `"Walk Out at Dawn (Black Creek)"`) for players who want the dawn walk & MJ gate inspection.
  - Add a companion campaign button right beside it: `rest_to_day_button` (`GameLocale.pick("Отоспаться до полудня (в город, 11:30)", "Sleep Till Noon (Main Street, 11:30 A.M.)")`) when `CampaignState` is active.
  - Pressing `rest_to_day_button` executes BOTH `campaign.begin_dawn_from_shift(world, knowledge, save_path)` (so shift wages are paid accurately!) AND `campaign.complete_sleep_to_day(world, knowledge, save_path)`, setting `campaign.pending_spawn_point = &"saloon_porch"` (central Main Street right between Saloon, Well, Assay, and Depot so the player starts right in the heart of town action instead of the far eastern edge!) and transitions to `res://scenes/town/black_creek_exterior.tscn`.

### 3. Responsive Indoor & Outdoor Stride (`PlayerController`)
- In `scripts/player/player_controller.gd`:
  - Raise default indoor `move_speed` from `1.35` to `1.78` (adjust `footstep_step_distance` proportionally if needed so footstep cadence stays natural and grounded, without breaking any existing footstep/body tests!).
  - Raise `outdoor_walk_speed` from `2.65` to `3.35` and `outdoor_brisk_speed` from `3.75` to `4.60`.
  - Check `scenes/office/m1_office.tscn`, `scenes/town/black_creek_exterior.tscn`, and interior `.tscn` files for serialized overrides of `move_speed` / `outdoor_walk_speed` / `outdoor_brisk_speed` on `$Player` so the new speeds actually apply in live scenes!

## TDD & VERIFICATION GATE
1. Write/extend a dedicated headless test `tests/town/stage_d1_pacing_and_commute_test.gd` (red -> green) verifying:
   - `ShiftEndCard` exposes both Dawn Walk and Sleep-Till-Noon, and Sleep-Till-Noon pays exact shift wages, clears intoxication, sets `PHASE_DAY_TOWN`, spawns centrally on Main Street, and saves cleanly.
   - During `PHASE_DAY_TOWN` (`day_index` 1 and 2), `depot_door` two-step confirmation advances `day_index` and enters Night Watch without visiting the Boarding House.
   - `boarding_house_room.gd` `begin_next_night_watch()` works on `day_index >= 1` (not just Day 1).
   - Live `PlayerController` speeds in town and interiors reflect the snappier values, and all existing player/office/town suites (`m2a_dawn_lodging_flow_test.gd`, `player_body_test.gd` if passing, `stage_a1_room_tension_test.gd`, `stage_a2_tactical_shift_test.gd`, `stage_c_town_progression_test.gd`) pass with 0 regressions.
2. Run `.venv-tools/Scripts/gdlint.exe scripts/` (must be 0 errors) and boot-smoke `m1_office.tscn` and `black_creek_exterior.tscn`.
```

---

### ПРОМПТ 2 из 3 — Этап D2 (Убрать «пластмассу» и поломки вёрстки на столе оператора)

```markdown
# ROLE & CONTEXT — FORM 19 (dead-wire) — STAGE D2: OPERATOR DESK CRAFT & READABILITY FIX

First read `AGENTS.md` and `docs/AGENT_RULES.md` (§3 strict craft bar: inspect full-res `1920×1080` close-ups critically; never accept overlapping props, clipped text, or flat plastic blocks). Do NOT revert uncommitted work or touch protected `.glb` assets.

## VISUAL BUGS CAUGHT ON `1920×1080` RENDERS (MUST FIX ALL 3)
1. **Wall `TimetableCard` text overflow (`scripts/office/timetable_card.gd`, `scenes/office/timetable_card.tscn`):**
   - In `.dream-loop/stage_a2/after/01_operator_desk.png` and `03_seated_view_ru.png`, the added Russian lines (`17  01:15  ПРОПУСТИТЬ`, `ПОЧТА 1 · ЕСЛИ ПУТЬ СВОБОДЕН`) overflow outside the right border of the `0.36 × 0.29` paper mesh onto the wooden wall and clash with the horizontal ruled lines of `card_timetable_stock.tres`.
   - Fix typography, `font_size` / `pixel_size` / `width` / concise period wording (`17   01:15   ВОСТОК`, `71   02:00   ДЕРЖАТЬ`, `П1   ПУТЬ СВОБ.`, `MJ   ЗАКРЫТА`) so both RU and EN fit strictly inside the paper's printed margins with clean alignment and high legibility from the seated `DESK` camera.
2. **`TrackBlockBoard` clipping & flat unreadable slab (`scripts/office/track_block_board.gd`):**
   - Currently `TrackBlockBoard` (`0.38 × 0.25` flat slab at `Vector3(-2.00, 0.752, -1.94)`) clips directly into the base of `OrderSpike` (top-left) and crowds `TinCup`/`CoffeeMug`, while its flat `-90°` `Label3D` captions squash into unreadable pixel mush from the `DESK` view (`03_seated_view_ru.png`). Also, `_on_citation` hides `_title` to draw floating red text in its place.
   - Redesign `TrackBlockBoard` into a compact, period-authentic **angled walnut & aged-brass train-block stand** (tilted ~`24°–30°` toward the seated operator, compact footprint ~`0.26 × 0.16` positioned cleanly in the front-left desk zone with >= 3 cm clearance from `OrderSpike`, `TinCup`, `DispatchLedger`, and blotter):
     - Use textured dark walnut (`materials/style_tests/` wood/brass materials already in the office so it matches the sounder and key hardware — zero bright plastic unshaded colors!).
     - Crisp recessed brass track bar + two tactile turned brass/wood pegs (`WestPeg`, `EastPeg`) that physically move between `СВОБОДЕН / CLEAR` and `ЗАНЯТ / OCCUPIED` holes with a crisp click.
     - When a citation (`−25¢`) arrives, reveal a small physical buff/pink paper penalty slip tucked on the corner of the stand (or beside the spike) instead of hiding the brass title plate!
3. **`KeyCodePlate` cut off at the bottom of the screen (`scripts/office/track_block_board.gd`):**
   - Currently `KeyCodePlate` at `Vector3(-1.72, 0.753, -1.665)` overlaps the green blotter corner AND is completely cut off below the bottom edge of the `1920×1080` seated `DESK` camera (`03_seated_view_ru.png`)!
   - Relocate `KeyCodePlate` to a compact, angled engraved brass/ivory call-plate mounted just behind/beside the `TelegraphKey` (`z` closer to `-1.82..-1.90`, tilted toward the seated camera) so `· · (I) ОТБОЙ` and `— · — (K) ПРОВЕРКА` are 100% visible inside the `1920×1080` seated `DESK` frame without colliding with the key, inkwell, blotter, or bottom HUD strip.

## TDD & VISUAL GATE
1. Keep `tests/office/stage_a2_tactical_shift_test.gd` (including seated `DESK` raycast checks on both pegs, key, paper, tape, and lamp!) 100% green, AND add assertions verifying:
   - `KeyCodePlate` unprojects well inside the safe `1920×1080` seated `DESK` frame (`y < 960`).
   - `TrackBlockBoard` AABB does not intersect `OrderSpike`, `TinCup`, `DispatchLedger`, or the blotter copy board.
   - `TimetableCard` `Label3D` AABB fits strictly inside `CardFace` (`0.36 × 0.29`) in both `"ru"` and `"en"`.
2. Capture fresh `1920×1080` frames in `.dream-loop/stage_d2/` (`01_seated_desk_ru.png`, `02_seated_desk_en.png`, `03_instruments_closeup.png`) and inspect them yourself to confirm zero clipping, zero text overflow, and genuine 1890s brass/walnut craft.
3. Run `.venv-tools/Scripts/gdlint.exe scripts/` (0 errors).
```

---

### ПРОМПТ 3 из 3 — Этап D3 (Оживить Салун и Город: убрать клонов, кашу субтитров и мёртвые замки)

```markdown
# ROLE & CONTEXT — FORM 19 (dead-wire) — STAGE D3: DE-PLASTICIZE SALOON & INTERACTIVE TOWN INVESTIGATION

First read `AGENTS.md` and `docs/AGENT_RULES.md` (§3 strict craft bar). Preserve all invariants (`WorldState` vs `KnowledgeState`, RU + EN parity, `gdlint scripts/` 0 errors, < 1000 lines/file, protected `.glb` & `town_npc_library.res` untouched).

## BUGS & "PLASTIC" DESIGN FLAWS TO FIX

### 1. Fix Cloned NPCs, Wall-Staring Hank, Clipping Arms & Primitive Cylinder Cup
- **Continuity bug:** Currently `HankMiller` and `JedMercer` spawn outside at the depot (`scripts/town/black_creek_depot_cast.gd`) WHILE `HallHank` and `HallJed` sit inside the Saloon (`scripts/town/saloon_lively_hall.gd`) at the exact same time!
  - Fix continuity cleanly: during `PHASE_DAY_TOWN`, **Hank Miller** is off-duty warming up inside `copper_mule_saloon.tscn` (so `black_creek_depot_cast.gd` only spawns `JedMercer` on the depot porch/platform during the day, where Jed takes a breather right outside his telegraph window!). Remove `HallJed` from `saloon_lively_hall.gd` (or seat a distinct off-duty brakeman/patron role if a second ambient patron is needed, NEVER a clone of Jed while Jed is at the depot!). Update `tests/town/saloon_lively_gameplay_test.gd` only if needed — OR better: let Hank be in the Saloon and if a second railroad patron sits in the Saloon, keep `heard_jed_saloon_71` / trust compatible or move Jed inside Saloon only after 14:00 / keep one canonical location per named character so Hank and Jed NEVER exist in two places at once! (Check all existing tests in `tests/town/` first so zero existing tests break!)
- **Fix Saloon Patron Pose, Table Clipping & Primitive Cup (`scripts/town/saloon_lively_hall.gd`):**
  - In `.dream-loop/stage_b/after/05_hank.png`, Hank sits facing the wall (`rotation.y` backwards) so the player talks to the back of his head! Rotate seated patrons to face INTO the saloon hall / across the table, adjust seat distance/height so forearms & hands NEVER clip into the tabletop (`.dream-loop/stage_b/after/06_jed.png`), and smoothly turn their head/look target toward `player.camera.global_position` when spoken to!
  - Delete the untextured beige primitive `CylinderMesh` cup in `saloon_lively_hall.gd` — `copper_mule_saloon.gd` already places brass/pewter cups on tables, or build a proper textured pewter tankard with handle and dark rim.
  - Give Saloon Hank multi-beat reactive lines (varying with night outcomes + buying the `20¢` hall round + follow-up line) rather than repeating one dead static string forever.

### 2. Single Shared Caption Bus (Eliminate Overlapping `DawnWalkThoughts` & UI Bleed)
- **Town Exterior (`.dream-loop/stage_c/after/02_miller.png`):** `scripts/town/street_life_director.gd` currently creates its own `StreetBanterCaption = DawnWalkThoughts.new()`, causing two subtitle boxes to overlap when `black_creek_exterior.gd` shows a thought! Fix `StreetLifeDirector` to use `world.thoughts` (only advancing ambient banter when `world.thoughts` is not showing an active player interaction thought, and pausing cleanly when dialogue/documents open).
- **Saloon (`.dream-loop/stage_b/after/04_faro.png` & `03_chuck.png`):** `SaloonCounterSupplies`, `SaloonHallProps`, and `SaloonLivelyHall` currently spawn **three** separate `DawnWalkThoughts` layers that overlap each other and bleed right behind `FaroTableController`!
  - Create ONE shared `DawnWalkThoughts` on `copper_mule_saloon.gd`, pass/share it across `SaloonCounterSupplies`, `SaloonHallProps`, and `SaloonLivelyHall`, and immediately `clear_thought()` + `hide()` whenever `FaroTableController.open_table()`, `LivingCinemaDirector.dialogue_started`, or `DocumentViewer.document_opened` fires (restoring visibility on close).
  - For `ChuckALuck`, show roll/payout feedback in the top HUD strip or position the caption cleanly below `y` of the felt layout / step camera slightly so it does NOT cover the numbers `1..6` on the baize.

### 3. Direct Tactile Betting on `Chuck-a-Luck` + De-Plasticize Props
- In `scripts/town/saloon_wager_games.gd`:
  - Replace the tedious 1-button number cycling (`1 -> 2 -> 3 -> 4 -> 5 -> 6`) on `ChuckALuck` with **6 direct small `Interactable` spots right over numbers `1` through `6` on the painted baize**! Aiming at spot `4` shows `"[E] Поставить 5¢ на 4 и бросить кости" / "[E] Bet 5¢ on 4 & Roll Cage"` (moving the brass chip onto `4` and rolling immediately on `[E]`, while clicking the wire cage itself still rolls on the currently marked number).
  - Replace the glowing unshaded yellow `ClosedPlate` under `BigSix` with a shaded dark walnut & aged-brass plaque (`materials/style_tests/` / saloon `_wood` & `_brass` PBR surfaces) centered cleanly beneath the wheel.
- In `scripts/town/town_supply_stands.gd`:
  - Fix `MillerOilStand` (`.dream-loop/stage_c/after/02_miller.png`) so its tin cans have dark oil-stained metal tint, brass caps, painted stencil panels, and shift its counter/labels slightly so the porch post NEVER clips across `"COAL OIL"` or `"ВЫДАЧА · МАСЛО 35¢"`.

### 4. Make Sheriff Boone's Drawer & Sterling's Books Actually Unlockable Through Gameplay!
- Right now `sheriff_office.gd` checks `knowledge.knows(&"boone_inquest_authorized")` and `bcw_assay_office.gd` checks `knowledge.knows(&"sterling_books_authorized")` or `world.get_fact(&"sterling_distracted", false)`, **but nothing in the game ever sets them!**
- Wire real, rewarding investigative gameplay on Day 1+:
  1. **Sheriff Boone (`data/dialogue/boone_day1.tres`):** Add a dialogue choice unlocked when Elias has a real lead (`require_any_knowledge`: `[&"heard_mj_wire_call", &"committed_water_core_hook", &"amendment_entered_core_hook", &"heard_boone_signature_doubt"]` + either `saloon_found_courage` OR `inspected_mj_gate`): Elias presses Boone (into his good right ear) about the unscheduled MJ wire signal and the 1885 signature. Boone relents and grants `grant_knowledge = [&"boone_inquest_authorized"]` (*"Чёрт с конторой. Иди в управу, я не запирал верхний ящик на засов — сам взгляни на инициалы под тем приказом."*).
  2. **Arthur Sterling (`scripts/town/bcw_assay_office.gd` + `data/dialogue/sterling_day1.tres`):** Give the player a diegetic way inside `bcw_assay_office.tscn` (or via dialogue) to distract Sterling from his desk! For example: if Elias knows `&"heard_flint_sterling_permit"` or `&"inspected_mj_gate"`, add a dialogue choice with Sterling challenging him about the fresh chain on MJ Spur / Stand Permit No. 2 — or an interactable telegraph sounder / window shutter tap inside the Assay Office — causing Sterling to walk over to the front window / safe to check his ledger reference for **22 seconds**, setting temporary distraction state (`sterling_distracted = true` while he is stepped away, then clearing it when he returns to his desk) so the player can genuinely slip behind the rail and read `WaterReport1885` and `PaymasterLedger`!

## TDD & VISUAL GATE
1. Extend `tests/town/stage_c_town_progression_test.gd` and `tests/town/saloon_lively_gameplay_test.gd` (red -> green) to verify:
   - Zero overlapping `DawnWalkThoughts` in both Saloon and Town Exterior; opening Faro hides saloon thoughts.
   - Direct selection on Chuck-a-Luck spots `1..6` places the brass marker on that exact number and rolls cleanly.
   - Real dialogue path in `boone_day1.tres` grants `boone_inquest_authorized` and unlocks `InquestDrawer1885` end-to-end without manual flag injection!
   - Real gameplay action in `bcw_assay_office` triggers Sterling's distraction window and unlocks reading the company books!
2. Capture `1920×1080` verification screenshots in `.dream-loop/stage_d3/` (`01_saloon_hank_facing_hall.png`, `02_chuck_direct_spots.png`, `03_faro_clean_overlay.png`, `04_miller_stand_clean.png`, `05_assay_sterling_distracted.png`) and inspect every frame critically.
3. Run `.venv-tools/Scripts/gdlint.exe scripts/` (0 errors) and run all town + saloon test suites.
```
