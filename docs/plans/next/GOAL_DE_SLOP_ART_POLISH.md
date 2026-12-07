# FORM 19 — Автономный `/goal` план: De-Slop Art & Craft Polish (Анти-слоп полировка интерьеров, Blender-героев, света, звука и лора перед `P4`)

> **Назначение документа:** единое самодостаточное техническое задание для длительного автономного прогона (`/goal`), чтобы убрать остаточный процедурный и текстовый «слоп» и довести 4 новых городских интерьера (`miller_mercantile`, `bcw_assay_office`, `chronicle_print_shop`, `crane_clinic`), общий реквизит, материалы салуна, макушку Отца Маттео и диалоги Дня 1 до авторского стандарта `m1_office`, `boarding_house_room` и `copper_mule_saloon` **до** начала `P4` (Акт I).
> **Опорные правила и библии:**
> - [`AGENTS.md`](../../../AGENTS.md)
> - [`docs/AGENT_RULES.md`](../../AGENT_RULES.md)
> - [`docs/plans/next/ACTIVE_ROADMAP.md`](./ACTIVE_ROADMAP.md)
> - [`docs/art/BLACK_CREEK_1890_VISUAL_PRODUCTION_BIBLE.md`](../../art/BLACK_CREEK_1890_VISUAL_PRODUCTION_BIBLE.md)
> - [`docs/design/FORM19_MASTER_CREATIVE_AND_CAST_BIBLE.md`](../../design/FORM19_MASTER_CREATIVE_AND_CAST_BIBLE.md)
> - [`docs/design/DEAD_WIRE_CHARACTER_DOSSIERS.md`](../../design/DEAD_WIRE_CHARACTER_DOSSIERS.md)
> - [`docs/plans/next/GOAL_WORLD_FOUNDATION_P2_4_AND_CAST.md`](./GOAL_WORLD_FOUNDATION_P2_4_AND_CAST.md)

---

## 1. Семь анти-слоп принципов и критерий готовности (`Definition of Done`)

Агент последовательно, без пропуска этапов и с обязательной покадровой сверкой `before / after` с **одних и тех же камер**, доводит до цельного авторского качества следующие 5 рубежей (`A–E`):

1. **Убить гладкий пластик `paint(hex)`:** заменить голые однотонные материалы (`iron`, `brass`, `paper`, `cloth`, `sack`, `enamel`, `green`, `red`, `sediment`, `porcelain`, `type_metal`) в `foundation_room_fittings.gd` и `saloon_hall_props.gd` на единый `256×256 NEAREST` PBR-набор фактур (`albedo` + `normal` + `roughness`) и сукно `blotter_*` из `office_surfaces`.
2. **Убить шары-мешки и примитивы-заглушки:** перенести ключевые героические объекты из блочного `BoxMesh`/`SphereMesh`-конструктора в низкополигональные Blender-меши (`≤ 1400` треугольников) с запечённым Cycles Vertex Color AO (`ARRAY_COLOR`), переиспользовать готовую чугунную печь `stove_static.res` и стулья `chair_static.res`.
3. **Убить шаблон «одна и та же оштукатуренная коробка»:** дать каждой из 4 новых комнат собственную архитектуру стен/панелей/полов, заменить плоские светящиеся бирюзовые прямоугольники `DaylightGlass` на прозрачное стекло + солнечную уличную диораму + пыльные лучи света (в `miller_mercantile`, `bcw_assay_office`, `chronicle_print_shop`), добавить плинтусы, контактные тени, грязь у порогов и аккуратный «слом сетки» (`±3–12°`).
4. **Световая иерархия `60-30-10` («открытка с порога»):** опустить завышенный ровный `ambient_light_energy` (`0.43–0.50 → ~0.22–0.27`), усилить температурный контраст холодного дневного окна и тёплой керосиновой лампы, не пересвечивая и не проваливая углы в чёрный.
5. **Объёмный звук 4 пустых комнат и единый HUD:** смонтировать позиционный `AudioStreamPlayer3D`-звук (`Ambience` и `Foley`) во всех четырёх немых интерьерах и выровнять плашку `PurseHUD` / `[J] Тетрадь` под латунно-пергаментный стиль `PeriodUIStyle`.
6. **Убить лор-баги и текстовый слоп:** исправить **4 реальных противоречия лора** (Стерлинг, Джед и Хэнк в День 1 ошибочно зовут Элиаса Крейна чужой фамилией «Вэнс», а Маттео ошибочно причисляет отца-врача к 11 погибшим шахтёрам в штреке № 4), вычистить британскую орфографию `rust-coloured` и провести полный аудит RU/EN текстов 1890-х.
7. **Дочистить последний артефакт каста:** локально убрать светло-серый остаточный блик на правой части макушки `father_matteo_atlas_256.png` без перерига и без изменения геометрии лица/костей.

