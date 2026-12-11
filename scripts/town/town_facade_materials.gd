extends RefCounted
## Instance-local finishes for the multi-surface boarding-house mesh (which has no UVs).

const PLANK := preload("res://assets/textures/town_v2/plank_albedo.png")
const NORMAL := preload("res://assets/textures/town_v2/plank_normal.png")
const ROUGHNESS := preload("res://assets/textures/town_v2/plank_roughness.png")
const STONE := preload("res://assets/textures/town_v2/stone_albedo.png")
const STONE_NORMAL := preload("res://assets/textures/town_v2/stone_normal.png")
const STONE_ROUGHNESS := preload("res://assets/textures/town_v2/stone_roughness.png")
const WOOD := ["Sage", "SageLight", "SageShade", "OldWhite", "DarkGreen", "Fir", "FirD", "FirL", "Apron", "Batten"]


static func finish_hargrove(house: Node3D) -> void:
	var materials := {}
	var meshes := house.find_children("*", "MeshInstance3D", true, false)
	if house is MeshInstance3D:
		meshes.push_front(house)
	for part: MeshInstance3D in meshes:
		if part.mesh == null or part.is_in_group(&"town_oil_flame") or part.name == &"PorchRockingChair":
			continue
		if house != part and "PorchRockingChair" in String(house.get_path_to(part)):
			continue
		for surface in part.mesh.get_surface_count():
			var source := part.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			if source.resource_name in WOOD or source.resource_name == "DarkGlass":
				if not materials.has(source):
					materials[source] = _finish(source)
				part.set_surface_override_material(surface, materials[source])
			elif source.albedo_texture != null:
				if not materials.has(source):
					materials[source] = _finish_psx_atlas(source, part.mesh, surface)
				part.set_surface_override_material(surface, materials[source])


static func _finish_psx_atlas(source: StandardMaterial3D, mesh: Mesh, surface: int) -> Material:
	var mat := source.duplicate() as StandardMaterial3D
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.emission_enabled = false
	mat.metallic = 0.0
	mat.roughness = 0.90
	mat.metallic_specular = 0.20
	if source.resource_name == "CanopySign":
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.vertex_color_use_as_albedo = false
	else:
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		if (mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR) != 0:
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
	return mat


static func _finish(source: StandardMaterial3D) -> StandardMaterial3D:
	var material := source.duplicate() as StandardMaterial3D
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if source.resource_name == "DarkGlass":
		material.albedo_color = Color("222b29")
		material.roughness = 0.18
		material.metallic_specular = 0.58
		return material
	var base := source.albedo_color
	var neutral := Color(base.get_luminance(), base.get_luminance(), base.get_luminance())
	material.albedo_color = base.lerp(neutral, 0.26) * Color(0.93, 0.89, 0.84)
	material.albedo_texture = PLANK
	material.normal_enabled = true
	material.normal_texture = NORMAL
	material.normal_scale = 0.48
	material.roughness_texture = ROUGHNESS
	material.roughness = 0.94
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(0.68, 0.68, 0.68)
	return material


static func finish_hillside(model: Node3D) -> void:
	var finishes := {}
	var parts := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		parts.push_front(model)
	for part: MeshInstance3D in parts:
		for i in part.mesh.get_surface_count():
			var source := part.get_active_material(i) as StandardMaterial3D
			if source == null:
				continue
			var label := source.resource_name
			var wood_surface := label in WOOD or label in ["Cabin", "CabinDark", "white"] or label.begins_with("wood")
			var stone_surface := label.to_lower().begins_with("stone") or label in ["Plinth", "mortar"]
			var glass_surface := label in ["DarkGlass", "dark_glass"]
			if not (wood_surface or stone_surface or glass_surface):
				continue
			if not finishes.has(source):
				if stone_surface:
					finishes[source] = _stone(source)
				elif glass_surface:
					var glass := source.duplicate() as StandardMaterial3D
					glass.albedo_color = Color("29312d")
					glass.roughness = 0.18
					glass.metallic_specular = 0.58
					finishes[source] = glass
				else:
					finishes[source] = _finish(source)
			part.set_surface_override_material(i, finishes[source])


static func churchyard_bank() -> StandardMaterial3D:
	var dirt := StandardMaterial3D.new()
	dirt.albedo_color = Color("90806a")
	return _stone(dirt)


static func _stone(source: StandardMaterial3D) -> StandardMaterial3D:
	var material := source.duplicate() as StandardMaterial3D
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	material.albedo_texture = STONE
	material.normal_texture = STONE_NORMAL
	material.normal_enabled = true
	material.normal_scale = 0.62
	material.roughness_texture = STONE_ROUGHNESS
	material.roughness = 0.99
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.91
	return material
