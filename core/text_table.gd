class_name TextTable
extends RefCounted
## Three-language text table. Reads the CSV at runtime and registers one Translation per locale.

const PATH := "res://i18n/text.csv"
const LOCALES: PackedStringArray = ["zh_CN", "en", "ja"]
## System font families for the CJK columns, tried in order (macOS, Windows, Linux). Left to
## Godot's automatic fallback, macOS draws Chinese with PingFang HK, which has no glyph for
## simplified forms such as 远. A real licensed font replaces these later.
const CJK_FAMILIES: Dictionary = {
	"zh_CN": ["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Microsoft YaHei", "Noto Sans CJK SC",
		"Source Han Sans SC", "WenQuanYi Micro Hei"],
	"ja": ["Hiragino Sans", "Hiragino Kaku Gothic ProN", "Yu Gothic", "Meiryo", "Noto Sans CJK JP",
		"Source Han Sans JP"],
}

static var _installed: Array[String] = []
static var _fonts: Dictionary[String, Font] = {}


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


## The font for text in `locale` (matched to a column the way translations are, so zh_Hans_JP
## gets zh_CN): a SystemFont of the first CJK_FAMILIES entry that is installed as itself. Null
## for the other columns, or when none is installed: keep the theme font. Cached per column.
static func font_for(locale: String) -> Font:
	var column := _column_for(locale)
	if _fonts.has(column):
		return _fonts[column]
	var found: Font = null
	var families: Array = CJK_FAMILIES.get(column, [])
	for family: String in families:
		var font := SystemFont.new()
		font.font_names = PackedStringArray([family])
		# SystemFont takes the first face of a collection ("PingFang SC" gives PingFang HK) and
		# falls back to the theme font when the family is missing: accept only the family itself.
		var got := font.get_font_name()
		if got == family or got.begins_with(family + " "):
			found = font
			break
	_fonts[column] = found
	return found


## The LOCALES column the TranslationServer would pick for `locale`; "" when none matches.
static func _column_for(locale: String) -> String:
	var best := ""
	var best_score := 0
	for column: String in LOCALES:
		var score := TranslationServer.compare_locales(locale, column)
		if score > best_score:
			best = column
			best_score = score
	return best
