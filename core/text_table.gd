class_name TextTable
extends RefCounted
## Three-language text table. Reads the CSV at runtime and registers one Translation per locale.

const PATH := "res://i18n/text.csv"
const LOCALES: PackedStringArray = ["zh_CN", "en", "ja"]

static var _installed: Array[String] = []


## Returns {locale: {key: text}}; column 0 of the header is "keys", the rest follow LOCALES.
static func read(path: String = PATH) -> Dictionary:
	var out: Dictionary = {}
	for locale: String in LOCALES:
		out[locale] = {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("TextTable: cannot open %s" % path)
		return out
	file.get_csv_line() # header
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 1 + LOCALES.size() or row[0].is_empty():
			continue
		for i in LOCALES.size():
			var rows: Dictionary = out[LOCALES[i]]
			rows[row[0]] = row[i + 1]
	return out


## Adds one Translation per locale to the TranslationServer. A second call for the same path does nothing.
static func install(path: String = PATH) -> void:
	if _installed.has(path):
		return
	_installed.append(path)
	var table := read(path)
	for locale: String in LOCALES:
		var translation := Translation.new()
		translation.locale = locale
		var rows: Dictionary = table[locale]
		for key: String in rows:
			translation.add_message(key, rows[key] as String)
		TranslationServer.add_translation(translation)
