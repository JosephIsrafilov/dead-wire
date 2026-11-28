# FORM 19 (dead-wire) — HANDOVER (read this first)

Обновлён **2026-11-28**. Опорная база **`main` / `b53d504`** (полный SHA `b53d504a6eb674aa46c82a845fed6b60212fd249`) включает ребрендинг **`FORM 19`**, визуальный апгрейд M1/M2-A, **принятого Сайласа Вэнса PSX v3**, диалоги **«Живое кино»** и **ядро бара «Медного Мула»**.
**Активный хэндовер для продолжения с новой сессии:** [`docs/plans/SESSION_HANDOVER_2026-11-28.md`](./plans/SESSION_HANDOVER_2026-11-28.md) *(банк 3D-моделей остальных 9 видимых NPC через Tripo AI + ревизия интерьера и прозрачной двери салуна + зачистка недочётов улицы Блэк-Крик + дальнейшие блоки Этапа 2 без спешки)*.
Исторические снимки `docs/plans/SESSION_HANDOVER_2026-11-24.md` и `docs/plans/SESSION_HANDOVER_2026-11-23.md` сохраняют прежний контекст, но их статусы ветки, RED-заготовок и незакоммиченных файлов **не описывают текущую базу**. История прошлых циклов — `docs/plans/HANDOVER_HISTORY.md` и `git log`.
Документы на русском (кроме `AGENTS.md` и `docs/AGENT_RULES.md`), код и комментарии на английском.

## 1. Текущее состояние (M1 Final + M2-A + Салун база; main / b53d504)

- **Движок:** Godot 4.7.1 stable (`C:/Users/YUSIF/Desktop/Godot_v4.7.1-stable_win64.exe/Godot_v4.7.1-stable_win64_console.exe`).
- **Рабочая ветка:** `main`, опорный коммит **`b53d504`**. Вне коммита остаются только два неиспользуемых файла-дубля атласа (`assets/models/npc/silas_vance_silas_psx_atlas_256.png` и `.import`).
- **Принятый Checkpoint 3 — Сайлас Вэнс PSX v3 + «Живое кино» + ядро бара «Медного Мула» (2026-11-28).** Сайлас v3 собран из модели Tripo `b6574a2b` через `.dream-loop/npc_sources/psx_v3/rig_and_export_silas_v3.py`: исходные руки/предплечья Tripo и утверждённый атлас `256×256` сохранены полностью, добавлено мягкое полосатое полотенце на `prop_R` и поправлен естественный хват стакана левой рукой `hand_L` без изменения размеров рук. Метрики модели: **1510 треугольников, 2035 вершин, 22 кости**, `bone_roll` `neck=0.0`/`head=0.0`, рост `~1.8144 м`, **4 клипа `30 fps LINEAR`** (`idle_prop` 4.0 с, `talk_nod` 1.4 с, `react_tell` 1.2 с, `pour_serve` 1.8 с).
  - Проверено после финальной сборки: Blender `Clearance passed across 4 clips x 13 samples` (`towel contact y=1.0671..1.0671`, `dorsal margin=0.0664..0.0703`), `.venv-tools/Scripts/gdlint.exe scripts/` — **0 ошибок**, Godot `--import` и headless boot салуна exit `0` (**0 `SCRIPT ERROR`**). Шесть фокусных сьютов дали **329 PASS / 0 FAIL / 0 `SCRIPT ERROR`** (`psx_npc_pipeline_test` 174, `living_cinema_dialogue_test` 60, `saloon_bar_service_test` 27, `copper_mule_saloon_stability_test` 10, `scene_transition_test` 19, `m2a_dawn_lodging_flow_test` 39); сняты и визуально проверены **9 оконных кадров `1920×1080`**, **48 кадров движения** и крупные кроп-листы хвата. Полный `tools/run_all_tests.sh` к этому чекпоинту не запускался.
- **Чекпоинт салуна, полная ревизия анатомии, рук, полотенца, атласа и 30 fps анимаций Сайласа Вэнса (2026-11-27).** По туторам PSX/Mouthwashing и гайдам `arjun988/blender-skills` пересобраны геометрия, импорт и риг (`tools/build_silas_vance_blender.py`, `tools/psx_npc_rig_lib.py`, `tools/silas_painted_atlas.py`, `assets/models/npc/silas_vance.glb.import`): **2108 треугольников, 22 кости, высота `1.820 м`, нулевой `neck`/`head` roll, `animation/fps=30` при импорте и 4 клипа `30 fps LINEAR` (`idle_prop` 4.0 с, `talk_nod` 1.4 с, `react_tell` 1.2 с, `pour_serve` 1.8 с)**. Устранено вертикальное растяжение головы (`HEAD W=0.198 м, D=0.214 м, H=0.226 м, H/W=1.141`, подчелюстная площадка + чистая шея + 1:1 UV по измеренным координатам глаз `mw_face_uv.png`), убраны зебра-полосы с рукавов (ткань рубашки и полосатый лён полотенца из `silas_cloth_sheet.png`), убраны пики плеч и скручивание рукавов (параллельный перенос колец `tube` + спрятанная в пройме вставка), заменены «раздельные палочки-вилки» и пережатые запястья на цельносварные предплечье→запястье→ладонь с распределённым пронационным роллом, естественным хватом пальцев и мягким свёрнутым льняным полотенцем с двойной бордовой каймой на анимированной `prop_R` (в `react_tell` аккуратно складывается под правую кисть без перекрытия стакана; верхняя кайма фартука опущена ниже кромки жилета на уровень бёдер `0.935 м`, чтобы не просвечивать сквозь стакан).
  - Проверено после финальной сборки `silas_vance.glb` и перевода импорта на `30 fps`: Blender rebuild & clip clearance audit exit `0` (`min_towel_z=1.0736`, `react_tell min_front_z=1.0700`), `.venv-tools/Scripts/gdlint.exe scripts/` — **0 ошибок**, `--import` exit `0`, `git diff --check` и LF — чисто, headless boot салуна exit `0` (**0 SCRIPT ERROR**). Шесть фокусных сьютов дали **329 PASS / 0 FAIL / 0 SCRIPT ERROR / 0 WARNING** (NPC **174**, диалог **60**, бар **27**, салун **10**, переход **19**, рассвет и пансион **39**), оконная съёмка в `.dream-loop/saloon_silas/` — **9 кадров 1920×1080**, 48 кадров движения + 4 contact sheets + боковой ростовой кадр `polish_after/01_silas_fullbody_boots_rag.png` (визуально проверены; прежние кадры сохранены в `.dream-loop/saloon_silas/rework_before/`). Полный `run_all_tests.sh` после этой ревизии не повторялся.
