class_name DialogueNodeData
extends Resource

@export var node_id: StringName = &""
@export var speaker_ru: String = ""
@export var speaker_en: String = ""
@export var text_ru: String = ""
@export var text_en: String = ""
@export var pause_before: float = 0.0
@export var actor_cue: StringName = &""
@export var sfx_cue: StringName = &""
@export var cinematic_bars: bool = false
@export var next_node_id: StringName = &""
@export var conditional_branches: Array[DialogueEntryRule] = []
@export var choices: Array[DialogueChoiceData] = []
@export var grant_knowledge: Array[StringName] = []
@export var rapport_delta: int = 0

func localized_text() -> String:
	return GameLocale.pick(text_ru, text_en)

func is_router() -> bool:
	return text_ru.is_empty() and text_en.is_empty() and not conditional_branches.is_empty()
