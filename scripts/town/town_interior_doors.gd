extends RefCounted

const ROOMS := "res://scenes/town/interiors/"
const ROUTES := {
	&"saloon_door": ["copper_mule_saloon", "", "", "Салун «Медный Мул»", "The Copper Mule Saloon"],
	&"chapel_door": ["chapel_interior", "ЧАСОВНЯ СВ. ИУДЫ", "ST. JUDE'S CHAPEL",
		"Войти в часовню", "Enter the Chapel"],
	&"calaboose_door": ["sheriff_office", "КОНТОРА МАРШАЛА", "MARSHAL'S OFFICE",
		"Войти в контору маршала", "Enter Marshal's Office"],
	&"mercantile_door": ["miller_mercantile", "ЛАВКА МИЛЛЕРА", "MILLER & SONS MERCANTILE",
		"Войти в лавку Миллера", "Enter Miller & Sons"],
	&"assay_door": ["bcw_assay_office", "КОНТОРА БЛЭК-КРИК И УЭСТЕРН", "B.C. & W. DIVISION OFFICE",
		"Войти в пробирную контору", "Enter the Assay Office"],
	&"chronicle_door": ["chronicle_print_shop", "ТИПОГРАФИЯ БЛЭК-КРИК", "THE BLACK CREEK CHRONICLE",
		"Войти в типографию", "Enter the Print Shop"],
	&"clinic_door": ["crane_clinic", "ВРАЧЕБНИЦА ДОКТОРА КРЕЙНА", "DR. CRANE'S CLINIC",
		"Войти во врачебницу Крейна", "Enter Crane's Clinic"],
}
const PORCHES := BlackCreekLayout.PORCHES

static func try_enter(id: StringName, campaign: CampaignStateStore, knowledge: KnowledgeStateStore,
		enter: Callable) -> bool:
	if not is_open(id, campaign, knowledge):
		return false
	var route: Array = ROUTES[id]
	enter.call(ROOMS + String(route[0]) + ".tscn", route[1], route[2])
	return true

static func is_open(id: StringName, campaign: CampaignStateStore, knowledge: KnowledgeStateStore) -> bool:
	if not ROUTES.has(id) or campaign == null or campaign.phase != CampaignStateStore.PHASE_DAY_TOWN:
		return false
	if id == &"chronicle_door":
		return campaign.day_index >= 2 or (knowledge != null and knowledge.knows(&"chronicle_invited_inside"))
	if id == &"mercantile_door":
		return campaign.day_index >= 2
	return id != &"clinic_door" or campaign.day_index >= 3 \
		or (knowledge != null and knowledge.knows(&"heard_clara_clinic_key"))

static func prompt(id: StringName, campaign: CampaignStateStore, knowledge: KnowledgeStateStore) -> String:
	if id == &"saloon_door" or is_open(id, campaign, knowledge):
		var route: Array = ROUTES[id]
		return GameLocale.pick(route[3], route[4])
	if id == &"chapel_door":
		return GameLocale.pick("Дёрнуть дверь часовни", "Try Chapel Door")
	return GameLocale.pick("Постучать", "Knock")

static func place_player(player: PlayerController, campaign: CampaignStateStore, porch: StringName) -> void:
	var pose: Array = PORCHES[porch]
	player.global_position = pose[0]
	player.reset_physics_interpolation()
	player.aim_at(pose[1])
	campaign.pending_spawn_point = &""
