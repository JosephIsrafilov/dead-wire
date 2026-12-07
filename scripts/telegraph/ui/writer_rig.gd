class_name WriterRig
extends Node3D

## A small, anchored hand/pen presentation rig. It intentionally has no physics
## body: the transcript owns timing and this node only follows authored cues.
##
## Space contract (B2): every point and vector of the solve lives in ONE
## space — this rig's local space. World contacts enter through to_local of
## the rig itself; joint targets are computed as local transforms and applied
## as local transforms. A rigidly moved or rotated paper therefore produces an
## equivalent local pose: the hand writes the same way wherever the sheet is.
##
## Motion contract (Q2): glyphs are not teleports. Each glyph is a short,
## controlled motion from the current pose to the contact pose; the rig emits
## `glyph_contact` only when the nib has actually arrived, and the paper lets
## ink appear on that event — never on the cue alone.
##
## Reset contract (B3): full authored transforms (position AND basis) of the
## assembly and every joint are captured once and restored on reset, so no
## pose survives between sheets.
enum PresentationState {
	HIDDEN,
	ENTER,
	CONTACT,
	WRITING,
	LETTER_PAUSE,
	FINISH,
	WITHDRAWN,
}

signal glyph_contact(glyph_index: int)

@export var enter_duration: float = 0.18
@export var withdraw_duration: float = 0.22
@export var pause_lift: float = 0.008
## How far the wrist may translate from its rest position while following the
## letters (metres). Glyph travel beyond this is covered by rotating the
## forearm around its elbow instead — the hand chain (wrist->hand->pen) never
## separates because only whole-joint transforms move.
@export var wrist_travel_limit: float = 0.035
## The elbow pivot, in this rig's local space. The sleeve rotates around this
## point when a glyph lies beyond the wrist's fine travel.
@export var elbow_offset_rig: Vector3 = Vector3(0.0, 0.02, 0.0)
## One glyph's motion to its contact point: short, legible, never a jump.
@export var glyph_motion_duration: float = 0.06
## A row change is slightly longer: a small lift over the finished line.
@export var row_change_duration: float = 0.09
## Final rigid-reach bound: the whole assembly may translate this far as one
## piece when the contact's radius around the elbow differs from the nib's.
## Recomputed from the actual pose each glyph, so nothing accumulates; beyond
## this bound a residual stays VISIBLE as a solver defect.
@export var max_final_correction: float = 0.05
## A living hand between letters: after this long without a stroke the pen
## starts to hover and the hand to drift. Pose-only — the drift fades out
## during the next glyph motion, so every contact still lands on rest.
@export var idle_drift_enabled: bool = true
@export var idle_drift_delay: float = 0.6
@export var idle_drift_ramp: float = 1.4
## Pen tilt amplitude (radians) and hover lift (metres) at full drift.
@export var idle_drift_tilt: float = 0.03
@export var idle_drift_lift: float = 0.005
## Purely cosmetic telegrapher's cramp ("glass arm") tremor during the core hook.
@export var cramp_tremor_intensity: float = 0.0
var cold_tremor_intensity: float = 0.0
var visual_override_active: bool = false
## Plan 5.8: once the copy is complete the pen goes to the inkwell for a dip
## before the arm withdraws. Only then: a glyph never waits for the ink.
@export var dip_reach_seconds: float = 0.45
@export var dip_seconds: float = 0.16
const INKWELL_GROUP := &"inkwell_mouth"

var presentation_state: PresentationState = PresentationState.HIDDEN
var _active_tween: Tween = null
var _last_nib_position: Vector3 = Vector3.ZERO
var _last_glyph_index: int = -1
var _assembly_rest_position: Vector3 = Vector3.ZERO
var _assembly_rest_captured: bool = false
var _hand_rest_position: Vector3 = Vector3.ZERO
var _nib_rest_position: Vector3 = Vector3.ZERO

## Full authored rests (B3): position AND basis of every moved joint.
var _sleeve_rest_transform: Transform3D = Transform3D.IDENTITY
var _wrist_rest_transform: Transform3D = Transform3D.IDENTITY
var _hand_rest_transform: Transform3D = Transform3D.IDENTITY
var _wrist_rest_position: Vector3 = Vector3.ZERO

