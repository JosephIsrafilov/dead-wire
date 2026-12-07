class_name BoardingHouseRoomController
extends Node3D

## Elias Crane's Room #4 in Mrs. Hargrove's Boarding House (April 1890).
## Handles Dawn->Sleep->Sunny Morning transition, washstand, April 1890 calendar,
## Mrs. Hargrove's note, and the KnowledgeState-only Case Notebook.

const NIGHT_OFFICE_SCENE := "res://scenes/office/m1_office.tscn"
const TOWN_EXTERIOR_SCENE := "res://scenes/town/black_creek_exterior.tscn"
const FONT_REG := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const BED_CREAK_SFX := preload("res://audio/sfx/town/bed_creak_sleep.wav")
const SPLASH_SFX := preload("res://audio/sfx/town/water_splash_basin.wav")
const BIRDS_WAKE_SFX := preload("res://audio/sfx/town/morning_birds_wake.wav")
const DOOR_LATCH_SFX := preload("res://audio/sfx/foley/door_latch.wav")

## The campaign's one week: Monday 14 April 1890 through Sunday 20 April 1890.
## A night shift begins after midnight, so day_index 1 is the first dawn on the
## 14th, and the index only advances when Elias leaves for the next watch.
const WEEK_LENGTH := 7
const RENT_DAY := 3
const HEARING_DAY := 7
## A combining long stroke (U+0336, zero advance in the bundled face), so a day
## already spent is struck through in the calendar's own ink.
const STRIKE := "\u0336"
const WEEK_ROWS: Array[Dictionary] = [
	{
		"date_ru": "Пн, 14 апр.", "date_en": "Mon, Apr 14", "ringed": false,
		"entry_ru": "Ночная смена на станции",
		"entry_en": "Night watch at the depot",
	},
	{
		"date_ru": "Вт, 15 апр.", "date_en": "Tue, Apr 15", "ringed": false,
		"entry_ru": "Ночная смена",
		"entry_en": "Night watch",
	},
	{
		"date_ru": "Ср, 16 апр.", "date_en": "Wed, Apr 16", "ringed": true,
		"entry_ru": "Аренда $4.00 — миссис Харгроув",
		"entry_en": "Board $4.00 due to Mrs. Hargrove",
	},
	{
		"date_ru": "Чт, 17 апр.", "date_en": "Thu, Apr 17", "ringed": false,
		"entry_ru": "Ночная смена",
		"entry_en": "Night watch",
	},
	{
		"date_ru": "Пт, 18 апр.", "date_en": "Fri, Apr 18", "ringed": false,
		"entry_ru": "Ночная смена",
		"entry_en": "Night watch",
	},
	{
		"date_ru": "Сб, 19 апр.", "date_en": "Sat, Apr 19", "ringed": false,
		"entry_ru": "Тихая суббота, город затихает",
		"entry_en": "Quiet Saturday; the town goes still",
	},
	{
		"date_ru": "Вс, 20 апр.", "date_en": "Sun, Apr 20", "ringed": true,
		"entry_ru": "08:00 — Суд на ключе, Денвер",
		"entry_en": "08:00 A.M. — the wire court, from Denver",
	},
]

@export var enable_psx_rendering: bool = true

@onready var psx_host: PSXPresentationHost = $PSXPresentationHost
@onready var room_builder: BoardingRoomBuilder = $BoardingRoomBuilder
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var window_sun: DirectionalLight3D = $WindowSunLight

@onready var player: PlayerController = $Player
@onready var document_viewer: DocumentViewer = $DocumentViewer
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var thoughts: DawnWalkThoughts = $DawnWalkThoughts
@onready var room_ambience: AudioStreamPlayer = $RoomAmbiencePlayer
@onready var sfx_player: AudioStreamPlayer = $RoomSfxPlayer
@onready var fade_rect: ColorRect = $TransitionLayer/FadeRect
@onready var sleep_title_label: Label = $TransitionLayer/SleepTitleLabel
@onready var hud_label: Label = $RoomHudLayer/TopStripLabel

var door_knock := DoorKnockSequence.new()

