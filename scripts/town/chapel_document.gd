extends Resource

@export var title_ru: String
@export var title_en: String
@export_multiline var body_ru: String
@export_multiline var body_en: String

func open_in(viewer: DocumentViewer, fact: StringName) -> void:
	viewer.open_document(String(fact), GameLocale.pick(title_ru, title_en), GameLocale.pick(body_ru, body_en),
		GameLocale.pick("[E / Esc] Отложить", "[E / Esc] Put away"))
