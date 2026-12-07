class_name BlackCreekExteriorController
extends Node3D

## Controls the shared 1890 Black Creek exterior street scene across Dawn Walk,
## Sunny Day, Golden Afternoon, and Dusk transitions.

const ROAD_ENDS := preload("res://scripts/town/black_creek_road_ends.gd")
const CHRONICLE := preload("res://data/town/chronicle_april_14_1890.tres")
const BOARDING_ROOM_SCENE := "res://scenes/town/interiors/boarding_house_room.tscn"
const INTERIOR_DOORS := preload("res://scripts/town/town_interior_doors.gd")
const STREET_LIFE := preload("res://scripts/town/street_life_director.gd")
const DOOR_REPLIES := preload("res://scripts/town/town_door_replies.gd")
const OFFICE_SCENE := "res://scenes/office/m1_office.tscn"
const WATCH_CONFIRM_SECONDS := 6.0
const FONT_REG := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const DOOR_LATCH_SFX := preload("res://audio/sfx/foley/door_latch.wav")
const SPLASH_SFX := preload("res://audio/sfx/town/water_splash_basin.wav")
## Phase B: outdoor boots read the ground they land on. The street is dirt, the
## boardwalks, bridge, depot ramps and stairs are tagged timber, the rail bed is
## ballast and the rails themselves are steel; this scene only supplies the
## outdoor context so an untagged patch of valley still sounds like ground.
const OUTDOOR_SURFACE: StringName = &"dirt"
## The fallback set when the resolver has no bank at all: the recorded dirt
## contacts, never the synthesised `footstep_gravel_*.wav` leftovers.
const FALLBACK_SURFACE_STEPS: Array[AudioStream] = [
	preload("res://audio/sfx/foley/surfaces/dirt_1.wav"),
	preload("res://audio/sfx/foley/surfaces/dirt_2.wav"),
	preload("res://audio/sfx/foley/surfaces/dirt_3.wav"),
	preload("res://audio/sfx/foley/surfaces/dirt_4.wav"),
]

@export var enable_psx_rendering: bool = true

@onready var psx_host: PSXPresentationHost = $PSXPresentationHost
@onready var time_of_day: TownTimeOfDay = $TownTimeOfDay
@onready var builder: TownArchitectureBuilder = $TownArchitectureBuilder
@onready var player: PlayerController = $Player
@onready var document_viewer: DocumentViewer = $DocumentViewer
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var thoughts: DawnWalkThoughts = $DawnWalkThoughts
@onready var sfx_player: AudioStreamPlayer = $TownSfxPlayer
@onready var fade_rect: ColorRect = $TransitionLayer/FadeRect
@onready var hud_label: Label = $TownHudLayer/TopStripLabel

var door_knock := DoorKnockSequence.new()

var _transitioning: bool = false
var _watch_confirmation: SceneTreeTimer
var _dawn_thought_timer: SceneTreeTimer = null
var _night_intro: NightApproachIntro = null
var _mist_particles: GPUParticles3D = null
var _night_bounds: Node3D = null
var _creek_splash_cooldown_msec: int = 0
var _notebook_toast: CaseNotebookToast = null
var _returned_from_interior: bool = false
var _dialogue_hud: LivingCinemaHud = null
var _dialogue: LivingCinemaDirector = null
var _town_cast: BlackCreekTownCast = null
var _bound_campaign: CampaignStateStore = null

func _enter_tree() -> void:
	_bound_campaign = _campaign()
	if _bound_campaign != null and not _bound_campaign.wallet_changed.is_connected(_on_wallet_changed):
		_bound_campaign.wallet_changed.connect(_on_wallet_changed)

func _exit_tree() -> void:
	if _bound_campaign != null and _bound_campaign.wallet_changed.is_connected(_on_wallet_changed):
		_bound_campaign.wallet_changed.disconnect(_on_wallet_changed)
	_bound_campaign = null

func _on_wallet_changed(_cents: int) -> void:
	_refresh_hud()