**Цель считается выполненной (`DONE`), ТОЛЬКО когда одновременно выполнены ВСЕ условия:**
- Все 5 рубежей (`A–E`) отмечены `[x]` **после явного визуального одобрения владельца**;
- `tools/de_slop_capture.gd -- --before` выполнен **ДО любых правок** в Рубеже `A`, а `.dream-loop/goal_de_slop/before/` сохранён в неизменном виде;
- `Godot --headless --audio-driver Dummy --path . --import` завершается с кодом `0`;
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
- Все **30 существующих фокусных сьютов** + новый TDD-сьют `tests/town/de_slop_art_polish_test.gd` (**`31/31`**) проходят с **`0 FAIL`**;
- `SHA-256` всех **12 защищённых `.glb`** файлов совпадает 1-в-1 (`sha256-before.csv` vs `sha256-after.csv`);
- В `.dream-loop/goal_de_slop/review/` лежат **5 обзорных листов `1920×1080`** (`01_hero_props_blender.jpg` .. `05_matteo_crown_dialogue_and_saloon.jpg`) + итоговая сводка `.dream-loop/goal_de_slop/checks.txt`;
- Если инструмент предпросмотра не передаёт изображения агенту — **НЕ ставить `DONE` вслепую**: оставить статус `[~] РЕАЛИЗОВАН, ВИЗУАЛЬНАЯ ПРОВЕРКА ОТКРЫТА` и остановиться на визуальном чекпоинте;
- **НЕ делались** `git commit`, `git reset`, `git checkout --`, `git stash`, `git clean`, `git add -A`, `graphify`, экспорт и упаковка.

---

## 2. Трекер прогресса (ОБЯЗАТЕЛЬНО обновлять после каждого рубежа)

| Рубеж | Статус | Что сделано / проверено | Кадры `review/` | Логи / заметки |
| :--- | :--- | :--- | :--- | :--- |
| **A. Материалы `256px`, печь/стулья и 5 Blender-героев с Vertex AO** | `[x] DONE — 2026-12-02` | 21 исходный кадр 1920×1080 и SHA-256 для 12 GLB; восемь PBR-фактур, пять Blender-пропов с Cycles Vertex AO, авторские печь, стулья и лампы. | `01_hero_props_blender.jpg` | `a-import.log`: импорт и gdlint без ошибок. Три сьюта: 254 PASS. Промежуточные кадры — `after_a/`. |
| **B. Уникальная отделка 4 комнат, окна-диорамы, плинтусы, грязь и слом сетки** | `[x] DONE — 2026-12-02` | Разная отделка четырёх комнат, три оконные диорамы с фасадами нужной стороны улицы, плинтусы, следы, контактные тени и локальные детали. | `02_miller_and_assay_before_after.jpg` · `03_chronicle_and_clinic_before_after.jpg` | 113 PASS, физические лучи сохранены; промежуточные кадры — `after_b/`. |
| **C. Режиссура света `60-30-10`, 3D-звук 4 комнат и единый `TownHudStrip`** | `[x] DONE — 2026-12-02` | Приглушённый ambient, холодные ключи и локальный тёплый свет; позиционный фон и Foley; общий TownHudStrip с живым кошельком. | `04_lighting_windows_and_hud.jpg` | gdlint и три сьюта (254 PASS); оконные кадры RU/EN — `after_c/`. |
| **D. Фикс 4 лор-багов в диалогах, макушка Маттео и микро-фактура салуна** | `[x] DONE — 2026-12-02` | Исправлены обращения в трёх диалогах, реплика Маттео и `rust-colored`; Исправлена макушка Маттео: восстановлена фактура волос и перенаправлена одна пара лучей у алтаря; детали салуна приняты. | `05_matteo_crown_dialogue_and_saloon.jpg` | 1147 PASS (4 сьюта), импорт и линт без ошибок. Исходный бинарный блок геометрии и рига Маттео побайтно совпадает. |
| **E. Финальный гейт (`31/31`, 10 smoke, `SHA-256` 12/12) и визуальный чекпоинт** | `[x] DONE — 2026-12-02` | 31/31 сьютов, 2735 PASS, 10/10 boot smokes, SHA-256 12/12, импорт и линт без ошибок. | Все 5 листов `1920×1080` + `.dream-loop/goal_de_slop/checks.txt` | 21 пара с одинаковых камер; RU/EN HUD проверен в 960×540 и 1920×1080. Визуальная приёмка владельцем завершена 2026-12-02: приняты листы 01–05, включая финальный кадр Маттео. Цель закрыта; P4 не начат. Прежний лист сохранён в `review_prev/05_matteo_crown_before_final_fix.jpg`. |

---

## 3. Среда, бюджеты, защищённые модели (`12 / 12`) и контракты

### 3.1 Инструменты Windows PowerShell 5.1
- **Цепочки команд:** НИКОГДА не используй `&&` (в PowerShell 5.1 не поддерживается) — соединяй шаги через `; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }`.
- **Godot 4.7.1:** `& "C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"`
- **Blender 5.2.2 LTS:** `& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"`
- **Python venv:** `.venv-tools\Scripts\python.exe`
- **Lint (`gdlint`):** `.venv-tools\Scripts\gdlint.exe scripts/` (обязательно `0` ошибок; тесты и тулы в `tests/`/`tools/` линтить не нужно).
- **Импорт ассетов:** после добавления или пересборки любого `.glb`, `.tscn`, `.tres` или PNG-текстуры обязательно выполняй `--headless --audio-driver Dummy --path . --import`.

