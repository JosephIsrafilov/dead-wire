# TRIPO AI × PSX — Каталог и руководство по персонажам Блэк-Крика (v2.1 — «Ноль одинаковых лиц + PSX Macro Color-Blocking»)

> **Назначение:** единая боевая шпаргалка для генерации всех **29 базовых персонажей** (`#01–#22` сюжет + `#F1–#F7` массовка и жёны + `5` бесплатных реколоров = до **34 живых лиц**, включая **11 базовых / 13 с реколорами женщин**).
>
> **Что изменилось в v2.0–v2.1 (2026-11-29):**
> 1. Убрали из промптов для Nano Banana слова `~1500 triangles / flat-shaded polygonal planes` (они давали «бумажный 2D-картон» и 2-палые клешни) — наш Blender-скрипт [build_psx_npc_v3.py](file:///c:/Users/YUSIF/Documents/dead-wire/tools/build_psx_npc_v3.py) **сам** делает PS1-децимацию `29K → 1500`, `EDGE_SPLIT`, `ARRAY_COLOR` и `256×256` Bayer-атлас.
> 2. Убрали шаблон одинакового «усатого Артура Моргана» и ввели жёсткую **7-осную матрицу «Ноль одинаковых лиц»** (череп × нос × лимит на усы `3/18` × возраст/типаж Колорадо 1890 × глаза/мимика × волосы/шапка × телосложение/рост).
> 3. **Инженерная PSX-ревизия v2.1 (`256×256 NEAREST` + `Vagrant Story / Mouthwashing` color-blocking + исторический ресёрч Колорадо 1890):** убраны все мелкие парчовые/ситцевые узоры и микро-вышивки (которые при box-downsample `1024 → 256` превращаются в мутную кашу), разведены тёмные слои светлыми жилетами/манжетами/гамашами/передниками против слияния в `vertex AO`, синхронизирована фамильная черта братьев Миллер (Хэнк ↔ Уолт) и внедрены аутентичные детали горного Колорадо 1890 г. (госпитальный скапулярий *Sisters of Charity* Лидвилля, корнуолльская смоляная каска `"tull"`, чёрные нарукавники наборщика, столичные гамаши `spats`).

---

## 1. Рабочий пайплайн: Nano Banana → Tripo AI → Blender PSX v3

1. **Nano Banana (2D-скульпт для Tripo):**
   - **Формат:** строго **`1:1` (квадрат)** или **`3:4`** (если вышел `16:9` с пустыми серыми полями слева/справа — перед загрузкой в Tripo обрежь поля до квадрата `1:1`).
   - **Стиль-шапка v2.1:** `Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium` (+ точечный графический крой *Steel Ball Run* для ярких фронтирных фигур) с обязательным правилом **`bold high-contrast macro color-blocking between garment layers (clean solid color blocks with zero noisy micro-patterns, designed for crisp PSX readability)`**.
   - **Без дублей лиц:** у каждого персонажа прописаны **своя форма черепа/челюсти**, **свой нос**, **своя этничность/возраст** (по реальной переписи горных городов Колорадо 1890 г. — Лидвилл и Сильвертон: ирландцы, корнуолльцы *Cousin Jacks*, поляки, итальянцы, афроамериканцы, испано/мексиканцы, янки-денверцы) и **жёсткая квота на усы (`3/18`)**.
2. **Tripo AI (`HD модель`):**
   - Модель: **`H3.1 — Точный`**, текстура **`2K`**, **`Удалить освещение: Вкл`**, **`PBR: Вкл`**, топология **`Треугольник`**.
3. **Наш Blender + Godot ([build_psx_npc_v3.py](file:///c:/Users/YUSIF/Documents/dead-wire/tools/build_psx_npc_v3.py)):**
   - Автоматически переводит 2K `.glb` в честный PS1 (`~1400–1650` треугольников, `22` кости, `roll=0.0` на `neck`/`head`, `256×256` 5-битный Bayer-атлас, `ARRAY_COLOR` vertex AO, 3 клипа `idle_prop`/`talk_nod`/`react_tell`, отдельные 3D-пропы на `head`/`prop_L`/`prop_R`).

### 1.5. Пять железных правил под наш PSX-движок (`256×256 NEAREST` + `~1500` трис)

В [build_psx_npc_v3.py](file:///c:/Users/YUSIF/Documents/dead-wire/tools/build_psx_npc_v3.py#L420-L435) UV-острова раскладываются с жёстким приоритетом: `head_face` получает **`110×110 px`**, `torso_front` — **`90×106 px`**, фартук/подол — **`96×49 px`**, а ширина рукава и штанины — всего **`22–23 px`**! Плюс нижняя полоса `256×30 px` выделена под чистую плашку для 3D-аксессуаров. Из этого следуют 5 правил:
1. **Макро-блоки вместо мелкого узора (`Light / Mid / Dark`):** любая парча, мелкий цветочек ситца, тонкая вышивка или полоска уже `< 2 см` при усреднении `4×4` + 24-шаговом Bayer превращается в грязный шум. Работают **крупные цельные цветовые блоки**: кожаные кокетки плеч (как у Хэнка), контрастный двубортный жилет (как у Стерлинга), яркий шейный платок, широкие нарукавники, светлый передник и гамаши `spats`.
2. **Запрет на «чёрное по чёрному»:** тёмный сюртук или монашеский хабит поверх тёмных брюк с `vertex AO (0.68)` сливается в угольное пятно. Разбиваем силуэт: белые отвороты манжет у запястий (отделяют кисти от рукавов!), белый воротник/вимпл, светлый жилет или льняной госпитальный скапулярий, стальные/полосатые брюки или светлые гамаши.
3. **Чистая зона подмышек и бедра для авто-весов (`assign_apose_weights`):** пелерины (`capelet`) заканчиваются **выше подмышек**; полы пальто и юбок — трапецией строго до середины икры с чистым просветом между ботинками.
4. **Открытые глаза и белки склер:** козырьки, поля шляп, капоры `sunbonnet` и каски всегда приподняты спереди над бровями, чтобы Cycles AO-бейк не заливал глазницы тенью.
5. **Тонкие очки, пенсне, самокрутки, соломинки и значки — ТОЛЬКО в Blender:** никогда не рисуем проволочные очки или цепочки часов в 2D-рефе (Tripo вплавит их в кожу). Делаем их чистыми гранёными 3D-мешами на кости `head`/`chest` с развёрткой на нижнюю `30 px` плашку атласа (как `Flint_Mustache` и `Ruby_HairComb`).

---

## 2. Матрица «Ноль одинаковых лиц» (18 мужчин + 11 женщин)

### 2.1. Все 18 мужчин (квота на классические усы ЗАКРЫТА — всего 3 из 18!)

| № | Персонаж | Статус | Возраст и типаж (Колорадо 1890) | Череп / челюсть | Нос | Растительность на лице | Глаза / мимика | Рост / фигура |
|---|---|---|---|---|---|---|---|---|
| `#01` | **Сайлас Вэнс** | ✅ Готов 3D | 48, англа | Средний квадрат | Прямой | Рыже-русые усы *(квота 1/3)* | Сухое спокойствие | `1.82 м`, крепкий |
| `#02` | **Старик Амос** | ✅ Готов 3D | 60, старый горняк | Вытянутый впалый | Красный с горбинкой | Лохматая жёлто-седая борода | Красные бессонные | `1.73 м`, сутулый |
| `#03` | **Барнаби Флинт** | ✅ Готов 3D | 45, шоумен | Острый узкий клин | Узкий острый | Закрученные 3D-усы *(квота 2/3)* | Хитрое презрение | `1.94 м`, тощий + цилиндр |
| `#04` | **Джед Мерсер** | 📦 Raw GLB (PSX в работу) | 20, юный клерк | Тонкий юный овал | Короткий прямой | **Гладко выбрит** | Большие усталые | `1.76 м`, юношеский стройный |
| `#21` | **Отец Маттео** | 📦 Raw GLB (PSX в работу) | 43, итальянец *(Пуччи)* | Хищные острые скулы | Острый римский | **Гладко выбрит** | Одержимые тёмные | `1.84 м`, строгая сутана |
| `#07` | **Шериф Бун** | 📦 Raw GLB (глаза + PSX в работу) | 55, старый лев | Тяжёлые брыли | Чуть сломанный | Седые висячие усы *(квота 3/3 — ЛИМИТ!)* | Открытые усталые глаза | `1.85 м`, коренастый тяжёлый |
| `#05` | **Хэнк Миллер** | 📦 Raw GLB (глаза + PSX в работу) | 46, ночной обходчик *(Ringo Roadagain × RDR2)* | **Сухое резкое породистое лицо, острые скулы, тонкий шрам на щеке** | **Прямой узкий с лёгкой горбинкой** | **Чёткая скульптурная борода-клин по подбородку БЕЗ усов** | **Спокойный хитро-тревожный взгляд, длинные седеющие волосы до воротника** | `1.83 м`, сухой высокий |
| `#09` | **Отис Уэверли** | 🔥 Пачка 3 | 52, **афроамериканец-виртуоз** *(Новый Орлеан × SBR)* | **Длинное благородное лицо, высокие острые скулы** | **Широкий благородный** | **Тонкая скульптурная седая эспаньолка** | **Меланхоличные янтарно-карие глаза (ясные склеры), львиная грива кудрей** | `1.86 м`, высокий аристократичный |
| `#10` | **Артур Стерлинг** | 📦 Raw GLB (глаза + PSX в работу) | 42, денверский хищник *(Blackmore × Trelawny)* | **Острый ледяной узкий череп, бритвенная линия челюсти** | **Тонкий острый аристократический** | **Идеально гладко выбрит**, гладкие чёрные волосы назад | **Холодные узкие серо-ледяные глаза** | `1.88 м`, высокий холёный |
| `#12` | **Холлис Пайк** | ⏳ Волна В | 62, старый сторож рудника | **Костлявый череп-скелет, проваленные щёки** | **Крючковатый ястребиный вниз** | **Клочковатая редкая седая щетина на подбородке (без усов)** | **Запавшие пугливые исподлобья** | `1.74 м`, сгорбленный скелет |
| `#13` | **Уолт Миллер** | ⏳ Волна В | 51, ирл.-немецкий лавочник *(ст. брат Хэнка)* | **Круглая полная голова, ЛЫСАЯ МАКУШКА + седеющие пучки по бокам** | **Фамильный прямой с горбинкой (шире и мягче, чем у Хэнка)** | **Гладко выбрита губа/подбородок + пышные седые бакенбарды (НОЛЬ усов)** | **Хитрый сухой прищур нотариуса** | `1.72 м`, плотный с животиком |
| `#14` | **Стэн Ковальски** | ⏳ Волна В | 44, поляк-кузнец | **Огромная широкая славянская квадратная голова, бычья шея** | **Крупный прямой мясистый** | **Короткая густая чёрная борода лопатой** | **Спокойные тяжёлые под густыми бровями** | **`1.96 м`, гигант-шкаф** |
| `#17` | **Гектор Беллами** | ⏳ Волна Г | 31, взъерошенный редактор | **Узкий «крысино-интеллигентный» клин, оттопыренные уши** | **Длинный острый тонкий нос** | **Гладко выбрит**, рыже-русая копна торчком | **Большие воспалённые азартные глаза** | `1.78 м`, худой сутулый |
| `#18` | **Калеб Рурк** | ⏳ Волна Г | 34, **испано-денверский шулер** *(SBR-вайб)* | **Точёный треугольник, смуглая загорелая кожа** | **Прямой благородный тонкий** | **Острая аккуратная козлиная бородка (`goatee`)** | **Наглая полуулыбка, одна бровь чуть приподнята** | `1.83 м`, стройный хищный |
| `#20` | **Джек Трелони** | ⏳ Волна Г | 39, корнуолльский горняк | **Узкое жилистое кельтское лицо, веснушки** | **Короткий вздёрнутый** | **Рыжая шкиперская бородка по краю челюсти БЕЗ усов (`chinstrap`)** | **Настороженные суеверные светлые глаза** | **`1.68 м`, компактный жилистый** |
| `#F4` | **Возчик фуры** | ⏳ Волна Д | 43, **мексиканец/испано-возчик** | **Широкое загорелое лицо, высокие скулы** | **Широкий с горбинкой** | **Гладко выбрит / лёгкая щетина (без усов)** | **Спокойный прищур от горного солнца** | `1.75 м`, крепкий |
| `#F5` | **Путник №17** | ⏳ Волна Д | 36, проезжий клерк | **Бледное вытянутое мягкое лицо** | **Тонкий чуть опущенный** | **Гладко выбрит** | **Усталые настороженные с синяками** | `1.77 м`, худой |
| `#F6` | **Охранник BC&W** | ⏳ Волна Д | 38, наёмник компании | **Тяжёлый подбородок-кирпич, короткий шрам на щеке** | **Короткий сломанный** | **Идеально гладко выбрит (армейская выправка)** | **Холодный пустой взгляд** | `1.89 м`, широкоплечий |

### 2.2. Все 11 женщин (разные возрасты, лица, причёски и цветовые пары)

| № | Персонаж | Статус | Возраст / типаж | Лицо / причёска | Цветовая пара и силуэт |
|---|---|---|---|---|---|
| `#06` | **Руби Делакруа** | ✅ Готов 3D | 29, крупье Фаро | Острые скулы, тёмно-каштановый пучок с гребнем | Изумрудный лиф + винная плиссированная юбка |
| `#08` | **Клара Харгроув** | 📦 Raw GLB (PSX в работу) | 56, хозяйка пансиона (`1.68 м`) | Властное тёплое лицо, высокая седая причёска | Глубокое сливовое платье + терракотовая шаль + камея |
| `#22` | **Сестра Агнесса** | 🔥 Пачка 3 | 46, старшая монахиня *(Sisters of Charity, Лидвилл)* | Благородное усталое спокойствие, белый вимпл + чёрная вуаль *(без крыльев!)* | Угольно-индиго хабит + белые манжеты + льняной госпитальный скапулярий |
| `#11` | **Мисс Беатрис Олден** | 🔥 Пачка 3 | 27, школьная учительница | Худое строгое лицо, острый прямой нос, жёсткая соломенная канотье | Короткая горчичная пелерина *(выше подмышек)* + белая блуза + хвойная юбка |
| `#15` | **Эдит Марлоу** | ⏳ Волна В | 41, портниха | Остроумное треугольное лицо с лучиками смеха, тёмно-сливовая шляпка | Пыльно-лавандовый жакет с кремовыми лацканами + графитовая юбка с каймой |
| `#16` | **Мэгги О’Хара** | ⏳ Волна В | 26, ирландка-прачка | Круглощёкое веснушчатое живое лицо, рыжие косы под белым платком | Терракотовая кофта + кремовый фартук с пятном `Yellow Boy` + юбка индиго |
| `#19` | **Нора Вэнс** | ⏳ Волна Г | 22, наборщица *(племянница Сайласа)* | Тонкое юное лицо с бровями/каштановыми волосами Вэнсов и лентой | Белая блуза + нагрудный фартук наборщицы + васильковая юбка |
| `#F1` | **Марта Миллер** | ⏳ Волна Д | 48, жена лавочника Уолта | Круглое добродушное румяное лицо, скромный пучок | Глубокое индиго платье (без мелкого ситца) + серая шаль + кремовый передник |
| `#F2` | **Хелена Ковальски** | ⏳ Волна Д | 38, жена кузнеца Стэна | Широкое открытое славянское лицо, белый капор `sunbonnet` (откинут) | Охряная блуза + оливково-бурая юбка + крупнополосатый фартук |
| `#F3` | **Сара Грейвс** | ⏳ Волна Д | 33, горожанка с террас | Простое усталое угловатое лицо, круглая соломенная шляпка | Пыльно-бордовое платье с белым воротником/манжетами + белый передник |
| `#F7` | **Сестра Маргарет** | ⏳ Волна Д | 24, молодая послушница | Мягкий юный светлый овал, кроткий живой взгляд, короткая серо-чёрная вуаль | Простой угольный хабит с белыми манжетами + светлый рабочий передник |

---

## 3. Готовые 1-Click промпты для Nano Banana (PSX Macro-Block v2.1)

> **Инструкция:** копируй весь блок целиком, ставь формат **`1:1`** (или **`3:4`**). Перед загрузкой в Tripo обрежь пустые боковые поля до квадрата **`1:1`**.

### Волна А — День 1: улица и салун (`4/6` готовы в 3D v3 + `2` raw GLB)

- **`#01` Сайлас Вэнс (`silas`)** — ✅ Готов в 3D v3: [silas_vance.glb](file:///c:/Users/YUSIF/Documents/dead-wire/assets/models/npc/silas_vance.glb) (`1510` трис, `22` кости, `1.82 м`).
- **`#02` Старик Амос (`amos`)** — ✅ Готов в 3D v3 (глаза исправлены): [old_amos.glb](file:///c:/Users/YUSIF/Documents/dead-wire/assets/models/npc/old_amos.glb) (`1416` трис, `22` кости, `1.734 м`).
- **`#03` Барнаби Флинт (`flint`)** — ✅ Готов в 3D v3 (с 3D-усами `Flint_Mustache`): [barnaby_flint.glb](file:///c:/Users/YUSIF/Documents/dead-wire/assets/models/npc/barnaby_flint.glb) (`1613` трис, `22` кости, `1.938 м`).
- **`#06` Руби Делакруа (`ruby`)** — ✅ Готов в 3D v3 (с гребнем `Ruby_HairComb`): [ruby_delacroix.glb](file:///c:/Users/YUSIF/Documents/dead-wire/assets/models/npc/ruby_delacroix.glb) (`1604` трис, `22` кости, `1.710 м`).
- **`#04` Джед Мерсер (`jed`)** — 📦 Raw GLB (PSX в работу): [jed_tripo.glb](file:///c:/Users/YUSIF/Documents/dead-wire/.dream-loop/npc_sources/tripo_bank/jed/jed_tripo.glb) (`1.76 м`).
- **`#05` Хэнк Миллер (`hank`, 46)** — 📦 Raw GLB (глаза + PSX в работу): [hank_tripo.glb](file:///c:/Users/YUSIF/Documents/dead-wire/.dream-loop/npc_sources/tripo_bank/hank/hank_tripo.glb) (`1.83 м`).

---

### Волна Б — Закон, пансион, музыка, власть, школа и Часовня (`0/7` в 3D, `4` raw GLB готовы, `3` на генерацию в Пачке 3)

- **`#07` Шериф Гарри Бун (`boone`)** — 📦 Raw GLB (глаза/веки/шляпа + PSX в работу): [boone_tripo.glb](file:///c:/Users/YUSIF/Documents/dead-wire/.dream-loop/npc_sources/tripo_bank/boone/boone_tripo.glb) (`1.85 м`).
- **`#08` Клара Харгроув (`clara`)** — 📦 Raw GLB (PSX в работу): [clara_tripo.glb](file:///c:/Users/YUSIF/Documents/dead-wire/.dream-loop/npc_sources/tripo_bank/clara/clara_tripo.glb) (`1.68 м`).
- **`#21` Отец Маттео Валенти (`father_matteo`)** — 📦 Raw GLB (PSX в работу): [father_matteo_tripo.glb](file:///c:/Users/YUSIF/Documents/dead-wire/.dream-loop/npc_sources/tripo_bank/father_matteo/father_matteo_tripo.glb) (`1.84 м`).
- **`#10` Артур Стерлинг (`sterling`, 42)** — 📦 Raw GLB (глаза + PSX в работу): [sterling_tripo.glb](file:///c:/Users/YUSIF/Documents/dead-wire/.dream-loop/npc_sources/tripo_bank/sterling/sterling_tripo.glb) (`1.88 м`). *(Золотое пенсне на шнурке и запечатанная бутылка воды добавим 3D-пропами при расстановке.)*

#### `#09` «Профессор» Отис Уэверли (`otis`, 52) — 🔥 Пачка 3 (салунный тапёр 1890 г.: изумрудный визиточный фрак + матовое античное золото жилета без мыльной парчи + белые манжеты и гамаши!)
```text
Stylized realistic 3D game character model full-body front sculpt blending the dramatic graphic 1890s silhouettes of JoJo Steel Ball Run (grounded in realistic frontier grit, NOT anime) with the painterly oil-on-canvas 3D character art of Red Dead Redemption 2 and Dishonored (Cédric Peyravernay). Rich sculpted 3D volume, tall slender aristocratic 7.8-head proportions, bold high-contrast macro color-blocking between clothing layers (clean solid color blocks with zero noisy micro-patterns, designed to read crisply at PSX resolution), matte painterly brushstroke textures, soft even studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO generic NPC slop.

Character: Magnetic, faded-aristocratic 52-year-old African-American 1890s former New Orleans and St. Louis saloon ragtime piano "Professor" man. Rich deep-brown weathered skin, long sculpted noble face with razor-sharp high cheekbones and hollow cheeks, broad dignified nose, deep soulful melancholic amber-brown eyes with clear visible white sclera and dark pupils looking straight forward, sleek closely sculpted silver-flecked chin goatee (NO bushy mustache), dramatic swept-back lion's mane of thick curly silver-streaked black hair framing a high forehead (NO hat). Wearing a tailored faded deep-emerald-green 1890s cutaway morning coat ending cleanly mid-thigh with bold matte charcoal-black velvet lapels, worn open over a bright solid antique-ochre-gold double-breasted wool waistcoat with large spaced brass buttons (solid matte fabric, NO busy brocade pattern), crisp white high-collar shirt with rolled-back white cuffs peeking cleanly at the wrists and a bold deep-ruby-red silk ascot cravat at the throat, medium-grey wide-striped formal trousers, and black leather dress boots with pale buff-cream button spats.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of hair to soles of boots with generous margin on all sides; clean symmetrical 45-degree downward A-pose with clear gap under armpits; palms turned forward with 5 long slender clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO held props, NO glasses, NO watch chains); clearly separated legs and boots; plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#11` Мисс Беатрис Олден (`beatrice`, 27) — 🔥 Пачка 3 (строгая учительница: канотье выше бровей + короткая горчичная пелерина ВЫШЕ подмышек + белая `shirtwaist` + хвойная юбка)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, crisp angular facial planes, bold high-contrast macro color-blocking between garment layers (solid historical fabrics with zero noisy micro-prints, designed for crisp PSX readability), matte painterly brushstroke textures, lean upright 7.5-head adult proportions, soft even studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Strict, principled, fiercely intelligent 27-year-old 1890s Colorado frontier schoolteacher woman. Lean serious pale angular face with high forehead, straight narrow refined nose, sharp determined dark-brown eyes looking straight forward with clear dark pupils (100% uncovered and well-lit), firm unyielding mouth, dark chestnut hair pinned in a tight bun under a stiff flat-brimmed warm golden-straw 1890s boater hat with a wide dark-navy ribbon band worn tilted slightly back high above her brows. Wearing a short structured dusty mustard-ochre wool collar-capelet ending high on the upper chest ABOVE the armpits (leaving sleeves 100% unobstructed) buttoned neatly with a dark-navy ribbon brooch over a crisp starched cream-white 1890s cotton shirtwaist blouse with modest puffed shoulders and fitted cuffs, cinched at the waist with a wide dark-brown leather belt and brass buckle over a deep forest-green wool A-line skirt lightly dusted at the hem stopping cleanly mid-calf above worn black laced leather granny boots with clearly separated ankles.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of straw boater hat to soles of boots with generous margin on all sides; clean symmetrical 45-degree downward A-pose with clear daylight gap under armpits and between hands and skirt; palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO glasses, NO book or bell, NO dangling ribbons); clearly separated legs and boots; plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#22` Сестра Агнесса (`sister_agnes`, 46) — 🔥 Пачка 3 (*Sisters of Charity of Leavenworth*, госпиталь Лидвилля 1890: белый вимпл/манжеты + пепельно-льняной госпитальный скапулярий против чёрного слипания в PSX!)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, refined angular facial planes, bold high-contrast macro color-blocking between garment layers (designed so dark habit layers never merge into flat black at PSX resolution), matte painterly brushstroke textures, realistic slender 7.6-head adult proportions, soft even studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Composed, formidable, quietly authoritative 46-year-old 1890s Colorado mining-town Catholic Sister of Charity frontier hospital and parish nun woman (inspired by historic 1880s-1890s Leadville St. Vincent's Hospital nursing sisters). Sculpted weathered mature face with dignified calm stoic expression, refined high cheekbones, tired under-eye shadows, observant grey-green eyes looking straight forward with clear dark pupils, firm composed mouth. Wearing a crisp starched bright off-white linen forehead band, chin wimple, and structured geometric white chest bib (guimpe) framed by a short sleek matte black wool veil resting neatly on her shoulders (STRICTLY NO winged cornette, NO fluttering tails). Wearing a deep charcoal-indigo coarse wool 1890s habit with neat white turned-back linen cuffs at the wrists (cleanly separating hands from dark sleeves), layered with a practical faded warm ash-cream unbleached linen frontier nursing scapular-apron panel down the front cinched at the waist by a worn dark-brown leather belt; A-line habit hem lightly dusted with ochre mountain dirt stopping cleanly mid-calf above sturdy scuffed black laced leather ankle boots with clearly separated ankles and clear gap between boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of veil to soles of boots with generous margin on all sides; clean symmetrical 45-degree downward A-pose with clear daylight gap under armpits and between hands and habit skirt; palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO held props, NO dangling rosary chains, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

---

### Волна В — Рудник, лавка, кузня, портниха и ручей (PSX Macro-Block v2.1)

#### `#12` Холлис «Старый Фонарь» Пайк (`pike`, 62) — ⏳ Волна В (костлявый череп-скелет, ястребиный нос, без усов + жёлто-горчичный промасленный плащ шахтёра)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, highly distinctive skeletal facial anatomy, bold high-contrast macro color-blocking between garment layers (designed for crisp PSX readability, zero noisy micro-patterns), matte painterly brushstroke textures, gaunt slightly stooped 7.4-head older adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Superstitious, haunted, gaunt 62-year-old 1890s Colorado abandoned-mine night watchman man. COMPLETELY DISTINCTIVE FACE: narrow hollow-cheeked skull-like bony face with deep sunken temples, prominent downward-curved hawk nose, sunken fearful tired pale eyes looking straight forward under heavy bony brows, sparse patchy grey chin-stubble ONLY on lower chin with a clean-shaven weathered upper lip (NO thick mustache, NO full beard). Wearing a battered wide-brimmed dark-brown felt slouch hat with front brim pinned slightly up so eyes are 100% uncovered, a weathered yellow-ochre 1890s oiled-canvas miner slicker coat with a contrasting dark-brown corduroy collar worn open ending cleanly mid-thigh over a dark-navy wool vest, faded brick-red neck rag, and grey flannel shirt, dark slate corduroy trousers, and heavy mud-caked brown laced work boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of hat to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated bony fingers on each bare hand (NO claws, NO mittens, NO lantern, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#13` Уолтер «Уолт» Миллер (`walt`, 51) — ⏳ Волна В (лысый круглолицый старший брат Хэнка с фамильным миллеровским носом, бакенбардами без усов и нарукавниками)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, highly distinctive rounded facial anatomy, bold high-contrast macro color-blocking between garment layers (wide stripes and clean blocks designed for crisp PSX readability), matte painterly brushstroke textures, stocky barrel-bellied 7.2-head adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Shrewd, dry-humored 51-year-old 1890s Colorado mercantile shopkeeper and postmaster man (older brother of Hank Miller). COMPLETELY DISTINCTIVE FACE: broad round moon-shaped jowly head with a soft double chin, shiny bald domed crown with neatly combed tufts of grey-streaked dark-brown hair only above the ears (NO hat), prominent straight slightly aquiline Miller-family nose (wider and softer than his leaner younger brother Hank), completely CLEAN-SHAVEN upper lip and chin with bushy greying muttonchop sideburns along the cheeks (STRICTLY NO MUSTACHE, NO CHIN BEARD), shrewd narrow amused notary eyes looking straight forward with clear dark pupils. Wearing a cream-and-rust BOLD WIDE-STRIPED cotton shirt with wide black elastic arm-garters above the elbows, a buttoned dark walnut-brown tweed waistcoat stretched snugly over his round belly, a bright pale-ochre unbleached linen waist shop apron with large front pockets ending cleanly mid-thigh above medium-charcoal wool trousers, and brown leather shop boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of bald head to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO held props, NO glasses on face); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#14` Станислав «Стэн» Ковальски (`kowalski`, 44) — ⏳ Волна В (польский кузнец-гигант `1.96 м`: квадратная борода лопатой + рыжий фартук поверх светло-пепельных холщовых штанов)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, monumental broad facial anatomy, bold high-contrast macro color-blocking between leather apron, light shirt, and light-ash trousers (designed for crisp PSX readability), matte painterly brushstroke textures, towering massive broad-shouldered 7.8-head giant proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Massive, gentle-giant 44-year-old 1890s Polish-American frontier blacksmith man. Huge wide blocky Slavic square skull and thick bull neck, broad straight fleshy nose, calm heavy steady dark eyes under thick dark brows looking straight forward with clear pupils, full dense short square-cut black spade beard framing his massive jaw. Wearing a small weathered dark-olive wool flat cap sitting high on his large head (brows and eyes 100% uncovered), a bright unbleached off-white coarse linen work shirt with open collar and sleeves rolled high above huge muscular forearms, a heavy scarred rust-chestnut split-leather blacksmith bib-apron with wide leather straps and large brass rivets ending cleanly at the knees over contrasting medium ash-grey heavy canvas work trousers (cleanly separating dark leather apron from dark boots), and thick heavy dark-brown square-toed leather work boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of cap to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 large clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO hammer or tongs, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#15` Эдит «Иголка» Марлоу (`edith`, 41) — ⏳ Волна В (портниха: сливовая шляпка-ток + лавандовый жакет с крупными кремовыми лацканами + графитовая юбка с бархатной каймой)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, expressive angular facial planes, bold high-contrast macro color-blocking between garment layers (solid historical fabrics with zero noisy micro-stripes, designed for crisp PSX readability), matte painterly brushstroke textures, graceful 7.5-head mature adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Sharp-witted, observant, warm 41-year-old 1890s Colorado town seamstress woman. Slender heart-shaped angular weathered face with delicate upturned nose, clever amused hazel eyes looking straight forward with clear dark pupils and fine laugh lines, dark wavy hair streaked with silver tucked neatly under a modest structured dark-plum Victorian felt toque hat worn high above brows (NO feathers, NO dangling ribbons). Wearing a tailored dusty-lavender wool 1890s leg-o-mutton fitted jacket featuring bold contrasting cream-white wide lapels, high cream lace collar, and turned cream cuffs, cinched with a narrow burgundy belt over a solid charcoal-slate wool A-line skirt with a wide dark-plum velvet trim band near the hem stopping cleanly mid-calf above black laced leather boots with clearly separated ankles.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of hat to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO scissors, NO pincushion, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#16` Мэгги О’Хара (`maggie`, 26) — ⏳ Волна В (ирландка-прачка: белая косынка + терракотовая кофта + кремовый фартук с рыжей каймой `Yellow Boy` + юбка индиго)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, expressive youthful working-class facial planes, bold high-contrast macro color-blocking between kerchief, blouse, apron, and indigo skirt (designed for crisp PSX readability), matte painterly brushstroke textures, sturdy athletic 7.4-head adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Spirited, warm-hearted, tough 26-year-old 1890s Irish-American frontier laundress woman. Round wind-flushed rosy freckled face with a cute short snub nose, bright determined green-hazel eyes looking straight forward with clear dark pupils, thick reddish-auburn hair braided tightly under a crisp cream-white linen kerchief knotted neatly at the nape (NO loose dangling ties, forehead and eyes 100% uncovered). Wearing a saturated terracotta-rust cotton work blouse with open cream collar and sleeves rolled to mid-forearm, a bright cream utility waist apron stained distinctly along its lower edge with rusty-orange mineral creek sediment, over a contrasting deep slate-indigo wool A-line skirt stopping cleanly mid-calf above sturdy scuffed brown lace-up boots with clearly separated ankles.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of kerchief to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO laundry basket, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

---

### Волна Г — Типография, азарт и горняк (PSX Macro-Block v2.1)

#### `#17` Гектор «Чернила» Беллами (`bellamy`, 31) — ⏳ Волна Г (редактор без усов: рыжие вихры + чёрные сатиновые нарукавники наборщика поверх белой рубашки + горчичный жилет)
*(Круглые очки с перевязанной переносицей и незажжённую самокрутку добавляем чистыми 3D-пропами на `head` в Blender!)*
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, highly distinctive skinny intellectual facial anatomy, bold high-contrast macro color-blocking (black printer oversleeves on cream shirt + ochre vest, designed for crisp PSX readability), matte painterly brushstroke textures, lanky slightly hunched 7.6-head adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Disheveled, passionate, razor-tongued 31-year-old 1890s Colorado frontier newspaper editor and printer man. COMPLETELY DISTINCTIVE FACE: skinny narrow triangular wedge face with sharp chin, noticeably slightly protruding ears, long thin sharp pointed nose, completely CLEAN-SHAVEN pale face with a small dark printer-ink smudge on one cheekbone (ZERO mustache, ZERO beard), wide intensely curious tired hazel eyes looking straight forward with clear dark pupils, unruly wild mop of tousled ginger-sandy hair sticking out in sculptural messy tufts (NO hat). Wearing a rumpled cream-white cotton shirt fitted from wrist to elbow with authentic 1890s matte charcoal-black sateen printer's sleeve-protectors (oversleeves) and a crooked loosened burgundy tie, an unbuttoned warm mustard-brown tweed vest, dark slate wool trousers held by suspenders, and scuffed brown laced ankle boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of messy hair to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO glasses on face, NO cigarette, NO newspaper); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#18` Калеб «Серебряный Язык» Рурк (`rourke`, 34) — ⏳ Волна Г (*Gyro Zeppeli (SBR) × Javier Escuella (RDR2)*: горчичный дастер с чёрными бархатными лацканами без мелкой вышивки + алый платок)
```text
Stylized realistic 3D game character model full-body front sculpt blending the flamboyant graphic 1890s western tailoring of JoJo Steel Ball Run (Gyro Zeppeli / Mountain Tim, grounded in realistic frontier grit, NOT anime) with the painterly oil-on-canvas 3D character art of Red Dead Redemption 2 (Javier Escuella) and Dishonored (Cédric Peyravernay). Rich sculpted 3D volume, sleek athletic 7.8-head proportions with sharp inverted-triangle silhouette, bold high-contrast macro color-blocking (zero muddy micro-embroidery, designed for crisp PSX readability), soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO generic NPC slop.

Character: Dangerously charismatic, flamboyant 34-year-old 1890s Hispano-American Denver high-stakes Faro "sporting man" gambler and corporate fixer. Sun-tanned warm olive skin, sharp chiseled angular jawline and high cheekbones, sleek straight refined nose, cynical knowing dark eyes looking straight forward with clear white sclera and dark pupils, one subtly cocked eyebrow, confident wry half-smirk, razor-neat sculpted geometric dark chin-goatee trim (NO bushy walrus mustache). Wearing a narrow-brimmed pale-sand flat-crown 1890s gambler hat with a wide black leather band and bold antique silver concho discs (tilted back so eyes are 100% uncovered), a vivid crimson-red silk neckerchief knotted at the throat over a crisp cream shirt and fitted matte-black waistcoat with large silver buttons, a tailored knee-length mustard-ochre linen duster coat featuring bold solid charcoal-black velvet lapels and black turned cuffs worn open, a silver-buckled western belt, dark slate trousers, and tall black riding boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of gambler hat to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 long dexterous clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO coin, NO playing cards, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#19` Нора Вэнс (`nora`, 22) — ⏳ Волна Г (юная племянница Сайласа с фамильными чертами Вэнсов + нагрудный фартук наборщицы + васильковая юбка)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, gentle youthful realistic facial planes, bold high-contrast macro color-blocking between white blouse, dark printer bib-apron, and cornflower-blue skirt (designed for crisp PSX readability), matte painterly brushstroke textures, slender 7.4-head young-adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Earnest, intelligent, grief-shadowed 22-year-old 1890s Colorado young newspaper typesetter woman (niece of Silas Vance, sharing subtle Vance family warm russet-chestnut hair and expressive straight brows). Pale oval youthful face with faint freckles, delicate straight nose, clear expressive hazel eyes looking straight forward with dark pupils and faint tired shadows, warm russet-chestnut hair tied neatly back at the nape with a wide cream cloth ribbon (NO hat, NO long hanging ribbon tails). Wearing a crisp cream-white 1890s cotton shirtwaist blouse with sleeves rolled neatly to mid-forearm and a small dark-navy neck ribbon, layered under an authentic dark walnut-brown 1890s typesetter's bib-apron with chest pocket ending above the knees over a flared cornflower-blue wool A-line skirt stopping cleanly mid-calf above scuffed dark-brown laced ankle boots with clearly separated ankles.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of head to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO newspapers, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#20` Джек «Кузен Джек» Трелони (`trelawney`, 39) — ⏳ Волна Г *(+ реколор `trelawney_b`)* (корнуоллец `1.68 м`: смоляная каска `"tull"` + кирпичная фланель + светлые молескиновые штаны с наколенниками)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, wiry weathered Celtic facial anatomy, bold high-contrast macro color-blocking between dark helmet, brick-red shirt, cream neck-rag, and pale-tan moleskin trousers (designed for crisp PSX readability), matte painterly brushstroke textures, compact sinewy shorter 7.2-head adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Wiry, superstitious, tough 39-year-old 1890s Cornish hard-rock miner man in Colorado ("Cousin Jack"). COMPLETELY DISTINCTIVE FACE: lean narrow Celtic cheekbones with pale freckled skin, short upturned snub nose, watchful bright pale-blue eyes looking straight forward with clear dark pupils, thick reddish-auburn chinstrap beard hugging ONLY the lower jawline and chin while his upper lip is 100% CLEAN-SHAVEN (STRICTLY NO MUSTACHE). Wearing an authentic rounded stiff boiled-felt resin-hardened dark-brown Cornish miner "tull" helmet-hat with narrow brim and a small flat brass candle-clip block on the front crown (eyes and brows 100% uncovered), a saturated brick-red wool flannel work shirt with rolled sleeves and a pale-cream cotton sweat-rag knotted around his neck, contrasting pale dusty-tan heavy moleskin work trousers held by wide brown leather suspenders with dark-brown leather knee patches, and heavy hobnailed brown laced miner boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of miner helmet to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated weathered fingers on each bare hand (NO claws, NO mittens, NO pickaxe, NO food, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

---

### Волна Д — Жёны, послушница и бытовая массовка города (PSX Macro-Block v2.1 — без мелкого ситца!)

#### `#F1` Марта Миллер (`martha`, 48) — ⏳ Волна Д (добродушная жена Уолта Миллера: чистое индиго + серая шаль + светлый передник)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, warm matronly facial anatomy, bold high-contrast macro color-blocking (solid matte fabrics, ZERO noisy floral calico micro-prints), sturdy fuller-figured 7.3-head adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Warm, stout, kindly 48-year-old 1890s Colorado shopkeeper wife woman. Round rosy weathered face with soft cheeks, gentle button nose, kind warm brown eyes looking straight forward with clear dark pupils, greying chestnut hair gathered in a neat bun (NO hat). Wearing a solid deep-indigo cotton long-sleeve 1890s dress with crisp white turned cuffs, a thick heather-grey wool shawl crossed neatly over her shoulders and pinned at the chest, and a bright pale-cream pocketed waist apron over her flared skirt stopping cleanly mid-calf above brown laced granny boots with clearly separated ankles.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of hair to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO held props, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#F2` Хелена Ковальски (`helena`, 38) — ⏳ Волна Д (жена кузнеца в откинутом белом капоре `sunbonnet`)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, strong Slavic facial planes, bold high-contrast macro color-blocking (designed for crisp PSX readability), broad-shouldered sturdy 7.4-head adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Strong, practical, warm 38-year-old 1890s Polish-American blacksmith wife woman. Honest broad high-cheekboned freckled weathered face, sturdy straight nose, steady calm grey eyes looking straight forward with clear dark pupils, wearing a crisp off-white cotton frontier sunbonnet pushed back on her head so her entire forehead, brows, and eyes are 100% lit and uncovered (NO loose hanging strings). Wearing a warm golden-ochre cotton work blouse with rolled sleeves, a bold wide-striped cream-and-slate waist apron over a dark olive-brown wool A-line skirt stopping cleanly mid-calf above sturdy dark-brown laced leather boots with clearly separated ankles.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of sunbonnet to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO held items, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#F3` Сара Грейвс (`town_woman`, 33) — ⏳ Волна Д *(+ реколор `town_woman_b`)* (горожанка: соломенная шляпка + бордовое платье с белым воротником/манжетами + белый передник)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, realistic working-class facial planes, bold high-contrast macro color-blocking (solid fabrics, ZERO noisy floral prints), average 7.4-head adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Ordinary weary working-class 33-year-old 1890s Colorado mining-town housewife woman. Plain slightly angular tired face with faint under-eye shadows, narrow nose, weary honest dark eyes looking straight forward with clear pupils, brown hair tucked neatly under a modest round warm-straw sunhat worn tilted back high above her brows (eyes 100% uncovered). Wearing a solid dusty burgundy-plum cotton 1890s everyday dress with contrasting crisp white collar and white turned cuffs, layered with a clean off-white waist apron stopping cleanly mid-calf above worn black laced ankle boots with clearly separated ankles.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of straw hat to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO held props, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#F4` Возчик рудной фуры (`teamster`, 43) — ⏳ Волна Д *(+ реколор `town_miner_b`)* (мексиканец/испано-возчик без усов: красная бандана + тёмный жилет + светлая фланель + песочные штаны)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, distinctive sun-bronzed facial anatomy, bold high-contrast macro color-blocking (designed for crisp PSX readability), sturdy 7.4-head adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Rugged, stoic 43-year-old 1890s Mexican / Hispano Colorado mountain ore-wagon freight teamster man. COMPLETELY DISTINCTIVE FACE: broad sun-bronzed leathery brown skin with strong high cheekbones, wide bridged nose, calm sun-squinting dark eyes looking straight forward with clear white sclera and dark pupils, completely CLEAN-SHAVEN with only faint jaw shadow (STRICTLY NO MUSTACHE, NO BEARD). Wearing a dusty tan felt slouch hat with front brim turned up so eyes are 100% uncovered, a bright brick-red cotton bandana knotted around his neck, a pale ash-grey flannel work shirt with rolled sleeves under a contrasting dark walnut-brown leather vest, dusty tan duck-canvas trousers tucked cleanly into tall dark-brown leather work boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of hat to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated weathered fingers on each bare hand (NO claws, NO mittens, NO whip or reins, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#F5` Путник Поезда № 17 (`drifter`, 36) — ⏳ Волна Д *(+ реколор `saloon_patron`)* (бледный гладко выбритый пассажир: ореховый пиджак + светло-песочный жилет)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, lean weary facial anatomy, bold high-contrast macro color-blocking (designed for crisp PSX readability), slender 7.5-head adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Gaunt, quiet, travel-worn 36-year-old 1890s railroad passenger drifter man. Pale narrow soft-jawed weary face with thin slightly drooping nose, guarded hollow-eyed gaze looking straight forward with clear dark pupils, completely CLEAN-SHAVEN (NO mustache, NO beard). Wearing a crumpled olive-grey wool flat cap tilted slightly back (eyes 100% uncovered), a walnut-brown travel sack coat worn open over a contrasting pale buff-tan waistcoat, white collar, and dark tie, medium-charcoal wool trousers, and scuffed muddy lace-up leather boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of cap to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO suitcase, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#F6` Охранник `BC&W` (`bcw_guard`, 38) — ⏳ Волна Д (брутальный гладко выбритый наёмник: двубортный бушлат с крупными латунными пуговицами + рыже-коричневая портупея + стальные брюки)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, heavy intimidating facial anatomy, bold high-contrast macro color-blocking (brass buttons, brown leather rig, and steel-grey trousers breaking up the dark coat for PSX readability), tall broad-shouldered 7.7-head enforcer proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Imposing, stone-faced 38-year-old 1890s corporate mining company security guard man. COMPLETELY DISTINCTIVE FACE: massive heavy brick-shaped square chin and thick neck, short once-broken flat nose, faint pale diagonal scar on left cheek, strictly military CLEAN-SHAVEN face (ZERO mustache, ZERO beard), flat cold watchful eyes looking straight forward with clear dark pupils. Wearing a stiff dark-navy peaked company guard cap with a brass front badge worn high so brows and eyes are 100% uncovered, a heavy matte charcoal-navy double-breasted wool peacoat ending mid-thigh with two bold rows of brass buttons, cinched with a contrasting warm saddle-brown wide leather duty belt and closed empty holster, medium steel-grey wool trousers, and heavy black laced work boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of cap to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO rifle, NO baton, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```

#### `#F7` Сестра Маргарет (`chapel_nun`, 24) — ⏳ Волна Д *(+ реколор `chapel_nun_b`)* (юная послушница: белый вимпл + белые манжеты + белый передник против угольного хабита)
```text
Stylized realistic 3D game character model full-body front sculpt in the gritty oil-painted dark aesthetic of Dishonored (Cédric Peyravernay), Red Dead Redemption 2, and Disco Elysium. Rich sculpted 3D volume, gentle youthful realistic facial planes, bold high-contrast macro color-blocking (bright white wimple, cuffs, and apron cleanly breaking up the dark habit for PSX readability), slender 7.4-head young-adult proportions, soft studio 3D form lighting. ZERO flat papercraft triangles, ZERO 2D cartoon outlines, ZERO smooth Pixar/anime look.

Character: Gentle, earnest 24-year-old 1890s frontier Catholic novice nun woman. Soft young pale oval face with small delicate nose, calm sympathetic dark eyes looking straight forward with clear pupils, natural unadorned skin. Wearing a crisp fitted bright off-white starched linen wimple, chest bib, and forehead band under a short matte dark-slate draped wool veil resting neatly on her shoulders (NO oversized wings, NO fluttering tails), a matte charcoal-black 1890s wool habit with crisp white turned cuffs at the wrists and a bright clean off-white utility waist apron, lightly dusted skirt hem stopping cleanly mid-calf above dark laced leather ankle boots with clearly separated ankles and a clear gap between boots.

TRIPO 3D MODELING RULES: Single centered full-body strictly front orthogonal view from top of veil to soles of boots with generous padding; clean neutral 45-degree downward A-pose, palms turned forward with 5 clearly sculpted separated fingers on each bare hand (NO claws, NO mittens, NO dangling rosary chains, NO glasses); plain solid neutral light-grey background (#C8CACF), zero cast floor shadow.
```
