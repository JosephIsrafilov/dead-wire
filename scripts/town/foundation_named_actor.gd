extends TownNpcActor
## The four new actors share a pipeline, not a silhouette or a signature clip.

const LIBRARY := preload("res://assets/animations/town_npc_library.res")
const CAST := {
	&"matteo": ["father_matteo", "prime_count", "breviary", 1.68,
		"Поговорить с Отцом Маттео", "Speak to Father Matteo",
		Vector3(-0.058851, 0.107263, -0.034419), Vector3(-159.8164, 4.3181, 78.335)],
	&"jed": ["jed_mercer", "nervous_glance", "pad", 1.59,
		"Поговорить с Джедом Мерсером", "Speak to Jed Mercer", Vector3(0.004,0.073,0.011), Vector3(-48.7,-33.3,44.4)],
	&"hank": ["hank_miller", "lantern_check", "lantern", 1.67,
		"Поговорить с Хэнком Миллером", "Speak to Hank Miller", Vector3(0.002,0.077,0.006), Vector3(7.4,0,-177.1)],
	&"sterling": ["arthur_sterling", "austere_tilt", "folio", 1.74,
		"Поговорить с Артуром Стерлингом", "Speak to Arthur Sterling", Vector3(-0.039,0.073,0.018), Vector3(6,90,180)],
}

var role: StringName
var director: LivingCinemaDirector
var world_blocked: Callable

func _ready() -> void:
	var spec: Array = CAST[role]
	model_scene = load("res://assets/models/npc/%s.glb" % spec[0])
	dialogue_graph = load("res://data/dialogue/%s_day1.tres" % role)
	shared_animation_library = LIBRARY
	clip_map = {
		&"idle_prop": StringName("%s_idle" % role),
		&"talk_nod": StringName("%s_talk" % role),
		&"react_tell": StringName("%s_%s" % [role, spec[1]]),
	}
	if role == &"sterling":
		clip_map[&"walk"] = &"walk_formal"
	eye_height = spec[3]
	focus_offset = Vector3(0, eye_height - 0.22, 0.23)
	prompt_ru = spec[4]
	prompt_en = spec[5]
	nervous_glances = role == &"jed"
	super._ready()
	var prop := load("res://assets/models/props/npc/prop_%s_%s.glb" % [role, spec[2]]) as PackedScene
	var attachment := attach_prop(&"LeftHand", prop, spec[6], spec[7])
	if attachment != null:
		attachment.name = "SignatureProp"
	interaction_requested.connect(_speak)

func _speak(_actor: PSXNpcActor) -> void:
	if director != null and not world_blocked.call():
		director.start_dialogue(self, dialogue_graph)
