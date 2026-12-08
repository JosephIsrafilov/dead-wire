class_name DocumentViewer
extends CanvasLayer

signal document_opened(doc_id: String)
signal document_closed(doc_id: String)

@export var default_footer: String = "[E / Esc] Put Down Document"
## Plan 6.4: a document is lifted from the desk toward the eye, and put down
## the same way: it rises into view and sinks out of it, never pops.
## Bounded (tests/interaction/bounded_responsiveness_test.gd): a lift is quick.
@export var open_duration: float = 0.16
@export var put_down_duration: float = 0.22
## How far below its reading place the sheet starts and ends (pixels), and
## the small tilt of a hand-held page.
@export var lift_rise: float = 150.0
@export var lift_tilt_degrees: float = 2.5
var _motion_tween: Tween = null
var _putting_down: bool = false

var _current_doc_id: String = ""
var _is_open: bool = false
var _just_opened_frame: int = -1
## The footer the document was opened with; a live status line may temporarily
## replace it, and closing the situation restores it without reopening.
var _opened_footer: String = ""
## The live status currently replacing the footer ("" = none). Kept so layout
## refreshes (text scale, resize) re-present it instead of the opened footer.
var _live_footer: String = ""

var panel_container: PanelContainer = null
var title_label: Label = null
var body_label: RichTextLabel = null
var footer_label: Label = null
var _tape_cadence: Label
var _tape_cadence_snapshot := ""
static var _localized_timing_font: FontFile
var text_scale: float = 1.2
var _copy_pan_y: float = 32.0
var _copy_reading_footer: Label = null
var _copy_incomplete := false
var _companion := DeskCompanionCard.new()

## Bundled faces only — never the host's fallback. Printed forms are letterpress;
## the transcript is Elias's own hand, which is the whole point of reading it.
const PAPER_FONT = preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const HAND_FONT = preload("res://assets/fonts/elias_working/elias_working.fnt")
const HAND_DOC_ID := "transcript_paper"
const HAND_FONT_SIZE := 18.0
const HAND_PIXEL_SIZE := 0.00148
const CADENCE := preload("res://scripts/telegraph/ui/tape_cadence_ruler.gd")
const MORSE_FONT = preload("res://assets/fonts/courierprime/CourierPrime-Regular.ttf")
## Tape body = measured widest line + inner padding; card chrome = side margins.
const TAPE_LINE_PADDING := 12.0
const CARD_CHROME_WIDTH := 80.0
const CARD_MIN_WIDTH := 620.0
const BODY_MIN_WIDTH := 560.0
const CARD_MIN_HEIGHT := 420.0
const BODY_MIN_HEIGHT := 260.0
const CARD_GUTTER := 24.0

func _ready() -> void:
	visible = false
	_is_open = false
	_find_nodes()
	_companion.attach(self)
	_style_paper_chrome()
	text_scale = GameSettings.load_settings().text_scale

# The office is reparented into OfficeFrame, which now owns the reader's size.
func _enter_tree() -> void:
	get_viewport().size_changed.connect(_on_viewport_resized)

func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_on_viewport_resized)

func _find_nodes() -> void:
	if panel_container == null:
		panel_container = get_node_or_null("CenterContainer/PanelContainer") as PanelContainer
	if title_label == null:
		title_label = get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TitleLabel") as Label
	if body_label == null:
		var body_path := "CenterContainer/PanelContainer/MarginContainer/VBoxContainer/BodyScroll/BodyLabel"
		body_label = get_node_or_null(body_path) as RichTextLabel
	if footer_label == null:
		var footer_path := "CenterContainer/PanelContainer/MarginContainer/VBoxContainer/FooterLabel"
		footer_label = get_node_or_null(footer_path) as Label
	if panel_container != null:
		panel_container.texture_filter = Control.TEXTURE_FILTER_NEAREST
	var copy_sheet := get_node_or_null("TranscriptSheet") as TextureRect
	if copy_sheet != null:
		copy_sheet.texture_filter = Control.TEXTURE_FILTER_NEAREST

func is_open() -> bool:
	return _is_open

func get_current_doc_id() -> String:
	return _current_doc_id

