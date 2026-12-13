class_name HintPanel
extends CanvasLayer
## The "hint" button in the bottom-right corner and the panel above it. The panel names where
## to go for the puzzle HintService picks, then reveals its hints one level at a time. Reading
## hints only writes `hint.<id>.level`. Button and panel swallow their clicks so nothing
## underneath (a portal, a draggable) gets them. Graybox look; art pass may reskin.
##
## Whenever the open panel names where to go, it also guides there: the portal to click next in
## the current frame glows (or SolveCue lights the "zoom out" edges), step by step, until the
## player reaches the puzzle's frame or another puzzle takes over (with the panel open, guidance
## then moves on to that one). Closing the panel does not stop it. When the same puzzle stays
## unsolved for STUCK_SEC with the panel shut, the button pulses until the panel is opened (never
## for an optional puzzle, and the clock waits while the window is unfocused).

const MARGIN := 24.0
const BUTTON_SIZE := Vector2(160, 64)
const GAP := 16.0
const PANEL_WIDTH := 760.0
const FONT_SIZE := 28
const BACKDROP := Color(0.08, 0.07, 0.06, 0.85)
const WARM_WHITE := Color(1.0, 0.95, 0.86)
const PADDING := 24.0
const LINE_SPACING := 16
## Seconds on the same unsolved puzzle with the panel shut before the button pulses.
const STUCK_SEC := 300.0
const PULSE_SEC := 1.6
## Peak brightness (modulate) of the stuck pulse; it swings between 1 and this.
const PULSE_BRIGHT := 1.8

@export var service: HintService
@export var nav: ZoomNavigator
## Lights the "zoom out" edges when the next step of the guidance is the outer frame.
@export var cue: SolveCue
## The settings-menu switch for the stuck pulse ("hint flashing"), on by default.
@export var pulse_when_stuck: bool = true

var _button: Button
var _panel: PanelContainer
var _lines: VBoxContainer
var _more: Button
## The puzzle being guided to (null: no guidance) and the portal lit for its current step.
## Portal nodes can be freed or reused when frames change: check before touching it.
var _guide: PuzzleDef = null
var _glow: ZoomPortal = null
var _stuck_id: StringName = &""
var _stuck_sec := 0.0
var _pulsing := false
var _pulse_t := 0.0
## False while the game window is not the focused application: the stuck clock waits.
var _focused := true