func _ready() -> void:
	add_child(door_knock)
	if psx_host != null:
		psx_host.enable_psx_rendering = enable_psx_rendering
	var campaign := _campaign()
	var is_night := campaign != null and campaign.phase == CampaignStateStore.PHASE_NIGHT_APPROACH
	if builder != null:
		builder.build_town(is_night)
		builder.set_night_approach_mode(is_night)
		var ends := ROAD_ENDS.new()
		ends.name = "RoadClosures"
		add_child(ends)
		ends.build(builder.get_node("StreetDressing"), is_night)
		ends.approached.connect(_on_road_closure)
		if not builder.interactable_triggered.is_connected(_on_town_interactable):
			builder.interactable_triggered.connect(_on_town_interactable)
		if not builder.creek_waded.is_connected(_on_creek_waded):
			builder.creek_waded.connect(_on_creek_waded)
	_mount_miller_supplies()
	_configure_outdoor_player()
	_bind_document_viewer()
	_notebook_toast = CaseNotebookToast.new()
	_notebook_toast.name = "CaseNotebookToast"
	add_child(_notebook_toast)
	_build_town_dialogue(campaign != null and campaign.phase == CampaignStateStore.PHASE_DAY_TOWN)
	var preset := TownTimeOfDay.PRESET_DAY_CLEAR
	if is_night:
		preset = TownTimeOfDay.PRESET_NIGHT_APPROACH
	elif campaign != null and campaign.phase == CampaignStateStore.PHASE_DAWN_WALK:
		preset = TownTimeOfDay.PRESET_DAWN
	elif campaign != null and campaign.phase == CampaignStateStore.PHASE_DUSK:
		preset = TownTimeOfDay.PRESET_DUSK
	if time_of_day != null:
		time_of_day.apply_preset(preset, builder)
	_place_player_at_spawn()
	_style_hud()
	refresh_locale()
	if is_night:
		_build_night_atmosphere()
		_start_night_intro()
	else:
		_play_fade_in()
		_schedule_arrival_thoughts()

func _build_town_dialogue(is_day_town: bool) -> void:
	_dialogue_hud = LivingCinemaHud.new()
	_dialogue_hud.name = "LivingCinemaHud"
	add_child(_dialogue_hud)
	_dialogue = LivingCinemaDirector.new()
	_dialogue.name = "LivingCinemaDirector"
	add_child(_dialogue)
	_dialogue.configure(player, _dialogue_hud, pause_menu)
	_dialogue.dialogue_started.connect(_on_dialogue_started)
	_dialogue.dialogue_ended.connect(_on_dialogue_ended)
	_town_cast = BlackCreekTownCast.new()
	_town_cast.name = "BlackCreekTownCast"
	add_child(_town_cast)
	var clara_pivot: Node3D = builder.get_clara_rocking_pivot() if builder != null else null
	_town_cast.setup(player, _dialogue, _dialogue_hud, is_day_town, clara_pivot)
	if is_day_town:
		preload("res://scripts/town/black_creek_depot_cast.gd").mount(self, _dialogue)
		STREET_LIFE.mount(self, _town_cast)

func _on_dialogue_started(_actor: PSXNpcActor, _graph_id: StringName) -> void:
	door_knock.cancel()
	thoughts.set_pacing_blocked(true)

func _on_dialogue_ended(_actor: PSXNpcActor, _graph_id: StringName) -> void:
	thoughts.set_pacing_blocked(document_viewer.is_open())
	_refresh_hud()

func _mount_miller_supplies() -> void:
	var porch := builder.get_node("SouthBuildings/MillerMercantile")
	var blocked := func() -> bool: return is_world_view_blocked() or (_dialogue != null and _dialogue.is_active())
	preload("res://scripts/town/town_supply_stands.gd").mount_miller(porch, blocked, thoughts,
		_campaign() != null and _campaign().phase == CampaignStateStore.PHASE_DAY_TOWN)

func _configure_outdoor_player() -> void:
	if player == null:
		return
	player.outdoor_mode = true
	var interaction := player.get_node("InteractionController") as InteractionController
	interaction.interaction_ray.target_position.z = -2.7
	player.step_height = 0.34
	player.floor_snap_length = 0.36
	player.footstep_step_distance = 1.16
	player.footstep_variants = FALLBACK_SURFACE_STEPS
	player.configure_footstep_surface(false, OUTDOOR_SURFACE)
	player.surface_resolver.ground_surface_at = FootstepSurfacePaint.avenue_surface
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _bind_document_viewer() -> void:
	if document_viewer == null:
		return
	if not document_viewer.document_opened.is_connected(_on_document_opened):
		document_viewer.document_opened.connect(_on_document_opened)
	if not document_viewer.document_closed.is_connected(_on_document_closed):
		document_viewer.document_closed.connect(_on_document_closed)

func _place_player_at_spawn() -> void:
	if player == null:
		return
	var campaign := _campaign()
	var spawn_id := campaign.pending_spawn_point if campaign != null else &"depot_south"
	_returned_from_interior = INTERIOR_DOORS.PORCHES.has(spawn_id)
	if spawn_id == &"boarding_house_porch":
		player.global_position = BlackCreekLayout.BOARDING_PORCH
		player.reset_physics_interpolation()
		player.aim_at(Vector3(BlackCreekLayout.CROSSING_X, 2.2, BlackCreekLayout.AVENUE_Z))
	elif _returned_from_interior:
		INTERIOR_DOORS.place_player(player, campaign, spawn_id)
	elif spawn_id == &"night_arrival":
		player.global_position = BlackCreekLayout.NIGHT_ARRIVAL
		player.reset_physics_interpolation()
		player.aim_at(TownArchitectureBuilder.DEPOT_ORIGIN + TownArchitectureBuilder.DEPOT_DOOR)
		if campaign != null:
			campaign.pending_spawn_point = &""
	else:
		player.global_position = TownArchitectureBuilder.DEPOT_SOUTH_SPAWN
		player.reset_physics_interpolation()
		player.aim_at(Vector3(0.0, 1.8, BlackCreekLayout.SOUTH_WALK_Z))

