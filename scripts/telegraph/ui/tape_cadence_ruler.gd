extends RefCounted

## The ruler reads only the exposed ink's timing groups, never a telegram string.
static func latest_fed_counts(register: TapeRegisterController) -> PackedInt32Array:
	if register == null:
		return PackedInt32Array()
	var fed_left := register.get_fed_record().size()
	var latest := PackedInt32Array()
	for segment in register.get_segment_snapshots():
		if fed_left == 0:
			break
		var events: Array[TapeInkEvent] = segment["events"]
		var count := mini(fed_left, events.size())
		fed_left -= count
		var groups := TapeRegisterController.count_word_groups(events.slice(0, count))
		if not groups.is_empty():
			latest = groups
	return latest

static func format_groups(counts: PackedInt32Array) -> String:
	if counts.is_empty():
		return ""
	var digits := PackedStringArray()
	for group in counts:
		digits.append("[ %d ]" % group)
	return GameLocale.pick("СЧЁТЧИК ГРУПП · ПОСЛЕДНЯЯ ПОЛОСА", "MARK-GROUP COUNTER · LATEST STRIP") \
		+ "     " + "   ".join(digits)
