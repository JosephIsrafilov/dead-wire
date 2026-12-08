extends RefCounted

const GREEN := preload("res://materials/style_tests/textures/psx/form_19_green.png")
const YELLOW := preload("res://materials/style_tests/textures/psx/form_31_yellow.png")

static func texture_for(kind: StringName) -> Texture2D:
	return YELLOW if kind == &"form_31" else GREEN

static func apply_to_face(face: MeshInstance3D, kind: StringName) -> void:
	if face == null:
		return
	var stock := face.material_override as StandardMaterial3D
	if stock == null:
		stock = face.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		face.material_override = stock
	stock.albedo_texture = texture_for(kind)