func _style_hud() -> void:
	if hud_label == null:
		return
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(PeriodUIStyle.LEDGER_BG, 0.88)
	backing.border_color = PeriodUIStyle.BRASS_DIM
	backing.border_width_left = 2
	backing.border_width_bottom = 1
	backing.content_margin_left = 10.0
	backing.content_margin_right = 10.0
	backing.content_margin_top = 5.0
	backing.content_margin_bottom = 4.0
	hud_label.add_theme_stylebox_override("normal", backing)
	hud_label.add_theme_font_override("font", FONT_REG)
	hud_label.add_theme_font_size_override("font_size", 15)
	hud_label.add_theme_color_override("font_color", PeriodUIStyle.INK_CREAM)
	hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	hud_label.add_theme_constant_override("shadow_offset_x", 1)
	hud_label.add_theme_constant_override("shadow_offset_y", 2)

func refresh_locale() -> void:
	if builder != null:
		builder.refresh_locale(_watch_confirmation != null)
		for child in builder.get_node("SouthBuildings/MillerMercantile").get_children():
			if child.name in [&"MillerOilStand", &"MillerTobaccoStand"]:
				child.refresh_locale()
	if pause_menu != null:
		pause_menu.refresh_locale()
	if _night_intro != null:
		_night_intro.refresh_locale()
	if _notebook_toast != null:
		_notebook_toast.refresh_locale()
	if _dialogue != null:
		_dialogue.refresh_locale()
	if _town_cast != null:
		_town_cast.refresh_locale()
	if has_node("BlackCreekDepotCast"):
		$BlackCreekDepotCast.refresh_locale()
	_refresh_hud()

func _refresh_hud() -> void:
	if hud_label == null:
		return
	var campaign := _campaign()
	var day_num := campaign.day_index if campaign != null else 1
	var wallet_str := CampaignStateStore.format_cents(campaign.wallet_cents) if campaign != null else "$1.50"
	var phase := campaign.phase if campaign != null else CampaignStateStore.PHASE_DAY_TOWN
	match phase:
		CampaignStateStore.PHASE_NIGHT_APPROACH:
			hud_label.text = GameLocale.pick("НОЧЬ · 00:45  /  К депо", "NIGHT · 12:45 AM  /  Depot")
		CampaignStateStore.PHASE_DAWN_WALK:
			hud_label.text = GameLocale.pick("РАССВЕТ · 06:15  /  К пансиону", "DAWN · 06:15 AM  /  Boarding house")
		CampaignStateStore.PHASE_DUSK:
			hud_label.text = GameLocale.pick("СУМЕРКИ  /  К депо", "DUSK  /  Depot")
		_:
			hud_label.text = GameLocale.pick("ДЕНЬ %d · 11:30", "DAY %d · 11:30 AM") % day_num
	hud_label.text += GameLocale.pick(
		"   ·   %s   |   [J] Тетрадь · F1",
		"   ·   %s   |   [J] Notebook · F1"
	) % wallet_str
	hud_label.reset_size()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or is_world_view_blocked():
		return
	if _dialogue != null and _dialogue.is_active():
		return
	if event.physical_keycode == KEY_J or event.keycode == KEY_J:
		CaseNotebook.open_in(document_viewer, _knowledge(), _campaign())
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed(&"repeat_thought"):
		return
	var campaign := _campaign()
	var phase := campaign.phase if campaign != null else CampaignStateStore.PHASE_DAY_TOWN
	var note: String
	match phase:
		CampaignStateStore.PHASE_NIGHT_APPROACH, CampaignStateStore.PHASE_DUSK:
			note = GameLocale.pick("К огням депо. Вход со стороны города.", "Follow the depot lights. Use the town-side door.")
		CampaignStateStore.PHASE_DAWN_WALK:
			note = GameLocale.pick("Пансион Харгроув — на восточном конце настила.",
				"Hargrove Boarding House is at the east end of the boardwalk.")
		_:
			note = GameLocale.pick("Салун на Главной улице. У типографии — свежая газета.",
				"The saloon is on Main Street. Find the latest paper outside the print shop.")
	thoughts.show_thought(note, 5.0)
	get_viewport().set_input_as_handled()

func _on_road_closure(ru: String, en: String) -> void:
	if not is_world_view_blocked():
		thoughts.show_thought(GameLocale.pick(ru, en))

static var _shift_tip_seen := false
var _street_walk_time := 0.0

