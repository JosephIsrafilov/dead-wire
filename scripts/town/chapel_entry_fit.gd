extends RefCounted

## The original mesh has its panel floating 1.30 m above the terrace. Move only
## the central casings, leaf and lock on this instance; keep the protected GLB intact.
static func lower_to_porch(chapel: Node3D) -> void:
	const AUTHORED_SILL := 1.30
	const PORCH_SILL := 0.031
	const VERTICAL_SCALE := 0.95
	var fit := Transform3D(Basis.from_scale(Vector3(1, VERTICAL_SCALE, 1)),
		Vector3(0, PORCH_SILL - VERTICAL_SCALE * AUTHORED_SILL, 0))
	for mesh: MeshInstance3D in chapel.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if not label.begins_with("Recessed lancet panel") and not label.begins_with("Milled lancet casing") \
				and not label.begins_with("Raised door stile") and not label.begins_with("Door lock plate"):
			continue
		var local_pose := chapel.global_transform.affine_inverse() * mesh.global_transform
		var bounds: AABB = local_pose * mesh.get_aabb()
		if absf(bounds.get_center().x) < 0.78 and bounds.get_center().z < -4.85:
			mesh.global_transform = chapel.global_transform * fit * local_pose
