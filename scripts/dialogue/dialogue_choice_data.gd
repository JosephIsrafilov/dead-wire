class_name DialogueChoiceData
extends Resource

@export var choice_id: StringName = &""
@export var text_ru: String = ""
@export var text_en: String = ""
@export var next_node_id: StringName = &""
@export var action_id: StringName = &""
@export var topic_key: StringName = &""
@export var is_silent_action: bool = false
@export var require_world_facts: Array[StringName] = []
@export var require_any_world_facts: Array[StringName] = []
@export var forbid_world_facts: Array[StringName] = []
@export var require_knowledge: Array[StringName] = []
@export var require_any_knowledge: Array[StringName] = []
@export var forbid_knowledge: Array[StringName] = []
@export var grant_knowledge: Array[StringName] = []
@export var rapport_delta: int = 0
@export var on_select_cue: StringName = &""

func localized_text() -> String:
	return GameLocale.pick(text_ru, text_en)