func _process(delta: float) -> void:
	if _shift_tip_seen or player == null or is_world_view_blocked() \
			or (_dialogue != null and _dialogue.is_active()):
		return
	if player.velocity.length_squared() > 0.7:
		_street_walk_time += delta
	if _street_walk_time > 4.0 and not door_knock.is_pending() and thoughts.get_current_text().is_empty():
		_shift_tip_seen = true
		thoughts.show_thought(GameLocale.pick("[Shift] Быстрый шаг", "[Shift] Walk briskly"), 4.5)

func _play_fade_in() -> void:
	if fade_rect == null:
		return
	fade_rect.visible = true
	fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		fade_rect.color.a = 0.0
		fade_rect.visible = false
		return
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		if fade_rect != null:
			fade_rect.visible = false)

static func morning_thought_fact_id(day_index: int) -> StringName:
	return StringName("seen_day%d_morning_thought" % maxi(day_index, 1))

static func should_show_sunny_morning_thought(
	knowledge: KnowledgeStateStore,
	campaign: CampaignStateStore
) -> bool:
	if campaign == null or campaign.phase != CampaignStateStore.PHASE_DAY_TOWN:
		return false
	if INTERIOR_DOORS.PORCHES.has(campaign.pending_spawn_point):
		return false
	if knowledge != null:
		if knowledge.knows(morning_thought_fact_id(campaign.day_index)):
			return false
		if campaign.day_index == 1 and (
			knowledge.knows(&"met_silas_day1")
			or knowledge.knows(&"had_drink_at_copper_mule")
		):
			return false
	return true

func _schedule_arrival_thoughts() -> void:
	if thoughts == null or not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var campaign := _campaign()
	var knowledge := _knowledge()
	if campaign != null and campaign.phase == CampaignStateStore.PHASE_NIGHT_APPROACH:
		var lines: Array[String] = [
			GameLocale.pick(
				"Пять лет не ступал на эти доски. В кармане приказ на станцию "
				+ "и обрывок с номером P01/W — и больше ни следа.",
				"Five years off these planks. A station order in my coat, "
				+ "a torn slip marked P01/W, and nothing else to go on."
			),
			GameLocale.pick(
				"Вон огни депо — Джед уже сдал ключ. Отцовская врачебница всё так же "
				+ "заколочена напротив. Пора заступать.",
				"There are the depot lanterns—Jed already left the key. Father's clinic "
				+ "still stands shuttered across the mud. Time to take the wire."
			),
		]
		_run_thought_sequence(lines)
	elif campaign != null and campaign.phase == CampaignStateStore.PHASE_DAWN_WALK:
		var lines := DawnWalkThoughts.build_dawn_thoughts(knowledge, campaign)
		_run_thought_sequence(lines)
	elif campaign != null and campaign.phase == CampaignStateStore.PHASE_DAY_TOWN \
			and not _returned_from_interior and should_show_sunny_morning_thought(knowledge, campaign):
		_dawn_thought_timer = get_tree().create_timer(1.2)
		_dawn_thought_timer.timeout.connect(func() -> void:
			if is_inside_tree() and not is_world_view_blocked() and not door_knock.is_pending() \
					and (_dialogue == null or not _dialogue.is_active()):
				var cur_campaign := _campaign()
				var cur_knowledge := _knowledge()
				if cur_campaign != null and should_show_sunny_morning_thought(cur_knowledge, cur_campaign):
					if cur_knowledge != null:
						cur_knowledge.learn(morning_thought_fact_id(cur_campaign.day_index))
					thoughts.show_thought(DawnWalkThoughts.build_sunny_morning_thought()))

func _run_thought_sequence(lines: Array[String]) -> void:
	thoughts.queue_thoughts(lines, 1.8)

static func door_knock_reply(id: StringName, phase: StringName) -> String:
	return DOOR_REPLIES.get_reply(id, phase)

func _on_town_interactable(id: StringName) -> void:
	if _transitioning or is_world_view_blocked() or (_dialogue != null and _dialogue.is_active()):
		return
	var campaign := _campaign()
	var phase := campaign.phase if campaign != null else CampaignStateStore.PHASE_NIGHT
	match id:
		&"boarding_door":
			_enter_boarding_house()
		&"saloon_door":
			_show_saloon_preview()
		&"depot_door":
			_show_depot_status()
		&"depot_notices":
			_open_depot_notices()
		&"mj_gate":
			_open_mj_gate_notice()
		&"chronicle_paper":
			_learn_clue(&"read_chronicle_apr14")
			CHRONICLE.open_in(document_viewer)
		&"chapel_door", &"calaboose_door", &"mercantile_door", &"assay_door", \
				&"chronicle_door", &"clinic_door":
			if not INTERIOR_DOORS.try_enter(id, campaign, _knowledge(), _enter_day_interior):
				_knock_at(id, door_knock_reply(id, phase), id == &"chapel_door")
				if id == &"chronicle_door" and has_node("StreetLifeDirector"):
					$StreetLifeDirector.press_behind(builder.get_town_interactable(id))
		&"smithy_door":
			_knock_at(id, door_knock_reply(id, phase))
		&"clinic_plaque":
			_open_clinic_plaque()
		&"town_well":
			_interact_town_well()
		&"flint_wagon":
			_inspect_flint_wagon()
		&"horse_trough":
			_splash_trough()