### 3.2 Запреты и защита `12` принятых `.glb` (`SHA-256`)
- **Никогда не запускай `graphify`** в этом проекте.
- **Git и сборка:** запрещены `git commit`, `git reset`, `git checkout --`, `git stash`, `git clean`, `git add -A`, откат незакоммиченных правок владельца, экспорт и `.zip`-упаковка.
- **Не трогать без необходимости:** `m1_office.tscn`, `boarding_house_room.tscn`, `sheriff_office.tscn`, `black_creek_exterior.tscn` и принятые 25 + 12 анимационных клипов в `assets/animations/town_npc_library.res`.
- **Защищённые 12 `.glb` (в начале сессии снять `Get-FileHash -Algorithm SHA256` в `.dream-loop/goal_de_slop/sha256-before.csv`, в конце сверить 1-в-1):**
  1. `assets/models/npc/silas_vance.glb`
  2. `assets/models/npc/clara_hargrove.glb`
  3. `assets/models/npc/old_amos.glb`
  4. `assets/models/npc/barnaby_flint.glb`
  5. `assets/models/npc/sheriff_boone.glb`
  6. `assets/models/npc/ruby_delacroix.glb`
  7. `assets/models/npc/jed_mercer.glb`
  8. `assets/models/npc/hank_miller.glb`
  9. `assets/models/npc/arthur_sterling.glb`
  10. `assets/models/town/hargrove_house_1890.glb`
  11. `assets/models/town/chapel_steeple.glb`
  12. `assets/models/town/stone_calaboose.glb`

> **Примечание по `father_matteo.glb`:** файл `assets/models/npc/father_matteo.glb` сознательно не входит в lock-список из 12 файлов, только чтобы в Рубеже `D` перепаковать обновлённую `father_matteo_atlas_256.png` с поправленной макушкой. Его 23 кости, `neck`/`head` `bone_roll == 0.0`, треугольники (`≤ 1800`) и геометрия лица меняться НЕ должны (`world_foundation_cast_test.gd` контролирует это автоматически).

### 3.3 Бюджеты строк `gdlint` (строго `< 1000` строк на файл!)
- `scripts/office/m1_office_controller.gd` (`994 / 1000`) — **НЕ ТРОГАТЬ.**
- `scripts/town/copper_mule_saloon.gd` (`947 / 1000`) — **НЕ ТРОГАТЬ.**
- `scripts/town/town_architecture_builder.gd` (`930 / 1000`) — **НЕ ТРОГАТЬ.**
- `scripts/town/black_creek_exterior.gd` (`837 / 1000`) — **НЕ ТРОГАТЬ.**
- Выноси общие хелперы заземления, плинтусов, грязевых следов, оконных диорам и текстурированных материалов из `scripts/town/foundation_room_fittings.gd` в отдельный модуль **`scripts/town/foundation_room_grounding.gd`** (`≤ 380` строк), удерживая `foundation_room_fittings.gd` ≤ `350` строк и `saloon_hall_props.gd` ≤ `430` строк.

### 3.4 Обязательные контракты, которые НЕЛЬЗЯ сломать
- **Интеракции и лучи:** в каждом из 4 интерьеров сохраняются ровно 5 `targets`, а точки осмотра `stances` продолжают чисто попадать лучом в каждый `Interactable` (`tests/town/mercantile_and_assay_test.gd` и `tests/town/chronicle_and_clinic_test.gd`).
- **HUD кошелька:** `miller_mercantile` сохраняет `hud_label`, синхронно обновляемый при `purchase_supply` (`mercantile_and_assay_test.gd:60`).
- **Маховик типографского пресса:** метод `furnishings.cycle_press()` в `chronicle_print_furnishings.gd` обязан плавно крутить узел `wheel` (`Flywheel` новой Blender-модели `hero_printing_press_1890.glb`).
- **Свет и тени:** строго **`≤ 2` источников света с `shadow_enabled = true`** в каждом помещении; на стёклах, лучах, контактных тенях, пятнах и мелких пропсах `cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF`.
- **Локализация и эпоха 1890-х:** 100% RU + EN, ни одного слова из `BANNED` (`tests/town/block4_wave1_cast_test.gd` и `world_foundation_cast_test.gd`), `WorldState` не меняется осмотрами, `InteractionController.cursor_mode` только в сессионном режиме телеграфа, UTF-8 без BOM, переводы строк `LF`.
- **Никаких белых табличек и голых `Label3D`:** печатные формы/ярлыки только через `PeriodPrintSurface`.

---

## 4. Шаг 0 (`before` baseline) и Рубеж `A` — Материалы `256px`, печь/стулья и 5 Blender-героев с Vertex AO