## Manual entry clock, driven by the paper's presentation tick so "the hand has
## arrived" is one shared fact instead of two independent 0.18 s timers.
var _enter_elapsed: float = 0.0
var _enter_start: Vector3 = Vector3.ZERO
var _enter_target: Vector3 = Vector3.ZERO
## The pose the arm left when the operator stood up; resume returns to it.
var _resume_position: Vector3 = Vector3.ZERO
var _has_resume_position: bool = false
var _hand_resume_transform: Transform3D = Transform3D.IDENTITY
var _wrist_resume_transform: Transform3D = Transform3D.IDENTITY
var _sleeve_resume_transform: Transform3D = Transform3D.IDENTITY

## The glyph motion under way: start pose, target pose, clock.
const UPPER_LENGTH := 0.30
const FOREARM_LENGTH := 0.27
const ELBOW_POLE := Vector3(1.0, -0.45, 0.0)
var _shoulder_rest: Vector3 = Vector3.ZERO
var _motion_pending: bool = false
var _motion_glyph_index: int = -1
var _motion_elapsed: float = 0.0
var _motion_duration: float = 0.06
var _motion_is_row_change: bool = false
## The first glyph of a new word: the nib lifts over the gap instead of
## dragging. Same duration as any glyph — only the path changes, not timing.
var _motion_is_word_start: bool = false
var _motion_sleeve_start: Transform3D = Transform3D.IDENTITY
var _motion_sleeve_target: Transform3D = Transform3D.IDENTITY
var _motion_wrist_start: Vector3 = Vector3.ZERO
var _motion_wrist_target: Vector3 = Vector3.ZERO
## The layout row of the last accepted glyph: a real row change is a change
## in the paper's fixed-column layout, not a rig-space Y wobble.
var _last_contact_row: int = -1
## Idle drift: seconds since the last contact, a free-running phase clock, and
## the weight the drift had when the current motion began (it fades from there).
var _idle_time: float = 0.0
var _idle_clock: float = 0.0
var _motion_drift_start: float = 0.0
var _dipping: bool = false

func _ready() -> void:
	var upper := get_node_or_null("UpperArm") as MeshInstance3D
	if upper != null:
		_shoulder_rest = upper.position
	_apply_visibility(false)
	_capture_rest_transforms()
	_update_upper_arm()
	_last_nib_position = _get_nib_position()
	var hand := get_node_or_null("%s" % _get_hand_path()) as Node3D
	var nib := get_node_or_null("%s/Pen/Nib" % _get_hand_path()) as Node3D
	if hand != null:
		_hand_rest_position = hand.position
	if nib != null:
		_nib_rest_position = nib.position
	call_deferred("_capture_rest_transforms")

func _capture_rest_transforms() -> void:
	if _assembly_rest_captured:
		return
	# Prefer the authored sleeve path so capture is independent of ready-order
	# and of optional alternate assembly nodes used by test fixtures.
	var assembly := get_node_or_null("Sleeve") as Node3D
	if assembly == null:
		assembly = get_node_or_null("Assembly") as Node3D
	var wrist := get_node_or_null("Sleeve/Wrist") as Node3D
	var hand := get_node_or_null(_get_hand_path()) as Node3D
	if assembly != null:
		_assembly_rest_position = assembly.position
		_sleeve_rest_transform = assembly.transform
		_assembly_rest_captured = true
	if wrist != null:
		_wrist_rest_transform = wrist.transform
		_wrist_rest_position = wrist.position
	if hand != null:
		_hand_rest_transform = hand.transform

func get_presentation_state() -> PresentationState:
	return presentation_state

func is_active() -> bool:
	return presentation_state != PresentationState.HIDDEN and presentation_state != PresentationState.WITHDRAWN

## The hand is physically at the paper and ink may appear. ENTER does not
## qualify: the arm is still on its way in.
func is_ready_to_write() -> bool:
	return presentation_state == PresentationState.WRITING or presentation_state == PresentationState.LETTER_PAUSE

## A glyph motion is under way (the nib is travelling to its contact).
func is_motion_pending() -> bool:
	return _motion_pending

func get_nib_position() -> Vector3:
	return _get_nib_position()