func open_document(doc_id: String, title: String, body: String, footer: String = "") -> void:
	_find_nodes()
	_current_doc_id = doc_id
	_is_open = true
	_just_opened_frame = Engine.get_process_frames()
	_opened_footer = footer if not footer.is_empty() else GameLocale.pick(
		"[E / Esc / ПКМ] Отложить", default_footer
	)
	_live_footer = ""

	if title_label != null:
		title_label.text = title
	if body_label != null:
		var font: Font = PAPER_FONT
		var font_size := 17
		if doc_id == "tape_register" or (doc_id in ["morse_reference", "timetable_card"] and not GameLocale.is_ru()):
			font = tape_timing_font() if doc_id == "tape_register" else MORSE_FONT
			font_size = 16
		elif doc_id in [HAND_DOC_ID, "previous_transcript"]:
			font = HAND_FONT
			font_size = 24
		body_label.add_theme_font_override("normal_font", font)
		body_label.add_theme_font_size_override("normal_font_size", int(round(font_size * text_scale)))
		body_label.autowrap_mode = TextServer.AUTOWRAP_OFF if doc_id == "tape_register" else TextServer.AUTOWRAP_WORD_SMART
		body_label.fit_content = false
		body_label.text = body
		_fit_body_width()
		body_label.scroll_to_line(0)
		if doc_id == "tape_register":
			show_latest_tape.call_deferred()
	if footer_label != null:
		footer_label.text = _opened_footer

	_companion.hide_all()
	_snapshot_tape_cadence(doc_id)
	_layout_tape_cadence()
	_fit_body_height()
	_style_paper_chrome(doc_id == "tape_register")
	_present_copy(doc_id, body)
	if doc_id == TapeRegisterController.TAPE_DOC_ID:
		_companion.setup_tape_view()
		_fit_body_height()
		_layout_tape_companion()
	_apply_lamp_light_to_paper()
	visible = true
	_animate_in()
	document_opened.emit(_current_doc_id)

func apply_wick_dimming(wick_level: float) -> void:
	var factor := clampf(lerpf(0.68, 1.0, clampf(wick_level, 0.0, 1.0)), 0.68, 1.0)
	var tint := Color(factor, factor * 0.97 + 0.03, factor * 0.92 + 0.08, 1.0)
	if panel_container != null:
		panel_container.self_modulate = tint
	var copy := get_node_or_null("TranscriptSheet") as Control
	if copy != null:
		copy.self_modulate = tint
	_companion.apply_tint(tint)

func _apply_lamp_light_to_paper() -> void:
	var office := get_parent()
	var lamp_life := office.get_node_or_null("LampLife") as LampLife if office != null else null
	if lamp_life != null:
		apply_wick_dimming(lamp_life.wick)
	else:
		apply_wick_dimming(1.0)

static func tape_timing_font() -> FontFile:
	if not GameLocale.is_ru():
		return MORSE_FONT
	if _localized_timing_font == null:
		# Courier Prime covers the ink marks; Old Standard covers the strip headings.
		_localized_timing_font = MORSE_FONT.duplicate() as FontFile
		_localized_timing_font.allow_system_fallback = false
		_localized_timing_font.fallbacks = [PAPER_FONT]
	return _localized_timing_font

func _snapshot_tape_cadence(doc_id: String) -> void:
	_tape_cadence_snapshot = ""
	if doc_id != TapeRegisterController.TAPE_DOC_ID:
		return
	var session := get_parent().get_node_or_null("TelegraphSessionController") as TelegraphSessionController
	if session != null:
		_tape_cadence_snapshot = CADENCE.format_groups(CADENCE.latest_fed_counts(session.get_tape_register()))

func _layout_tape_cadence() -> void:
	if _tape_cadence_snapshot.is_empty() or not is_instance_valid(title_label):
		if _tape_cadence != null:
			_tape_cadence.hide()
		return
	if _tape_cadence == null:
		_tape_cadence = Label.new()
		_tape_cadence.name = "TapeCadenceRuler"
		_tape_cadence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tape_cadence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tape_cadence.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tape_cadence.add_theme_font_override("font", PAPER_FONT)
		var line := StyleBoxFlat.new()
		line.bg_color = Color("e6d5ac")
		line.border_color = Color("8c714b")
		line.set_border_width_all(1)
		line.content_margin_top = 7
		line.content_margin_bottom = 7
		_tape_cadence.add_theme_stylebox_override("normal", line)
		_tape_cadence.add_theme_color_override("font_color", Color("443323"))
		var stack := title_label.get_parent()
		stack.add_child(_tape_cadence)
		stack.move_child(_tape_cadence, title_label.get_index() + 1)
	_tape_cadence.text = _tape_cadence_snapshot
	_tape_cadence.add_theme_font_size_override("font_size", int(round(20 * text_scale)))
	_tape_cadence.show()

func show_latest_tape() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or _current_doc_id != "tape_register":
		return
	var opened_frame := _just_opened_frame
	await get_tree().process_frame
	if _is_open and _current_doc_id == "tape_register" and opened_frame == _just_opened_frame \
		and not is_queued_for_deletion():
		body_label.scroll_to_line(maxi(body_label.get_line_count() - 1, 0))