func _knock_at(id: StringName, text: String, use_latch := false) -> void:
	door_knock.start(builder.get_town_interactable(id), thoughts, text, use_latch)

func _on_creek_waded() -> void:
	if _transitioning or is_world_view_blocked():
		return
	var now := Time.get_ticks_msec()
	if now < _creek_splash_cooldown_msec:
		return
	_creek_splash_cooldown_msec = now + 10000
	if sfx_player != null and DisplayServer.get_name() != "headless":
		sfx_player.stream = SPLASH_SFX
		sfx_player.play()
	if thoughts != null:
		thoughts.show_thought(GameLocale.pick(
			"Чёрт, ледяная вода... сапоги полны до краёв. Надо выбираться на берег.",
			"Devil take it, that water's glacial... boots soaked clean through. Get back onto dry bank."
		))

func _enter_boarding_house() -> void:
	var campaign := _campaign()
	if campaign != null and campaign.phase == CampaignStateStore.PHASE_NIGHT_APPROACH:
		_knock_at(&"boarding_door", GameLocale.pick(
			"Сейчас 00:45. Комната № 4 подождёт до рассвета — смена в депо.",
			"It's quarter to one. Room 4 waits till dawn — the depot wire needs me."
		))
		return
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
				SceneTransitionManager.go(get_tree(), BOARDING_ROOM_SCENE))
	elif is_inside_tree():
		SceneTransitionManager.go(get_tree(), BOARDING_ROOM_SCENE)

func _show_saloon_preview() -> void:
	var campaign := _campaign()
	if campaign != null and campaign.phase == CampaignStateStore.PHASE_NIGHT_APPROACH:
		_knock_at(&"saloon_door", GameLocale.pick(
			"«Медный Мул» заперт на засов. Мне туда — к депо с огнями.",
			"The Copper Mule is bolted for the night. The depot lights are up ahead."
		))
		return
	if campaign != null and campaign.phase == CampaignStateStore.PHASE_DAWN_WALK:
		_knock_at(&"saloon_door", GameLocale.pick(
			"Створки «Медного Мула» заперты до полудня. Сначала нужно дойти до пансиона и выспаться.",
			"The Copper Mule's batwings are bolted till noon. Better get to the boarding house and sleep first."
		))
		return
	if campaign != null:
		_learn_clue(morning_thought_fact_id(campaign.day_index))
	door_knock.cancel()
	_transitioning = true
	if player != null:
		player.set_movement_locked(true)
	if is_inside_tree():
		SceneTransitionManager.go(get_tree(), INTERIOR_DOORS.ROOMS + "copper_mule_saloon.tscn")

func _enter_day_interior(path: String, label_ru: String, label_en: String) -> void:
	door_knock.cancel()
	_transitioning = true
	player.set_movement_locked(true)
	if DisplayServer.get_name() != "headless":
		sfx_player.stream = DOOR_LATCH_SFX
		sfx_player.play()
	SceneTransitionManager.go(get_tree(), path, label_ru, label_en)

func _learn_clue(fact_id: StringName) -> void:
	var knowledge := _knowledge()
	if knowledge != null:
		knowledge.learn(fact_id)

func _show_depot_status() -> void:
	var campaign := _campaign()
	if campaign != null and campaign.phase == CampaignStateStore.PHASE_NIGHT_APPROACH:
		_enter_depot_for_watch()
		return
	if TownArchitectureBuilder.can_report_for_night_watch(campaign):
		_report_for_night_watch(campaign)
		return
	_knock_at(&"depot_door", GameLocale.pick(
		"В конторе сейчас дневной сменщик Джед Мерсер. Свой стол ждёт к полуночи.",
		"Jed Mercer is on the day wire inside. My night desk waits until midnight."
	))

func _report_for_night_watch(campaign: CampaignStateStore) -> void:
	if _watch_confirmation != null:
		thoughts.clear_thought()
		var night := campaign.start_next_night_shift(_world(), _knowledge())
		_enter_depot_for_watch(night)
		return
	door_knock.cancel()
	_watch_confirmation = get_tree().create_timer(WATCH_CONFIRM_SECONDS)
	_watch_confirmation.timeout.connect(func() -> void:
		_watch_confirmation = null
		_refresh_depot_watch_prompt())
	thoughts.show_thought(GameLocale.pick(
		"Дневная смена Джеда подходит к концу. Нажмите [E] ещё раз, чтобы дождаться 23:00 и заступить на вахту.",
		"Jed's day watch is winding down. Press [E] again to wait till 11:00 P.M. and begin your night watch."
	), 4.85)
	_refresh_depot_watch_prompt()

