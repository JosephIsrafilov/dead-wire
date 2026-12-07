extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.day_index = 2
	var office := load("res://scenes/office/m1_office.tscn").instantiate() as M1OfficeController
	root.add_child(office)
	await process_frame
	office.shift_director.set_process(false)
	office.shift_director._phase = ShiftDirector.Phase.WAITING
	var station := office.get_node("SeatedStationController") as SeatedStationController
	var dispatch := office.get_node("WireDispatchRules") as WireDispatchRules
	var meter := office.get_node("StationGalvanometer") as StationGalvanometer
	station.quiet_silence_dim_enabled = true
	dispatch.ack_remaining = -1.0
	meter.potential = 1.0
	station.advance_hud_fade(1.0)
	_check(station._is_quiet_silence() and is_equal_approx(station._duty_panel.modulate.a, 0.24),
		"Ordinary quiet wait still dims to 0.24")
	dispatch.ack_remaining = 0.0
	station.advance_hud_fade(1.0)
	_check(not station._is_quiet_silence() and is_equal_approx(station._duty_panel.modulate.a, 1.0),
		"Even at the zero-second acknowledgement boundary the strip stays bright")
	dispatch.ack_remaining = -1.0
	meter.potential = StationGalvanometer.LOW
	_check(station._is_quiet_silence(), "At the exact normal battery threshold idle dimming is allowed")
	meter.potential = StationGalvanometer.LOW - 0.001
	station.advance_hud_fade(1.0)
	_check(not station._is_quiet_silence() and is_equal_approx(station._duty_panel.modulate.a, 1.0),
		"Low battery alone keeps the strip at full opacity")

	var form := load("res://materials/style_tests/textures/psx/form_night_copy.png") as Texture2D
	var printed := form.get_image()
	_check(printed.get_size() == Vector2i(368, 480), "The imported production form has its authored dimensions")
	var left := 368
	var right := 0
	var ink := 0
	# Exclude the one-texel outer rule, not the text or its required margin.
	for y in range(459, 467):
		for x in range(11, 357):
			if printed.get_pixel(x, y).r < 0.60:
				ink += 1
				left = mini(left, x)
				right = maxi(right, x)
	_check(ink > 20 and left - 10 >= 8 and 357 - right >= 8,
		"Baked Rule 7 ink clears both frame edges (left %d / right %d px)" % [left - 10, 357 - right])
	office.queue_free()
	await process_frame
	quit(int(failures != 0))

func _check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	failures += int(not ok)