func toggle_tape_morse_card() -> bool:
	step_tape_morse_card()
	return is_tape_morse_card_open()

func step_tape_morse_card() -> int:
	if not _is_open or _current_doc_id != TapeRegisterController.TAPE_DOC_ID:
		return 0
	var first_step := not is_tape_morse_card_open()
	var revealed := _companion.step_tape_card()
	_fit_body_height()
	_layout_tape_companion()
	if first_step:
		show_latest_tape()
	return revealed

func get_tape_morse_revealed_count() -> int:
	return _companion.revealed_count() if is_tape_morse_card_open() else 0

func is_tape_morse_card_open() -> bool:
	return _is_open and _companion.is_tape_card_open()

func _layout_tape_companion() -> void:
	if not is_inside_tree():
		return
	# Use the final container layout, not a previous document or the lift tween's offsets.
	await get_tree().process_frame
	if not _is_open or _current_doc_id != TapeRegisterController.TAPE_DOC_ID:
		return
	var area := _view_area()
	var centre := panel_container.get_parent() as Control
	var stack_shift := _tape_stack_shift()
	if _motion_tween == null or not _motion_tween.is_running():
		_offset_printed_card(stack_shift, centre)
	var size := panel_container.size
	var position := (area - size) * 0.5 + Vector2(0.0, stack_shift)
	_companion.update_tape_layout(Rect2(position, size), area)

func _tape_stack_shift() -> float:
	return -roundf(_companion.tape_extension_height() * 0.5) if is_tape_morse_card_open() else 0.0

## Lift the same A4-like printed stock instead of inventing another wide card.
## The hidden logical body remains exact for document consumers and inspection tests.
func set_text_scale(value: float) -> void:
	text_scale = clampf(value, 1.0, 1.5)
	if not _is_open or body_label == null:
		return
	var base := 16 if (
		_current_doc_id == "tape_register" or
		(not GameLocale.is_ru() and _current_doc_id in ["morse_reference", "timetable_card"])
	) else 17
	if _current_doc_id in [HAND_DOC_ID, "previous_transcript"]:
		base = 24
	body_label.add_theme_font_size_override("normal_font_size", int(round(base * text_scale)))
	_fit_body_width()
	_layout_tape_cadence()
	_fit_body_height()
	_present_copy(_current_doc_id, body_label.text)
	_layout_tape_companion()

func _style_paper_chrome(is_tape: bool = false) -> void:
	var scroll_path := "CenterContainer/PanelContainer/MarginContainer/VBoxContainer/BodyScroll"
	var scroll := get_node_or_null(scroll_path) as ScrollContainer
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.26, 0.19, 0.12, 0.12)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	track.content_margin_left = 3.0
	track.content_margin_right = 3.0
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(0.42, 0.31, 0.20, 0.58)
	grabber.set_corner_radius_all(3)
	var grabber_hi := grabber.duplicate() as StyleBoxFlat
	grabber_hi.bg_color = Color(0.32, 0.22, 0.13, 0.80)
	var empty := StyleBoxEmpty.new()
	var bars: Array[ScrollBar] = []
	if scroll != null:
		bars.append(scroll.get_h_scroll_bar())
		bars.append(scroll.get_v_scroll_bar())
	if body_label != null:
		bars.append(body_label.get_v_scroll_bar())
	for bar in bars:
		if bar == null:
			continue
		bar.add_theme_stylebox_override("scroll", track)
		bar.add_theme_stylebox_override("scroll_focus", empty)
		bar.add_theme_stylebox_override("grabber", grabber)
		bar.add_theme_stylebox_override("grabber_highlight", grabber_hi)
		bar.add_theme_stylebox_override("grabber_pressed", grabber_hi)
	if panel_container != null:
		var style := panel_container.get_theme_stylebox("panel")
		if style is StyleBoxTexture:
			var tex_style := style as StyleBoxTexture
			tex_style.modulate_color = Color(0.95, 0.90, 0.77, 1.0) if is_tape else Color(0.96, 0.90, 0.78, 1.0)
			if _current_doc_id == "dispatcher_citation":
				tex_style.modulate_color = Color(0.96, 0.79, 0.73, 1.0)

