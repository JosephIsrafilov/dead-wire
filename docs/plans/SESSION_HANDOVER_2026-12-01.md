# FORM 19 (dead-wire) — Session Handover (2026-12-01)

> **Статус на конец сессии:** **ОСТАНОВЛЕНО НА ЧЕКПОИНТЕ 1 ПО ТРЕБОВАНИЮ ВЛАДЕЛЬЦА.**
> Владелец забраковал визуальный результат Фазы 1 (огромная «рама» / раздутые квадратные плечи у персонажей после ретаргета) и попросил сохранить все текущие стейты и обсудить решение в следующей сессии.
> **Ничего не откатывалось и не коммитилось** — рабочее дерево оставлено в чистом, воспроизводимом состоянии с зелёными тестами (`gdlint` 0 ошибок, фокусные тесты 1337 PASS / 0 FAIL, boot smoke exit 0).

---

## 1. Главная проблема для обсуждения в следующей сессии («огромная рама»)

**Замечание владельца (2026-12-01 16:12):**
> *«КАКОГО ХУЯ У ВСЕХ РАМА ТАКАЯ ОГРОМНАЯ? Я В СЛЕД СЕССИИ ЭТО ОБСУЖУ СОХРАНИ ВСЕ СТЕЙТЫ»*

### Что видно глазами на сравнении Before vs After
- **До** ([before/08_flint_closeup.png](../../.dream-loop/polish_p1_v2/before/08_flint_closeup.png), [before/07_amos_closeup.png](../../.dream-loop/polish_p1_v2/before/07_amos_closeup.png)): Флинт — худой высокий викторианский шарлатан с узкими покатыми плечами; Амос — тощий сгорбленный старик с опущенными узкими плечами.
- **После** ([after/08_flint_closeup.png](../../.dream-loop/polish_p1_v2/after/08_flint_closeup.png), [after/07_amos_closeup.png](../../.dream-loop/polish_p1_v2/after/07_amos_closeup.png), [after/09_boone_holster_closeup.png](../../.dream-loop/polish_p1_v2/after/09_boone_holster_closeup.png)): у всех мужских моделей плечи («рама») стали неестественно широкими и квадратными (как подплечники/«шкаф»), хотя стопы действительно стали плоскими на земле, а укус лука у Амоса и пропы Руби/Буна без спайков.

### Точная техническая причина «огромной рамы»
1. **Godot `retarget/rest_fixer/fix_silhouette/enable = true`** при переводе A-pose рига в канонический T-pose в [configure_npc_humanoid_imports.gd](../../tools/configure_npc_humanoid_imports.gd) **раздвинул кости плеч наружу** (`LeftUpperArm` у Флинта уехал с `0.185 м` на `0.225 м`, т.е. **+4 см с каждой стороны = +8 см ширины груди/плеч**), вытянув кожу и рукава вбок как накладные плечи.
2. **Ключицы (`DEF-shoulder.L/R`) в CC0 Quaternius UAL (`AnimationLibrary_Godot_Standard.gltf`)** анимированы под широкоплечий спортивный манекен: в `Idle_Loop`, `Idle_Torch_Loop` и `Idle_Talking_Loop` ключицы приподняты и разведены в стороны, а `DEF-upper_arm` опущена всего на ~65° вместо естественных ~80° вдоль рёбер, что ещё сильнее раздувает силуэт плеч.
3. **Слишком длинный `DEF-shoulder.L/R`** в [autorig_psx_npc_ual.py](../../tools/autorig_psx_npc_ual.py) (`clav_head = 0.032` → `sh_x = 0.185..0.215`), при этом вершины плечевого пояса/груди получили вес `DEF-shoulder` и разъехались вместе с ним.

### Варианты для обсуждения с владельцем в следующей сессии (НИЧЕГО не применять без его решения!)
- **Вариант А (починить текущую Humanoid-ветку — сохранить плоские стопы, нормальные кисти и `BoneAttachment3D`, убрать «раму»):**
  1. Убрать `DEF-shoulder.L/R` треки из `town_npc_library.res` (или занулить вращение `LeftShoulder`/`RightShoulder` в клипах) + посадить `upper_arm` ближе к реальному узкому плечевому суставу (`sh_x` по факту силуэта, без вытягивания ключицы).
  2. Проверить ретаргет **без** `fix_silhouette` (или переводить A-pose → T-pose/приводку без смещения плечевого сустава наружу, либо компенсировать угол `UpperArm` в клипах под узкие покатые 1890-е плечи и естественное прилегание рук вдоль корпуса).