func get_pen_nib_world_transform() -> Transform3D:
	var nib := get_node_or_null("%s/Pen/Nib" % _get_hand_path()) as Node3D
	return nib.global_transform if nib != null else Transform3D.IDENTITY

func get_last_glyph_index() -> int:
	return _last_glyph_index

func get_rest_position() -> Vector3:
	return _assembly_rest_position

func is_rest_captured() -> bool:
	return _assembly_rest_captured

func begin_writing(_text: String = "") -> void:
	# A fresh sheet: the arm starts off the paper and enters to its rest pose.
	_cancel_tween()
	_capture_rest_transforms()
	_restore_joint_rests()
	_last_glyph_index = -1
	_last_contact_row = -1
	_motion_pending = false
	_has_resume_position = false
	_idle_time = 0.0
	var assembly := _get_assembly()
	if assembly != null:
		assembly.position = _assembly_rest_position + Vector3(0.0, 0.0, 0.11)
	_begin_enter(_assembly_rest_position)

## The operator came back: the arm returns to the pose it left, with its glyph
## index and authoring history intact. Never resets the cursors.
func resume_writing() -> void:
	if is_ready_to_write() or presentation_state == PresentationState.ENTER:
		return
	# The withdrawal tween from finish_writing() must be dead before the
	# resume transforms are restored: a live tween keeps writing into
	# Sleeve.position and fights the re-entry.
	_cancel_tween()
	_motion_pending = false
	_idle_time = 0.0
	var hand := get_node_or_null(_get_hand_path()) as Node3D
	var wrist := get_node_or_null("Sleeve/Wrist") as Node3D
	var sleeve := _get_assembly()
	if hand != null:
		hand.transform = _hand_resume_transform
	if wrist != null:
		wrist.transform = _wrist_resume_transform
	if sleeve != null:
		sleeve.transform = _sleeve_resume_transform
	_begin_enter(_resume_position if _has_resume_position else _assembly_rest_position)

## The operator stood up: withdraw, but remember the pose for the return.
func suspend() -> void:
	if not is_active():
		return
	var assembly := _get_assembly()
	if assembly != null:
		_resume_position = assembly.position
		_has_resume_position = true
		_sleeve_resume_transform = assembly.transform
	var hand := get_node_or_null(_get_hand_path()) as Node3D
	var wrist := get_node_or_null("Sleeve/Wrist") as Node3D
	if hand != null:
		_hand_resume_transform = hand.transform
	if wrist != null:
		_wrist_resume_transform = wrist.transform
	_motion_pending = false
	finish_writing()

func _begin_enter(target: Vector3) -> void:
	presentation_state = PresentationState.ENTER
	_apply_visibility(true)
	_enter_elapsed = 0.0
	_enter_target = target
	var assembly := _get_assembly()
	if assembly == null or not is_inside_tree() or enter_duration <= 0.0:
		if assembly != null:
			assembly.position = target
		presentation_state = PresentationState.WRITING
		_update_upper_arm()
		return
	_enter_start = assembly.position
	_update_upper_arm()

## Deterministic clocks: entry and glyph motion both advance here, and one
## tick's time is spent ONCE. Production advances this from the paper's frame
## tick; tests advance it directly. Returns the time the tick did NOT consume:
## entry first, then any in-flight motion, sequentially — so a caller that
## starts a motion mid-tick may hand it only the honest remainder.
func advance_presentation(delta: float) -> float:
	var remaining := maxf(delta, 0.0)
	if presentation_state == PresentationState.ENTER:
		remaining -= _advance_entry(remaining)
	if _motion_pending and remaining > 0.0:
		remaining -= _advance_motion(remaining)
	_update_upper_arm()
	return maxf(remaining, 0.0)

## Advances the entry clock by at most `delta`. Returns the time actually
## consumed, so an entry that completes mid-tick leaves the rest of the tick
## honestly unused.
func _advance_entry(delta: float) -> float:
	if presentation_state != PresentationState.ENTER or delta <= 0.0:
		return 0.0
	var before := _enter_elapsed
	_enter_elapsed += delta
	var t := clampf(_enter_elapsed / maxf(enter_duration, 0.0001), 0.0, 1.0)
	var assembly := _get_assembly()
	if assembly != null:
		var eased: float = sin(t * PI * 0.5)
		assembly.position = _enter_start.lerp(_enter_target, eased)
	if t >= 1.0:
		presentation_state = PresentationState.WRITING
		return clampf(enter_duration - before, 0.0, delta)
	return delta

