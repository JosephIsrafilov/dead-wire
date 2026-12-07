class_name TitleMood
extends Control

## Live 3D station diorama behind the FORM 19 menu.
## Renders TitleBackdrop3D inside an isolated SubViewport through our 5-bit
## Bayer PSX grade shader, keeping menu typography razor-sharp above it.

signal sounder_pulse()

const BACKDROP_SCENE := preload("res://scenes/ui/title_backdrop_3d.tscn")
const PSX_GRADE_SHADER := preload("res://materials/shaders/psx_grade.gdshader")
const FALLBACK_TEXTURE := preload("res://assets/textures/title/title_window.png")

var _container: SubViewportContainer = null
var _viewport: SubViewport = null
var _backdrop: TitleBackdrop3D = null
var _grade_rect: ColorRect = null
var _fade_overlay: ColorRect = null
var _presentation_mode := ReadabilityPolicy.Mode.READABLE

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_live_diorama()
	_build_dark_veil()
	_build_fade_overlay()
	get_window().size_changed.connect(_resize_diorama)
	apply_presentation_mode(GameSettings.load_settings().presentation_mode)

func _build_live_diorama() -> void:
	_container = SubViewportContainer.new()
	_container.name = "DioramaFrame"
	_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_container)

	_viewport = SubViewport.new()
	_viewport.name = "DioramaViewport"
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	ReadabilityPolicy.configure_viewport(_viewport)
	_container.add_child(_viewport)

	_backdrop = BACKDROP_SCENE.instantiate() as TitleBackdrop3D
	if _backdrop != null:
		_viewport.add_child(_backdrop)
		_backdrop.sounder_pulse.connect(func() -> void: sounder_pulse.emit())

	var grade_layer := CanvasLayer.new()
	grade_layer.name = "PSXDither"
	grade_layer.layer = 1
	_viewport.add_child(grade_layer)
	_grade_rect = ColorRect.new()
	_grade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = PSX_GRADE_SHADER
	mat.set_shader_parameter("color_saturation", 0.88)
	mat.set_shader_parameter("shadow_tint", Vector3(0.004, 0.007, 0.016))
	mat.set_shader_parameter("highlight_tint", Vector3(1.03, 0.99, 0.93))
	mat.set_shader_parameter("shadow_crush_factor", 0.94)
	_grade_rect.material = mat
	grade_layer.add_child(_grade_rect)

func apply_presentation_mode(mode: int) -> void:
	_presentation_mode = mode as ReadabilityPolicy.Mode
	_resize_diorama()

func _resize_diorama() -> void:
	# The title's outer canvas uses the project's canvas_items stretch. Only
	# the diorama output needs a native-size texture; menu input stays logical.
	_viewport.size = get_window().size.max(Vector2i.ONE)
	var profile := ReadabilityPolicy.profile(_viewport.size.y, _presentation_mode)
	ReadabilityPolicy.apply_viewport_profile(_viewport, profile)
	_viewport.scaling_3d_scale = profile.scale
	_grade_rect.visible = profile.grade_enabled
	ReadabilityPolicy.apply_grade_to_material(_grade_rect.material as ShaderMaterial, profile)
	_resize_diorama_container.call_deferred()

func _resize_diorama_container() -> void:
	_container.size = Vector2(_viewport.size)
	_container.scale = size / Vector2(_viewport.size)

func _build_dark_veil() -> void:
	var shade := TextureRect.new()
	shade.name = "MenuVeil"
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.01, 0.01, 0.014, 0.0))
	gradient.set_color(1, Color(0.01, 0.01, 0.014, 0.88))
	gradient.add_point(0.46, Color(0.01, 0.01, 0.014, 0.20))
	gradient.add_point(0.62, Color(0.01, 0.01, 0.014, 0.68))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

func _build_fade_overlay() -> void:
	_fade_overlay = ColorRect.new()
	_fade_overlay.name = "EnterFade"
	_fade_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_overlay)

func _input(event: InputEvent) -> void:
	if _backdrop == null or not (event is InputEventMouseMotion):
		return
	var rect := get_viewport_rect().size
	if rect.x <= 1.0 or rect.y <= 1.0:
		return
	var pos := (event as InputEventMouseMotion).position
	var norm := Vector2(
		(pos.x / rect.x) * 2.0 - 1.0,
		(pos.y / rect.y) * 2.0 - 1.0
	)
	_backdrop.set_mouse_normalized(norm)

func get_backdrop() -> Texture2D:
	if _viewport != null:
		return _viewport.get_texture()
	return FALLBACK_TEXTURE

func get_backdrop_3d() -> TitleBackdrop3D:
	return _backdrop

func set_options_open(open: bool) -> void:
	if _backdrop != null:
		_backdrop.set_options_open(open)

func advance_mood(delta: float) -> void:
	if _backdrop != null:
		_backdrop.advance_visual(delta)

func play_enter_transition(duration: float = 0.36) -> void:
	if _backdrop != null:
		_backdrop.play_enter_transition()
	if _fade_overlay != null and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(_fade_overlay, "color:a", 1.0, duration).set_trans(Tween.TRANS_SINE)
