extends Node3D
## Stages overheard lines without ever taking input or the camera.

const PRESS := preload("res://audio/sfx/foley/register_whir.wav")
const WELL := BlackCreekLayout.WELL
const WAGON := BlackCreekLayout.WAGON
const SCENE_RADIUS := 11.0
const BANTER_HEARD := &"heard_amos_flint_at_well"
const NIGHT_REPORT := &"heard_night_one_depot_report"
const BANTER := [
	["Амос: Загляни в ведро, профессор. На дне ржавчина толщиной в палец.",
		"Amos: Look in the bucket, Professor. There's a finger of rust at the bottom."],
	["Флинт: Стало быть, колодец продаёт железо даром. За мой золотой эликсир хоть отвечаю я.",
		"Flint: Then the well gives iron away. At least I stand behind my Golden Elixir."],
	["Амос: Сперва напои им свою лошадь. Посмотрим, что она скажет.",
		"Amos: Give some to your horse first. See what she has to say."],
	["Флинт: Она покупает только овёс. И то в долг.", "Flint: She only buys oats. And even those on credit."],
]

var town: Node3D
var _campaign: CampaignStateStore
var _world: WorldStateStore
var _knowledge: KnowledgeStateStore
var _amos: TownNpcActor
var _flint: TownNpcActor
var _caption: DawnWalkThoughts
var _press: AudioStreamPlayer3D
var _ambient_text := ""
var _line := -1
var _timer := 0.0
var _banter_started := false
var _introduced_approach := false

static func mount(owner_town: Node3D, cast: BlackCreekTownCast) -> void:
	var life := new()
	life.name = "StreetLifeDirector"
	life.town = owner_town
	life._amos = cast.get_actor(&"old_amos")
	life._flint = cast.get_actor(&"barnaby_flint")
	owner_town.add_child(life)

func _ready() -> void:
	_campaign = get_node("/root/CampaignState") as CampaignStateStore
	_world = get_node("/root/WorldState") as WorldStateStore
	_knowledge = get_node("/root/KnowledgeState") as KnowledgeStateStore
	_caption = town.thoughts
	_press = AudioStreamPlayer3D.new()
	_press.name = "PressBehindDoor"
	_press.stream = PRESS
	_press.bus = &"Foley"
	_press.volume_db = -17.0
	_press.pitch_scale = 0.56
	_press.attenuation_filter_cutoff_hz = 850.0
	_press.unit_size = 2.4
	_press.max_distance = 8.0
	add_child(_press)

func press_behind(door: Node3D) -> void:
	if _campaign.phase == CampaignStateStore.PHASE_DAY_TOWN and door != null \
			and DisplayServer.get_name() != "headless" and not _press.playing:
		_press.global_position = door.global_position + Vector3.FORWARD * 0.9
		_press.play()

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if _campaign.day_index != 1 or _campaign.phase != CampaignStateStore.PHASE_DAY_TOWN:
		return
	if town.is_world_view_blocked() or town._dialogue.is_active() or town.door_knock.is_pending():
		if _line >= 0:
			_finish_banter(not town._dialogue.is_active())
			_banter_started = false
		_clear_ambient_caption()
		return
	var caption := _caption.get_current_text()
	if not caption.is_empty() and caption != _ambient_text:
		return
	if _line >= 0:
		_timer -= delta
		if not _in_earshot(2.0):
			_finish_banter(true)
		elif _timer <= 0.0:
			if _line + 1 == BANTER.size():
				_knowledge.learn(BANTER_HEARD)
				_finish_banter(true)
			else:
				_say(_line + 1)
		return
	if not _banter_started and not _knowledge.knows(BANTER_HEARD) and _in_earshot():
		_banter_started = true
		_say(0)
		return
	if not _introduced_approach and not _knowledge.knows(NIGHT_REPORT):
		var jed: Node3D = town.get_node_or_null("BlackCreekDepotCast/JedMercer")
		var reply := depot_report(_world)
		if jed != null and not reply.is_empty() and jed.global_position.distance_to(town.player.global_position) < 8.0:
			_introduced_approach = true
			jed.play_cue(&"talk_nod")
			_show_ambient(reply, 5.0)
			_knowledge.learn(NIGHT_REPORT)

func _in_earshot(margin := 0.0) -> bool:
	var at: Vector3 = town.player.global_position
	return at.distance_to(WELL) <= SCENE_RADIUS + margin or (at.distance_to(WAGON) <= SCENE_RADIUS + margin \
		and at.distance_to(_amos.global_position.lerp(_flint.global_position, 0.5)) <= SCENE_RADIUS + margin)

func _say(index: int) -> void:
	_line = index
	var speaker := _amos if index % 2 == 0 else _flint
	var other := _flint if speaker == _amos else _amos
	speaker.set_look_target_override(other.global_position + Vector3.UP * other.eye_height)
	other.set_look_target_override(speaker.global_position + Vector3.UP * speaker.eye_height)
	speaker.play_cue(&"talk_nod")
	other.play_cue(&"react_tell" if index == 1 or index == 2 else &"idle_prop")
	var line := GameLocale.pick(BANTER[index][0], BANTER[index][1])
	var hold := TextPacing.reading_seconds(line, 6.0, 9.5)
	_timer = beat_seconds(line)
	_ambient_text = line
	_caption.show_spoken_line(line, hold)

static func beat_seconds(line: String) -> float:
	return TextPacing.reveal_seconds(line) + TextPacing.reading_seconds(line, 6.0, 9.5) + 1.0

func _show_ambient(text: String, hold: float) -> void:
	_ambient_text = text
	_caption.show_thought(text, hold)

func _clear_ambient_caption() -> void:
	if _caption.get_current_text() == _ambient_text:
		_caption.clear_thought()
	_ambient_text = ""

func _finish_banter(clear_both: bool) -> void:
	_clear_ambient_caption()
	_line = -1
	var focused: Node = town._dialogue.get("_actor") if town._dialogue.is_active() else null
	for actor in [_amos, _flint]:
		if clear_both or actor != focused:
			actor.clear_look_target_override()

static func depot_report(world: WorldStateStore) -> String:
	if world.get_fact(&"freight_cleared_in_error", false):
		return GameLocale.pick("Джед: Семьдесят первый пустили не туда. Из-за остановки у развилки почту держали в депо.",
			"Jed: Seventy-one went the wrong way. The stop at the junction held the mail at the depot.")
	if world.get_fact(&"a2_mj_ore_cleared_in_error", false):
		return GameLocale.pick("Джед: Товарный пустили не туда. Из-за остановки у развилки почту держали в депо.",
			"Jed: The freight went the wrong way. The stop at the junction held the mail at the depot.")
	if world.get_fact(&"train_17_held_in_error", false):
		return GameLocale.pick("Джед: Семнадцатый держали зря. Почта с его вагона опоздала на утреннюю развозку.",
			"Jed: Seventeen was held for nothing. Its mail missed the morning delivery.")
	if world.get_fact(&"train_17_routed_clear", false) and world.get_fact(&"freight_held_correctly", false):
		return GameLocale.pick("Джед: Семнадцатый прошёл, товарный остался на разъезде. Чисто отработал, Крейн.",
			"Jed: Seventeen got through, freight held at the siding. Clean watch, Crane.")
	return ""
