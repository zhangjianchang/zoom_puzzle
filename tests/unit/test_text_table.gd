extends GutTest

const KEYS: PackedStringArray = [
	"ui.hint.button", "ui.hint.more", "ui.hint.none",
	"hint.sluice.where", "hint.sluice.1", "hint.sluice.2", "hint.sluice.3",
	"hint.view.where", "hint.view.1", "hint.view.2", "hint.view.3",
	"hint.gears.where", "hint.gears.1", "hint.gears.2", "hint.gears.3",
	"hint.bench.where", "hint.bench.1", "hint.bench.2", "hint.bench.3",
	"hint.knot.where", "hint.knot.1", "hint.knot.2", "hint.knot.3",
]

var _locale: String = ""


func before_all() -> void:
	_locale = TranslationServer.get_locale()
	TextTable.install()


func after_all() -> void:
	TranslationServer.set_locale(_locale)


func before_each() -> void:
	GameState.reset()
	TranslationServer.set_locale("zh_CN")


func test_header_and_locales() -> void:
	var table := TextTable.read()
	var got: Array = table.keys()
	got.sort()
	var want: Array = Array(TextTable.LOCALES)
	want.sort()
	assert_eq(got, want)


func test_every_key_in_every_language() -> void:
	var table := TextTable.read()
	for locale: String in TextTable.LOCALES:
		var rows: Dictionary = table[locale]
		var got: Array = rows.keys()
		got.sort()
		var want: Array = Array(KEYS)
		want.sort()
		assert_eq(got, want, "%s keys" % locale)
		assert_eq(got.size(), 23, "%s has no duplicates" % locale)
		for key: String in KEYS:
			var text: String = rows.get(key, "")
			assert_ne(text, "", "%s / %s empty" % [locale, key])
			assert_ne(text, key, "%s / %s untranslated" % [locale, key])


func test_chinese_matches_plan() -> void:
	var zh: Dictionary = TextTable.read()["zh_CN"]
	assert_eq(zh["ui.hint.button"], "提示")
	assert_eq(zh["hint.knot.3"], "拨盘转 9 格，再按中心的节疤芯。")
	assert_eq(zh["hint.view.3"], "把船拖到水渠中间稍微偏右的地方。")


func test_install_translates_and_is_idempotent() -> void:
	TextTable.install()
	TextTable.install()
	TranslationServer.set_locale("zh_CN")
	assert_eq(tr("ui.hint.more"), "再提示一点")
	for locale: String in ["en", "ja"]:
		TranslationServer.set_locale(locale)
		var text := tr("ui.hint.more")
		assert_ne(text, "")
		assert_ne(text, "ui.hint.more")
	var loaded := TranslationServer.get_loaded_locales()
	for locale: String in TextTable.LOCALES:
		assert_eq(loaded.count(locale), 1, "%s loaded once" % locale)


func test_csv_exported_as_is() -> void:
	var text := FileAccess.get_file_as_string("res://i18n/text.csv.import")
	assert_true(text.contains('importer="keep"'))
	var dir := DirAccess.open("res://i18n")
	var stray: PackedStringArray = []
	for f in dir.get_files():
		if f.ends_with(".translation"):
			stray.append(f)
	assert_eq(stray.size(), 0, "no .translation files: %s" % str(stray))


## True when `font_name` (e.g. "Hiragino Sans GB W3") is one of `families` rather than another
## face of the same collection or the theme font that SystemFont falls back to.
func _is_listed(font_name: String, families: Array) -> bool:
	for family: String in families:
		if font_name == family or font_name.begins_with(family + " "):
			return true
	return false


func test_cjk_font_covers_every_line() -> void:
	# has_char only looks at the face itself: the built-in theme font has no Han glyphs.
	assert_false(ThemeDB.fallback_font.has_char("远".unicode_at(0)))
	var table := TextTable.read()
	for locale: String in ["zh_CN", "ja"]:
		var font := TextTable.font_for(locale)
		if font == null:
			pending("no CJK system font for %s" % locale)
			continue
		var font_name := font.get_font_name()
		assert_true(_is_listed(font_name, TextTable.CJK_FAMILIES[locale]), "%s resolved to %s" % [locale, font_name])
		var missing := PackedStringArray()
		var rows: Dictionary = table[locale]
		for key: String in rows:
			var text: String = rows[key]
			for i: int in text.length():
				if not font.has_char(text.unicode_at(i)):
					missing.append("%s in %s" % [text[i], key])
		assert_eq(missing, PackedStringArray(), "%s lacks glyphs" % font_name)


func test_font_for_matches_locales_like_translations() -> void:
	assert_same(TextTable.font_for("zh_Hans_JP"), TextTable.font_for("zh_CN"))
	assert_same(TextTable.font_for("zh"), TextTable.font_for("zh_CN"))
	assert_same(TextTable.font_for("ja_JP"), TextTable.font_for("ja"))
	assert_null(TextTable.font_for("en"))
	assert_null(TextTable.font_for("en_US"))
	assert_null(TextTable.font_for("fr_FR"))