- **Чекпоинт салуна, ревизия пропорций, рук, анимаций и диалогов (после Фазы 3).** Исправлены анатомические пропорции Сайласа при сохранении 22 костей, нулевого `neck`/`head` roll и `1948` треугольников (`height = 1.824 м`, ширина головы с ушами `0.188 м` / черепа `0.164 м`, шея `0.128 м` в плотном воротнике, плечи `0.581 м`, соотношение плечи/голова `3.09×`, сглаженная пройма без торчащих углов). Сайлас сдвинут к стойке (`z = 4.58`), пересобраны раздельные 4-палые кисти с большим пальцем, пустой прозрачный гранёный стакан (`alpha = 0.30`), мягкое белое полотенце на `prop_R` с тонкой полоской по краю и плоскостной 2-bone IK во всех 4 клипах `30 fps LINEAR`. В `scripts/dialogue/living_cinema_director.gd` ускорена печать (`REVEAL_RATE = 88.0`, короткие паузы на знаках, `GLASS_CONTACT_SECONDS = 0.42`), сняты висячие задержки и переписаны RU/EN реплики `data/dialogue/silas_day1.tres`.
  - Проверено после финальной сборки `silas_vance.glb`: Blender rebuild exit `0`, замер пропорций `.blend`, `.venv-tools/Scripts/gdlint.exe scripts/` — **0 ошибок**, `--import` exit `0`, `git diff --check` и проверка LF — чисто, headless boot салуна exit `0` (**0 SCRIPT ERROR**). Шесть фокусных сьютов дали **329 PASS / 0 FAIL / 0 SCRIPT ERROR** (NPC **174**, диалог **60**, бар **27**, салун **10**, переход **19**, рассвет и пансион **39**), оконная съёмка в `.dream-loop/saloon_silas/` — **9 кадров 1920×1080 и 48 кадров движения** (`02`, `03`, `03b`, `04`, `04b`, `06` и клипы `idle_prop`/`talk_nod`/`react_tell`/`pour_serve` осмотрены). Полный прогон `run_all_tests.sh` после этой ревизии не повторялся (предыдущий полный прогон в `.dream-loop/saloon_silas/phase3_full_final.log`: 135/176 сьютов, 3600 PASS, 41 сбой).
- **Чекпоинт салуна, Фаза 3.** Сайлас выдвигает физический стакан по стойке. Четыре напитка, целые центы и жетон на пиво описаны в `data/town/saloon_drinks.tres`. Оплаченный напиток можно выпить в разговоре или со стойки по `[E]`. До первого глотка текущий оплаченный стакан сохраняется при повторной попытке заказа. Кофе отрезвляет, опьянение меняет только салунную камеру и цвет по краям кадра.
  - В `data/dialogue/silas_day1.tres` 31 узел и 20 вариантов RU/EN. Хаб и меню бара поддерживают `1–5`, пройденные темы отмечаются, кошелёк виден в меню бара. Пунктуация задаёт паузы в печати и жесты Сайласа. Сохранённый `false` теперь не активирует факт графа.
  - Сайлас пересобран в Blender 5.2.2. **1954 треугольника, 22 кости и 4 клипа 30 fps LINEAR** (`idle_prop` 4,0 с, `talk_nod` 1,4 с, `react_tell` 1,2 с, `pour_serve` 1,8 с). Проверены контакт стакана и кистей со стойкой, связность запястья в подаче, хват стакана и зазоры с задником. В салуне добавлены мягкое мерцание люстр и пыль в световых зонах.
  - Шесть фокусных сьютов дали **329 PASS / 0 FAIL / 0 SCRIPT ERROR**, все exit `0`. NPC **174**, диалог **60**, бар **27**, салун **10**, переход **19**, рассвет и пансион **39**. Линт и boot салуна exit `0`. Оконная съёмка дала **9 кадров 1920×1080 и 48 кадров движения**. Сопоставимая база Фазы 2 лежит в `.dream-loop/saloon_silas/phase3_before/`.
  - В окне WASAPI на шине Foley получены все четыре звука подачи и проверено скольжение стакана с `z=3.92` до `3.66`. Кадры `03`, `04`, `04b`, `05`, `06`, `06b` и ключевые позы двух клипов просмотрены после финального экспорта. Blender завершил экспорт с кодом `0`, в логе осталась ошибка записи системной миниатюры .blend. Импорт Godot завершился с кодом `0` с тремя прежними предупреждениями duplicate UID.
  - В полном прогоне с отдельными профилями **135/176 сьютов, 3600 PASS, 41 сбой, exit 1**. Совпали 40 упавших сьютов из прогона Фазы 2. `duty_sheet_test.gd` прошёл с 35 PASS. `filed_reply_wire_test.gd` завершился аварийно уже после 7 PASS и отдельно повторился с 7 PASS и exit `0`. Полный лог находится в `.dream-loop/saloon_silas/phase3_full_final.log`.
