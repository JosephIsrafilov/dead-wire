# scripts/presentation/readability_policy.gd
class_name ReadabilityPolicy
extends RefCounted

## Only the 3D pass is reduced. The canvas keeps its logical UI size and
## rasterizes at the native output size.
enum Mode { CLASSIC, READABLE, CLEAN }

const UI_SIZE := Vector2i(1280, 720)

static func profile(display_height: int, mode: int) -> Dictionary:
	var height := float(maxi(display_height, 1))
	var selected := clampi(mode, Mode.CLASSIC, Mode.CLEAN)
	var classic := selected == Mode.CLASSIC
	var clean := selected == Mode.CLEAN
	var lines := 270.0 if classic else 540.0
	var world_scale := 1.0 if clean else clampf(lines / height, 0.25, 1.0)
	var scaling_mode: int = Viewport.SCALING_3D_MODE_NEAREST if classic else Viewport.SCALING_3D_MODE_BILINEAR
	return {
		"scale": world_scale,
		"scaling_mode": scaling_mode,
		"fxaa": not classic,
		"pixel_size": maxf(1.0, height / lines) if classic else 1.0,
		"levels": 20.0 if classic else 40.0,
		"vignette": 0.24 if classic else 0.12,
		"dither_strength": 0.68 if classic else 0.20,
		"grain": 0.011 if classic else 0.0045,
		"grade_enabled": not clean,
	}

static func configure_viewport(viewport: Viewport) -> void:
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	viewport.use_taa = false
	viewport.use_debanding = false
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR

static func apply_viewport_profile(viewport: Viewport, grade: Dictionary) -> void:
	if viewport == null:
		return
	var scale_mode := int(grade.get("scaling_mode", Viewport.SCALING_3D_MODE_BILINEAR))
	viewport.scaling_3d_mode = scale_mode as Viewport.Scaling3DMode
	var aa_on := bool(grade.get("fxaa", true))
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa_on else Viewport.SCREEN_SPACE_AA_DISABLED

static func apply_grade_to_material(material: ShaderMaterial, grade: Dictionary) -> void:
	material.set_shader_parameter("pixel_size", float(grade.pixel_size))
	material.set_shader_parameter("levels", grade.levels)
	for parameter in ["vignette", "grain", "dither_strength"]:
		material.set_shader_parameter(parameter, grade[parameter])
