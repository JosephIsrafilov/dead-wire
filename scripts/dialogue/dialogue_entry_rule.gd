class_name DialogueEntryRule
extends Resource

@export var target_node_id: StringName = &""
@export var require_world_facts: Array[StringName] = []
@export var require_any_world_facts: Array[StringName] = []
@export var forbid_world_facts: Array[StringName] = []
@export var require_knowledge: Array[StringName] = []
@export var require_any_knowledge: Array[StringName] = []
@export var forbid_knowledge: Array[StringName] = []