var _transitioning: bool = false
var _is_day_mode: bool = false
var _common: BoardingHouseCommon
var _notebook_toast: CaseNotebookToast = null
var _bound_campaign: CampaignStateStore

func _enter_tree() -> void:
	_bound_campaign = _campaign()
	if _bound_campaign != null:
		_bound_campaign.wallet_changed.connect(_on_wallet_changed)

func _exit_tree() -> void:
	if is_instance_valid(_bound_campaign):
		_bound_campaign.wallet_changed.disconnect(_on_wallet_changed)
	_bound_campaign = null

func _on_wallet_changed(_cents: int) -> void:
	_refresh_hud()

func _ready() -> void:
	RoomMicroFoley.mount(self, "BoardingHouseRoom", Vector3(1.8, 1.84, -4.3))
	add_child(door_knock)
	if psx_host != null:
		psx_host.enable_psx_rendering = enable_psx_rendering
	_common = BoardingHouseCommon.new()
	_common.name = "HargroveCommon"
	add_child(_common)
	_common.build()
	if not _common.common_interactable_triggered.is_connected(_on_common_interactable):
		_common.common_interactable_triggered.connect(_on_common_interactable)
	var exit := Interactable.new()
	exit.position = Vector3(-1.46, 1.14, -4.22)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.20, 2.19, 0.15)
	collision.shape = shape
	exit.add_child(collision)
	add_child(exit)
	exit.prompt_text = GameLocale.pick("Выйти на крыльцо", "Step onto the Porch")
	exit.interacted.connect(_step_outside)
	if room_builder != null:
		room_builder.position = BoardingHouseCommon.ROOM_ANCHOR
		room_builder.build_room()
		if not room_builder.interactable_triggered.is_connected(_on_room_interactable):
			room_builder.interactable_triggered.connect(_on_room_interactable)
	_bind_document_viewer()
	var rent_desk := preload("res://scripts/town/boarding_rent_desk.gd").new()
	rent_desk.name = "BoardingRentDesk"
	rent_desk.position = Vector3(1.23, 0.808, -0.70)
	rent_desk.room = self
	room_builder.add_child(rent_desk)
	_notebook_toast = CaseNotebookToast.new()
	_notebook_toast.name = "CaseNotebookToast"
	add_child(_notebook_toast)
	_configure_player()
	var campaign := _campaign()
	var day_now := campaign != null and campaign.phase != CampaignStateStore.PHASE_DAWN_WALK
	apply_room_time_mode(day_now)
	_style_hud()
	refresh_locale()
	if room_ambience != null and DisplayServer.get_name() != "headless" and not room_ambience.playing:
		room_ambience.play()
	_play_fade_in()

func _configure_player() -> void:
	if player == null:
		return
	player.outdoor_mode = false
	player.step_height = 0.22
	player.floor_snap_length = 0.23
	# Phase B: bare boards underfoot in the rented room.
	player.configure_footstep_surface(true, &"wood_office")
	player.global_position = BoardingHouseCommon.ENTRY
	player.reset_physics_interpolation()
	player.aim_at(Vector3(-0.35, 1.52, -0.80))
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _bind_document_viewer() -> void:
	if document_viewer == null:
		return
	if not document_viewer.document_opened.is_connected(_on_document_opened):
		document_viewer.document_opened.connect(_on_document_opened)
	if not document_viewer.document_closed.is_connected(_on_document_closed):
		document_viewer.document_closed.connect(_on_document_closed)