func _ready() -> void:
	# Main installs the text table in its own _ready, which runs after its children's; the
	# caption below needs it now. install() is idempotent.
	TextTable.install()
	_button = Button.new()
	_button.name = "HintButton"
	_button.text = tr("ui.hint.button")
	_button.add_theme_font_size_override("font_size", FONT_SIZE)
	_button.custom_minimum_size = BUTTON_SIZE
	_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_button.mouse_force_pass_scroll_events = false  # STOP alone lets the wheel through
	_button.focus_mode = Control.FOCUS_NONE  # Space/Enter must not re-fire it after a click
	_pin_bottom_right(_button, Rect2(-MARGIN - BUTTON_SIZE.x, -MARGIN - BUTTON_SIZE.y, BUTTON_SIZE.x, BUTTON_SIZE.y))
	_button.pressed.connect(toggle)
	add_child(_button)

	_panel = PanelContainer.new()
	_panel.name = "Box"
	var style := StyleBoxFlat.new()
	style.bg_color = BACKDROP
	style.set_corner_radius_all(8)
	style.set_content_margin_all(PADDING)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.mouse_force_pass_scroll_events = false
	# Zero height in the offsets: the panel takes its content's height and grows upward.
	var bottom := -MARGIN - BUTTON_SIZE.y - GAP
	_pin_bottom_right(_panel, Rect2(-MARGIN - PANEL_WIDTH, bottom, PANEL_WIDTH, 0.0))
	_panel.visible = false
	add_child(_panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", LINE_SPACING)
	_panel.add_child(column)
	_lines = VBoxContainer.new()
	_lines.name = "Lines"
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_theme_constant_override("separation", LINE_SPACING)
	column.add_child(_lines)
	_more = Button.new()
	_more.name = "More"
	_more.text = tr("ui.hint.more")
	_more.add_theme_font_size_override("font_size", FONT_SIZE)
	_more.mouse_filter = Control.MOUSE_FILTER_STOP
	_more.focus_mode = Control.FOCUS_NONE
	_more.size_flags_horizontal = Control.SIZE_SHRINK_END
	_more.pressed.connect(more)
	column.add_child(_more)

	var font := TextTable.font_for(TranslationServer.get_locale())
	if font != null:
		var theme := Theme.new()
		theme.default_font = font
		_button.theme = theme
		_panel.theme = theme

	GameState.flag_changed.connect(_on_flag_changed)
	nav.transition_started.connect(_on_transition_started)
	nav.transition_finished.connect(_on_transition_finished)


func hint_button() -> Button:
	return _button


func more_button() -> Button:
	return _more


func is_open() -> bool:
	return _panel.visible


## Shows the panel. When it names where to go, guidance to that puzzle starts (or its current
## step is lit again); opening also stops the stuck pulse and restarts its clock.
func open() -> void:
	_panel.visible = true
	_stuck_sec = 0.0
	_set_pulsing(false)
	_stop_guiding()  # _refresh starts it afresh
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


## Id of the puzzle the glow is leading to, &"" when not guiding.
func guiding() -> StringName:
	return _guide.id if _guide != null else &""


func is_pulsing() -> bool:
	return _pulsing


## The panel's text lines, already translated, top to bottom; empty while closed.
func shown_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if not is_open():
		return out
	for child: Node in _lines.get_children():
		out.append((child as Label).text)
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


## The stuck clock: restarts whenever the current puzzle changes or the panel is open, and
## does not run while there is no puzzle left, the puzzle is optional, or the window is unfocused.
func _process(delta: float) -> void:
	var p := service.current()
	var id: StringName = p.id if p != null else &""
	if id != _stuck_id or is_open():
		_stuck_id = id
		_stuck_sec = 0.0
	elif p != null and not p.optional and _focused:
		_stuck_sec += delta
	_set_pulsing(pulse_when_stuck and p != null and _stuck_sec >= STUCK_SEC)
	if _pulsing:
		_pulse_t += delta
		var v := lerpf(1.0, PULSE_BRIGHT, 0.5 - 0.5 * cos(_pulse_t * TAU / PULSE_SEC))
		_button.modulate = Color(v, v, v)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_H:
		toggle()
		get_viewport().set_input_as_handled()


## Rebuilds the lines for the current puzzle: the where-line when the player is elsewhere,
## then every revealed level. Standing in the puzzle's frame with nothing revealed yet
## reveals the first level. Called while the panel is open, so a puzzle other than the guided
## one restarts guidance, as open() does: to it when the where-line is shown, else none.
func _refresh() -> void:
	var keys: PackedStringArray = []
	var p := service.current()
	if p == null:
		keys.append("ui.hint.none")
	else:
		if _is_away_from(p):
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
	if p != _guide:
		if _is_away_from(p):
			_guide = p
			_light_step()
		else:
			_stop_guiding()


## True when `p` is a puzzle outside the current frame (the panel shows its where-line).
func _is_away_from(p: PuzzleDef) -> bool:
	return p != null and nav.current_id() != p.frame


## Lights the next step toward the guided puzzle: its portal in the current frame, or the
## "zoom out" edges. Nothing when there is no way from here.
func _light_step() -> void:
	_unlight()
	var step := service.step_toward(_guide)
	if step == HintRoute.OUT:
		if cue != null:
			cue.cue_out()
	elif step != &"":
		var frame := nav.current_frame()
		var door: ZoomPortal = frame.get_portal(step) if frame != null else null
		if door != null:
			door.set_hint_glow(true)
			_glow = door


func _unlight() -> void:
	if is_instance_valid(_glow):
		_glow.set_hint_glow(false)
	_glow = null


## The "zoom out" edges are left to SolveCue, which clears them once the player changes frame.
func _stop_guiding() -> void:
	_unlight()
	_guide = null


func _set_pulsing(on: bool) -> void:
	if on == _pulsing:
		return
	_pulsing = on
	_pulse_t = 0.0
	_button.modulate = Color.WHITE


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


## The lit portal belongs to the frame being left (it becomes the outer, an inner or is freed).
func _on_transition_started(_kind: StringName) -> void:
	_unlight()


## Guidance first: an open panel's refresh may then start it toward another puzzle.
func _on_transition_finished(_current: StringName) -> void:
	if _guide != null:
		if nav.current_id() == _guide.frame or service.current() != _guide:
			_stop_guiding()
		else:
			_light_step()
	if is_open():
		_refresh()
