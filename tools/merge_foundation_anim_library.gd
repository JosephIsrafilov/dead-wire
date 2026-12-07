extends SceneTree
## Append only the new clips. Existing Animation subresources are not edited.

const LIBRARY := "res://assets/animations/town_npc_library.res"
const BACKUP := "res://.dream-loop/goal_world_foundation/town_npc_library-before.res"
const PRE_P1B := "res://.dream-loop/goal_overhaul/sterling-library-before.res"
const STERLING := "res://.dream-loop/goal_overhaul/sterling_rework_work/sterling_clips.res"
const MATTEO := "res://.dream-loop/goal_overhaul/phase6_work/matteo-clips.res"
const ADDITIONS := "res://.dream-loop/goal_world_foundation/town_npc_additions.res"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if "--matteo-rework" in OS.get_cmdline_user_args():
		_replace_clips(MATTEO, [&"matteo_idle", &"matteo_talk", &"matteo_prime_count"])
		return
	if "--sterling-rework" in OS.get_cmdline_user_args():
		_replace_clips(STERLING, [&"sterling_idle", &"sterling_talk", &"sterling_austere_tilt"])
		return
	var original := load(BACKUP) as AnimationLibrary
	var sterling_only := "--sterling-only" in OS.get_cmdline_user_args()
	var installed := load(PRE_P1B) as AnimationLibrary if sterling_only else null
	if sterling_only and installed == null:
		printerr("Missing the pre-P1B library; refusing to replace the other actors' clips.")
		quit(1)
		return
	var fresh := load(ADDITIONS) as AnimationLibrary
	if original == null or fresh == null or fresh.get_animation_list().size() != 12:
		quit(1)
		return
	for name in fresh.get_animation_list():
		if original.has_animation(name) or (sterling_only and not installed.has_animation(name)):
			printerr("Unexpected foundation clip: ", name)
			quit(1)
			return
		if not sterling_only or String(name).begins_with("sterling_"):
			original.add_animation(name, fresh.get_animation(name))
		else:
			original.add_animation(name, installed.get_animation(name))
	var error := ResourceSaver.save(original, LIBRARY)
	print("Appended 12 animations to the existing library; save result: ", error_string(error))
	quit(int(error != OK))

func _replace_clips(source: String, clips: Array[StringName]) -> void:
	var installed := load(LIBRARY) as AnimationLibrary
	var fresh := load(source) as AnimationLibrary
	if installed == null or fresh == null or fresh.get_animation_list().size() != clips.size():
		quit(1)
		return
	for clip in clips:
		if not installed.has_animation(clip) or not fresh.has_animation(clip):
			quit(1)
			return
	for clip in clips:
		installed.remove_animation(clip)
		installed.add_animation(clip, fresh.get_animation(clip))
	var error := ResourceSaver.save(installed, LIBRARY)
	print("Replaced only ", clips, ": ", error_string(error))
	quit(int(error != OK))