func apply_room_time_mode(is_day: bool) -> void:
	_is_day_mode = is_day
	if room_builder != null:
		room_builder.set_room_day_mode(is_day)
	if psx_host != null:
		psx_host.apply_grade_preset(&"DAY_CLEAR" if is_day else &"DAWN")
	if world_env != null and world_env.environment != null:
		if not world_env.environment.has_meta(&"room_env_unique"):
			world_env.environment = world_env.environment.duplicate(true) as Environment
			world_env.environment.set_meta(&"room_env_unique", true)
		var env := world_env.environment
		env.volumetric_fog_enabled = false
		env.ambient_light_color = Color(0.95, 0.86, 0.72) if is_day else Color(0.42, 0.48, 0.58)
		env.ambient_light_energy = 0.28 if is_day else 0.18
		env.tonemap_exposure = 1.15 if is_day else 1.05
		env.background_color = Color(0.55, 0.69, 0.78) if is_day else Color(0.27, 0.34, 0.43)
	if window_sun != null:
		window_sun.visible = is_day
		window_sun.light_energy = 1.85 if is_day else 0.25
		window_sun.rotation_degrees = Vector3(-42.0, 53.0, 0.0)
		window_sun.light_angular_distance = 1.15
	if _common != null:
		for source in get_tree().get_nodes_in_group(&"boarding_lamp"):
			if _common.is_ancestor_of(source):
				if source is TownOilLight:
					(source as Node3D).visible = true
					(source as TownOilLight).set_intensity_scale(0.38 if is_day else 1.0)
				else:
					(source as Node3D).visible = not is_day
	_refresh_hud()

func _style_hud() -> void:
	if hud_label != null:
		hud_label.add_theme_font_override("font", FONT_REG)
		hud_label.add_theme_font_size_override("font_size", 17)
		hud_label.add_theme_color_override("font_color", Color(0.94, 0.89, 0.77, 0.92))
		hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
		hud_label.add_theme_constant_override("shadow_offset_x", 1)
		hud_label.add_theme_constant_override("shadow_offset_y", 2)
	if sleep_title_label != null:
		sleep_title_label.add_theme_font_override("font", FONT_REG)
		sleep_title_label.add_theme_font_size_override("font_size", 24)
		sleep_title_label.add_theme_color_override("font_color", Color(0.92, 0.87, 0.74, 1.0))

func refresh_locale() -> void:
	if _common != null:
		_common.refresh_locale()
	if room_builder != null:
		room_builder.refresh_locale()
		room_builder.get_node("BoardingRentDesk").refresh_locale()
	if pause_menu != null:
		pause_menu.refresh_locale()
	if _notebook_toast != null:
		_notebook_toast.refresh_locale()
	_refresh_hud()

func _refresh_hud() -> void:
	if hud_label == null:
		return
	var campaign := _campaign()
	var day_num := campaign.day_index if campaign != null else 1
	var wallet_str := CampaignStateStore.format_cents(campaign.wallet_cents) if campaign != null else "$1.50"
	if _is_day_mode:
		hud_label.text = GameLocale.pick(
			"ПАНСИОН · КОМНАТА № 4 · 11:30 (ДЕНЬ %d)   |   %s   |   [J] Тетрадь" % [day_num, wallet_str],
			"BOARDING HOUSE · ROOM 4 · 11:30 A.M. (DAY %d)   |   %s   |   [J] Notebook" % [day_num, wallet_str]
		)
	else:
		hud_label.text = GameLocale.pick(
			"ПАНСИОН · КОМНАТА № 4 · РАССВЕТ   |   %s   |   [J] Тетрадь" % wallet_str,
			"BOARDING HOUSE · ROOM 4 · DAWN   |   %s   |   [J] Notebook" % wallet_str
		)

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or is_world_view_blocked():
		return
	if event.physical_keycode == KEY_J or event.keycode == KEY_J:
		_open_notebook()
		get_viewport().set_input_as_handled()

func _play_fade_in() -> void:
	if fade_rect == null:
		return
	fade_rect.visible = true
	fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	if sleep_title_label != null:
		sleep_title_label.visible = false
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		fade_rect.color.a = 0.0
		fade_rect.visible = false
		return
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.0, 0.65).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		if fade_rect != null:
			fade_rect.visible = false)

func _on_room_interactable(id: StringName) -> void:
	if _transitioning or is_world_view_blocked():
		return
	match id:
		&"bed":
			trigger_sleep()
		&"washstand":
			trigger_wash_face()
		&"notebook", &"case_pinboard":
			_open_notebook()
		&"calendar":
			_open_calendar()
		&"landlady_note":
			_open_landlady_note()

