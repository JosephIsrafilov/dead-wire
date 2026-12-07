extends SubViewportContainer

## Full-resolution canvas and input, with a separate low-resolution 3D pass.
var source: SubViewport

## Input reaches the office through this container, so it stays awake while the
## tree is paused (Escape must still resume); the frame and the office stop.
func attach_source(frame: SubViewport) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	frame.process_mode = Node.PROCESS_MODE_PAUSABLE
	# A SubViewport built in code does not read the project's shadow atlas
	# setting; without this the lamp casts through a smaller atlas than the
	# window used to give it. The quality preset picks the size (plan 10.3).
	frame.positional_shadow_atlas_size = GameSettings.load_settings().shadow_atlas_size()
	# Nor does it listen: with its own world, every positional sound in the
	# office (sounder, clock, pen, steps) is heard only through this frame.
	frame.audio_listener_enable_3d = true
	ReadabilityPolicy.configure_viewport(frame)
	add_child(frame)
	source = frame

func configure(window_size: Vector2i, profile: Dictionary) -> void:
	var safe_window := Vector2i(maxi(window_size.x, 1), maxi(window_size.y, 1))
	source.size = safe_window
	source.size_2d_override = ReadabilityPolicy.UI_SIZE
	source.size_2d_override_stretch = true
	ReadabilityPolicy.apply_viewport_profile(source, profile)
	source.scaling_3d_scale = profile.scale
	size = Vector2(safe_window)
	scale = Vector2.ONE
	position = Vector2.ZERO