func _refresh_depot_watch_prompt() -> void:
	builder.refresh_depot_prompt(_watch_confirmation != null)
	var interaction := player.get_node("InteractionController") as InteractionController
	interaction.refresh_prompt()

func _open_depot_notices() -> void:
	if document_viewer == null:
		return
	_learn_clue(&"inspected_depot_notices")
	var title := GameLocale.pick("ДОСКА ДЕПО — БЛЭК-КРИК", "BLACK CREEK DEPOT NOTICEBOARD")
	var body := GameLocale.pick(
		"ПРИКАЗ Ж.Д. BC&W № 44\n"
		+ "Пассажирский № 17 — восток, 01:15.\n"
		+ "Товарный № 71 — проверка на разъезде 02:00.\n"
		+ "Ветка MJ (Рудник): закрыта с 14 октября 1885 г.\n\n"
		+ "ОБЪЯВЛЕНИЕ САЛУНА «МЕДНЫЙ МУЛ»:\n"
		+ "Холодное пиво 5¢ · Виски 10¢ · Механический спин «Серебряная Шпора» — джекпот от $5.00.",
		"BC&W R.R. NOTICE — ORDER 44\n"
		+ "Train 17 Eastbound — 1:15 A.M.\n"
		+ "Freight 71 — Hold & check siding 2:00 A.M.\n"
		+ "MJ Mine Spur: Closed since Oct 14, 1885.\n\n"
		+ "THE COPPER MULE SALOON:\n"
		+ "Draft Beer 5¢ · Corn Whiskey 10¢ · The Silver Spur Bar Spinner — Jackpot from $5.00."
	)
	document_viewer.open_document("town_depot_notices", title, body,
		GameLocale.pick("[E / Esc] Отойти от доски", "[E / Esc] Step Back"))

func _open_mj_gate_notice() -> void:
	if document_viewer == null:
		return
	_learn_clue(&"inspected_mj_gate")
	var title := GameLocale.pick("ВОРОТА ВЕТКИ MJ — КАРАНТИН", "MJ SPUR GATE — QUARANTINE")
	var body := GameLocale.pick(
		"ОГОРОЖЕНО ПО РАСПОРЯЖЕНИЮ КОМПАНИИ BC&W\n"
		+ "Июнь 1885 г. — Выход грунтовых вод в штреке № 4.\n"
		+ "Замок ржавый, но цепи на воротах свежие. Вдоль жёлоба к ручью тянется мутно-рыжий осадок.",
		"CLOSED BY ORDER OF BC&W RAILROAD CO.\n"
		+ "June 1885 — Groundwater seepage in Drift No. 4.\n"
		+ "The padlock is rusted, yet the chain links are clean. Rusty mineral silt stains the culvert toward the creek."
	)
	document_viewer.open_document("town_mj_gate", title, body,
		GameLocale.pick("[E / Esc] Отойти", "[E / Esc] Step Back"))

func _open_clinic_plaque() -> void:
	if document_viewer == null:
		return
	_learn_clue(&"inspected_clinic_plaque")
	var title := GameLocale.pick("СТАРАЯ ВРАЧЕБНИЦА", "OLD COUNTY PHYSICIAN'S OFFICE")
	var body := GameLocale.pick(
		"Д-Р АРТУР КРЕЙН — ОКРУЖНОЙ ВРАЧ\n"
		+ "Приём прекращён с ноября 1885 года.\n\n"
		+ "На ставнях висит старый замок. Ключ хранится у миссис Харгроув в пансионе.",
		"DR. ARTHUR CRANE — COUNTY PHYSICIAN\n"
		+ "Closed since November 1885.\n\n"
		+ "Heavy shutters are latched shut. Mrs. Hargrove at the boarding house keeps the spare key."
	)
	document_viewer.open_document("town_clinic_plaque", title, body,
		GameLocale.pick("[E / Esc] Отойти", "[E / Esc] Step Back"))

func _splash_trough() -> void:
	var campaign := _campaign()
	if campaign != null:
		campaign.intoxication_level = maxf(0.0, campaign.intoxication_level - 0.35)
		campaign.washed_face_today = true
	if sfx_player != null and DisplayServer.get_name() != "headless":
		sfx_player.stream = SPLASH_SFX
		sfx_player.play()
	thoughts.show_thought(GameLocale.pick(
		"Ледяная вода из ручья — аж зубы свело. Зато ночной туман из головы выбило.",
		"Ice water off the creek—stings the teeth, cuts straight through the night-shift fog."
	))

