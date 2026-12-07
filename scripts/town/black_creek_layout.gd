class_name BlackCreekLayout
extends RefCounted

## World-space lot and route datums. Building fittings stay in model-local space.
const AVENUE_Z := 21.5
const AVENUE_HALF_WIDTH := 5.25
const NORTH_WALK_Z := 14.8
const SOUTH_WALK_Z := 28.2
const DEPOT_LANE := Vector2(-5.5, 4.0)
const CROSSING_X := -1.5
const CREEK_X := 33.5
const CREEK_HALF_WIDTH := 4.25
const BRIDGE := Vector3(CREEK_X, 0, AVENUE_Z)
const WEST_GATE := -46.0
const EAST_GATE := 57.5
const NIGHT_WEST_GATE := -25.25
const NIGHT_EAST_GATE := 23.25
const NIGHT_ARRIVAL := Vector3(-10.5, 0.05, 22.0)

const SMITHY := Vector3(-24.5, 0, 10.2)
const CHRONICLE := Vector3(-11.5, 0, 9.25)
const ASSAY := Vector3(10.75, 0, 9.0)
const MARSHAL := Vector3(21.25, 0, 7.45)
const MERCANTILE := Vector3(-15.5, 0, 36.0)
const SALOON := Vector3(CROSSING_X, 0, 37.25)
const CLINIC := Vector3(44.5, 0, 12.75)
const CLINIC_YAW := PI
const BOARDING := Vector3(46, 0, 30.5)
const CHAPEL_ORIGIN := Vector3(-34, 2.4, 40.0)
const CHAPEL_BELL := Vector3(0, 8.10, -3.10)
const CHAPEL_PATH_START_Z := AVENUE_Z + 1.5
const CHAPEL_PATH_END_Z := CHAPEL_ORIGIN.z - 8.0

const WELL := Vector3(5.25, 0, 17.6)
const WAGON := Vector3(12.5, 0, 24.5)
const TROUGH := Vector3(22.75, 0, 26.75)
const STREET_LAMPS := [Vector3(6, 0, SOUTH_WALK_Z - 1.35), Vector3(4.35, 0, 3.66)]
const GUIDEPOST := Vector3(3.15, 0, 27)
const NEWS_STAND := Vector3(CHRONICLE.x + 1.9, 0.3, NORTH_WALK_Z)
const BOARDING_PORCH := BOARDING + Vector3(-1.46, 0.48, -5.2)
const POLE_Z := NORTH_WALK_Z + 1.55
const POLE_X := [-43.0, -34.0, -18.0, -5.9, 19.2, 28.0]
const DEPOT_FEED_X := -5.9
const OUTFALL := Vector3(CREEK_X - 2.76, -0.07, 6.43)
const HITCH_CENTERS := [
	Vector3(-20, 0, SOUTH_WALK_Z - 1.9), Vector3(-6, 0, SOUTH_WALK_Z - 1.9),
	Vector3(4, 0, SOUTH_WALK_Z - 1.9), Vector3(27, 0, SOUTH_WALK_Z - 1.9),
	Vector3(-21.6, 0, POLE_Z), Vector3(17, 0, POLE_Z),
]

const PORCHES := {
	&"saloon_porch": [SALOON + Vector3(0, 0.31, -9.3), Vector3(CROSSING_X, 1.75, AVENUE_Z)],
	&"chapel_porch": [CHAPEL_ORIGIN + Vector3(0, 0, -5.6), Vector3(CHAPEL_ORIGIN.x, 1.8, AVENUE_Z)],
	&"marshal_porch": [MARSHAL + Vector3(0.15, 0.31, 5.85), Vector3(MARSHAL.x, 1.8, AVENUE_Z)],
	&"mercantile_porch": [MERCANTILE + Vector3(0, 0.31, -7.15), Vector3(MERCANTILE.x, 1.65, AVENUE_Z)],
	&"assay_porch": [ASSAY + Vector3(0, 0.31, 5.85), Vector3(ASSAY.x, 1.65, AVENUE_Z)],
	&"chronicle_porch": [CHRONICLE + Vector3(0, 0.31, 5.55), Vector3(CHRONICLE.x, 1.65, AVENUE_Z)],
	&"clinic_porch": [CLINIC + Vector3(0, 0.31, 5.75), Vector3(CLINIC.x, 1.65, AVENUE_Z)],
}

static func build_world_bounds(parent: Node3D) -> void:
	var bounds := Node3D.new()
	bounds.name = "WorldBounds"
	parent.add_child(bounds)
	var specs := [
		["North", Vector3(0.0, 2.0, -29.5), Vector3(130.0, 4.0, 1.0)],
		["South", Vector3(0.0, 4.0, 53.0), Vector3(130.0, 8.0, 1.0)],
		["West", Vector3(WEST_GATE - 0.65, 4.0, 11.0), Vector3(1.0, 8.0, 86.0)],
		["East", Vector3(EAST_GATE + 0.65, 4.0, 11.0), Vector3(1.0, 8.0, 86.0)],
	]
	for spec in specs:
		var body := StaticBody3D.new()
		body.name = String(spec[0])
		body.position = spec[1]
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec[2]
		cs.shape = box
		body.add_child(cs)
		bounds.add_child(body)