## Timing ink is never clipped: the tape card grows to the measured widest line
## (bundled mono face, current size), bounded by the viewport. Wider strips scroll
## sideways inside the card; marks are never hidden or silently shrunk.
func _fit_body_width() -> void:
	var scroll_path := "CenterContainer/PanelContainer/MarginContainer/VBoxContainer/BodyScroll"
	var scroll := get_node_or_null(scroll_path) as ScrollContainer
	if body_label == null or scroll == null or panel_container == null:
		return
	var viewport_limit := maxf(_view_area().x - CARD_GUTTER * 2.0, 1.0)
	if _current_doc_id != "tape_register":
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		body_label.custom_minimum_size.x = minf(BODY_MIN_WIDTH, maxf(viewport_limit - CARD_CHROME_WIDTH, 1.0))
		panel_container.custom_minimum_size.x = minf(CARD_MIN_WIDTH, viewport_limit)
		return
	var font := body_label.get_theme_font("normal_font")
	var font_size := body_label.get_theme_font_size("normal_font_size")
	var widest := 0.0
	for line in body_label.text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var vbar_width := body_label.get_v_scroll_bar().get_combined_minimum_size().x
	var body_width := maxf(BODY_MIN_WIDTH, ceilf(widest) + vbar_width + TAPE_LINE_PADDING)
	var needed_card := maxf(CARD_MIN_WIDTH, body_width + CARD_CHROME_WIDTH)
	panel_container.custom_minimum_size.x = minf(needed_card, viewport_limit)
	body_label.custom_minimum_size.x = body_width
	scroll.horizontal_scroll_mode = (
		ScrollContainer.SCROLL_MODE_AUTO if needed_card > viewport_limit else ScrollContainer.SCROLL_MODE_DISABLED
	)

## Leave fixed title, ruler and footer outside the scrolling ink area. Use the
## actual chrome minimum so accessibility text and the tape scrollbar fit too.
func _fit_body_height() -> void:
	if panel_container == null or body_label == null:
		return
	var scroll := body_label.get_parent() as ScrollContainer
	var margins := scroll.get_parent().get_parent() as MarginContainer
	var expanded := is_tape_morse_card_open()
	var box := scroll.get_parent() as VBoxContainer
	box.add_theme_constant_override("separation", 6 if expanded else 14)
	margins.add_theme_constant_override("margin_top", 12 if expanded else 24)
	margins.add_theme_constant_override("margin_bottom", 10 if expanded else 20)
	var area := _view_area()
	var max_height := minf(520.0, maxf(area.y - CARD_GUTTER * 2.0, 1.0))
	if expanded:
		max_height = minf(max_height, maxf(1.0, area.y - _companion.tape_extension_height() - 24.0))
	elif _current_doc_id == TapeRegisterController.TAPE_DOC_ID:
		max_height = minf(max_height, maxf(1.0, area.y - 108.0))
	if is_instance_valid(_tape_cadence):
		var strip_style := _tape_cadence.get_theme_stylebox("normal") as StyleBoxFlat
		strip_style.content_margin_top = 3 if expanded else 7
		strip_style.content_margin_bottom = 3 if expanded else 7
	var requested_min := body_label.custom_minimum_size.y
	var chrome := margins.get_combined_minimum_size().y - requested_min
	chrome += panel_container.get_theme_stylebox("panel").get_minimum_size().y
	panel_container.custom_minimum_size.y = minf(CARD_MIN_HEIGHT, max_height)
	body_label.custom_minimum_size.y = clampf(max_height - chrome, 0.0, BODY_MIN_HEIGHT)

func get_form_action_bar() -> HBoxContainer:
	return _companion.get_form_action_bar()

func trigger_form_tape() -> bool:
	return _is_open and _current_doc_id == HAND_DOC_ID and _companion.trigger_form_tape()

func trigger_form_pen() -> bool:
	return _is_open and _current_doc_id == HAND_DOC_ID and _companion.trigger_form_pen()

func _copy_footer(text: String) -> void:
	if _copy_reading_footer == null:
		# Opaque dark backing: light footer ink must never sit on pale paper.
		var backing := ColorRect.new()
		backing.name = "CopyReadingFooterBacking"
		backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		backing.color = Color(0.07, 0.06, 0.05, 1.0)
		add_child(backing)
		_copy_reading_footer = Label.new()
		_copy_reading_footer.name = "CopyReadingFooter"
		_copy_reading_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_copy_reading_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_copy_reading_footer.add_theme_color_override("font_color", Color(0.86, 0.79, 0.63, 1.0))
		_copy_reading_footer.add_theme_font_size_override("font_size", 16)
		add_child(_copy_reading_footer)
	var area := _view_area()
	var backing := get_node("CopyReadingFooterBacking") as ColorRect
	backing.position = Vector2(0, area.y - 52)
	backing.size = Vector2(area.x, 40)
	backing.visible = _is_open and _current_doc_id in [HAND_DOC_ID, "previous_transcript"]
	_copy_reading_footer.position = Vector2(24, area.y - 48)
	_copy_reading_footer.size = Vector2(maxf(area.x - 48, 1), 32)
	var status := GameLocale.pick("НЕ ДОПИСАНО  ·  ", "COPY INCOMPLETE  ·  ") if _copy_incomplete else ""
	_copy_reading_footer.text = status + text
	if not _companion.get_copy_panel().visible and not get_form_action_bar().visible:
		_copy_reading_footer.text += GameLocale.pick(
			"  ·  [Колесо / PgUp PgDn] Сдвинуть лист",
			"  ·  [Wheel / PgUp PgDn Home End] Move sheet"
		)
	_copy_reading_footer.visible = _is_open and _current_doc_id in [HAND_DOC_ID, "previous_transcript"]

