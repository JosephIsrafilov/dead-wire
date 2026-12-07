extends RefCounted

const PHASE_SECONDS := 0.45
const CARD_SLIDE_SECONDS := 0.37
const BANK_EDGE := Color("b74050")
const PLAYER_EDGE := Color("65b77a")
const GOLD := Color("f9d785")
const BAIZE_EDGE := Color("9b713f")
const MONO := preload("res://assets/fonts/courierprime/CourierPrime-Regular.ttf")
const Copy := preload("res://scripts/gambling/faro_table_copy.gd")


## Bounds of the authored spring box, measured from the card exit in the table model.
static func project_box(camera: Camera3D, mouth: Vector3) -> Rect2:
	if not is_instance_valid(camera) or not camera.is_inside_tree():
		return Rect2()
	var bounds := AABB(mouth + Vector3(-0.083, -0.071, -0.018), Vector3(0.166, 0.087, 0.205))
	var rect := Rect2()
	for i in 8:
		var point := bounds.get_endpoint(i)
		if camera.is_position_behind(point):
			return Rect2()
		var projected := camera.unproject_position(point)
		rect = Rect2(projected, Vector2.ZERO) if i == 0 else rect.expand(projected)
	var size := camera.get_viewport().get_visible_rect().size
	return rect.grow(3.0).intersection(Rect2(Vector2.ZERO, Vector2(size.x, size.y * 0.465)))


static func frame(color: Color, edge: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(4)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_content_margin(side, 0)
	return box


static func add_spot_overlays(button: Button, meta: Dictionary) -> void:
	var outline := Panel.new()
	outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outline.hide()
	var edge := frame(Color.TRANSPARENT, GOLD, 3)
	outline.add_theme_stylebox_override("panel", edge)
	button.add_child(outline)
	meta["outline"] = outline
	meta["edge"] = edge
	meta["phase_badge"] = make_badge(button, false)
	meta["outcome_badge"] = make_badge(button, true)


static func make_badge(parent: Control, bottom: bool) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", MONO)
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color("fff1d3"))
	label.add_theme_stylebox_override("normal", frame(Color("302215"), Color.TRANSPARENT, 0))
	parent.add_child(label)
	var y := 1.0 if bottom else 0.0
	label.anchor_left = 0.0
	label.anchor_right = 1.0
	label.anchor_top = y
	label.anchor_bottom = y
	label.offset_left = 4
	label.offset_right = -4
	label.offset_top = -18 if bottom else 3
	label.offset_bottom = -3 if bottom else 18
	label.hide()
	return label


static func update_spot(meta: Dictionary, info: Dictionary, cue: bool) -> void:
	var phase: StringName = info.get("phase", &"")
	var outcome: StringName = info.get("outcome", &"")
	var phase_label := meta["phase_badge"] as Label
	var outcome_label := meta["outcome_badge"] as Label
	var outline := meta["outline"] as Panel
	var edge := meta["edge"] as StyleBoxFlat
	var edge_color := GOLD
	var phase_fill := Color("5f4528")
	if phase == &"bank":
		edge_color = BANK_EDGE
		phase_fill = Color("67202d")
	elif phase == &"player":
		edge_color = PLAYER_EDGE
		phase_fill = Color("1c513a")
	edge.border_color = edge_color
	outline.visible = phase != &"" or cue
	phase_label.text = Copy.phase_badge(phase)
	phase_label.visible = phase != &""
	phase_label.add_theme_color_override("font_color", GOLD if phase == &"player" else Color("fff1d3"))
	(phase_label.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = phase_fill
	outcome_label.text = Copy.outcome_badge(outcome, int(info.get("amount", 0)))
	outcome_label.visible = not outcome_label.text.is_empty()
	var fill := Color("4d361f")
	match outcome:
		&"win": fill = Color("234e36")
		&"copper": fill = Color("683a23")
		&"loss": fill = Color("68232c")
	(outcome_label.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = fill
	meta["pulse"] = cue


static func pulse_panel(button: Button) -> Panel:
	var outline := Panel.new()
	outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outline.add_theme_stylebox_override("panel", frame(Color.TRANSPARENT, GOLD, 2))
	button.add_child(outline)
	outline.hide()
	return outline


static func pulse(outline: Panel, gold: Color, enabled: bool) -> void:
	outline.visible = enabled
	if enabled:
		(outline.get_theme_stylebox("panel") as StyleBoxFlat).border_color = gold


static func spot_feedback(snap: Dictionary, phase: int, rank: int) -> Dictionary:
	var info := {}
	var example := int(snap.get("tutorial_example_rank", 0)) == rank
	if example:
		info = {"outcome": &"riding" if phase == 2 else &"demo", "amount": 5}
	elif rank in snap.get("riding_ranks", []) and (phase == 2 or not snap.get("show_spot_feedback", false)):
		info = {"outcome": &"riding", "amount": snap["bets"][rank]["amount"]}
	if phase == 0 or not snap.get("show_spot_feedback", false):
		return info
	var result: Dictionary = snap.get("turn_result", {})
	var bank := int(result.get("losing_card", {}).get("rank", 0)) == rank
	var player := int(result.get("winning_card", {}).get("rank", 0)) == rank
	if phase == 2 and player:
		info["phase"] = &"split" if bank else &"player"
	elif bank:
		info["phase"] = &"bank"
	if phase == 2:
		for bet: Dictionary in result.get("bet_outcomes", []):
			if bet["rank"] == rank and bet["status"] != &"push":
				info["outcome"] = &"copper" if bet["status"] == &"win" and bet["copper"] else bet["status"]
				info["amount"] = bet["amount"]
	return info