### 4.0 ОБЯЗАТЕЛЬНЫЙ Шаг 0 — Снятие исходного baseline (`before`) и `SHA-256`
**До любого редактирования кода, сцен, текстур или моделей:**
1. Сохранить `SHA-256` всех 12 защищённых `.glb` в `.dream-loop/goal_de_slop/sha256-before.csv`.
2. Написать скрипт съёмки **`tools/de_slop_capture.gd`** (только оконный запуск `1920×1080`, в headless завершается с кодом `2`, `PSXPresentationHost.apply_presentation_mode(1)`, язык `ru`). Зафиксировать единый список камер для `--before` и `--after`:
   - `miller`: 3 камеры из `MERCANTILE` (`world_foundation_capture.gd:27-29`) + 1 камера `04_miller_front_stove_sacks` с видом на переднюю витрину, чугунную печь и мешки;
   - `assay`: 3 камеры из `ASSAY` (`world_foundation_capture.gd:32-34`) + 1 камера `04_assay_front_windows` с видом от стола на арочные окна;
   - `chronicle`: 3 камеры из `CHRONICLE` (`world_foundation_capture.gd:37-39`) + 1 камера `04_chronicle_doorway` от порога к прессу;
   - `clinic`: 2 общие камеры `CLINIC` (`04_clinic_couch_and_shutters`, `05_clinic_apothecary_and_casebook`) + 1 камера от порога;
   - `matteo_crown`: портретный крупный план правой стороны головы и сутаны Отца Маттео в `chapel_interior.tscn`;
   - `saloon_detail`: крупные планы «Серебряной Шпоры» и `Chuck-a-Luck` в `copper_mule_saloon.tscn`;
   - (`--after` дополнительно снимает `hud_en` для проверки ширины `PurseHUD` и кадр живого диалога Стерлинга с репликой `«Мистер Крейн»` в `bcw_assay_office.tscn`).
3. Запустить `& $GODOT --path . --script tools/de_slop_capture.gd -- --before` и проверить декодирование всех кадров в `.dream-loop/goal_de_slop/before/`. **Повторно `--before` не перезаписывать!**

### 4.1 Единый набор текстур `256×256 NEAREST` (`tools/build_interior_surface_textures.py` → `assets/textures/town_v2/surfaces/`)
Сгенерировать в `.venv-tools` бесшовные `256×256` текстуры в стиле PSX (дизеринг Байера 4×4 + умеренный микро-износ без кислотного шума, с `_albedo.png`, `_normal.png`, `_roughness.png`):
- `cast_iron` — шероховатый кованый/литой чугун 1890-х с лёгкой патиной и тёплой сажей;
- `aged_brass` — патинированная матово-тёртая латунь с тёмной окантовкой рельефа;
- `burlap_cloth` — грубая мешковина и суровое полотно с диагональным переплетением нитей;
- `worn_enamel` — старая кремово-серая эмаль со сколами по краю;
- `aged_paper` — желтоватая тряпичная бумага 1885–1890 гг. со следами старения;
- `painted_wood` — доски под глухой краской (под охотничье-зелёные панели типографии и крашеные ящики);
- `store_beadboard` — вертикальная дощатая обшивка (вагонка) сельской лавки с тёплым пазом;
- `clinic_wallpaper` — выцветшие обои 1885 г. (серо-шалфейная вертикальная полоса с сыростью у подоконников).

Подключить эти поверхности в `foundation_room_fittings.gd` через метод `textured_surface(stem, tint, uv, roughness, metal)` (`TEXTURE_FILTER_NEAREST_WITH_MIPMAPS`), чтобы **ни один средний/крупный предмет мебели или реквизита больше не использовал голую пластиковую заливку `paint(hex)`**. Для сукна стола Стерлинга и зелёного абажура в `bcw_assay_furnishings.gd` переиспользовать `res://assets/textures/office_surfaces/blotter_{albedo,normal,roughness}.png`.

### 4.2 Переиспользование авторских Blender-моделей из репозитория
- **Печь в лавке Миллера (`miller_mercantile_furnishings.gd:107-111`):** удалить 3 цилиндра-заглушки `Cast-Iron Stove` / `Stove Lid` и смонтировать `preload("res://assets/models/stove_v1/stove_static.res")` (та самая чугунная печь с дверцами и поддувалом, что стоит в салуне и у шерифа) на чугунной плите `Stove Hearth` с аккуратной трубой до потолочного фланца;
- **Рабочие стулья:** смонтировать `preload("res://assets/models/office_props_v1/chair_static.res")` у стола Беллами в Типографии (`chronicle_print_furnishings.gd`) и у стола ревизора в Конторе `BC&W` (`bcw_assay_furnishings.gd`, так, чтобы не мешать стоящему Стерлингу и лучу к `ArthurSterling`);
- **Керосиновые лампы:** заменить состав из 4 цилиндров в `foundation_room_fittings.gd:80-89` на `preload("res://scenes/style_tests/props/oil_lamp_lowpoly.tscn")` (отключив лишние встроенные тени, если они есть, чтобы не превысить лимит `≤ 2` теневых источников в комнате).

