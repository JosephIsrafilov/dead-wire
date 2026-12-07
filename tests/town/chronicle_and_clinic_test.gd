extends "res://tests/town/mercantile_and_assay_test.gd"

func _addresses() -> Array:
	return [[&"chronicle_door", "chronicle_print_shop", &"chronicle_porch"],
		[&"clinic_door", "crane_clinic", &"clinic_porch"]]

func _check_access(town: BlackCreekExteriorController, campaign: CampaignStateStore,
		knowledge: KnowledgeStateStore) -> void:
	var chronicle := town.builder.get_town_interactable(&"chronicle_door")
	chronicle.interact()
	_check(town.door_knock.is_pending() and not town._transitioning, "Printing shop is shut while today's paper is outside")
	town.door_knock.cancel()
	var door := town.builder.get_town_interactable(&"clinic_door") as Interactable
	door.interact()
	_check(town.door_knock.is_pending() and not town._transitioning and door.prompt_text == "Knock",
		"Clinic is locked before Day 3 without knowledge of the key")
	town.door_knock.cancel()
	campaign.day_index = 3
	town.builder.refresh_locale()
	_check(door.prompt_text == "Enter Crane's Clinic", "Clinic opens with no key on Day 3")
	campaign.day_index = 1
	knowledge.learn(&"heard_clara_clinic_key")
	town.builder.refresh_locale()
	_check(door.prompt_text == "Enter Crane's Clinic", "Clara's key opens the clinic on Day 1")
	for phase in [CampaignStateStore.PHASE_NIGHT, CampaignStateStore.PHASE_DAWN_WALK,
			CampaignStateStore.PHASE_DUSK, CampaignStateStore.PHASE_NIGHT_APPROACH]:
		campaign.phase = phase
		for id in [&"chronicle_door", &"clinic_door"]:
			town.builder.get_town_interactable(id).interact()
			_check(town.door_knock.is_pending() and not town._transitioning, "%s still knocks in %s" % [id, phase])
			town.door_knock.cancel()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.day_index = 2
	town.refresh_locale()
	_check(chronicle.prompt_text == "Enter the Print Shop", "Print shop admits the player on Day 2")