func _present_copy(doc_id: String, body: String) -> void:
	var copy := get_node_or_null("TranscriptSheet") as TextureRect
	var centre := get_node_or_null("CenterContainer") as Control
	if copy == null or centre == null:
		return
	var is_copy := doc_id in [HAND_DOC_ID, "previous_transcript"]
	copy.visible = is_copy
	centre.visible = not is_copy
	if _copy_reading_footer != null:
		_copy_reading_footer.visible = is_copy
	var backing := get_node_or_null("CopyReadingFooterBacking") as ColorRect
	if backing != null:
		backing.visible = is_copy
	if not is_copy:
		return
	var mark := body.find("\n\n— COPY INCOMPLETE —")
	_copy_incomplete = mark >= 0

	var area := _view_area()
	_companion.present_form_actions(doc_id == HAND_DOC_ID and not _copy_incomplete, area)
	var has_actions := get_form_action_bar().visible
	var bottom_y := _companion.copy_bottom(area)
	var ratio := 0.23 / 0.3
	var base_height := maxf(1.0, minf(bottom_y - 24.0, 620.0)) if has_actions \
		else maxf(1.0, minf(area.y - 88.0, 640.0))
	# In the office, the default 1.2 scale fits one sheet above its fixed footer.
	var magnification := text_scale / 1.2 if get_parent() is M1OfficeController else text_scale
	var height := minf(base_height * magnification, maxf(1.0, (area.x - 64.0) / ratio))
	if has_actions:
		height = minf(height, maxf(220.0, bottom_y - 16.0))
	var width := height * ratio
	copy.size = Vector2(width, height)
	_copy_pan_y = maxf(16.0, (16.0 + bottom_y - height) * 0.5) if has_actions else 32.0
	copy.position = Vector2((area.x - width) * 0.5, _copy_pan_y)
	var ink := copy.get_node("Ink") as Label
	var written := body.substr(0, mark) if mark >= 0 else body
	ink.text = TranscriptPaper.layout_text(written)
	# During an incomplete word, preserve the pad's precomputed positions.
	var paper := get_parent().get_node_or_null("TranscriptPaper") as TranscriptPaper
	var form_kind: StringName = &"form_19"
	if paper != null:
		form_kind = paper.previous_form_kind if doc_id == "previous_transcript" else paper.form_kind
	copy.texture = TranscriptPaper.FORM_STOCK.texture_for(form_kind)
	if paper != null:
		# A copy shown mid-word still wraps by the whole message the hand is
		# writing, so the word keeps the row it will end on.
		var full := paper.get_transcript_text()
		if doc_id == HAND_DOC_ID and not written.is_empty() and full.begins_with(written):
			ink.text = TranscriptPaper.layout_text(full, written.length())
		if doc_id == HAND_DOC_ID and written == paper.get_display_text():
			ink.text = paper.get_label_3d().text
		elif doc_id == "previous_transcript":
			var previous := paper.get_node_or_null("PreviousSheet/PreviousSheetText") as Label3D
			if previous != null:
				ink.text = previous.text
	var amendment := paper.get_amendment() if paper != null and doc_id == HAND_DOC_ID else null
	var amendment_word := amendment.get_written_text() if amendment != null else ""
	if get_parent().has_node("TelegraphSessionController"):
		_companion.present_copy_companion(doc_id, written, amendment_word, copy, area, text_scale)
	_copy_pan_y = copy.position.y
	_present_copy_ink_relayout(copy)
	var status := copy.get_node("Status") as Label
	status.text = GameLocale.pick("КОПИЯ НЕ ПОЛНА", "COPY INCOMPLETE") if mark >= 0 else ""
	(copy.get_node("Footer") as Label).visible = false
	_copy_footer(_active_footer())