func _interact_town_well() -> void:
	var campaign := _campaign()
	if campaign != null and campaign.phase == CampaignStateStore.PHASE_NIGHT_APPROACH:
		thoughts.show_thought(GameLocale.pick(
			"Ночью сруб обложен инеем, верёвка примёрзла к барабану. Вода подождёт до утра.",
			"Frost coats the well curb and the rope sits stiff on the drum. Water waits till daylight."
		), 4.5)
		return
	if campaign != null:
		campaign.intoxication_level = maxf(0.0, campaign.intoxication_level - 0.20)
	if sfx_player != null and DisplayServer.get_name() != "headless":
		sfx_player.stream = SPLASH_SFX
		sfx_player.play()
	var knowledge := _knowledge()
	var already_drank := knowledge != null and knowledge.knows(&"drank_well_water")
	if not already_drank:
		var world := _world()
		if world != null:
			world.set_fact(&"drank_well_water", true)
		_learn_clue(&"drank_well_water")
		thoughts.show_thought(GameLocale.pick(
			"Холодная до ломоты в зубах — а следом тяжёлый медно-железистый привкус. "
			+ "По кромке сруба та же рыжая накипь, что тянется от ветки MJ.",
			"Cold enough to ache the teeth—then a thick copper-iron tang behind it. "
			+ "The same rusty ochre crust stains the inner curb as runs from the MJ spur."
		), 6.0)
	else:
		thoughts.show_thought(GameLocale.pick(
			"Тот же холодный глоток с тяжёлым железистым осадком на языке.",
			"The same cold swallow—and the same metallic rust lingering on the tongue."
		), 4.5)

func _inspect_flint_wagon() -> void:
	if document_viewer == null:
		return
	_learn_clue(&"inspected_flint_wagon")
	var title := GameLocale.pick(
		"ПОВОЗКА «ПРОФЕССОРА» ФЛИНТА",
		"PROF. BARNABY FLINT'S ELIXIR WAGON"
	)
	var body := GameLocale.pick(
		"ЗОЛОТОЙ ГОРНЫЙ ЭЛИКСИР — 25¢\n"
		+ "На расписной вывеске — посулы от ночной дрожи, лихорадки и сглаза.\n\n"
		+ "От откупоренного синего пузырька тянет мятой, хлебным спиртом и каплей лауданума; "
		+ "под прилавком — ящик запечатанной привозной родниковой воды (колодезной Флинт не мешает).\n\n"
		+ "С краю латунным гвоздём приколот квиток участка от 12 апреля 1890 г.: "
		+ "«Торговое место № 2 (участок BC&W) разрешено — Артур Стерлинг».",
		"GOLDEN MOUNTAIN ELIXIR — 25 CENTS\n"
		+ "Hand-painted signboard promises relief from night tremors, ague, and miners' ills.\n\n"
		+ "An uncorked cobalt bottle smells sharply of peppermint, grain spirits, and laudanum; "
		+ "crated underneath are sealed jugs of imported spring water—Flint never brews from the town well.\n\n"
		+ "Pinned by the counter bracket is a BC&W lot slip dated April 12, 1890: "
		+ "\"Stand Permit No. 2 (Company Frontage) Approved — Arthur Sterling.\""
	)
	document_viewer.open_document(
		"town_flint_wagon",
		title,
		body,
		GameLocale.pick("[E / Esc] Отойти", "[E / Esc] Step Back")
	)

func _on_document_opened(_doc_id: String) -> void:
	door_knock.cancel()
	thoughts.set_pacing_blocked(true)
	if player != null:
		player.set_movement_locked(true)
		var ic := player.get_node_or_null("InteractionController") as InteractionController
		if ic != null:
			ic.is_ui_blocked = true
			ic.refresh_prompt()

func _on_document_closed(_doc_id: String) -> void:
	if _dialogue != null and _dialogue.is_active():
		return
	thoughts.set_pacing_blocked(false)
	if player != null:
		player.set_movement_locked(false)
		var ic := player.get_node_or_null("InteractionController") as InteractionController
		if ic != null:
			ic.is_ui_blocked = false
			ic.refresh_prompt()

func is_world_view_blocked() -> bool:
	if _transitioning:
		return true
	if _night_intro != null and _night_intro.is_running():
		return true
	if document_viewer != null and document_viewer.is_open():
		return true
	if pause_menu != null and pause_menu.is_paused:
		return true
	return false

func _start_night_intro() -> void:
	if fade_rect != null:
		fade_rect.visible = false
	_night_intro = NightApproachIntro.new()
	_night_intro.name = "NightApproachIntro"
	_night_intro.setup(self, player, hud_label)
	_night_intro.intro_finished.connect(_on_night_intro_finished, CONNECT_ONE_SHOT)
	add_child(_night_intro)
	_night_intro.begin()

func _on_night_intro_finished() -> void:
	_refresh_hud()
	_schedule_arrival_thoughts()

func _enter_depot_for_watch(night: int = 0) -> void:
	door_knock.cancel()
	_transitioning = true
	if player != null:
		player.set_movement_locked(true)
	if sfx_player != null and DisplayServer.get_name() != "headless":
		sfx_player.stream = DOOR_LATCH_SFX
		sfx_player.play()
	IntroCard.spare_next_card = true
	ShiftArrival.arrived_from_town = true
	var campaign := _campaign()
	if campaign != null:
		campaign.phase = CampaignStateStore.PHASE_NIGHT
	if fade_rect != null and is_inside_tree() and DisplayServer.get_name() != "headless":
		fade_rect.visible = true
		fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		var tw := create_tween()
		tw.tween_property(fade_rect, "color:a", 1.0, 0.25).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			if is_inside_tree():
				_open_office(night))
	elif is_inside_tree():
		_open_office(night)

