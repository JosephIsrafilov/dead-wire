class_name AirParticleVisual
extends RefCounted

static func radial(tint: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([tint, Color(tint, 0.0)])
	var texture := GradientTexture2D.new()
	texture.width = 16
	texture.height = 16
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture

static func material_for(texture: Texture2D) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return material

static func particles(at: Vector3, box: Vector3, count: int, size: float, tint: Color,
		velocity: Vector2, spread: float) -> GPUParticles3D:
	var material := material_for(radial(tint))
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = material
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = box * 0.5
	drift.gravity = Vector3.ZERO
	drift.direction = Vector3.UP
	drift.spread = spread
	drift.initial_velocity_min = velocity.x
	drift.initial_velocity_max = velocity.y
	drift.scale_min = 0.65
	drift.scale_max = 1.0
	var envelope := Gradient.new()
	envelope.offsets = PackedFloat32Array([0.0, 0.22, 0.75, 1.0])
	envelope.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = envelope
	drift.color_ramp = ramp
	material.vertex_color_use_as_albedo = true
	var cloud := GPUParticles3D.new()
	cloud.position = at
	cloud.amount = count
	cloud.lifetime = 6.0
	cloud.preprocess = 6.0
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.process_material = drift
	cloud.draw_pass_1 = quad
	return cloud