func _on_common_interactable(id: StringName) -> void:
	if _transitioning or is_world_view_blocked():
		return
	match id:
		&"guest_register":
			var knowledge := _knowledge()
			if knowledge != null:
				knowledge.learn(&"read_boarding_register")
			if document_viewer != null:
				var body := GameLocale.pick(
					"ПАНСИОН МИССИС ХАРГРОУВ — КНИГА ЖИЛЬЦОВ (АПРЕЛЬ 1890)\n"
					+ "────────────────────────────────────────────────\n"
					+ "№ 1 — Томас Бейнс (десятник рудника) ....... оплачено по сб.\n"
					+ "№ 2 — Артур Линдстром (путевой мастер) ..... в утренней смене\n"
					+ "№ 3 — СВОБОДНА (заперта с прошлой осени; ключ у хозяйки)\n"
					+ "№ 4 — Элиас Крейн (ночной телеграфист) .... расчёт в среду ($4.00)\n\n"
					+ "Памятка Клары Харгроув:\n"
					+ "Обед в зале накрыт. Угли в камине гостиной прошу не заливать.",
					"MRS. HARGROVE'S BOARDING HOUSE — GUEST REGISTER (APRIL 1890)\n"
					+ "────────────────────────────────────────────────\n"
					+ "No. 1 — Thomas Baines (shift boss) ........ paid through Sat.\n"
					+ "No. 2 — Arthur Lindstrom (gandy dancer) ... out on early track\n"
					+ "No. 3 — VACANT (locked since last autumn; Mrs. H. holds key)\n"
					+ "No. 4 — Elias Crane (night operator) ...... board due Wed. ($4.00)\n\n"
					+ "Clara Hargrove's house note:\n"
					+ "Stew keeps warm on the dining range. Please mind the parlor hearth."
				)
				document_viewer.open_document(
					"guest_register",
					GameLocale.pick("КНИГА ЖИЛЬЦОВ ПАНСИОНА", "BOARDING HOUSE REGISTER"),
					body,
					GameLocale.pick("[E / Esc] Закрыть книгу", "[E / Esc] Close Ledger")
				)
		&"room_1":
			door_knock.start(_common.get_common_interactable(id), thoughts, GameLocale.pick(
				"За дверью храпит Бейнс — до шахтного звонка ему остался час. Пусть спит, не стану будить.",
				"Baines snoring through the pine panels. Guy's got an hour left before shaft bell—leave him be."
			))
		&"room_2":
			door_knock.start(_common.get_common_interactable(id), thoughts, GameLocale.pick(
				"Тихо. Линдстром с путейцами уже ушёл проверять балласт до зари.",
				"Dead quiet inside. Lindstrom's already out walking ballast with the track crew."
			))
		&"room_3":
			door_knock.start(_common.get_common_interactable(id), thoughts, GameLocale.pick(
				"Замок ржавый, за дверью ни звука. Третью комнату Клара с осени не открывает.",
				"Rusted deadbolt and dead air behind the wood. Clara hasn't rented out Room 3 since last fall."
			))

func trigger_wash_face() -> void:
	var campaign := _campaign()
	if campaign != null:
		campaign.washed_face_today = true
		campaign.intoxication_level = 0.0
	if sfx_player != null and DisplayServer.get_name() != "headless":
		sfx_player.stream = SPLASH_SFX
		sfx_player.play()
	if thoughts != null:
		thoughts.show_thought(GameLocale.pick(
			"Ледяная вода из кувшина обожгла лицо. Дышать стало легче.",
			"Ice-cold pitcher water across the face. Clears the head a little."
		))

