class_name AmericanMorseDecoder
extends RefCounted

## Purely mechanical American Morse decoder operating ONLY on recorded
## MARK/GAP TapeInkEvent sequences and an AmericanMorseAlphabetData resource.
## It has no access to scenario text, true_message, or TranscriptPaper.

const MARK_DOT_MAX_UNITS := 2.2
const MARK_DASH_MAX_UNITS := 4.5
const GAP_INTRA_MAX_UNITS := 1.5
const GAP_INTERNAL_MAX_UNITS := 2.5
const GAP_LETTER_MAX_UNITS := 5.4

static func _symbol_lookup(alphabet: AmericanMorseAlphabetData) -> Dictionary:
	var table := {}
	if alphabet == null:
		return table
	for entry in alphabet.entries:
		if entry == null or entry.sequence == null or entry.symbol.is_empty():
			continue
		var sig := _sequence_signature(entry.sequence.events)
		if not sig.is_empty() and not table.has(sig):
			table[sig] = entry.symbol
	return table

static func _sequence_signature(events: Array[MorseTimingEvent]) -> String:
	var parts := PackedStringArray()
	for ev in events:
		if ev == null:
			continue
		if ev.kind == MorseTimingEvent.Kind.MARK:
			parts.append("M%d" % _quantize_mark_units(float(ev.duration_units)))
		else:
			parts.append("G%d" % _quantize_intra_gap_units(float(ev.duration_units)))
	return "|".join(parts)

static func _quantize_mark_units(units: float) -> int:
	if units <= MARK_DOT_MAX_UNITS:
		return 1
	if units < MARK_DASH_MAX_UNITS:
		return 3
	return 6

static func _quantize_intra_gap_units(units: float) -> int:
	return 1 if units < GAP_INTRA_MAX_UNITS else 2

static func _render_mark_glyph(units: int) -> String:
	if units <= 1:
		return "·"
	if units >= 6:
		return "———"
	return "—"

## Decodes a sequence of TapeInkEvent objects into words, string text, and per-letter groups.
## Each group dictionary has {"marks": String, "letter": String}.
static func decode_events(events: Array[TapeInkEvent], alphabet: AmericanMorseAlphabetData) -> Dictionary:
	var lookup := _symbol_lookup(alphabet)
	var groups: Array[Dictionary] = []
	var words := PackedStringArray()
	var word := ""
	var token := {"signature": PackedStringArray(), "marks": "", "broken": false}
	for ev in events:
		if ev == null:
			continue
		if ev.kind == MorseTimingEvent.Kind.MARK:
			if not ev.is_complete or ev.interrupted:
				token.broken = true
				token.marks += TapeRegisterController.INCOMPLETE_MARK
				continue
			var units := _quantize_mark_units(ev.duration_units)
			token.signature.append("M%d" % units)
			token.marks += _render_mark_glyph(units)
		elif ev.duration_units >= GAP_INTERNAL_MAX_UNITS:
			word += _flush_token(token, lookup, groups)
			if ev.duration_units >= GAP_LETTER_MAX_UNITS and not word.is_empty():
				words.append(word)
				word = ""
		elif not token.signature.is_empty():
			var units := _quantize_intra_gap_units(ev.duration_units)
			token.signature.append("G%d" % units)
			# Double blanks distinguish an internal American Morse gap (e.g. C/O/R).
			token.marks += " " if units == 1 else "  "
	word += _flush_token(token, lookup, groups)
	if not word.is_empty():
		words.append(word)
	return {"words": words, "text": " ".join(words), "groups": groups}

static func _flush_token(token: Dictionary, lookup: Dictionary, groups: Array[Dictionary]) -> String:
	if token.signature.is_empty() and not token.broken:
		return ""
	var letter := "?" if token.broken else String(lookup.get("|".join(token.signature), "?"))
	groups.append({"marks": token.marks, "letter": letter})
	token.signature = PackedStringArray()
	token.marks = ""
	token.broken = false
	return letter

## Freeze the exposed strip when the paper is lifted; opening the reference
## card later must decode the same marks even if the wire has moved on.
static func snapshot_latest_fed_strip(register: TapeRegisterController, strip_number := 0) -> Dictionary:
	var latest_events: Array[TapeInkEvent] = []
	var fully_fed := false
	if register != null:
		for segment in register.get_segment_snapshots():
			if strip_number > 0 and segment.number != strip_number:
				continue
			var events: Array[TapeInkEvent] = segment.events
			# Feed is per strip; flattened counts cannot place a hidden suffix.
			var count := register._visible_event_count(segment)
			var sliced := events.slice(0, count)
			if not TapeRegisterController.count_word_groups(sliced).is_empty():
				latest_events = sliced
				fully_fed = count == events.size() and segment.complete and not segment.interrupted
	return {"events": latest_events, "fully_fed": fully_fed}

static func decode_fed_snapshot(strip: Dictionary, alphabet: AmericanMorseAlphabetData) -> Dictionary:
	var result := decode_events(strip.events, alphabet)
	result["fully_fed"] = strip.fully_fed and alphabet != null
	return result

static func decode_latest_fed_strip(
	register: TapeRegisterController,
	alphabet: AmericanMorseAlphabetData
) -> Dictionary:
	return decode_fed_snapshot(snapshot_latest_fed_strip(register), alphabet)