### 4.3 Пять авторских низкополигональных Blender 5.2.2 LTS моделей-героев с запечённым Vertex AO (`Col`)
Создать скрипт **`tools/build_interior_hero_props.py`** (по принятому пайплайну `tools/build_npc_props_glb.py` + `office_blender_look.bake_vertex_ao`, `export_vertex_color="ACTIVE"`, встроенный `256×256 NEAREST` атлас + `vertex color AO`, нормальные скосы и фаски, **≤ 1400 треугольников** на модель) с экспортом в **`assets/models/props/town_interiors/`**:

1. **`hero_burlap_sack_1890.glb`** (`≤ 420` трис): осевшее мешковинное дно со складками по углам, округлый мягкий силуэт, перетянутая верёвкой горловина. Полностью **заменяет все 6 `SphereMesh`-мячей в `miller_mercantile_furnishings.gd:116-131`**, с лёгким разворотом и разным масштабом у каждого мешка; на почтовом мешке у окошка аккуратно сохранён трафарет `U.S. MAIL`.
2. **`hero_mercantile_scales_till.glb`** (`≤ 900` трис, либо пара `hero_brass_scales_1890.glb` + `hero_oak_till_1890.glb`): фигурные весы 1890 г. (литое основание, стойка, коромысло, подвесы с чашами) + ступенчатая дубово-латунная касса с рядом клавиш и ящиком. Заменяют примитивы в `miller_mercantile_furnishings.gd:29-32, 133-139`.
3. **`hero_halls_safe_1890.glb`** (`≤ 900` трис): чугунный несгораемый сейф *Hall's Safe & Lock Co.* на 4 литых ножках, с фасками корпуса, углублённой тяжёлой дверцей, латунными петлями, рельефным диском шифра, Т-рукояткой и карнизом. Заменяет коробку в `bcw_assay_furnishings.gd:42-51`, сохраняя картуш `Hall Safe Cartouche` и коллайдер `SAFE`.
4. **`hero_assay_balance_1890.glb`** (`≤ 950` трис): ассайерские аналитические весы в витрине из красного дерева (по образцу Oertling 1890): латунные регулировочные ножки, тонкие угловые стойки, полупрозрачное стекло витрины (`cast_shadow = OFF`), точёная стойка, ферменное коромысло и подвешенные чаши. Заменяют набор в `bcw_assay_furnishings.gd:59-70`.
5. **`hero_printing_press_1890.glb`** (`≤ 1350` трис): открытый чугунный печатный станок 1890-х гг. (ажурные арочные боковины, расширенные лапы, резная поперечина, салазки, винт, талер) с **отдельным дочерним узлом `Flywheel`** (изогнутые спицы, обод и деревянная ручка), к которому подключается `wheel` в `chronicle_print_furnishings.gd` для вращения при `cycle_press()`. Сохраняет макет гранки `Fresh Galley Proof`, луч `PRESS` и приподнятую половицу `Lifted Pine Board`.

После экспорта выполнить `--import` и убедиться, что все меши несут `ARRAY_COLOR` и вписываются в бюджет треугольников.

---

## 5. Рубеж `B` — Убить «клон-коробки»: уникальная отделка 4 комнат, окна-диорамы, плинтусы, грязь и слом сетки

Создать хелпер **`scripts/town/foundation_room_grounding.gd`** (`≤ 380` строк) и подключить к `foundation_room_fittings.gd` и всем 4 `*_furnishings.gd`:

1. **Индивидуальная архитектура 4 интерьеров (никаких 4 одинаковых комнат с разным оттенком штукатурки):**
   - `miller_mercantile`: верх стен `store_beadboard`, тёплая сосновая панель, потёртый дощатый пол, тёмные потолочные балки и рельефный прилавок с фрезерованными филёнками;
   - `bcw_assay_office`: побелённая холодная штукатурка, тёмный ореховый вайнскот, кирпичные пилястры с каменными базами и **каменный тамбурный настил `stone` у входной двери**;
   - `chronicle_print_shop`: прокопчённая тёплая штукатурка, **охотничье-зелёный крашеный вайнскот (`painted_wood`)**, потемневшие промасленные половицы вокруг пресса;
   - `crane_clinic`: **выцветшие обои 1885 г. (`clinic_wallpaper`)**, тусклый старый дуб панелей, локальные пятна старой штукатурки под затворёнными окнами.
2. **Окна с настоящей улицей за стеклом (`miller_mercantile`, `bcw_assay_office`, `chronicle_print_shop`):**
   - Убрать глухие светящиеся бирюзовые блоки `DaylightGlass` (`foundation_room_fittings.gd:50-55`);
   - Поставить полупрозрачное стекло (`alpha ≈ 0.22–0.28`, `cast_shadow = OFF`) и лёгкую уличную диораму за фасадом `-Z` по принципу `copper_mule_saloon.gd:292-355`: деревянный навес и стойки крыльца, грунтовая дорога `road_albedo`, силуэты зданий противоположной стороны Главной улицы (с учётом стороны улицы конкретного дома!), телеграфный столб и небо `saloon_street_sky.png`;
   - Добавить мягкие косые пыльные лучи света из передних окон (`chapel_sunbeam.gdshader` с низкой плотностью, `cast_shadow = OFF`). В `crane_clinic` сохранённые ставни, 3 луча и частицы пыли оставляются на месте.