func trigger_sleep() -> void:
	var campaign := _campaign()
	if _transitioning:
		return
	if campaign != null and campaign.phase != CampaignStateStore.PHASE_DAWN_WALK:
		if campaign.phase == CampaignStateStore.PHASE_DAY_TOWN and campaign.day_index >= 1:
			begin_next_night_watch()
		elif thoughts != null:
			thoughts.show_thought(GameLocale.pick(
				"До следующей смены ещё есть время.", "There's still time before the next watch."
			))
		return
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		complete_sleep_immediate("")
		return
	door_knock.cancel()
	_transitioning = true
	if player != null:
		player.set_movement_locked(true)
	if sfx_player != null:
		sfx_player.stream = BED_CREAK_SFX
		sfx_player.play()
	if fade_rect != null:
		fade_rect.visible = true
		fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	if sleep_title_label != null:
		sleep_title_label.text = GameLocale.pick(
			"11:30 — АПРЕЛЬ 1890 · БЛЭК-КРИК",
			"11:30 A.M. — APRIL 1890 · BLACK CREEK"
		)
		sleep_title_label.modulate.a = 0.0
		sleep_title_label.visible = true
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 1.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sleep_title_label, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		complete_sleep_immediate()
		if sfx_player != null:
			sfx_player.stream = BIRDS_WAKE_SFX
			sfx_player.play())
	tw.tween_interval(1.25)
	tw.tween_property(sleep_title_label, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		_transitioning = false
		if sleep_title_label != null:
			sleep_title_label.visible = false
		if fade_rect != null:
			fade_rect.visible = false
		if player != null:
			player.set_movement_locked(false)
		if thoughts != null:
			thoughts.show_thought(GameLocale.pick(
				"Солнце уже высоко, а голова всё тяжёлая, как свинец. Пора выйти на улицу.",
				"Sun's high already and my head still feels like lead. Time to step out onto the street."
			)))

func begin_next_night_watch(save_path: String = CampaignStateStore.DEFAULT_SAVE_PATH) -> bool:
	var campaign := _campaign()
	if _transitioning or campaign == null or campaign.phase != CampaignStateStore.PHASE_DAY_TOWN \
			or campaign.day_index < 1:
		return false
	_transitioning = true
	door_knock.cancel()
	var night := campaign.start_next_night_shift(_world(), _knowledge(), save_path)
	if DisplayServer.get_name() == "headless":
		return _enter_next_night()
	player.set_movement_locked(true)
	var interaction := player.get_node("InteractionController") as InteractionController
	interaction.is_ui_blocked = true
	interaction.refresh_prompt()
	sfx_player.stream = BED_CREAK_SFX
	sfx_player.play()
	fade_rect.visible = true
	fade_rect.color = Color(0, 0, 0, 0)
	sleep_title_label.text = GameLocale.pick(
		"НОЧЬ %d · %d АПРЕЛЯ 1890 · 23:00" % [night, 13 + night],
		"NIGHT %d · APRIL %d, 1890 · 11:00 P.M." % [night, 13 + night])
	sleep_title_label.modulate.a = 0.0
	sleep_title_label.show()
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.75).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sleep_title_label, "modulate:a", 1.0, 0.35)
	tw.tween_interval(1.15)
	tw.tween_property(sleep_title_label, "modulate:a", 0.0, 0.32)
	tw.tween_callback(_enter_next_night)
	return true

func _enter_next_night() -> bool:
	IntroCard.spare_next_card = true
	return get_tree().change_scene_to_file(NIGHT_OFFICE_SCENE) == OK

func complete_sleep_immediate(save_path: String = CampaignStateStore.DEFAULT_SAVE_PATH) -> void:
	var campaign := _campaign()
	if campaign != null:
		campaign.complete_sleep_to_day(_world(), _knowledge(), save_path)
	apply_room_time_mode(true)
	room_builder.refresh_locale()

func _open_notebook() -> void:
	CaseNotebook.open_in(document_viewer, _knowledge(), _campaign())

## Reads ONLY KnowledgeState + CampaignState — never peeks into objective WorldState.
static func build_case_notebook_text(knowledge: KnowledgeStateStore, campaign: CampaignStateStore) -> String:
	return CaseNotebook.build_text(knowledge, campaign)

func _open_calendar() -> void:
	if document_viewer == null:
		return
	var campaign := _campaign()
	document_viewer.open_document("room_calendar",
		GameLocale.pick("НАСТЕННЫЙ КАЛЕНДАРЬ — АПРЕЛЬ 1890", "WALL CALENDAR — APRIL 1890"),
		build_room_calendar_text(campaign),
		GameLocale.pick("[E / Esc] Отойти", "[E / Esc] Step Back"))

## Which day of the week the room is living, clamped to the week the campaign
## actually spans so a save outside 1..7 still shows a real morning.
static func resolve_week_day(day_index: int) -> int:
	return clampi(day_index, 1, WEEK_LENGTH)