- **Фаза 2, принятая база до полиша.** В `data/dialogue/silas_day1.tres` было 24 узла и 12 вариантов RU/EN. Приветствия и разговор о Ночи 1 учитывают факты смены и знания Элиаса. Молчание может открыть зацепку о Флинте и Стерлинге и повышает доверие. Камера за 0,35 с сужает FOV до 57° при базовых 65°, ходьба временно заблокирована, мышь сохраняет микрообзор. `Esc` замораживает разговор, RU/EN переключается на текущей реплике.
  - Пять фокусных сьютов, **266 PASS / 0 FAIL / 0 SCRIPT ERROR**, все exit `0`. Диалог **47**, NPC **151**, салун **10**, переход **19**, рассвет и пансион **39**. Импорт exit `0` с тремя прежними предупреждениями duplicate UID, линт и headless boot салуна exit `0`, 0 ошибок.
  - Оконная съёмка дала **7 кадров 1920×1080** и **36 кадров движения**. Визуально проверены `after/04_dialogue_living_cinema_ru.png`, `04b_dialogue_dramatic_ru.png` и `05_dialogue_living_cinema_en.png` в `.dream-loop/saloon_silas/`. Тонкие полосы видны на `04b`, лицо и реквизит читаются во всех трёх кадрах. Отдельный оконный тест подтвердил переход FOV туда и обратно и сигнал `bottle_knock` на шине Foley.
  - Переключение между двумя нативными окнами Windows подтвердило паузу при потере фокуса и возврат захвата мыши в активный диалог.
  - Полный `tools/run_all_tests.ps1` дал **134/175 сьютов, 3509 PASS, 41 сбой, exit 1**. Те же 40 сбоев утверждений воспроизведены на копии до Фазы 2. `duty_sheet_test.gd` завершился с кодом `-1073741819` в полном прогоне и отдельно дал **35 PASS / exit 0** и на текущем дереве, и на базе. Git Bash был недоступен из-за ограничения Windows-среды. Boot офиса M1 дал exit `0` с одинаковым шумом завершения на обоих деревьях (14 ObjectDB, 2 ресурса).
- **Сайлас Вэнс — принятая база Фазы 1, стиль `FORM 19 × Mouthwashing`:** полностью авторская PSX-геометрия (**1954 треугольника**, **2299 вершин**) с коренастыми пропорциями `1:7.3`, бесшовной скошенной кокеткой плеч и проймами жилета, сглаженными рукавами/предплечьями (`52°` crease split), сомкнутыми кистями, собранным в правый кулак льняным полотенцем с двумя свисающими полосатыми углами, тазовым переходом, брюками со складкой у щиколотки и вылепленными кожаными сапогами 1890-х (каблук, рант, потёртый мысок). Анимации переведены с дёрганых `12 fps STEP` на плавные **`30 fps LINEAR`** (`idle_prop` 3.0s, `talk_nod` 1.4s, `react_tell` 1.2s). Поверх экрана загрузки (`SceneTransitionManager` + `materials/shaders/vintage_film_overlay.gdshader`) добавлен эстетичный слой киноплёнки 1890-х (18 fps мерцание затвора, микро-дрожание кадрового окна, серебряно-сепийное зерно, вертикальные царапины целлулоида, пылинки, виньетка со скруглёнными углами рамки и едва заметная перфорация по краям). `psx_npc_pipeline_test.gd` **151 PASS**, `scene_transition_test.gd` **19/19 PASS**, `copper_mule_saloon_stability_test.gd` **10/10** (**17 MultiMesh / 251 MeshInstance**, 0 PCSS), `gdlint scripts/` — **0 ошибок**, boot smoke exit `0`. Полная регрессия в Фазе 1 не запускалась.
  - Сопоставимые оконные `01/02/03/03b` (`1920×1080`, одинаковые камеры и `--fixed-fps 60`) в `.dream-loop/saloon_silas/phase1_6_before/` и `after/`. Принятый пустой BEFORE и кадры Фазы 1 не перезаписаны. Исходники Фазы 1.5 сохранены в `phase1_5_source/`; новый `.blend` — `.dream-loop/npc_sources/silas_vance.blend`.
- **Фаза 1.5 (исторический снимок, художественно отклонена):**
  - По запросу владельца hero-бюджет расширен до `1100–1600`; новый GLB **1596 треугольников**, 22 кости, высота `1.823 м`. Риг, нулевой roll, три STEP-клипа и Head-Look сохранены. Прежняя модель/кадры Фазы 1 сохранены в `.dream-loop/saloon_silas/phase1_accepted/`.
  - Вместо свотчей — `tools/silas_painted_atlas.py`: оригинальная NumPy-рисовка цельных UV-островов `512×512`, без скачиваний. Имя `silas_vance_atlas_256.png` сохранено ради совместимости, фактический размер 512. Лицо/глазницы/веки/щетина, потёртый жилет, складки хлопка, лён и выцветшая бордовая полоска полотенца нарисованы в анатомических координатах. Нет отдельных плоских глаз/бровей/лацканов.
  - Smooth-органика и sharp-реквизит; голова 12 сегментов с рельефом носа/скул/глазниц, объёмные волосы и цельные усы-подкова; 10-гранные предплечья, согнутые пальцы, смешанные веса на 238 вершинах. Стакан 10-гранный, толстое дно, отдельная полупрозрачная поверхность; полотенце из шести изогнутых сечений.
  - Материалы: кожа/волосы/ткань roughness `.91`, specular off; латунь metallic `.78` / roughness `.36`; стекло `.05` / `.16`, alpha `.48`, depth prepass. Emission выключен у всех; AO и nearest+mipmaps сохранены.
  - `psx_npc_pipeline_test.gd`: **148 PASS**, салун **10/10**, **17 MultiMesh / 251 MeshInstance**, линт 0, boot exit 0. Ни один прежний риг/gaze/contact assert не ослаблен; обновлены только разрешённый бюджет и материал-контракт. Новая проверка хвата предотвращает попадание вершин левой кисти внутрь стакана; статический cross-review дополнительно проверил поверхности хвата. Логи `.dream-loop/saloon_silas/phase1_5_checks/`; импорт — прежние 3 duplicate UID, без SCRIPT ERROR.
  - Четыре итоговых оконных кадра `after/01`, `02`, `03`, `03b_silas_portrait_check.png` открыты и просмотрены агентом. `01–03` сохраняют принятые камеры; `03b` — отдельный контрольный 3/4 ракурс с FOV `45°` и нейтральным направлением головы, не замена игрового кадра. Фаза 2 не начата.
  - **Постоянное решение владельца:** больше никогда не запускать `graphify` в этом проекте; записано в `AGENTS.md` и project memory. Не исполнять старые указания об обновлении графа.
