@tool
extends EditorScenePostImport
## Bind the baked COLOR_0 on every opaque kit surface, including a mesh's slot zero.

func _post_import(scene: Node) -> Object:
	for instance: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in instance.mesh.get_surface_count():
			var material := instance.mesh.surface_get_material(i) as StandardMaterial3D
			if material == null or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			if (instance.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR) == 0:
				push_error("Kit surface is missing baked vertex AO: %s/%d" % [instance.name, i])
				continue
			material.vertex_color_use_as_albedo = true
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return scene
