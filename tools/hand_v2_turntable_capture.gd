extends SceneTree

## Art review of the writing hand and the copy sheet, isolated from the room.
##
##   godot --path . --script tools/hand_v2_turntable_capture.gd
##
## Windowed only. Neutral light, fixed cameras around the transcript sheet in
## its own local frame (+X across the sheet, +Z toward the operator, +Y up off
## the paper). The first three camera angles match the baseline exactly.

const OUT_DIR := "res://.dream-loop/phase2_operator_hand/after/turntable"

## name -> [eye (sheet-local), look-at (sheet-local)]
const VIEWS := {
	"t1_operator_eye": [Vector3(0.02, 0.36, 0.42), Vector3(0.0, 0.03, 0.02)],
	"t2_top_down": [Vector3(0.0, 0.5, 0.05), Vector3(0.0, 0.0, 0.0)],
	"t3_right_side": [Vector3(0.38, 0.12, 0.05), Vector3(0.0, 0.04, 0.02)],
	"t4_hand_macro_ink_cuff": [Vector3(0.22, 0.135, -0.02), Vector3(0.067, 0.039, 0.086)],
	"t5_pen_grip_macro": [Vector3(-0.117, 0.105, -0.079), Vector3(0.021, 0.036, 0.042)],
}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	root.grab_focus()
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.08, 0.08, 0.09)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.52)
	env.environment.ambient_light_energy = 0.6
	stage.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.9, 0.6, 0.0)
	key.light_energy = 1.4
	key.shadow_enabled = true
	stage.add_child(key)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.3, 0.5, -0.2)
	lamp.light_color = Color(1, 0.81, 0.61)
	lamp.light_energy = 1.2
	lamp.omni_range = 2.0
	stage.add_child(lamp)

	var paper: TranscriptPaper = load("res://scenes/telegraph/transcript_paper.tscn").instantiate()
	stage.add_child(paper)
	await process_frame
	var rig := paper.get_node("WriterRig") as WriterRig
	var hand := OperatorHandDirector.new()
	stage.add_child(hand)
	hand.build_visual(rig)
	hand.model.global_transform = paper.global_transform
	hand.model.global_position -= hand.pen_nib.to_global(Vector3(0, -0.011, 0)) - paper.global_position
	var cam := Camera3D.new()
	cam.fov = 50.0
	stage.add_child(cam)
	cam.current = true
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var failures := 0
	for name in VIEWS:
		var view: Array = VIEWS[name]
		cam.global_position = paper.to_global(view[0])
		cam.look_at(paper.to_global(view[1]), Vector3.UP)
		for _i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var ok := root.has_focus() and image.get_size() == Vector2i(1920, 1080) \
			and image.save_png(OUT_DIR.path_join(name + ".png")) == OK
		failures += int(not ok)
		print("%s: %s (%s)" % ["SHOT" if ok else "FAIL", name, image.get_size()])
	quit(int(failures > 0))