- **Фаза 1 к чекпоинту 1 (историческая база до hero-доводки; технический пайплайн принят):**
  - Сайлас стоит в `(1.90, 0, 4.78)`, модель `+Z` развёрнута к залу (`-Z`); **936 треугольников с реквизитом / 22 кости / 1.82 м**, атлас `256×256`, vertex AO, матовые материалы. Артефакты: `assets/models/npc/silas_vance.glb`, `silas_vance_atlas_256.png`, `silas_vance_manifest.json`; исходник `.dream-loop/npc_sources/silas_vance.blend` вне git/экспорта.
  - Библиотека `tools/psx_npc_rig_lib.py` + `tools/build_silas_vance_blender.py`; установленный CLI — **Blender 5.2.2 LTS** по заданному пути. В этой версии glTF использует `export_force_sampling`. Экспортёр переводит движущиеся sampled tracks в LINEAR: helper явно сохраняет их как glTF `STEP`; фактические интервалы `[0, 2.833333]`, `[0, 1.416667]`, `[0, 1.166667]`, 12 fps. Отдельно проверен сохранённый `.blend`: roll neck/head `0.0`, transforms рига/меша identity.
  - `PSXNpcActor` + `psx_npc_head_look.gd` (`SkeletonModifier3D`) применяют взгляд после animation mixer, не накапливая позу; оси переводятся через global rest. Neck/head `35/65%`, пределы `±42° / ±18°`, front gate `±75°`, reach `6.5 м`, override для предметных точек. Диалоговый focus — грудь/руки. `silas_vance_controller.gd` держит hall-facing Interactable над стойкой; `[E]` пока только кивок, разговор — Фаза 2.
  - Финальные проверки: `tests/npc/psx_npc_pipeline_test.gd` **141 PASS**, `copper_mule_saloon_stability_test.gd` **10/10**, **17 MultiMesh / 251 MeshInstance**; `gdlint scripts/` и новый capture — **0 ошибок**; boot салуна exit `0`; **0 SCRIPT ERROR/ERROR/WARNING в этих финальных тестах/boot/capture**. Импорт exit `0`, только прежние 3 duplicate UID. Полная регрессия и экспорт в Фазе 1 не повторялись.
  - AFTER `01–03` (`1920×1080`, прежние координаты/FOV/PSX) открыты и просмотрены; также просмотрены QA-листы всех 36 оконных кадров трёх клипов в `.dream-loop/saloon_silas/motion/`. `react_tell` ставит стакан и ладони на cap, скиннинг проверен по 13 samples/clip; контакт во время удержания `y≈1.071` при cap `1.070`. Кадры Фазы 0 сохранены без пересъёмки.
  - **Уточнение владельца:** `SilasCaptureCameras` удалены из production `.tscn`; шесть позиций/targets теперь константы только `tools/saloon_silas_capture.gd`. `--before` отказывается перезаписывать принятый baseline; `--after` в Фазе 1 снимает только `01–03`; `--motion` добавляет последовательности клипов. До ОК не начинать Фазу 2.
- **Реально повторено 2026-11-26 (Фаза 0; выборочная регрессия, не полный baseline проекта):**

  | Сьют (`tests/`) | PASS | FAIL | Exit | SCRIPT ERROR |
  |---|---:|---:|---:|---:|
  | `events/window_figure_uncanny_test.gd` | 38 | 0 | 0 | 0 |
  | `office/office_wall_dressing_test.gd` | 26 | 0 | 0 | 0 |
  | `office/shift_target_highlight_test.gd` | 21 | 0 | 0 | 0 |
  | `town/black_creek_phase4_dressing_test.gd` | 42 | 0 | 0 | 0 |
  | `town/room_calendar_and_note_test.gd` | 50 | 0 | 0 | 0 |
  | `town/copper_mule_saloon_stability_test.gd` | 10 | 0 | 0 | 0 |
  | `town/boarding_house_ground_floor_traversal_test.gd` | 6 | 0 | 0 | 0 |
  | `town/black_creek_chapel_test.gd` | 20 | 0 | 0 | 0 |
  | `audio/footstep_surface_test.gd` | 317 | 0 | 0 | 0 |
  | **Итого: 9 сьютов** | **530** | **0** | **все 0** | **0** |

  - `gdlint scripts/`: **0 ошибок**, exit `0`. Четыре headless boot smoke (`m1_office`, `black_creek_exterior`, `boarding_house_room`, `copper_mule_saloon`, `--quit-after 120`): **все exit `0`, 0 `SCRIPT ERROR`**, без сообщений ERROR/WARNING в этих boot-логах.
  - **Не скрывать teardown-шум:** ObjectDB leaks у `window_figure_uncanny` (10), `office_wall_dressing` (12), `shift_target_highlight` (10), `black_creek_phase4_dressing` (12), `footstep_surface` (2). `office_wall_dressing` и `footstep_surface` также сообщают `1 resources still in use at exit`; dressing — утечки Dummy renderer RID. Это сообщения WARNING/ERROR при завершении, несмотря на exit `0`; не заявлять «0 всех ERROR».
  - Логи: `.dream-loop/saloon_silas/phase0_checks/`. После добавления камер салун повторно **10/10 PASS**: **17 MultiMesh, 250 MeshInstance**, PCSS у оконных SpotLight выключен, PBR triplets валидны; повторный `--import` и линт exit `0`. Импорт предупреждает о трёх уже существующих duplicate UID между `materials/style_tests/textures/psx/` и историческими копиями в `docs/research/first_night_2026-10-12_sound_handoff_final_2507287/q2_parity/` (`card_morse_stock`, `form_night_copy`, `map_division`); эти чужие ассеты не изменялись.
  - `tools/saloon_silas_capture.gd -- --before`: **6 оконных PNG `1920×1080`**, каждый открыт и просмотрен агентом, `.dream-loop/saloon_silas/before/`. Шесть позиций камер были зафиксированы в Фазе 0; по уточнению владельца в Фазе 1 перенесены в константы `tools/saloon_silas_capture.gd`, без изменения координат и без пересъёмки BEFORE; PSX `SALOON_WARM`, presentation mode `1`, FOV `65°`. RU/EN кадры пока пустые staging points, без поддельного диалога/посуды. Флаг `--after` выбирает отдельный каталог; реальная постановка диалога/заказа добавляется только в соответствующих следующих фазах.
  - **Не проверялось заново:** полный `run_all_tests.sh`, `first_night_playthrough.gd`, экспорт, аудиозамеры/прослушивание и художественная приёмка остальных локаций. Результаты ниже с датой 24 ноября — история, не новый прогон.
