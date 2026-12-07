class_name DispatchWatchData
extends Resource

@export var scenarios: Array[TelegraphScenarioData]
@export var wait_seconds: PackedFloat32Array
@export var party_line_by_slot: Dictionary
@export var party_time_by_slot: Dictionary

func apply(director: ShiftDirector) -> void:
	director.wait_seconds_before_call = wait_seconds
	director.party_line_by_slot = party_line_by_slot.duplicate()
	director.foreign_traffic_after_by_slot = party_time_by_slot.duplicate()
	director.foreign_traffic_text = ""
	director.route_deadline_seconds = 28.0
	director.route_nag_interval_seconds = 14.0
