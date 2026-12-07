extends SceneTree

var _failures := 0
const SAVE := "user://p3_economy_contract_v2.json"
const LEGACY := "user://p3_economy_contract_v1.json"
const LAMP := preload("res://scripts/office/lamp_life.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var camp := root.get_node("CampaignState") as CampaignStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	_check(camp.has_method("can_afford_rent") and camp.has_method("purchase_supply"), "Campaign exposes P3 economy")
	if _failures:
		quit(1)
		return
	_wages(camp)
	_check(camp.call("can_afford_rent") and camp.wallet_cents == 500, "Two ordinary shifts leave $5 before spending")
	_check(camp.call("pay_clara_rent", world, knowledge) and camp.wallet_cents == 100,
		"An economical Wednesday pays exactly $4 without a loan")
	_check(not camp.get("rent_paid_via_sterling") and not camp.call("pay_clara_rent", world, knowledge),
		"Own-money rent cannot be double charged")
	_check(world.has_fact(&"clara_rent_paid") and knowledge.knows(&"paid_clara_rent")
		and camp.npc_trust.get(&"clara_hargrove") == 1, "Paid board separates receipt, clue and trust")
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	_wages(camp)
	for purchase in [[&"flint_tonic", 25, &"bought_flint_tonic"], [&"pipe_tobacco", 15, &"bought_pipe_tobacco"],
			[&"clean_lamp_oil", 35, &"bought_clean_lamp_oil"]]:
		_check(camp.call("purchase_supply", purchase[0], purchase[1], knowledge, purchase[2]) == &"bought",
			"Supply %s is purchased and logged" % purchase[0])
		_check(knowledge.knows(purchase[2]) and not world.has_fact(purchase[2]), "Supply clue stays out of WorldState")
	_check(camp.call("purchase_supply", &"pipe_tobacco", 15, knowledge) == &"already_owned", "No double supply charge")
	var faro := FaroGameEngine.new()
	faro.start_tutorial_deal()
	for rank in [2, 7]:
		faro.set_tutorial_next_pair(rank, 5 if rank == 2 else 9)
		var first := faro.place_bet(rank, 10, false, camp.wallet_cents)
		camp.adjust_wallet(-int(first["delta_cents"]))
		var second := faro.place_bet(rank, 5, false, camp.wallet_cents)
		camp.adjust_wallet(-int(second["delta_cents"]))
		_check(first["ok"] and second["ok"], "Faro accepts 10¢ + 5¢ on the losing rank")
		var settled := faro.resolve_turn()
		_check(settled.get("ok", false) and int(settled["total_returned_cents"]) == 0, "No return on the losing rank")
	_check(camp.wallet_cents == 395 and camp.call("get_rent_shortfall_cents") == 5, "Supplies and Faro leave a 5¢ shortfall")
	var room := preload("res://scenes/town/interiors/boarding_house_room.tscn").instantiate() as BoardingHouseRoomController
	root.add_child(room)
	await process_frame
	_check(room.hud_label.text.contains("$3.95"), "Room HUD initially shows the pre-advance purse")
	_check(not camp.call("pay_clara_rent", world, knowledge), "Too little cash does not pay rent")
	_check(camp.call("accept_sterling_advance", world, knowledge) and camp.wallet_cents == 895,
		"Signed advance credits $5 only on acceptance")
	_check(room.hud_label.text.contains("$8.95"), "Sterling advance immediately refreshes the room HUD")
	_check(not camp.call("accept_sterling_advance", world, knowledge), "Advance cannot be taken twice")
	_check(camp.call("pay_clara_rent", world, knowledge) and camp.get("rent_paid_via_sterling")
		and world.has_fact(&"took_sterling_advance") and knowledge.knows(&"took_sterling_advance"),
		"Loan-funded board retains separate court and notebook facts")
	_check(room.hud_label.text.contains("$4.95"), "Paying the board immediately refreshes the room HUD")
	room.queue_free()
	await process_frame
	_check(camp.call("get_hand_steadiness_bonus") == 2, "Tonic and tobacco each contribute one steadiness point")
	var oil := LAMP.new()
	root.add_child(oil)
	_check(is_equal_approx(oil.get("burn_rate_scale"), 0.72), "Clean-oil lamp burns at 0.72×")
	oil.queue_free()
	_check(camp.save_to_disk(world, knowledge, SAVE) == OK, "Save writes v2")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(saved["version"] == 2, "Save version is explicit")
	camp.reset_for_new_game()
	_check(camp.load_from_disk(world, knowledge, SAVE) and camp.get("rent_paid_via_sterling")
		and camp.get("shift_wages_history") == [175, 175] and camp.wallet_cents == 495, "v2 round trip retains economy")
	var old := FileAccess.open(LEGACY, FileAccess.WRITE)
	old.store_string('{"version":1,"campaign":{"day_index":2,"wallet_cents":321}}')
	old.close()
	_check(camp.load_from_disk(world, knowledge, LEGACY) and camp.wallet_cents == 321
		and not camp.get("rent_paid") and not camp.get("sterling_advance_taken")
		and camp.get("shift_wages_history").is_empty(), "v1 keeps money and supplies v2 defaults")
	var ordinary := LAMP.new()
	root.add_child(ordinary)
	_check(is_equal_approx(ordinary.get("burn_rate_scale"), 1.0), "Without clean oil the original lamp still burns at 1.0×")
	ordinary.queue_free()
	for path in [SAVE, LEGACY]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit(int(_failures > 0))

func _wages(camp: CampaignStateStore) -> void:
	camp.reset_for_new_game()
	camp.begin_dawn_from_shift(null, null, "")
	camp.day_index = 2
	camp.begin_dawn_from_shift(null, null, "")
	camp.day_index = 3
	camp.phase = CampaignStateStore.PHASE_DAY_TOWN

func _check(ok: bool, title: String) -> void:
	_failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", title])