- **Вариант Б (откат 4 NPC к исходным 22-костным моделям `build_psx_npc_v3.py` и точечная правка):**
  - Исходные Tripo 2K модели в `.dream-loop/npc_sources/tripo_bank/` и полный генератор `tools/build_psx_npc_v3.py` полностью целы — исходные `barnaby_flint.glb`, `old_amos.glb`, `sheriff_boone.glb`, `ruby_delacroix.glb` восстанавливаются одной командой Blender.
- **Вариант В (перейти к Фазе 2 — Фаро Руби, или Фазе 3 — Город, а к плечам NPC вернуться отдельно).**

---

## 2. Полная карта текущего состояния рабочего дерева (незакоммиченная работа)

> **КРИТИЧНО:** в репозитории лежит большой объём незакоммиченной работы владельца из предыдущих блоков (Block 1–4.5: NPC, Фаро, городские пропы, салун, диалоги) плюс наработки Фазы 1. **Никогда не делать `git reset`, `git checkout --`, `git stash`, `git clean`.**

### Что добавлено / изменено в рамках Фазы 1 (2026-12-01)
1. **Шаг 1А (сделано агентом `6.2 Sol`):**
   - `tools/build_psx_npc_v3.py` — добавлен режим `--export-static-fbx` (старый путь сборки 22-костных моделей сохранён нетронутым).
   - `.dream-loop/npc_sources/for_rigging/` — 4 чистых статических A-pose FBX (`barnaby_flint_static.fbx`, `old_amos_static.fbx`, `sheriff_boone_static.fbx`, `ruby_delacroix_static.fbx` + `*_atlas_256.png`).
   - `tools/build_npc_props_glb.py` → `assets/models/props/npc/` (`prop_flint_tonic.glb`, `prop_amos_onion.glb`, `prop_boone_revolver.glb`, `prop_ruby_cards.glb`).
   - `scripts/npc/psx_npc_actor.gd` — добавлены `shared_animation_library`, `clip_map`, регистронезависимый поиск `Neck`/`Head` (Сайлас не сломан), хелпер `attach_prop(...)` через `BoneAttachment3D`.
   - `data/npc/mixamo_bone_map.tres`, `tools/convert_mixamo_pack.py`, `tools/build_npc_anim_library.gd`.
2. **Шаг 1Б (сделано в этой сессии — CC0 UAL без ручного Mixamo):**
   - `.dream-loop/anim_sources/ual_cc0/` — скачан **Quaternius Universal Animation Library (Godot Standard, CC0-1.0)** из `J-Ponzo/gltf-universal-animation-library` (`AnimationLibrary_Godot_Standard.gltf`, `.bin`, `LICENSE`) + собран `ual_curated.glb` (16 клипов). Также скачаны для справки CC0 KayKit GLB в `.dream-loop/anim_sources/kaykit_cc0/` (не использованы в рантайме из-за слишком широких мультяшных пропорций).
   - `data/npc/ual_rigify_bone_map.tres` — `BoneMap` (`SkeletonProfileHumanoid`) для Rigify `DEF-*`.
   - `tools/build_ual_signature_clips.py` — собирает 16 клипов из UAL с приземлёнными стопами + IK-слоями (`Amos_Onion_Bite`, `Boone_Holster_Warn`, `Ruby_Card_Idle_Loop`).
   - `tools/autorig_psx_npc_ual.py` — Blender 5.2 авто-риг 4 статических FBX на 23 кости `DEF-*` (`ARMATURE_AUTO` на сваренной прокси + геодезический BFS для отделения рук от плаща/юбки). **Перезаписаны:** `assets/models/npc/{barnaby_flint,old_amos,sheriff_boone,ruby_delacroix}.{glb,glb.import,_manifest.json}`. (`silas_vance.glb` и `clara_hargrove.glb` **не тронуты**!)
   - `tools/configure_npc_humanoid_imports.gd` — прописывает `retarget/bone_map` + `fix_silhouette` в `.glb.import` четырёх NPC с сохранением UID.
   - `assets/animations/town_npc_library.res` — собранная 15 fps `AnimationLibrary` (16 клипов, `Neck`/`Head` очищены).
   - `scripts/town/black_creek_town_cast.gd` и `scripts/town/copper_mule_saloon.gd` — подключены `NPC_ANIM_LIBRARY`, `clip_map` и `attach_prop(...)` для Флинта, Амоса, Буна и Руби.
   - `tests/town/block4_5_living_cast_test.gd` и `tests/town/block4_wave1_cast_test.gd` — обновлены под 23-костный Humanoid-контракт 4 NPC (Сайлас и Клара остались на 22 костях).
   - `tools/polish_p1_v2_capture.gd` — оконный захват 1920×1080 в `.dream-loop/polish_p1_v2/after/` + `after/motion/`.
   - `docs/third_party_assets.md` — зарегистрирована CC0 Quaternius Universal Animation Library.
   - `docs/plans/next/POLISH_PLAN_NPC_FARO_TOWN.md` — мастер-план полировки всех 3 направлений (Фаза 1, Фаза 2, Фазы 3А–3В) с трекером прогресса.

