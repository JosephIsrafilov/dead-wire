# tests/presentation/readability_policy_test.gd
extends SceneTree

var passed := 0

func _init() -> void:
	_run.call_deferred()

func require(ok: bool, message: String) -> bool:
	print(("  PASS: " if ok else "  FAIL: ") + message)
	if not ok:
		quit(1)
		return false
	passed += 1
	return true

func _run() -> void:
	var policy = load("res://scripts/presentation/readability_policy.gd")
	if not require(policy != null, "Readability policy loads"): return
	for height in [540, 720, 1080, 1440, 2160, 4320]:
		for mode in [0, 1]:
			var profile: Dictionary = policy.profile(height, mode)
			var lines := 270.0 if mode == 0 else 540.0
			var expected_px: float = float(height) / 270.0 if mode == 0 else 1.0
			var expected_levels: float = 20.0 if mode == 0 else 40.0
			if not require(is_equal_approx(profile.scale, clampf(lines / height, 0.25, 1.0)),
					"Mode %d scales the 3D pass within engine limits at %d" % [mode, height]): return
			if not require(is_equal_approx(profile.pixel_size, expected_px),
					"Mode %d uses its Bayer cell size at %d" % [mode, height]): return
			if not require(profile.levels == expected_levels,
					"Mode %d grades the render grid once at %d" % [mode, height]): return
			if not require(profile.grade_enabled,
					"Mode %d keeps its grade at %d" % [mode, height]): return
			if not require(profile.fxaa == (mode != 0),
					"Mode %d sets FXAA only outside CLASSIC at %d" % [mode, height]): return
		var clean: Dictionary = policy.profile(height, 2)
		if not require(clean.pixel_size == 1.0
				and clean.scale == 1.0 and clean.fxaa and not clean.grade_enabled,
				"CLEAN renders natively without a grade at %d" % height): return
	for height in [0, 1, 320]:
		var tiny: Dictionary = policy.profile(height, 1)
		if not require(tiny.scale == 1.0,
				"A small window does not render above its native height: %d" % height): return
		if not require(tiny.pixel_size == 1.0,
				"A small window cannot divide by zero or add a second reduction: %d" % height): return
	if not require(not policy.profile(1080, 99).grade_enabled, "Invalid high modes clamp to CLEAN"): return
	if not require(policy.profile(1080, -1).grade_enabled, "Invalid low modes clamp to CLASSIC"): return
	print("Readability policy assertions: ", passed)
	quit(0)