func _present_copy_ink_relayout(copy: Control) -> void:
	var ink := copy.get_node("Ink") as Label
	ink.position = copy.size * Vector2(0.1435, 0.2833)
	ink.size = copy.size * Vector2(0.72, 0.60)
	ink.add_theme_font_override("font", HAND_FONT)
	var font_size := maxi(16, int(round(copy.size.x * HAND_FONT_SIZE * HAND_PIXEL_SIZE / 0.23)))
	ink.add_theme_font_size_override("font_size", font_size)
	var paper := get_parent().get_node_or_null("TranscriptPaper") as TranscriptPaper
	_present_amendment(copy, ink, paper if _current_doc_id == HAND_DOC_ID else null)

## The lifted copy repeats the ink already on the physical sheet, never a hidden draft.
func _present_amendment(copy: Control, ink: Label, paper: TranscriptPaper) -> void:
	var correction := copy.get_node_or_null("AmendmentInk") as Label
	if correction == null:
		correction = ink.duplicate() as Label
		correction.name = "AmendmentInk"
		correction.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.add_child(correction)
	var strikes := copy.get_node_or_null("AmendmentStrikes") as Control
	if strikes == null:
		strikes = Control.new()
		strikes.name = "AmendmentStrikes"
		strikes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.add_child(strikes)
	for child in strikes.get_children():
		strikes.remove_child(child)
		child.queue_free()
	var amendment := paper.get_amendment() if paper != null else null
	var word := amendment.get_written_text() if amendment != null else ""
	correction.visible = not word.is_empty()
	strikes.visible = correction.visible
	if word.is_empty():
		correction.text = ""
		return
	var font := ink.get_theme_font("font")
	var font_size := ink.get_theme_font_size("font_size")
	var line_height := font.get_height(font_size)
	var lines := ink.text.split("\n")
	correction.add_theme_font_override("font", font)
	correction.add_theme_font_size_override("font_size", font_size)
	correction.position = ink.position + Vector2(0, line_height * (lines.size() + amendment.gap_rows))
	correction.size = ink.size
	correction.text = TranscriptPaper.layout_text(word)
	for index in lines.size():
		if lines[index].is_empty():
			continue
		var stroke := ColorRect.new()
		stroke.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stroke.color = ink.get_theme_color("font_color")
		stroke.position = ink.position + Vector2(0, line_height * index + font.get_ascent(font_size) * 0.62)
		stroke.size = Vector2(font.get_string_size(lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, 1.0)
		strikes.add_child(stroke)

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	var is_copy := _current_doc_id in [HAND_DOC_ID, "previous_transcript"]
	if event is InputEventKey and event.pressed:
		if _current_doc_id == HAND_DOC_ID and not event.echo:
			var tape: bool = (event.keycode == KEY_T or event.physical_keycode == KEY_T) \
				and (_companion.trigger_form_timetable() or trigger_form_tape())
			if tape or ((event.keycode == KEY_P or event.physical_keycode == KEY_P) and trigger_form_pen()):
				get_viewport().set_input_as_handled()
				return
		if _current_doc_id == TapeRegisterController.TAPE_DOC_ID \
				and (event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE):
			if not event.echo:
				toggle_tape_morse_card()
			get_viewport().set_input_as_handled()
			return
		var navigated := _copy_key_pan(event) if is_copy else _scroll_printed_document(event)
		if navigated:
			get_viewport().set_input_as_handled()
		return
	if not is_copy or not event is InputEventMouseButton or not event.pressed:
		return
	var direction := 0.0
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		direction = 1.0
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		direction = -1.0
	else:
		return
	if _companion.point_inside_companions(event.position):
		return
	_pan_copy_to(_copy_pan_y + direction * 48.0)
	get_viewport().set_input_as_handled()

## The world keeps mouse capture while reading. Use the body's own scroll
## range so keyboard and wheel always continue from the same place.
func _scroll_printed_document(event: InputEventKey) -> bool:
	if body_label == null or not body_label.scroll_active:
		return false
	var bar := body_label.get_v_scroll_bar()
	var bottom := bar.max_value - bar.page
	if bottom <= bar.min_value:
		return false
	var line := float(body_label.get_line_height(0))
	var page := maxf(line, bar.page - line)
	match event.keycode:
		KEY_UP:
			bar.value -= line
		KEY_DOWN:
			bar.value += line
		KEY_PAGEUP:
			bar.value -= page
		KEY_PAGEDOWN:
			bar.value += page
		KEY_HOME:
			bar.value = bar.min_value
		KEY_END:
			bar.value = bottom
		_:
			return false
	return true

## Keyboard pan for the magnified sheet. Only page/line-navigation keys are taken
## while a copy is open; letters (WASD) stay with the game and text entry.
func _copy_key_pan(event: InputEventKey) -> bool:
	var target: float
	match event.keycode:
		KEY_PAGEUP:
			target = _copy_pan_y + 240.0
		KEY_PAGEDOWN:
			target = _copy_pan_y - 240.0
		KEY_HOME:
			target = 32.0
		KEY_END:
			target = -INF
		_:
			return false
	_pan_copy_to(target)
	return true

## The single bounded pan path shared by wheel and keyboard.
func _pan_copy_to(target: float) -> void:
	var copy := get_node("TranscriptSheet") as Control
	if _companion.get_copy_panel().visible or get_form_action_bar().visible:
		return # The whole sheet fits above the controls; the companion scrolls independently.
	_copy_pan_y = clampf(target, _copy_pan_minimum(copy), 32.0)
	copy.position.y = _copy_pan_y

## The frame the viewer draws in. While the office is being moved into its
## presentation frame the viewer briefly has no viewport; use the logical UI size.
func _view_area() -> Vector2:
	var viewport := get_viewport()
	if viewport == null:
		return Vector2(ReadabilityPolicy.UI_SIZE)
	return viewport.get_visible_rect().size

func _copy_pan_minimum(copy: Control) -> float:
	var area := _view_area()
	return minf(32.0, area.y - 64.0 - copy.size.y)

## Resize re-presents the open sheet and fixed footer for the new viewport and
## keeps the reader's pan (clamped to the new bounds). Logical content is untouched.
func _on_viewport_resized() -> void:
	if not _is_open or body_label == null:
		return
	_fit_body_width()
	_fit_body_height()
	_layout_tape_companion()
	if _current_doc_id not in [HAND_DOC_ID, "previous_transcript"]:
		return
	var pan := _copy_pan_y
	_present_copy(_current_doc_id, body_label.text)
	_pan_copy_to(pan)

## A live status line — a deadline warning — can replace the footer while the
## document stays open, so the warning is readable behind the paper it concerns.
## An empty text restores the footer the document was opened with. The body,
## scroll and doc_id are never touched: this is a status, not a reopen.
func set_live_footer(text: String) -> void:
	_find_nodes()
	if footer_label == null or not _is_open:
		return
	_live_footer = text
	var target := _active_footer()
	if footer_label.text != target:
		footer_label.text = target
		_fit_body_height()
		_layout_tape_companion()
	if _current_doc_id in [HAND_DOC_ID, "previous_transcript"]:
		_copy_footer(target)
	var copy_footer := get_node_or_null("TranscriptSheet/Footer") as Label
	if copy_footer != null:
		copy_footer.text = target

func _active_footer() -> String:
	return _live_footer if not _live_footer.is_empty() else _opened_footer

## Lifting a document into view takes a moment. Instant appearance is the single
## most common reason a first-person game reads as a slideshow of states.
func _animate_in() -> void:
	var backdrop := get_node_or_null("Backdrop") as ColorRect
	var centre := get_node_or_null("CenterContainer") as Control
	var copy := get_node_or_null("TranscriptSheet") as Control
	if copy != null and copy.visible:
		centre = copy
	_stop_motion()
	_rest_sheets()
	if not is_inside_tree():
		if centre != null:
			centre.modulate.a = 1.0
		return

	var tween := create_tween()
	_motion_tween = tween
	tween.set_parallel(true)
	_fade_companions(tween, true, open_duration)
	if backdrop != null:
		backdrop.color.a = 0.0
		tween.tween_property(backdrop, "color:a", 0.56, open_duration).set_trans(Tween.TRANS_SINE)
	if centre != null:
		centre.modulate.a = 0.0
		centre.scale = Vector2(0.94, 0.94)
		centre.pivot_offset = centre.size * 0.5
		centre.rotation = deg_to_rad(-lift_tilt_degrees)
		tween.tween_property(centre, "modulate:a", 1.0, open_duration * 0.7).set_trans(Tween.TRANS_SINE)
		# Paper is lifted, not sprung: up from the desk, no overshoot.
		tween.tween_property(centre, "scale", Vector2.ONE, open_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(centre, "rotation", 0.0, open_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if centre is CenterContainer:
			# The transcript pans by its own position; only the card rises.
			_offset_lifted_card(lift_rise, centre)
			tween.tween_method(_offset_lifted_card.bind(centre), lift_rise, 0.0, open_duration) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _fade_companions(tween: Tween, showing: bool, seconds: float) -> void:
	for panel: Control in [
		_companion.get_copy_panel(), _companion.get_tape_button(), _companion.get_tape_drawer(), get_form_action_bar()
	]:
		if panel == null:
			continue
		if showing:
			panel.modulate.a = 0.0 if panel.visible else 1.0
		if panel.visible:
			tween.tween_property(panel, "modulate:a", 1.0 if showing else 0.0, seconds).set_trans(Tween.TRANS_SINE)

func close_document() -> void:
	if not _is_open:
		return
	var closed_id := _current_doc_id
	_is_open = false
	_current_doc_id = ""
	_live_footer = ""
	# The record of closing is immediate (controls come back at once); only
	# the paper takes its moment to go back down to the desk.
	_put_down()
	document_closed.emit(closed_id)

## True while a closed sheet is still going back down to the desk.
func is_putting_down() -> bool:
	return _putting_down

## The sheet sinks back toward the desk and fades; then the layer hides.
func _put_down() -> void:
	_stop_motion()
	var centre := get_node_or_null("CenterContainer") as Control
	var copy := get_node_or_null("TranscriptSheet") as Control
	if copy != null and copy.visible:
		centre = copy
	if not is_inside_tree() or put_down_duration <= 0.0 or centre == null:
		_finish_put_down()
		return
	_putting_down = true
	var backdrop := get_node_or_null("Backdrop") as ColorRect
	var tween := create_tween()
	_motion_tween = tween
	tween.set_parallel(true)
	_fade_companions(tween, false, put_down_duration)
	if backdrop != null:
		tween.tween_property(backdrop, "color:a", 0.0, put_down_duration).set_trans(Tween.TRANS_SINE)
	centre.pivot_offset = centre.size * 0.5
	var seconds := put_down_duration
	tween.tween_property(centre, "modulate:a", 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(centre, "scale", Vector2(0.94, 0.94), seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(centre, "rotation", deg_to_rad(lift_tilt_degrees), seconds).set_trans(Tween.TRANS_SINE)
	if centre is CenterContainer:
		tween.tween_method(_offset_printed_card.bind(centre), centre.offset_top, lift_rise, seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(_finish_put_down)

func _finish_put_down() -> void:
	_putting_down = false
	if _is_open:
		return
	visible = false
	_companion.hide_all()
	_rest_sheets()

func _stop_motion() -> void:
	if _motion_tween != null and _motion_tween.is_valid():
		_motion_tween.kill()
	_motion_tween = null
	_putting_down = false

## Move both full-rect edges together without deriving offsets from a size
## the container may have temporarily expanded to fit its minimum.
func _offset_lifted_card(y: float, centre: Control) -> void:
	_offset_printed_card(y + _tape_stack_shift(), centre)

func _offset_printed_card(y: float, centre: Control) -> void:
	if y >= centre.offset_top:
		centre.offset_bottom = y
		centre.offset_top = y
	else:
		centre.offset_top = y
		centre.offset_bottom = y

## Both sheets back at their reading pose (the transcript keeps its pan).
func _rest_sheets() -> void:
	var centre := get_node_or_null("CenterContainer") as Control
	if centre != null:
		centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		centre.rotation = 0.0
		centre.scale = Vector2.ONE
		centre.modulate.a = 1.0
	var copy := get_node_or_null("TranscriptSheet") as Control
	if copy != null:
		copy.rotation = 0.0
		copy.scale = Vector2.ONE
		copy.modulate.a = 1.0

func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return

	# Prevent closing on the exact frame the document was opened
	if _just_opened_frame == Engine.get_process_frames():
		return

	if event is InputEventMouseButton and event.pressed and not event.is_echo():
		var mb := event as InputEventMouseButton
		var clicked_outside := mb.button_index == MOUSE_BUTTON_LEFT \
			and not _point_inside_visible_sheet(mb.position)
		if mb.button_index == MOUSE_BUTTON_RIGHT or clicked_outside:
			close_document()
			var vp := get_viewport()
			if vp != null:
				vp.set_input_as_handled()
			return

	if _current_doc_id == CaseNotebook.DOC_ID and event is InputEventKey \
			and event.pressed and not event.echo \
			and (event.physical_keycode == KEY_J or event.keycode == KEY_J):
		close_document()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		return

	if not event.is_echo() and (event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel")):
		close_document()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()

func _point_inside_visible_sheet(pos: Vector2) -> bool:
	if _companion.point_inside_companions(pos):
		return true
	var copy_sheet := get_node_or_null("TranscriptSheet") as Control
	if copy_sheet != null and copy_sheet.visible:
		return copy_sheet.get_global_rect().has_point(pos)
	if panel_container != null and panel_container.visible:
		return panel_container.get_global_rect().has_point(pos)
	return false