- **Чекбоксы roadmap сверены по объёму доказательств:** 0.3, 0.4, 1.1 и контракт Фазы A подтверждены; внутри остальных пунктов отмечены проверенные подпункты. Северный ввод линии 0.2 не подтверждён, конкретный визуальный полиш 0.5 и понятность новичку 1.2 остаются открыты; Фазы B–D и пансион не объявлены целиком художественно принятыми по одним headless-тестам.
- **Игровой поток M1 (гибридный):**
  1. **Вход и свободная ходьба (`WASD` + мышь `[CAPTURED]`):** Элиас заходит в станцию Блэк-Крик ночью;
     может осмотреть комнату (печь, полки, книги, дверь, окно) и сесть за телеграфный стол (`[E]` на стул).
  2. **Посадка за рабочий пост (`SeatedStationController`, вид 360°):** курсор `[VISIBLE]`, полный
     круговой обзор по клавишам/кнопкам:
     - `A` / `‹`: `Стол → Поездной сигнал → Дверь → Подшивка → Стол`
     - `D` / `›`: обратное кольцо
     - `W` / `⌃`: прямо к `Стол` из любой позиции; `S` / `⌄`: прямо к `Дверь` из любой позиции
     - Взаимодействие кликом ЛКМ по приборам/папкам/рычагу, ПКМ прильнуть к окну, колесо мыши — фитиль лампы, `Пробел`/удерж. ЛКМ — телеграфный ключ.
  3. **Рассветный уход:** после завершения смены появляется `[Tab]` / `Встать`, Элиас встаёт и
     выходит через входную дверь. (В M2-A этот выход перейдёт в рассветную дорогу домой и сон.)
- **Визуал и предметная среда (доведено в финализации M1):**
  - **Восточная стена:** `Bookcase` с томами `PhLedgerVolumes` (`(2.62, 0, -0.45)`), рядом тумбочка
    `CornerSideTable` (`(2.55, 0, -1.62)`) с горящей латунной свечой `CornerCandle` (`CandleLife`,
    теплое мерцание с тенями); `StoveEmberLight` вынесен наружу решётки печи; без-теневой black-crush
    смягчён в `psx_grade.gdshader` (`ambient_light_energy = 0.095`, `tonemap_exposure = 1.36`).
  - **Левый простенок (`RoutingBoard`, 1890s Train-Order Signal Stand):** перестроен по историческим
    референсам 1890-х (чугунная A-рама `CastIronWorn`, зубчатый квадрант, тяга и шкив вверх,
    латунный репитер-диск с двумя аспектами, эмалевые таблички на заклёпках, тёплый керосиновый
    бра `RoutingBoardSconceLight`, RU/EN подписи).
  - **Стол и бумаги:** `PreviousSheet` лежит на свободном зелёном сукне слева от основного листа
    (`(-0.27, -0.0115, 0.03)`), а не свисает с края; `CopyCommitDesk` пересобран в ореховые
    планшеты-клипборды с латунными зажимами, штемпельной подушечкой и угловыми штампами;
    `DocumentViewer` стилизован под состаренный пергамент 1890-х со шрифтом `OldStandardTT` и
    тонким сепия-скроллом (горизонтальный скролл ленты отключён, когда полоса помещается в окно).
- **Бренд, иконка и главное меню (`FORM 19`):**
  - Витринное название игры — **`FORM 19`** (`MainMenu.WINDOW_TITLE`); внутренний `config/name="dead-wire"` в `project.godot` сохранён для совместимости путей настроек и сейвов.
  - Иконка — сургучно-латунная печать 1890-х с рельефным `19` и `· — ·` (`icon.ico` на 7 размеров `16..256 px`, `icon.png`, обновлённый `icon.svg`, мастер `assets/branding/form19_icon_master.png`, генератор `tools/build_form19_icon.py`).
  - Главное меню (`scenes/ui/main_menu.tscn`, `TitleMood`, `TitleBackdrop3D`) рендерит в реальном времени 3D-диораму ночного депо через 5-битный Bayer PSX-шейдер с живым мерцанием лампы, параллаксом от мыши, редким импульсом `· — ·` и силуэтом за забором; настройки оформлены через `PeriodUIStyle` в 3-вкладочную книгу (`Игра / Звук / Экран`) с быстрым переключателем `RU | EN` и живым звуком по аудиошинам.