## Request the motion that brings the nib onto glyph `glyph_index` of `text`.
## Returns false when the rig cannot accept it (not at the paper, or a motion
## is already under way). The nib travels; `glyph_contact` fires on arrival.
func request_glyph_motion(glyph_index: int, text: String) -> bool:
	var settled_states := [
		PresentationState.HIDDEN, PresentationState.WITHDRAWN,
		PresentationState.ENTER, PresentationState.FINISH
	]
	if presentation_state in settled_states:
		return false
	if _motion_pending:
		return false
	if text.is_empty():
		return false
	var glyph_count := _glyph_count(text)
	if glyph_index < 0 or glyph_index >= glyph_count:
		return false
	var paper := get_parent() as TranscriptPaper
	if paper == null or not is_inside_tree():
		return false

	_last_glyph_index = glyph_index

	# The whole solve happens in this rig's local space (B2). The world
	# contact enters through the rig's own inverse transform.
	var contact_rig := to_local(paper.to_global(paper.get_glyph_contact(glyph_index)))
	# A row change is decided by the paper's own layout contract — the same
	# fixed columns that place the ink — not by hoping a rig-space Y delta
	# survives this rig's orientation.
	var row := _layout_row_of_glyph(text, glyph_index)
	_motion_is_row_change = _last_contact_row >= 0 and row != _last_contact_row
	_motion_is_word_start = not _motion_is_row_change and _glyph_follows_space(text, glyph_index)

	var sleeve := _get_assembly()
	var wrist := get_node_or_null("Sleeve/Wrist") as Node3D
	var nib := get_node_or_null("%s/Pen/Nib" % _get_hand_path()) as Node3D
	if sleeve == null or wrist == null or nib == null:
		return false

	# The hand/pen is one authored rigid pose. Translation places the real nib
	# on the glyph; the cloth arm is solved separately with fixed bone lengths.
	# Solve from REST every time, never accumulate a last-letter correction.
	var hand := get_node_or_null(_get_hand_path()) as Node3D
	var sleeve_original := sleeve.transform
	var wrist_original := wrist.transform
	var hand_original := hand.transform if hand != null else Transform3D.IDENTITY
	sleeve.transform = _sleeve_rest_transform
	wrist.transform = _wrist_rest_transform
	if hand != null:
		hand.transform = _hand_rest_transform
	var rest_tip := to_local(nib.to_global(Vector3(0, -0.011, 0)))
	var sleeve_target := _sleeve_rest_transform
	sleeve_target.origin += contact_rig - rest_tip
	var wrist_target := _wrist_rest_position
	sleeve.transform = sleeve_original
	wrist.transform = wrist_original
	if hand != null:
		hand.transform = hand_original
	_motion_drift_start = _idle_drift_weight()

	# --- record and start the motion (Q2) ---
	_motion_sleeve_start = sleeve.transform
	_motion_sleeve_target = sleeve_target
	_motion_wrist_start = wrist.position
	_motion_wrist_target = wrist_target
	_motion_glyph_index = glyph_index
	_motion_elapsed = 0.0
	_motion_duration = row_change_duration if _motion_is_row_change else glyph_motion_duration
	_motion_pending = true
	_last_contact_row = row
	presentation_state = PresentationState.WRITING
	return true