### Кадры для сравнения (все на диске)
- **Before (исходные 22-костные NPC):** `.dream-loop/polish_p1_v2/before/` (12 кадров + `motion/` + `capture.json`).
- **Static + 4 пропа (Шаг 1А):** `.dream-loop/polish_p1_v2/static-and-props.png`.
- **After (текущий Humanoid-кандидат с проблемой «рамы»):** `.dream-loop/polish_p1_v2/after/` (12 кадров + 15 кадров `after/motion/`).
- **Отклонённый патч первой попытки `6.2 Sol` (НЕ применять):** `.dream-loop/polish_p1/phase1-source.patch`.

---

## 3. Последние проверенные метрики (2026-12-01 16:09)

- **`.venv-tools\Scripts\gdlint.exe scripts/`** — `0` ошибок.
- **`tests/npc/psx_npc_pipeline_test.gd` (Сайлас):** `174 PASS / 0 FAIL`, `assets/models/npc/silas_vance.glb` SHA-256 `B91E87E51DB1DB1F1640C634A11B36C1C8141B2E5113FC162C19387A2755CDAB` (не изменён).
- **`tests/town/block4_5_living_cast_test.gd`:** `193 PASS / 0 FAIL`.
- **`tests/town/block4_wave1_cast_test.gd`:** `970 PASS / 0 FAIL`.
- **Boot smoke (`--quit-after 120`):** `scenes/town/black_creek_exterior.tscn` и `scenes/town/interiors/copper_mule_saloon.tscn` — оба `exit 0`, `0 SCRIPT ERROR`.

---

## 4. Оставшиеся утверждённые фазы в `docs/plans/next/POLISH_PLAN_NPC_FARO_TOWN.md`

1. **Фаза 1 (Чекпоинт 1 — НА ПАУЗЕ):** решить с владельцем проблему «рамы» (широких квадратных плеч) у NPC.
2. **Фаза 2 (PENDING):** Фаро Руби — авторский 3D-стол `faro_table_1890.glb`, латунная коробка, кейскипер, подвесная лампа, чистый диегетичный UI без `[EV +7%]`, 4-ходовая интерактивная обучающая первая партия (`MODE_TUTORIAL`).
3. **Фаза 3А (PENDING):** Город Блэк-Крик — **золотисто-пыльный горный Колорадо (*RDR2 Valentine / Strawberry*)** (`sun -24°`, тёплая дымка `30–190 м`, пыль в воздухе, текстурированные горные хребты вместо unshaded-конусов, рельефный грунт/колеи, каменистый ручей + `Yellow Boy`).
4. **Фаза 3Б (PENDING):** Фасады и материалы («смерть пластику» — текстурированные тримы, глубокие окна, полноценный Шерифский дом + Калабуз §5.3 вместо кубика за Буном, тёмные бутылки у Флинта).
5. **Фаза 3В (PENDING):** Вестерн-наполнение улицы и закрытие пустот (загоны, поилка, коновязи, бочки/ящики/колёса, тест «30-сек клипа»).

## 5. Среда и инструменты (Windows PowerShell 5.1 — без `&&`)

- **Blender 5.2.2 LTS:** `"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"`
- **Godot 4.7.1:** `"C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"` *(запускать напрямую из PowerShell, не через Python subprocess; вне песочницы т.к. путь на Desktop)*
- **Python venv:** `.venv-tools\Scripts\python.exe`
- **Lint:** `.venv-tools\Scripts\gdlint.exe scripts/`
- **Запреты:** никогда не запускать `graphify`; не трогать `silas_vance.glb` и каркас пансиона Харгроув (Scope Lock); говорить с владельцем по-русски.
