class_name TextPacing
extends RefCounted

const DIALOGUE_CHARS_PER_SEC := 36.0
const THOUGHT_CHARS_PER_SEC := 38.0

static func reading_seconds(text: String, min_seconds: float = 6.5, max_seconds: float = 13.0) -> float:
	return clampf(2.6 + float(text.length()) / 12.5, min_seconds, max_seconds)

static func reveal_seconds(text: String, rate: float = THOUGHT_CHARS_PER_SEC) -> float:
	return 0.0 if DisplayServer.get_name() == "headless" else float(text.length()) / rate