- **M2-A и Блэк-Крик (Фаза 6 принята):**
  - Проходимость моста в обе стороны (`tests/town/m2a_street_traversal_test.gd` — 8/8 PASS), связка рассвета/пансиона/сна/дня (`tests/town/m2a_dawn_lodging_flow_test.gd` — 27/27 PASS).
  - Визуал Фазы 6 (27 кадров в `.dream-loop/town_overhaul/phase6/`): выправлены рампа моста, телега со спицованными колёсами на грунте, вывески кузницы/врачебницы/ворот `MJ`, копёр и заснеженные хребты, белёная часовня с посаженными на склон елями, дневное освещение салуна «Медный Мул» в 11:30 и вид из окон Комнаты № 4. Готово к переходу в **M2-B1**.
- **Визуал и UX Фаз 1–3 (историческая приёмка кадров `1920×1080`; реализация включена в `889a222`):**
  - **Фаза 1 (Депо и ночное интро):** перестроенное вытянутое 1890-х депо (`BLACK CREEK / ELEV. 8,850 FT.`), колея синхронизирована через `scripts/town/black_creek_rail_layout.gd`, реальные двери и торцевые пандусы, мягкая ночная дымка, плавный подъезд в интро.
  - **Фаза 2 + дожим (`M1Office`):** вертикальная вагонка, потёртый пол, кованые балки, 1890s Капитанское кресло, ключ Bunnell, тёмная полость резонатора, регистр со стеклом, наколка и спички на открытой столешнице, чугунная печь с алым жаром, сектор пульта с потолочными тягами, угольный плащ и обруч Form 19 (`m1_office_controller.gd` по-прежнему `997` строк).
  - **Фаза 3 (Блэк-Крик):** еловые группы по горизонту, небо и дымка Колорадо, дощатые переходы, заграждения на концах дороги, деревянный указатель RU/EN, компактный HUD, опущенные `DawnWalkThoughts`, памятка `J`/`F1` и читаемая газета *Black Creek Chronicle* (14 апр. 1890, RU/EN) у типографии.
  - **Актуальная регрессия Фазы 3:** `m2a_street_traversal` 17/17, `night_approach_playtest_flow` 29/29, `phase2_hybrid_flow` 36/36, `main_scene_smoke` 11/11, `m2a_dawn_lodging_flow` 33/33, тест газеты/памятки RU/EN 11/11, 3 boot smoke exit 0, `gdlint scripts/` = 0.
- **Локализация и фокус:** русский язык стоит по умолчанию (`GameLocale`, переключается на EN);
  исправлена потеря интеракции после Alt-Tab в оконном режиме (`PauseMenu` биндит `get_tree().root`
  в `_enter_tree()`, перещёлкивает `VISIBLE → CAPTURED` для Windows `ClipCursor`, а неактивный
  `SeatedStationController` не трогает `InteractionController.cursor_mode`).
