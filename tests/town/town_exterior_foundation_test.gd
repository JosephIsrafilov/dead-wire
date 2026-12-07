extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var town := load("res://scenes/town/black_creek_exterior.tscn").instantiate() as BlackCreekExteriorController
	town.enable_psx_rendering = false
	root.add_child(town)
	var polish := town.builder.get_node_or_null("FoundationPolish")
	if not _check(polish != null, "Exterior foundation dressing is mounted"):
		quit(1)
		return
	var path: PackedVector3Array = polish.DRAIN_POINTS
	_check(path[0].distance_to(Vector3(21,0,-26)) < 4.5 and is_equal_approx(path[-1].x, BlackCreekLayout.CREEK_X - 3.28) and path[-1].y <= -0.08,
		"The timber drain leads visibly from MJ to the creek waterline")
	_check(polish.get_node("YellowBoyDrain").get_child_count() >= 4, "Drain has joined bottom, sides and ochre bed")
	for name in ["MillerPostBox", "AssayStepScraper", "ChroniclePaperRack", "ClinicChainNotice"]:
		_check(polish.find_child(name, true, false) != null, "Dressed threshold: " + name)
	var windows: Dictionary = polish.window_materials
	_check(windows.size() == 5, "Independent graded storefront, boarding-house and marshal glazing")
	for preset in [TownTimeOfDay.PRESET_DUSK, TownTimeOfDay.PRESET_DAWN, TownTimeOfDay.PRESET_DAY_CLEAR]:
		town.time_of_day.apply_preset(preset, town.builder)
		var should_glow: bool = preset != TownTimeOfDay.PRESET_DAY_CLEAR
		for facade in windows:
			var materials: Array = windows[facade]
			_check(not materials.is_empty() and materials.all(func(m): return m.emission_enabled == should_glow),
				"%s window glow matches %s" % [facade, preset])
		_check(not polish.clinic_glass.is_empty() and polish.clinic_glass.all(func(m): return not m.emission_enabled),
			"Clinic remains dark in " + String(preset))
	quit(int(failures > 0))

func _check(ok: bool, message: String) -> bool:
	failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", message])
	return ok