func _open_office(night: int) -> void:
	if night > 0:
		SceneTransitionManager.go(get_tree(), OFFICE_SCENE, "НОЧЬ %d · 23:00" % night, "NIGHT %d · 11:00 P.M." % night)
	else:
		SceneTransitionManager.go(get_tree(), OFFICE_SCENE)

func _build_night_atmosphere() -> void:
	_mist_particles = GPUParticles3D.new()
	_mist_particles.name = "NightMistParticles"
	_mist_particles.position = Vector3(0.0, 0.62, 11.0)
	_mist_particles.amount = 76
	_mist_particles.lifetime = 7.0
	_mist_particles.preprocess = 7.0
	_mist_particles.visibility_aabb = AABB(Vector3(-32, -3, -24), Vector3(64, 14, 64))
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(16.0, 0.32, 18.0)
	pmat.direction = Vector3(1.0, 0.03, -0.35)
	pmat.spread = 18.0
	pmat.initial_velocity_min = 0.22
	pmat.initial_velocity_max = 0.52
	pmat.gravity = Vector3.ZERO
	pmat.scale_min = 0.9
	pmat.scale_max = 1.5
	pmat.color = Color(0.24, 0.31, 0.42, 0.068)
	_mist_particles.process_material = pmat
	var qm := QuadMesh.new()
	qm.size = Vector2(8.4, 1.35)
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.albedo_texture = _make_soft_mist_texture()
	mmat.vertex_color_use_as_albedo = true
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = mmat
	_mist_particles.draw_pass_1 = qm
	add_child(_mist_particles)

	var chimney_smoke := _mist_particles.duplicate() as GPUParticles3D
	chimney_smoke.name = "DepotStoveSmoke"
	chimney_smoke.position = TownArchitectureBuilder.DEPOT_ORIGIN + Vector3(2.10, 5.39, 1.55)
	chimney_smoke.amount = 18
	chimney_smoke.lifetime = 4.2
	chimney_smoke.preprocess = 3.5
	chimney_smoke.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(5, 6, 5))
	var smoke_quad := qm.duplicate() as QuadMesh
	smoke_quad.size = Vector2(3.6, 1.8)
	chimney_smoke.draw_pass_1 = smoke_quad
	var smoke := pmat.duplicate() as ParticleProcessMaterial
	smoke.emission_box_extents = Vector3(0.12, 0.08, 0.12)
	smoke.direction = Vector3(0.30, 1.0, -0.14)
	smoke.initial_velocity_min = 0.24
	smoke.initial_velocity_max = 0.48
	smoke.scale_min = 0.16
	smoke.scale_max = 0.53
	smoke.color = Color(0.47, 0.48, 0.50, 0.22)
	chimney_smoke.process_material = smoke
	add_child(chimney_smoke)

	_night_bounds = Node3D.new()
	_night_bounds.name = "NightPerimeterBounds"
	add_child(_night_bounds)
	var walls := [
		["West", Vector3(-26.0, 2.0, 5.0), Vector3(1.0, 4.0, 52.0)],
		["East", Vector3(24.0, 2.0, 5.0), Vector3(1.0, 4.0, 52.0)],
		["South", Vector3(0.0, 2.0, BlackCreekLayout.SOUTH_WALK_Z + 2.6), Vector3(54.0, 4.0, 1.0)],
		["North", Vector3(0.0, 2.0, -20.5), Vector3(54.0, 4.0, 1.0)],
	]
	for spec in walls:
		var sb := StaticBody3D.new()
		sb.name = String(spec[0])
		sb.position = spec[1]
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = spec[2]
		cs.shape = bx
		sb.add_child(cs)
		_night_bounds.add_child(sb)

func _make_soft_mist_texture() -> ImageTexture:
	var sz := 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in sz:
		for x in sz:
			var nx := (float(x) - half) / half
			var ny := (float(y) - half) / half
			var dist := sqrt(nx * nx + ny * ny)
			var a := pow(clampf(1.0 - dist, 0.0, 1.0), 2.3)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)

func _campaign() -> CampaignStateStore:
	return get_tree().root.get_node_or_null("CampaignState") as CampaignStateStore if is_inside_tree() else null

func _world() -> WorldStateStore:
	return get_tree().root.get_node_or_null("WorldState") as WorldStateStore if is_inside_tree() else null

func _knowledge() -> KnowledgeStateStore:
	return get_tree().root.get_node_or_null("KnowledgeState") as KnowledgeStateStore if is_inside_tree() else null
