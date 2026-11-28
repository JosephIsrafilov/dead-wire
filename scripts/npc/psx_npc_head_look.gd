extends SkeletonModifier3D
## Runs after AnimationMixer evaluation; bone pose edits never race the idle clip.

var update_look: Callable

func _process_modification() -> void:
	if update_look.is_valid():
		update_look.call(get_process_delta_time())