3. **Заземление всех предметов, грязь порогов и слом сетки `0°/90°`:**
   - Сплошные **плинтусы** и узкая тёмная теневая полоса стыка пола со стеной (`y = 0.004`, `alpha ≈ 0.30`, `cast_shadow = OFF`) по периметру всех 4 комнат;
   - Мягкие тёмные **контактные тени-подложки** (`y = 0.003`, `cast_shadow = OFF`) под прилавками, столами, сейфом, печатным прессом, плитой печи, аптечным шкафом, бочками и группами мешков;
   - **Следы уличной грязи** от входного порога внутрь на `1.5–2.2 м` (по образцу `sheriff_office_furnishings.gd:69-76`) + плетёный половик у входа;
   - **Слом идеальной сетки (`±3–12°`) и живой предметный рассказ:**
     - *Лавка Миллера:* белёсое пятно рассыпанной муки под мешками, чуть скошенный ящик с товаром, слегка развёрнутая торговая книга и канистры масла, деревянный табурет приказчика за прилавком;
     - *Контора BC&W:* латунная плевательница/стойка для трости у входа, повёрнутый рабочий стул `chair_static.res`, мелкая крошка руды у тиглей, неровно лежащие бланки `$5.00` и пресс-папье на сукне Стерлинга;
     - *Типография Chronicle:* слегка выдвинутый под углом стул у стола Беллами, смятые/упавшие на пол оттиски у пресса, многослойные матовые брызги краски и обрезки свинцового набора;
     - *Врачебница Крейна:* мелкая осыпавшаяся штукатурка под ставнями, чуть сдвинутый табурет у накрытой кушетки и табличка 1885 г. на стене (через `PeriodPrintSurface` PNG, без голого `Label3D`).

---

## 6. Рубеж `C` — Режиссура света `60-30-10`, 3D-звук 4 комнат и единый `TownHudStrip`

1. **Световая иерархия `60-30-10` и «открытка с порога» (строго `≤ 2` теневых света в комнате):**
   - Настроить `WorldEnvironment` в 4 `.tscn`-сценах, убрав плоско-светлый `ambient_light_energy`:
     - `miller_mercantile.tscn`: `ambient_light_energy: 0.50 → 0.27`, прохладно-нейтральный заполняющий оттенок `Color(0.84, 0.85, 0.88, 1)`, направленный `FrontDaylight` (`spot_angle ≈ 44°`) на центральный проход и тёплая керосиновая зона (`#FFC278`) над книгой, весами и почтовым окошком;
     - `bcw_assay_office.tscn`: `ambient_light_energy: 0.45 → 0.24`, прохладный корпоративный тон `Color(0.76, 0.83, 0.90, 1)`, жёсткий дневной конус от арочных окон и тёплая зелёная лампа Стерлинга в глубине;
     - `chronicle_print_shop.tscn`: `ambient_light_energy: 0.43 → 0.25`, `Color(0.84, 0.83, 0.78, 1)`, боковой дневной луч скользит по рельефу чугунного пресса и сушащимся оттискам, в глубине светится лампа Беллами;
     - `crane_clinic.tscn`: `ambient_light_energy: 0.32 → 0.22`, приглушённый пыльно-голубой полумрак `Color(0.75, 0.82, 0.86, 1)` с читаемой накрытой кушеткой, медкнигой и достаточной читаемостью аптечного шкафа (без провала в густую черноту).
2. **Позиционный 3D-звук для 4 ранее беззвучных интерьеров (`scripts/town/foundation_interior.gd`):**
   - Смонтировать `AudioStreamPlayer3D` (запуск только при `DisplayServer.get_name() != "headless"`, с явным `LOOP_FORWARD` для фоновых сэмплов на копии WAV):
     - `miller_mercantile`: `boarding_room_tone.wav` (`-25 дБ`, центр), тёплый треск дров `saloon_stove_fire.wav` (`-21 дБ`, в координатах чугунной печи `(2.78, 0.5, -3.44)`), лёгкий ветерок у витрины `saloon_window_wind.wav` (`-26 дБ`);
     - `bcw_assay_office`: `boarding_room_tone.wav` (`-27 дБ`), негромкий ветер у передней рамы (`-27 дБ`) и редкий сухой ход настенных часов у кабинета Стерлинга (`clock_tick.wav` по короткому таймеру с мягким уровнем `-24 дБ`);
     - `chronicle_print_shop`: `boarding_room_tone.wav` (`-25 дБ`), сквозняк у переднего стекла `saloon_window_wind.wav` (`-23 дБ`) и тяжёлый механический проворот пресса при `cycle_press()` (`door_latch.wav` на `pitch_scale = 0.58`, `-12 дБ`, шина `Foley`);
     - `crane_clinic`: глухой тихий фон `boarding_room_tone.wav` (`-28 дБ`) и сквозняк за ставнями `saloon_window_wind.wav` (`-19 дБ`; **БЕЗ тиканья часов**, потому что часы доктора Крейна остановлены!);
     - В общих методах `foundation_interior.gd`: короткий звук щеколды (`door_latch.wav`, `-16 дБ`, `Foley`) при выходе в `leave()` и мягкий шорох бумаги (`paper_turn.wav` / тихий `wick_turn.wav`, если не в headless) при открытии документов в `read_document()`.
