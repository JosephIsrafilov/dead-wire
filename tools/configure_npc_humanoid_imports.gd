extends SceneTree
## Configure Godot 4.7 SkeletonProfileHumanoid retargeting in .glb.import for auto-rigged UAL NPCs.
## Preserves existing UIDs and import metadata while setting _subresources on Skeleton3D.

const BONE_MAP_PATH := "res://data/npc/ual_rigify_bone_map.tres"
const STEMS := ["barnaby_flint", "old_amos", "sheriff_boone", "ruby_delacroix"]
const FOUNDATION := ["father_matteo", "jed_mercer", "hank_miller", "arthur_sterling"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bone_map := load(BONE_MAP_PATH) as BoneMap
	if bone_map == null:
		printerr("Failed to load BoneMap: " + BONE_MAP_PATH)
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var stems := FOUNDATION if "--foundation" in args else STEMS
	if "--sterling-only" in args:
		stems = ["arthur_sterling"]
	for stem in stems:
		var glb_path := "res://assets/models/npc/%s.glb" % stem
		var import_path := glb_path + ".import"
		var gltf := GLTFDocument.new()
		var state := GLTFState.new()
		var err := gltf.append_from_file(glb_path, state)
		if err != OK:
			printerr("Failed to parse GLB: %s (%s)" % [glb_path, error_string(err)])
			quit(1)
			return
		var scene := gltf.generate_scene(state)
		var skels := scene.find_children("*", "Skeleton3D", true, false)
		if skels.size() != 1:
			printerr("Expected 1 Skeleton3D in %s, got %d" % [glb_path, skels.size()])
			scene.free()
			quit(1)
			return
		var node_key := "PATH:" + str(scene.get_path_to(skels[0]))
		scene.free()

		var cfg := ConfigFile.new()
		if FileAccess.file_exists(import_path):
			cfg.load(import_path)
		cfg.set_value("params", "animation/import", false)
		cfg.set_value("params", "_subresources", {
			"nodes": {
				node_key: {
					"retarget/bone_map": bone_map,
					"retarget/bone_renamer/rename_bones": true,
					"retarget/bone_renamer/unique_node/make_unique": false,
					"retarget/rest_fixer/retarget_method": 1,
					"retarget/rest_fixer/fix_silhouette/enable": false,
					"retarget/rest_fixer/normalize_position_tracks": true,
				}
			}
		})
		err = cfg.save(import_path)
		if err != OK:
			printerr("Failed to save %s: %s" % [import_path, error_string(err)])
			quit(1)
			return
		print("Configured Humanoid retarget on %s (%s)" % [stem, node_key])
	quit()