## One line of a tear-off calendar page: the date, what the day holds, ringed in
## pencil if it is an obligation, and struck through with a pencil line if the
## day has already been lived. Today is called out rather than coloured.
static func _calendar_line(row: Dictionary, index: int, day: int, ru: bool) -> String:
	var date := String(row["date_ru"]) if ru else String(row["date_en"])
	var entry := String(row["entry_ru"]) if ru else String(row["entry_en"])
	var line := "%s · %s" % [date, entry]
	if index < day - 1:
		var struck := ""
		for i in date.length():
			struck += date.substr(i, 1) + STRIKE
		line = "%s · %s" % [struck, entry]
	elif index == day - 1:
		line = GameLocale.pick("Сегодня: %s", "Today: %s") % line
	if bool(row["ringed"]):
		line = "[ %s ]" % line
	return line

## The wall calendar as it hangs on a given morning of the week: days already
## spent are struck through, the rent and the hearing stay ringed, and today is
## named. Body text matches the document viewer's plain (non-BBcode) style.
static func build_room_calendar_text(campaign: CampaignStateStore) -> String:
	var day := resolve_week_day(campaign.day_index if campaign != null else 1)
	var ru := GameLocale.is_ru()
	var text := GameLocale.pick(
		"АПРЕЛЬ 1890 ГОДА · БЛЭК-КРИК, КОЛОРАДО\n────────────────────────────────\n",
		"APRIL 1890 · BLACK CREEK, COLORADO\n────────────────────────────────\n")
	for index in WEEK_ROWS.size():
		text += _calendar_line(WEEK_ROWS[index], index, day, ru) + "\n"
	text += "\n" + GameLocale.pick(
		"Зачёркнутое — прожитые дни. Обведено карандашом: аренда (среда, 16-го)\n"
		+ "и воскресный суд на ключе в 08:00.\n"
		+ "На полях, рукой Клары: «Мистер Крейн — плата за комнату по средам».",
		"Struck through: days already lived. Ringed in pencil: the board\n"
		+ "(Wednesday the 16th) and the Sunday wire court at 08:00.\n"
		+ "In the margin, in Clara's hand: \"Room 4 settles its board on Wednesdays.\"")
	return text

func _open_landlady_note() -> void:
	if document_viewer == null:
		return
	var campaign := _campaign()
	document_viewer.open_document("landlady_note",
		GameLocale.pick("ЗАПИСКА ОТ КЛАРЫ ХАРГРОУВ", "NOTE FROM MRS. CLARA HARGROVE"),
		build_landlady_note_text(campaign),
		GameLocale.pick("[E / Esc] Сложить записку", "[E / Esc] Fold Note"))

