class_name RoomAcoustics
extends Node
## One active profile owner. The shared Events reverb is kept independent.

const PROFILES := {
	&"OFFICE": Vector3(0.22, 0.75, 0.08),
	&"CHAPEL": Vector3(0.68, 0.44, 0.26),
	&"SALOON": Vector3(0.46, 0.56, 0.18),
	&"INTERIOR_SMALL": Vector3(0.28, 0.68, 0.11),
	&"EXTERIOR_OPEN": Vector3(0.35, 0.62, 0.06),
}

var _original: Dictionary[AudioEffectReverb, Vector3] = {}

func apply(profile: StringName) -> void:
	if not PROFILES.has(profile):
		restore()
		return
	var values: Vector3 = PROFILES[profile]
	for bus_name in [&"Ambience", &"Foley"]:
		var bus := AudioServer.get_bus_index(bus_name)
		if bus < 0:
			continue
		for slot in AudioServer.get_bus_effect_count(bus):
			var effect := AudioServer.get_bus_effect(bus, slot) as AudioEffectReverb
			if effect == null:
				continue
			if not _original.has(effect):
				_original[effect] = Vector3(effect.room_size, effect.damping, effect.wet)
			_apply_values(effect, values)

func restore() -> void:
	for effect in _original:
		_apply_values(effect, _original[effect])
	_original.clear()

func _exit_tree() -> void:
	restore()

static func _apply_values(effect: AudioEffectReverb, values: Vector3) -> void:
	effect.room_size = values.x
	effect.damping = values.y
	effect.wet = values.z