3. **Единый `TownHudStrip` (`foundation_interior.gd`):**
   - Убедиться, что плашка в левом верхнем углу (`mount_wallet()`) в лавке Миллера и опциональный компактный маркер `[J] Тетрадь` / `[J] Notebook` используют единый стиль `PeriodUIStyle` (фон `LEDGER_BG`, латунная окантовка `BRASS_DIM`, шрифт `OldStandardTT-Regular.ttf`), корректно ужимаются без наложений в `960×540` и `1920×1080` в RU + EN и сохраняют узел `hud_label` для совместимости с `mercantile_and_assay_test.gd:60`.

---

## 7. Рубеж `D` — Исправление 4 реальных лор-багов, финиш макушки Маттео и микро-фактура салуна

1. **Исправление 4 найденных багов лора + сплошная вычитка новых `.tres`:**
   - **`data/dialogue/sterling_day1.tres` (`L38–39`, `L56–57`):**
     - Сейчас Стерлинг дважды обращается к Элиасу **`"Мистер Вэнс"` / `"Mr. Vance"`** (фамилия бармена Сайласа Вэнса!). Заменить на **`"Мистер Крейн"` / `"Mr. Crane"`** (Стерлинг лично подписывал назначение Элиаса Крейна и с первой встречи называет его по фамилии).
   - **`data/dialogue/jed_day1.tres` (`L56–57`):**
     - Сейчас Джед в День 1 говорит `"А, Вэнс."` / `"Ah, Vance."`. Заменить на **`"А, Элиас."` / `"Ah, Elias."`** (соответствует канону Дня 1: горожане вне конторы `BC&W` знают имя «Элиас»).
   - **`data/dialogue/hank_day1.tres` (`L56–57`):**
     - Сейчас Хэнк в День 1 говорит `"Вэнс"` / `"Vance"`. Заменить на **`"Элиас"` / `"Elias"`**.
   - **`data/dialogue/matteo_day1.tres` (`L21–22`):**
     - Сейчас Отец Маттео в реплике про 11 свечей говорит: `"За одиннадцать человек из четвёртого штрека. Я помню каждое имя. Твоего отца тоже."` / `"For eleven men from the fourth drift. I remember each name. Your father among them."` — это прямо противоречит канону (в октябре 1885 г. в четвёртом штреке погибли 11 шахтёров, а д-р Артур Крейн их лечил и умер лишь в **1888 году**!). Переписать эти 2 строки точно по лору:
       - `text_ru = "За одиннадцать человек из четвёртого штрека. Я помню каждое имя — как помнил их старый доктор."`
       - `text_en = "For eleven men from the fourth drift. I remember each name—just as the old doctor did."`
   - **`data/town/assay_water_report_1885.tres` (`L10`):**
     - Заменить британское `"rust-coloured"` на американское Колорадо 1890 г. **`"rust-colored"`**.
   - Проверить все остальные `data/dialogue/*.tres` и `data/town/*.tres`: ни одного ошибочного обращения `"Вэнс"`/`"Vance"` к Элиасу, ноль слов из `BANNED`, живой сухой слог 1890-х, все `topic_key` и `grant_knowledge` прежние.

2. **Локальная доводка правой стороны макушки Отца Маттео (`father_matteo_atlas_256.png`):**
   - В `02 matteo face` листа 05 прошлого прогона справа на макушке тёмных волос оставалось небольшое светло-серое пятно UV/блика. Точечно затемнить этот участок волос в `assets/models/npc/father_matteo_atlas_256.png` и обновить упакованный атлас в `father_matteo.glb`, **не изменяя ни одного вертекса, кости, `neck`/`head` roll (`0.0`) или позиции пропа**.

3. **Точечная фактуризация деталей Салуна (`scripts/town/saloon_hall_props.gd`):**
   - Заменить гладкие нетекстурированные `_flat()` материалы на секторах «Серебряной Шпоры» и `Big Six`, костяных кубиках `Chuck-a-Luck` и свечах на пианино на приглушённые текстурированные материалы из `assets/textures/town_v2/surfaces/` (`painted_wood`, `aged_paper`, `worn_enamel`), строго удерживая `saloon_hall_props.gd` `< 430` строк и сохраняя 100% прохождение `copper_mule_saloon_stability_test.gd` и `saloon_craft_foundation_test.gd`.

---

## 8. Рубеж `E` — TDD-сьют анти-слоп, полный целевой гейт (`31/31`), 5 обзорных листов `before / after` и чекпоинт