## Advances the in-flight motion by at most `delta`. Returns the time
## actually consumed; the contact fires only when the nib has truly arrived.
func _advance_motion(delta: float) -> float:
	if not _motion_pending or delta <= 0.0:
		return 0.0
	var before := _motion_elapsed
	_motion_elapsed += delta
	var t := clampf(_motion_elapsed / maxf(_motion_duration, 0.0001), 0.0, 1.0)
	var eased: float = t * t * (3.0 - 2.0 * t)
	var sleeve := _get_assembly()
	var wrist := get_node_or_null("Sleeve/Wrist") as Node3D
	if sleeve != null:
		var base_sleeve := _motion_sleeve_start.interpolate_with(_motion_sleeve_target, eased)
		# Micro-stroke inside the glyph cell before contact (TACTILE_M1 P1):
		# the pen scribes a small down-right arc inside the cell and lands on
		# the exact target at t = 1.0, keeping wrist_stray and joint span exact.
		var stroke_wave := sin(PI * t) * sin(TAU * t)
		base_sleeve.origin += Vector3(0.0018 * stroke_wave, 0.0008 * sin(PI * t), 0.0022 * sin(PI * t))
		sleeve.transform = base_sleeve
	if wrist != null:
		var lerped := _motion_wrist_start.lerp(_motion_wrist_target, eased)
		if _motion_is_row_change or _motion_is_word_start:
			# A small lift over the finished line or the word gap: the nib
			# hops, it does not scrape across the paper.
			lerped += Vector3(0.0, sin(PI * t) * pause_lift, 0.0)
		wrist.position = lerped
	# Any hover from the pause settles back onto the paper with the stroke.
	_apply_idle_pose(_motion_drift_start * (1.0 - eased))
	if t >= 1.0:
		_idle_time = 0.0
		_motion_drift_start = 0.0
		# Arrived: the exact target pose, then the contact event the paper
		# has been waiting for. Ink appears now, not on the cue.
		if sleeve != null:
			sleeve.transform = _motion_sleeve_target
		if wrist != null:
			wrist.position = _motion_wrist_target
		var nib := get_node_or_null("%s/Pen/Nib" % _get_hand_path()) as Node3D
		if nib != null:
			_last_nib_position = nib.global_position
		_motion_pending = false
		presentation_state = PresentationState.WRITING
		_update_upper_arm()
		glyph_contact.emit(_motion_glyph_index)
		return clampf(_motion_duration - before, 0.0, delta)
	return delta

## Legacy entry point kept so older callers and the saved diagnostic probe
## still compile: it routes into the request/motion flow.
func set_writing_progress(_ratio: float, text: String = "", visible_characters: int = 0) -> void:
	if text.is_empty() or visible_characters < 0:
		return
	request_glyph_motion(clampi(visible_characters, 0, _glyph_count(text) - 1), text)