- **Историческое состояние тестов до сверки 2026-11-26 (не результаты нового полного прогона):**
  - Активные ключевые сьюты гибридного M1 + рендер/бумага/подшивка/сигнал стабильно **PASS** (0 FAIL),
    `gdlint scripts/` — 0 ошибок, headless boot smoke — exit 0, Windows Beta release export + PCK — exit 0.
  - Известные легаси-расхождения ветки (остались от старой EN/standing-only базы до гибрида):
    `bookshelf_inspect_test.gd` и `tape_layout_test.gd` (ждут старые EN-строки/шрифт),
    `m1_spatial_metrics_test.gd` (8 ассертов ждут старую геометрию шкафа/стола подшивки).
  - Известный шум движка на teardown: редкий ObjectDB leak при выходе и `shift_director_test`
    teardown crash в ~1/3 полных прогонов после всех 132 PASS ([Godot #117991](https://github.com/godotengine/godot/pull/117991)).
- **Исторический статус от 2026-11-24 (не текущий checkout):** собран и проверен в окне (`--quit-after 180`) Windows Beta x64 релиз (`builds/windows-beta/FORM19-Playtest-2026-11-24-Windows-x64.zip`, `87.88 MiB`); по фидбэку 1-го плейтеста друга новичку была непонятна задача 1-й смены (Этап 1.2). Внешнему агенту («Генда») был передан 4-фазный пакет A–D; к `889a222` реализация фигуры и ряд городских исправлений уже закоммичены. `window_figure_uncanny_test.gd` больше не RED-заготовка: повторно **38/38 PASS** 2026-11-26. Старый снимок и планы дальнейших окраин: `docs/plans/SESSION_HANDOVER_2026-11-24.md`.

## 2. Порядок чтения для нового агента

1. `docs/AGENT_RULES.md` — правила работы, чекпоинты, арт-дирекшн, антипаттерны.
2. `AGENTS.md` — команды и **нерушимые архитектурные инварианты**.
3. Этот файл (`docs/HANDOVER.md`) — текущее состояние и ловушки. `docs/plans/SESSION_HANDOVER_2026-11-24.md` и `docs/plans/SESSION_HANDOVER_2026-11-23.md` — исторический контекст/канон, не актуальные статусы ветки и тестов.
4. **`docs/plans/next/ACTIVE_ROADMAP.md`** — **единственный активный план развития** (M1 Final →
   M2 Рассвет/пансион/солнечный Блэк-Крик/салун → Ночь 2+ → M3 Концовки).
5. **Дизайн-библия города и дня:** `docs/design/BLACK_CREEK_TOWN_AND_DAYTIME_DESIGN.md` (генеральный план Блэк-Крика 140×75 м, 14 объектов, салун «Медный Мул», экономика 1890 г., выпивка, спины/казино, персонажи в духе RDR2 + Steel Ball Run, дуальный шейдер День/Ночь).
6. **Мастер-библия визуального продакшна города 1890 г.:** `docs/art/BLACK_CREEK_1890_VISUAL_PRODUCTION_BIBLE.md` (историческая архитектура Колорадо 1890, CC0-библиотека текстур Poly Haven/AmbientCG, полиграфия и вывески вместо белых квадратиков, экстерьер и интерьер Салуна «Медный Мул», 5-фазный автономный арт-план и 15-пунктовый чек-лист).
7. **Глобальная библия сюжета, хоррора и дневного контраста (v3.0):** `docs/design/DEAD_WIRE_STORY_AND_HORROR_BIBLE.md` (единый канон v3.0 без противоречий: 90% корпоративного городка и смешного живого Запада + 10% необъяснимой жути, честный д-р Артур Крейн без *Long Drop*, аренда в День 3, уличный протест Дня 4, «Тихая суббота» Дня 6, 5-раундовый Воскресный суд и 5 финалов `FORM 31` / `FORM 19`).
8. **Канонические досье персонажей (13 фигур, v3.0):** `docs/design/DEAD_WIRE_CHARACTER_DOSSIERS.md` (полный ансамбль с возвращённым **Хэнком Миллером #13**, **Стариком Амосом**, **«Профессором» Флинтом**, юмором, дугами по дням и повадками за столом **«Фаро-Дуэли 1890»**).
9. **Режиссёрская и продюсерская библия:** `docs/design/DIRECTOR_AND_PRODUCER_BIBLE.md` (синтез 7 референсов, пейсинг первых 60–90 минут, силуэт в Ночь 1, курение 1890 г., азарт + «Аванс Стерлинга», «Живое кино» в диалогах и 3-уровневая библия PSX-анимаций).
10. **Режиссёрский бриф по звуку и музыке:** `docs/audio/DEAD_WIRE_Sound_Brief_Mobile.pdf` (короткая 6-страничная выжимка для чтения с телефона — пересылать другу) + `docs/audio/SOUND_AND_MUSIC_DIRECTOR_BRIEF.md` (полная тех. карта для движка: 4–6-нотный лейтмотив, церковный хор/фисгармония, секретный стук `· — ·`, *Audio Fairness* `1.2–4 kHz`, 12 сигнатур и полезные плагины/базы SFX).
11. GDD: `docs/design/DEAD_WIRE_GDD_v1.0.md` (§3, §7, §10, §28, §35) + `docs/design/DEAD_WIRE_HORROR_LAYER_DESIGN.md`.

## 3. Headless-команды (Windows PowerShell 5.1 и bash)

В PowerShell 5.1 нет `&&` — связывайте шаги через `; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }`.

```powershell
$GODOT = "C:\Users\YUSIF\Desktop\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe"

# Линт production-скриптов (tests/ и tools/ освобождены; лимит 1000 строк/файл)
.venv-tools\Scripts\gdlint.exe scripts/

# Boot smoke (должен вернуть exit 0 без SCRIPT ERROR)
& $GODOT --headless --audio-driver Dummy --path . --quit-after 120 res://scenes/office/m1_office.tscn

# Фокусный тест
& $GODOT --headless --audio-driver Dummy --path . --script tests\office\phase2_hybrid_flow_test.gd

# Обновление кэша классов/ассетов после нового class_name или .png/.ogg/.tres
& $GODOT --headless --path . --import

# Сборка и упаковка Windows Beta релиза в .zip для плейтеста
& $GODOT --headless --path . --export-release "Windows Beta x86_64" ".dream-loop/export_check/dead-wire-windows-beta-x86_64.exe"
.venv-tools\Scripts\python.exe tools/package_windows_beta.py .dream-loop/export_check --output builds/windows-beta
```

Полная bash-регрессия:
```bash
GODOT_BIN="/c/Users/YUSIF/Desktop/Godot_v4.7.1-stable_win64.exe/Godot_v4.7.1-stable_win64_console.exe" bash tools/run_all_tests.sh
```

Сьюты: `tests/{audio,debug,events,integration,office,player,state,telegraph,ui}/`.

## 4. Оконные инструменты (только реальное окно, не headless; запускать по одному)

| Инструмент | Что проверяет | Ожидание | Вывод |
|---|---|---|---|
| `tools/production_evidence_capture.gd` | полный production-маршрут с подшивкой | **63 PASS** | `.dream-loop/production_evidence/` |
| `tools/first_night_playthrough.gd -- --capture` | вся ночь: калибровка, подшивки, хук, рассвет | **87 PASS** | `.dream-loop/playthrough_water/` |
| `tools/first_night_playthrough.gd -- --walk` | живые часы, ходьба, фитиль, выход | **113 PASS** | `.dream-loop/playthrough_water_walk/` |
| `tools/room_overview_capture.gd` | обзор комнаты стоя и сидя | — | `.dream-loop/overview/` |
| `tools/writing_evidence_capture.gd` | рука и перо на листе | — | `.dream-loop/writing_evidence/` |
| `tools/hand_turntable_capture.gd` | кисть/манжет/рукав | — | `.dream-loop/hand_turntable/` |
| `tools/saloon_silas_capture.gd -- --before` / `--after` | 6 постоянных камер салуна, оконный PSX; в Фазе 0 только пустые точки постановки | **6 PNG**, exit `0` для BEFORE | `.dream-loop/saloon_silas/before/` / `after/` |
| `tools/window_evidence_capture.gd` | окно, луна, фигура | — | `.dream-loop/window_evidence/` |
| `tools/commit_input_route_capture.gd` | стол подшивки | — | `.dream-loop/commit_route/` |

Визуальная приёмка = всегда открывать и смотреть реальные PNG глазами; `tools/vision_check.py` — только второе мнение.

## 5. Генераторы (перезаписывают вывод; после запуска смотреть `git diff`)

| Генератор | Пишет | Правило |
|---|---|---|
| `tools/author_writer_hand.py` → `tools/build_authored_writer_hand.gd` | `hand_authored_v1.json/.res` | frame tool после правки |
| `tools/build_paper_forms.gd` | формы PNG | константы = `Label3D` |
| `tools/build_wallpaper.gd` | `psx_wallpaper_stripe_128.png` | — |
| `tools/generate_action_foley.py` | foley WAV | **общий RNG: новые звуки только в конец** |
| `tools/generate_sounder.py`, `generate_office_ambience.py` | sounder/ambience WAV | запускать из `.venv-tools` |
| `tools/package_windows_beta.py` | `.zip` архив релиза + манифесты | проверяет PCK v4, MD5, `class_name` |

## 6. Ловушки (каждая стоила часов отладки)

1. Новый `class_name` невидим до `--import`.
2. Комментарии `;` в `.tscn` — только перед `[node …]`.
3. `Transform3D`-литералы: задавайте `rotation`, не basis.
4. Числа проверок/инвариантов не опускать молча.
5. UI-строки могут пиниться тестами — меняя строку, проверяйте `rg` по `scripts scenes data tests tools`.
6. `ShiftDirector.Phase` только дописывать в конец.
7. Генераторы (§5) перезаписывают сцены — проверяйте перед запуском.
8. Foley RNG: новые звуки добавлять только в конец.
9. Оконные тулы требуют фокус, мышь и запускаются строго по одному.
10. `.dream-loop/` вне git — ценные референсные кадры при необходимости копировать в `docs/art/`.
11. `vision_check.py` может ошибаться в деталях — смотреть кадры глазами.
12. Системный Python без PIL/numpy — использовать `.venv-tools\Scripts\python.exe`.
13. (снято) `rewrite.py` удалён.
14. GDScript-лямбды захватывают `int` по значению — счётчики делать массивами (`[0]`).
15. Многострочные лямбды в аргументах не парсятся — выносить в именованные методы.
16. Рука: `vertex_color_is_srgb`; меши на `layers = 2`; cloth `SPECULAR_DISABLED`.
17. В рабочем дереве могут быть незакоммиченные файлы владельца — никогда `git add -A` или `git checkout --`.
18. Центрирование yaw кресла намеренное.
19. У раннера `run_all_tests.sh` свой `SUITE_TIMEOUT`.
20. Writer rig тратит `delta` один раз (`advance_presentation`), чернила ложатся только на `glyph_contact`.
21. `*.import` в git: коммитить вместе с ассетами.
22. Windows CRLF: нормализуйте `.tscn`/`.gd`/`.md` к LF (`\n`), иначе CRLF ломает `Label.text` в `.tscn`.
23. **`SubViewport` reparent & фокус окна:** `M1OfficeController` переносит `M1Office` в `OfficePresentation/OfficeFrame`, вызывая `_exit_tree()` → `_enter_tree()`. Любые подписки на `get_tree().root` (как в `PauseMenu`) вешать в `_enter_tree()` и снимать в `_exit_tree()`. При возврате из Alt-Tab на Windows обязательно циклить `VISIBLE → CAPTURED`, чтобы `DisplayServer` перезахватил OS `ClipCursor`.
24. **`SeatedStationController` vs `InteractionController.cursor_mode`:** системные `NOTIFICATION_WM_MOUSE_EXIT` / `FOCUS_OUT` приходят и пока Элиас ещё стоит. Неактивный `SeatedStationController` (`not enabled or not _activated`) не имеет права вызывать `_clear_cursor_target()` и переводить `InteractionController.cursor_mode` в `true`.
25. **`physics_interpolation` в тестах:** при телепортации игрока в тесте вызывать `player.reset_physics_interpolation()` и ждать **два** `physics_frame` + `process_frame`, чтобы `camera.top_level = true` и луч успели синхронизироваться.
26. **PowerShell 5.1 и лимит 1000 строк:** в PowerShell 5.1 нет `&&`; `gdlint` ограничивает файл 1000 строками (`m1_office_controller.gd` сейчас 997 строк — не раздувать, выносить новые механики и будущие сцены M2 в отдельные скрипты/узлы).
27. **NTFS Low Mandatory Level (`CodexSandboxUsers`):** `.venv-tools` и распакованные внутри репо экспорты могут наследовать Low Integrity (`0xC0000142` на `ctypes`/spawn или `-1073741502` у `.exe`). Проверять собранный `.exe` в `%TEMP%`, а Python-скрипты при падении `.venv-tools` запускать системным Python 3.12.
28. **Правило анти-слопа по звуку:** никогда не заменять SFX/эмбиенты новым Python-синтезом на `sin()` и белом шуме; использовать реальные CC0-записи с атрибуцией в `docs/third_party_assets.md`, контролем швов/громкости/маскирования через `tools/audio_measure.py` (защита полосы Морзе `1.2–4.0 kHz`).

## 7. Шаблон теста

```gdscript
extends SceneTree
## <Какой контракт охраняет suite, 1–2 предложения.>
##   godot --headless --audio-driver Dummy --path . --script tests/<dir>/<name>_test.gd

func _init() -> void:
	call_deferred("_run")

func assert_condition(ok: bool, desc: String) -> bool:
	print(("  PASS: " if ok else "  FAIL: ") + desc)
	if not ok:
		quit(1)
	return ok

func _run() -> void:
	if not assert_condition(1 + 1 == 2, "Описывайте поведение, не код"): return
	quit(0)
```

## 8. Конвенции коммитов

- Идентичность владельца, без co-author, только явные пути:
  `git -c user.name="Yusif Israfilov(Kaiser)" -c user.email="113928967+JosephIsrafilov@users.noreply.github.com" commit ...`
- Тема: `feat:`/`fix:`/`refactor:`/`test:`/`docs:`/`chore:` + коротко и по сути.
- Пушит только владелец; не переписывать историю и не пушить без прямой просьбы.