## Clara's note is the room's other clock: it is dated on the morning Elias reads
## it and its one errand moves with the week — the board is not yet due, due
## today, or settled on Sunday.
static func build_landlady_note_text(campaign: CampaignStateStore) -> String:
	var day := resolve_week_day(campaign.day_index if campaign != null else 1)
	var ru := GameLocale.is_ru()
	var date := String(WEEK_ROWS[day - 1]["date_ru" if ru else "date_en"])
	date += " 1890" if ru else ", 1890"
	var closing := ""
	if day < RENT_DAY:
		closing = GameLocale.pick(
			"Плата за неделю ($4.00) не горит до среды, 16 апреля.",
			"Board for the week ($4.00) is not due until Wednesday, April 16.")
	elif day == RENT_DAY:
		closing = GameLocale.pick(
			"Сегодня среда — плата за неделю ($4.00) за вами. Оставьте на комоде,\n"
			+ "когда пойдёте в город.",
			"Today is Wednesday, so the week's board ($4.00) is due. Leave it on\n"
			+ "the dresser when you head into town.")
	elif day < HEARING_DAY:
		closing = GameLocale.pick(
			"Плата за неделю ($4.00) за вами с прошлой среды — не забудьте до воскресенья.\n"
			+ "В воскресенье в восемь утра вас ждут на проводе из Денвера.",
			"The week's board ($4.00) has stood since Wednesday—settle it before Sunday.\n"
			+ "Sunday at eight they want you on the wire from Denver.")
	else:
		closing = GameLocale.pick(
			"Плата за неделю ($4.00) по-прежнему за вами; после суда сочтёмся.\n"
			+ "В восемь утра ключ уже стучит — Денвер ждёт вас.",
			"The week's board ($4.00) still stands; we will square it after the hearing.\n"
			+ "At eight the key is already ticking—Denver is waiting on you.")
	var body := ""
	if ru:
		body = "Мистер Крейн,\n\n"
		body += "Комната № 4 протоплена, свежая вода в кувшине на рукомойнике.\n"
		body += "Отоспитесь после дежурства. Когда выйдете на солнце, загляните напротив —\n"
		body += "Сайлас уже открыл «Медный Мул», там сегодня горячее жаркое и приличный кофе.\n"
		body += closing + "\n\n"
		body += "%s\n\n" % date
		body += "— Клара Харгроув"
	else:
		body = "Mr. Crane,\n\n"
		body += "Room 4 is aired and fresh pitcher water is on the washstand.\n"
		body += "Get proper rest after the wire. Once you wake to the sun, Silas has\n"
		body += "opened The Copper Mule across the road—hot stew and decent coffee.\n"
		body += closing + "\n\n"
		body += "%s\n\n" % date
		body += "— Clara Hargrove"
	if campaign != null and campaign.rent_paid:
		body += GameLocale.pick("\n\nПриписка: $4.00 получены. Благодарю.", "\n\nPostscript: $4.00 received. Thank you.")
	return body

func _step_outside() -> void:
	var campaign := _campaign()
	if campaign != null and campaign.phase == CampaignStateStore.PHASE_DAWN_WALK:
		if thoughts != null:
			thoughts.show_thought(GameLocale.pick(
				"Сначала нужно поспать в койке — впереди целый день в городе и новая ночь на проводе.",
				"Need to sleep in the bed first—there's a whole day ahead before the next night watch."
			))
		return
	if campaign != null:
		campaign.pending_spawn_point = &"boarding_house_porch"
	door_knock.cancel()
	_transitioning = true
	if player != null:
		player.set_movement_locked(true)
	if sfx_player != null and DisplayServer.get_name() != "headless":
		sfx_player.stream = DOOR_LATCH_SFX
		sfx_player.play()
	if fade_rect != null and is_inside_tree() and DisplayServer.get_name() != "headless":
		fade_rect.visible = true
		var tw := create_tween()
		tw.tween_property(fade_rect, "color:a", 1.0, 0.25).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			if is_inside_tree():
				SceneTransitionManager.go(get_tree(), TOWN_EXTERIOR_SCENE))
	elif is_inside_tree():
		SceneTransitionManager.go(get_tree(), TOWN_EXTERIOR_SCENE)

func _on_document_opened(_doc_id: String) -> void:
	door_knock.cancel()
	if player != null:
		player.set_movement_locked(true)
		var ic := player.get_node_or_null("InteractionController") as InteractionController
		if ic != null:
			ic.is_ui_blocked = true
			ic.refresh_prompt()

func _on_document_closed(_doc_id: String) -> void:
	if player != null:
		player.set_movement_locked(false)
		var ic := player.get_node_or_null("InteractionController") as InteractionController
		if ic != null:
			ic.is_ui_blocked = false
			ic.refresh_prompt()

func is_world_view_blocked() -> bool:
	if _transitioning:
		return true
	if document_viewer != null and document_viewer.is_open():
		return true
	if pause_menu != null and pause_menu.is_paused:
		return true
	return false

func _campaign() -> CampaignStateStore:
	return get_tree().root.get_node_or_null("CampaignState") as CampaignStateStore if is_inside_tree() else null

func _world() -> WorldStateStore:
	return get_tree().root.get_node_or_null("WorldState") as WorldStateStore if is_inside_tree() else null

func _knowledge() -> KnowledgeStateStore:
	return get_tree().root.get_node_or_null("KnowledgeState") as KnowledgeStateStore if is_inside_tree() else null
