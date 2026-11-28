class_name DialogueGraphData
extends Resource

@export var graph_id: StringName = &""
@export var npc_id: StringName = &""
@export var default_speaker_ru: String = ""
@export var default_speaker_en: String = ""
@export var entry_rules: Array[DialogueEntryRule] = []
@export var default_entry_node_id: StringName = &""
@export var nodes: Array[DialogueNodeData] = []

static func matches_conditions(
	req_w: Array[StringName], req_any_w: Array[StringName], forb_w: Array[StringName],
	req_k: Array[StringName], req_any_k: Array[StringName], forb_k: Array[StringName],
	world: WorldStateStore, knowledge: KnowledgeStateStore
) -> bool:
	var world_has := func(fact: StringName) -> bool:
		return world != null and bool(world.get_fact(fact, false))
	var knowledge_has := func(fact: StringName) -> bool:
		return knowledge != null and knowledge.knows(fact)
	return _matches_facts(req_w, req_any_w, forb_w, world_has) \
		and _matches_facts(req_k, req_any_k, forb_k, knowledge_has)

static func _matches_facts(
	required: Array[StringName], any_of: Array[StringName], forbidden: Array[StringName], has_fact: Callable
) -> bool:
	for fact in required:
		if not has_fact.call(fact):
			return false
	for fact in forbidden:
		if has_fact.call(fact):
			return false
	for fact in any_of:
		if has_fact.call(fact):
			return true
	return any_of.is_empty()

func resolve_entry_node_id(world: WorldStateStore, knowledge: KnowledgeStateStore) -> StringName:
	return _resolve_rules(entry_rules, default_entry_node_id, world, knowledge)

func resolve_router_target(
	node: DialogueNodeData, world: WorldStateStore, knowledge: KnowledgeStateStore
) -> StringName:
	return _resolve_rules(node.conditional_branches, node.next_node_id, world, knowledge)

func _resolve_rules(
	rules: Array[DialogueEntryRule], fallback: StringName, world: WorldStateStore, knowledge: KnowledgeStateStore
) -> StringName:
	for rule in rules:
		if matches_conditions(
			rule.require_world_facts, rule.require_any_world_facts, rule.forbid_world_facts,
			rule.require_knowledge, rule.require_any_knowledge, rule.forbid_knowledge, world, knowledge
		):
			return rule.target_node_id
	return fallback

func get_node_by_id(id: StringName) -> DialogueNodeData:
	for node in nodes:
		if node.node_id == id:
			return node
	return null

func filter_choices(
	node: DialogueNodeData, world: WorldStateStore, knowledge: KnowledgeStateStore
) -> Array[DialogueChoiceData]:
	var result: Array[DialogueChoiceData] = []
	for choice in node.choices:
		if matches_conditions(
			choice.require_world_facts, choice.require_any_world_facts, choice.forbid_world_facts,
			choice.require_knowledge, choice.require_any_knowledge, choice.forbid_knowledge, world, knowledge
		):
			result.append(choice)
	return result

func speaker_for(node: DialogueNodeData) -> String:
	var ru := node.speaker_ru if not node.speaker_ru.is_empty() else default_speaker_ru
	var en := node.speaker_en if not node.speaker_en.is_empty() else default_speaker_en
	return GameLocale.pick(ru, en)
