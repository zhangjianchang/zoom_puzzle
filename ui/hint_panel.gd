class_name HintPanel
extends CanvasLayer
## The "hint" button in the bottom-right corner and the panel above it. The panel names where
## to go for the puzzle HintService picks, then reveals its hints one level at a time. Reading
## hints only writes `hint.<id>.level`. Button and panel swallow their clicks so nothing
## underneath (a portal, a draggable) gets them. Graybox look; art pass may reskin.

const MARGIN := 24.0
const BUTTON_SIZE := Vector2(160, 64)
const GAP := 16.0
const PANEL_WIDTH := 760.0
const FONT_SIZE := 28
const BACKDROP := Color(0.08, 0.07, 0.06, 0.85)
const WARM_WHITE := Color(1.0, 0.95, 0.86)
const PADDING := 24.0
const LINE_SPACING := 16

@export var service: HintService
@export var nav: ZoomNavigator

var _button: Button
var _panel: PanelContainer
var _lines: VBoxContainer
var _more: Button


func _ready() -> void:
	# Main installs the text table in its own _ready, which runs after its children's; the
	# caption below needs it now. install() is idempotent.
	TextTable.install()
	_button = Button.new()
	_button.text = tr("ui.hint.button")
	_button.add_theme_font_size_override("font_size", FONT_SIZE)
	_button.custom_minimum_size = BUTTON_SIZE
	_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_pin_bottom_right(_button, Rect2(-MARGIN - BUTTON_SIZE.x, -MARGIN - BUTTON_SIZE.y, BUTTON_SIZE.x, BUTTON_SIZE.y))
	_button.pressed.connect(toggle)
	add_child(_button)

	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = BACKDROP
	style.set_corner_radius_all(8)
	style.set_content_margin_all(PADDING)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	# Zero height in the offsets: the panel takes its content's height and grows upward.
	var bottom := -MARGIN - BUTTON_SIZE.y - GAP
	_pin_bottom_right(_panel, Rect2(-MARGIN - PANEL_WIDTH, bottom, PANEL_WIDTH, 0.0))
	_panel.visible = false
	add_child(_panel)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", LINE_SPACING)
	_panel.add_child(column)
	_lines = VBoxContainer.new()
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_theme_constant_override("separation", LINE_SPACING)
	column.add_child(_lines)
	_more = Button.new()
	_more.text = tr("ui.hint.more")
	_more.add_theme_font_size_override("font_size", FONT_SIZE)
	_more.mouse_filter = Control.MOUSE_FILTER_STOP
	_more.size_flags_horizontal = Control.SIZE_SHRINK_END
	_more.pressed.connect(more)
	column.add_child(_more)

	GameState.flag_changed.connect(_on_flag_changed)
	nav.transition_finished.connect(_on_transition_finished)


func hint_button() -> Button:
	return _button


func more_button() -> Button:
	return _more


func is_open() -> bool:
	return _panel.visible


func open() -> void:
	_panel.visible = true
	_refresh()


func close() -> void:
	_panel.visible = false


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


## Reveals one more level of the current puzzle's hints.
func more() -> void:
	var p := service.current()
	if p == null:
		return
	p.reveal_next()
	_refresh()


## The panel's text lines, already translated, top to bottom; empty while closed.
func shown_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if not is_open():
		return out
	for child: Node in _lines.get_children():
		out.append((child as Label).text)
	return out


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_H:
		toggle()
		get_viewport().set_input_as_handled()


## Rebuilds the lines for the current puzzle: the where-line when the player is elsewhere,
## then every revealed level. Standing in the puzzle's frame with nothing revealed yet
## reveals the first level.
func _refresh() -> void:
	var keys: PackedStringArray = []
	var p := service.current()
	if p == null:
		keys.append("ui.hint.none")
	else:
		if nav.current_id() != p.frame:
			keys.append(p.where_key)
		elif p.revealed() == 0:
			p.reveal_next()
		keys.append_array(p.hint_keys.slice(0, p.revealed()))
	_more.visible = p != null and p.revealed() < PuzzleDef.MAX_LEVEL
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	for key: String in keys:
		_lines.add_child(_line(tr(key)))


func _line(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", WARM_WHITE)
	return label


## Anchors `c` to the bottom-right corner with `r` as offsets from it, growing up and left.
func _pin_bottom_right(c: Control, r: Rect2) -> void:
	c.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.end.x
	c.offset_bottom = r.end.y


## Hint flags are this panel's own writes; anything else (a solve) may change the puzzle.
func _on_flag_changed(key: StringName, _value: Variant) -> void:
	if is_open() and not String(key).begins_with("hint."):
		_refresh()


func _on_transition_finished(_current: StringName) -> void:
	if is_open():
		_refresh()