### 8.1 Новый TDD-сьют `tests/town/de_slop_art_polish_test.gd`
Написать `extends SceneTree` сьют, который автоматически проверяет все 7 анти-слоп контрактов:
1. Все 5 новых Blender `.glb` (`hero_burlap_sack_1890`, `hero_mercantile_scales_till` [или пара весы+касса], `hero_halls_safe_1890`, `hero_assay_balance_1890`, `hero_printing_press_1890`) существуют, загружаются без ошибок, содержат запечённый `Mesh.ARRAY_COLOR` и укладываются в бюджет `≤ 1400` треугольников на модель;
2. В `miller_mercantile.tscn` больше нет **ни одного** `SphereMesh`-мешка и смонтирована печь `stove_static.res`;
3. В каждом из 4 интерьеров (`miller_mercantile`, `bcw_assay_office`, `chronicle_print_shop`, `crane_clinic`) **≤ 2** источников света с `shadow_enabled = true`;
4. Все 4 комнаты используют индивидуальные текстуры стен/отделки (не копипасту одного и того же материала), монтируют узел заземления (плинтусы, контактные тени, грязь порога), а Миллер / `BC&W` / Типография имеют прозрачные стёкла, уличную диораму и солнечные лучи;
5. Во всех 4 интерьерах смонтированы позиционные `AudioStreamPlayer3D` узлы фона (`Ambience`); в Типографии вызов `cycle_press()` реально вращает `Flywheel` новой Blender-модели;
6. Все 4 лор-бага исправлены: `sterling_day1`, `jed_day1`, `hank_day1`, `matteo_day1` **НЕ** содержат обращения `"Вэнс"`/`"Vance"` к Элиасу; `sterling_day1` содержит `"Крейн"`/`"Crane"`; `matteo_day1` не хоронит отца в четвёртом штреке; `assay_water_report_1885` использует `"rust-colored"`.

### 8.2 Полный гейт верификации в PowerShell 5.1 (без `&&`, строго после финальной правки!)
```powershell
$GODOT = "C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"
$LINT = ".venv-tools\Scripts\gdlint.exe"

& $GODOT --headless --audio-driver Dummy --path . --import
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& $LINT scripts/
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
```
Далее выполнить и занести результаты в `.dream-loop/goal_de_slop/checks.txt`:
1. **Бюджет строк:** проверить в PowerShell, что каждый `.gd` в `scripts/` имеет `< 1000` строк (а `m1_office_controller.gd`, `copper_mule_saloon.gd`, `town_architecture_builder.gd`, `black_creek_exterior.gd` не раздуты);
2. **10 / 10 Headless Boot Smokes** (`--headless --audio-driver Dummy --path . --quit-after 120 <scene>`): все 10 сцен `exit 0`, **`0 SCRIPT ERROR`**, **`0 SHADER ERROR`**;
3. **31 / 31 Целевой регресс (`0 FAIL`):**
   - Все 30 фокусных сьютов из `GOAL_WORLD_FOUNDATION_P2_4_AND_CAST` (включая `block4_wave1_cast_test.gd`, `copper_mule_saloon_stability_test.gd`, `saloon_craft_foundation_test.gd`, `mercantile_and_assay_test.gd`, `chronicle_and_clinic_test.gd`, `town_exterior_foundation_test.gd`, `world_foundation_cast_test.gd`, `m2a_dawn_lodging_flow_test.gd`);
   - Плюс `tests/town/de_slop_art_polish_test.gd`.
4. **Сверка `SHA-256`** всех **12 защищённых `.glb`** (`sha256-before.csv` vs `sha256-after.csv`).
5. **Оконная пересъёмка `tools/de_slop_capture.gd -- --after`** (строго с окном, камеры идентичны `--before`) и сборка **5 обзорных листов `1920×1080`** в `.dream-loop/goal_de_slop/review/`:
   - `01_hero_props_blender.jpg` — крупные планы 5 новых Blender-моделей с Vertex AO и реальной чугунной печи в лавке Миллера;
   - `02_miller_and_assay_before_after.jpg` — парные `BEFORE / AFTER` с одних камер для Лавки Миллера и Конторы `BC&W`;
   - `03_chronicle_and_clinic_before_after.jpg` — парные `BEFORE / AFTER` с одних камер для Типографии и Врачебницы Крейна;
   - `04_lighting_windows_and_hud.jpg` — 4 «открытки с порога», виды через передние окна на улицу и проверка `PurseHUD` в RU и EN;
   - `05_matteo_crown_dialogue_and_saloon.jpg` — парный `BEFORE / AFTER` крупный план макушки Маттео, кадр диалога Стерлинга (`«Мистер Крейн»`) и крупный план перетекстуренных деталей Салуна.
6. **Остановка на визуальном чекпоинте:** обновить таблицу §2 (не отмечая `DONE` вслепую, если предпросмотр не вернул пиксели), приложить кликабельные `file:///` ссылки на все 5 листов в `review/` и `checks.txt`, и передать на визуальную приёмку владельцу. **НЕ коммитить, НЕ экспортировать, НЕ собирать `.zip`.**