func finish_writing() -> void:
	if presentation_state == PresentationState.HIDDEN or presentation_state == PresentationState.WITHDRAWN:
		_apply_visibility(false)
		return
	_cancel_tween()
	_motion_pending = false
	presentation_state = PresentationState.FINISH
	var assembly := _get_assembly()
	if assembly == null:
		presentation_state = PresentationState.WITHDRAWN
		_apply_visibility(false)
		return
	var target := assembly.position + Vector3(0.0, 0.0, 0.11)
	if not is_inside_tree() or withdraw_duration <= 0.0:
		assembly.position = target
		_update_upper_arm()
		presentation_state = PresentationState.WITHDRAWN
		_apply_visibility(false)
		return
	_active_tween = create_tween()
	_active_tween.tween_property(assembly, "position", target, withdraw_duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_active_tween.finished.connect(func():
		if presentation_state == PresentationState.FINISH:
			presentation_state = PresentationState.WITHDRAWN
			_apply_visibility(false)
	)

## The copy is complete: dip the pen if an inkwell is in reach, then withdraw.
## Without an inkwell (a bare sheet, a test fixture) this is finish_writing.
func finish_with_dip() -> void:
	var mouth: Node3D = null
	if is_inside_tree():
		mouth = get_tree().get_first_node_in_group(INKWELL_GROUP) as Node3D
	var sleeve := _get_assembly()
	var nib := get_node_or_null("%s/Pen/Nib" % _get_hand_path()) as Node3D
	if mouth == null or sleeve == null or nib == null or not is_active():
		finish_writing()
		return
	_cancel_tween()
	_motion_pending = false
	_apply_idle_pose(0.0)
	presentation_state = PresentationState.FINISH
	var tip := to_local(nib.to_global(Vector3(0, -0.011, 0)))
	var above := sleeve.position + to_local(mouth.global_position + Vector3.UP * 0.035) - tip
	var dipped := sleeve.position + to_local(mouth.global_position + Vector3.DOWN * 0.01) - tip
	_active_tween = create_tween()
	_active_tween.tween_property(sleeve, "position", above, dip_reach_seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween.tween_property(sleeve, "position", dipped, dip_seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween.tween_property(sleeve, "position", above, dip_seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween.finished.connect(_after_dip)
	_dipping = true

func is_dipping() -> bool:
	return _dipping

func _after_dip() -> void:
	_active_tween = null
	if not _dipping or presentation_state != PresentationState.FINISH:
		return
	_dipping = false
	# finish_writing() withdraws from wherever the hand is now.
	presentation_state = PresentationState.WRITING
	finish_writing()

## B3: the full authored pose — assembly AND joints, position AND basis —
## returns. Nothing of the last sheet survives into the next one.
func reset() -> void:
	_cancel_tween()
	presentation_state = PresentationState.HIDDEN
	_last_glyph_index = -1
	_last_contact_row = -1
	_has_resume_position = false
	_motion_pending = false
	_enter_elapsed = 0.0
	_apply_visibility(false)
	_capture_rest_transforms()
	var assembly := _get_assembly()
	if assembly != null and _assembly_rest_captured:
		assembly.transform = _sleeve_rest_transform
	_restore_joint_rests()
	_last_nib_position = _get_nib_position()
	_update_upper_arm()

func _restore_joint_rests() -> void:
	var wrist := get_node_or_null("Sleeve/Wrist") as Node3D
	var hand := get_node_or_null(_get_hand_path()) as Node3D
	var nib := get_node_or_null("%s/Pen/Nib" % _get_hand_path()) as Node3D
	if wrist != null:
		wrist.transform = _wrist_rest_transform
	if hand != null:
		hand.transform = _hand_rest_transform
	if nib != null:
		nib.position = _nib_rest_position

func _glyph_count(text: String) -> int:
	var count := 0
	for index in text.length():
		if not _is_layout_whitespace(text.substr(index, 1)):
			count += 1
	return count

## One whitespace contract, shared with the paper: these characters carry no
## glyph and never receive a contact.
func _is_layout_whitespace(character: String) -> bool:
	return character in [" ", "\t", "\n", "\r"]

## The layout row a glyph lives on, from the same fixed-column contract the
## paper's ink layout uses (TranscriptPaper.GLYPH_COLUMNS).
func _glyph_follows_space(text: String, glyph_index: int) -> bool:
	var glyph := 0
	for index in text.length():
		if _is_layout_whitespace(text.substr(index, 1)):
			continue
		if glyph == glyph_index:
			return index > 0 and _is_layout_whitespace(text.substr(index - 1, 1))
		glyph += 1
	return false

func _layout_row_of_glyph(text: String, glyph_index: int) -> int:
	return TranscriptPaper.layout_before_glyph(text, glyph_index).count("\n")

func _get_nib_position() -> Vector3:
	var nib := get_node_or_null("%s/Pen/Nib" % _get_hand_path()) as Node3D
	if nib == null:
		return Vector3.ZERO
	return nib.global_position if is_inside_tree() else nib.position

func _apply_visibility(value: bool) -> void:
	var assembly := _get_assembly()
	if assembly != null:
		assembly.visible = value and not visual_override_active
	var upper := get_node_or_null("UpperArm") as MeshInstance3D
	if upper != null:
		upper.visible = value and not visual_override_active

func _get_assembly() -> Node3D:
	var assembly := get_node_or_null("Assembly") as Node3D
	if assembly != null:
		return assembly
	return get_node_or_null("Sleeve") as Node3D

func _get_assembly_path() -> String:
	return "Assembly" if get_node_or_null("Assembly") != null else "Sleeve"

func _get_hand_path() -> String:
	var assembly_path := _get_assembly_path()
	var wrist_hand := "%s/Wrist/Hand" % assembly_path
	if get_node_or_null(wrist_hand) != null:
		return wrist_hand
	return "%s/Hand" % assembly_path

func _cancel_tween() -> void:
	if _active_tween != null and is_instance_valid(_active_tween):
		_active_tween.kill()
	_active_tween = null
	_dipping = false

## Analytical two-link arm: both meshes keep unit scale, the elbow is the
## sphere intersection for two fixed lengths, on one stable bend side.
func _update_upper_arm() -> void:
	var upper := get_node_or_null("UpperArm") as MeshInstance3D
	var forearm := get_node_or_null("Sleeve/SleeveMesh") as MeshInstance3D
	var cuff := get_node_or_null("Sleeve/Wrist/CuffAnchor") as Marker3D
	var elbow := get_node_or_null("Sleeve/ElbowAnchor") as Marker3D
	var sleeve := _get_assembly()
	if upper == null or forearm == null or cuff == null or elbow == null or sleeve == null:
		return
	var target := to_local(cuff.global_position)
	var to_cuff := target - _shoulder_rest
	var distance := to_cuff.length()
	if distance < 0.001 or distance >= UPPER_LENGTH + FOREARM_LENGTH:
		return
	var axis := to_cuff / distance
	var along := (UPPER_LENGTH * UPPER_LENGTH - FOREARM_LENGTH * FOREARM_LENGTH 		+ distance * distance) / (2.0 * distance)
	var height := sqrt(maxf(UPPER_LENGTH * UPPER_LENGTH - along * along, 0.0))
	var bend := (ELBOW_POLE - axis * ELBOW_POLE.dot(axis)).normalized()
	var joint := _shoulder_rest + axis * along + bend * height
	upper.transform = _segment_transform(_shoulder_rest, joint)
	forearm.transform = sleeve.transform.affine_inverse() * _segment_transform(target, joint)
	elbow.position = sleeve.transform.affine_inverse() * joint

func _segment_transform(start: Vector3, end: Vector3) -> Transform3D:
	var z := (end - start).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), start)

func _process(delta: float) -> void:
	_advance_idle(delta)
	_apply_cramp_tremor()
	# Withdrawal is tween-driven, so its elbow follows on rendered frames too.
	_update_upper_arm()

func _apply_cramp_tremor() -> void:
	var amp := clampf(cramp_tremor_intensity + cold_tremor_intensity, 0.0, 1.0)
	if amp <= 0.001 or _motion_pending or not is_ready_to_write():
		return
	var hand := get_node_or_null(_get_hand_path()) as Node3D
	if hand == null or not _assembly_rest_captured:
		return
	var t := _idle_clock
	var jitter_rot := Vector3(
		deg_to_rad(1.1) * amp * sin(t * 27.0),
		0.0,
		deg_to_rad(1.2) * amp * cos(t * 31.0 + 0.7)
	)
	var jitter_pos := Vector3(
		0.0014 * amp * sin(t * 23.0 + 0.3),
		0.0009 * amp * absf(sin(t * 19.0)),
		0.0
	)
	hand.transform = Transform3D(
		hand.transform.basis * Basis.from_euler(jitter_rot),
		hand.transform.origin + jitter_pos
	)

## The hand waits between letters the way a hand does: after a short pause
## the pen lifts a few millimetres and the hand drifts and tilts slowly.
func _advance_idle(delta: float) -> void:
	_idle_clock += delta
	if _motion_pending or not is_ready_to_write():
		return
	_idle_time += delta
	_apply_idle_pose(_idle_drift_weight())

func get_idle_drift_weight() -> float:
	return _idle_drift_weight()

func _idle_drift_weight() -> float:
	if not idle_drift_enabled or not is_ready_to_write():
		return 0.0
	var t := clampf((_idle_time - idle_drift_delay) / maxf(idle_drift_ramp, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Pose-only offset of the hand joint around its authored rest. Weight 0 is
## the exact rest transform, so contacts are untouched.
func _apply_idle_pose(weight: float) -> void:
	var hand := get_node_or_null(_get_hand_path()) as Node3D
	if hand == null or not _assembly_rest_captured:
		return
	if weight <= 0.0:
		hand.transform = _hand_rest_transform
		return
	var c := _idle_clock
	var pitch := idle_drift_tilt * (0.7 * sin(c * 0.83) + 0.3 * sin(c * 2.1 + 1.3))
	var roll := idle_drift_tilt * 0.6 * sin(c * 0.51 + 0.4)
	var lift := idle_drift_lift * (0.8 + 0.2 * sin(c * 1.27))
	var drift := Transform3D(Basis.from_euler(Vector3(pitch, 0.0, roll) * weight), Vector3(0.0, lift * weight, 0.0))
	hand.transform = Transform3D(_hand_rest_transform.basis * drift.basis,
		_hand_rest_transform.origin + drift.origin)
