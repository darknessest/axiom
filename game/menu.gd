extends CanvasLayer

## Camera remains live under this overlay. All controls share one hit map,
## independent of whether selection comes from a thumb, mouse or controller.
signal action(id: String)

var completed: Array = []

const WHITE := Color("fbfaf5")
const MUTED := Color("c2c6c6")
const RED := Color("ff422c")
const RULE := Color("ffffff3d")
const CHAPTERS := ["IMPULSE", "INVERSION", "RESONANCE", "MEASURE", "RADIANCE", "SYNTHESIS"]
const BINDINGS := [
	["Movement", "Left thumb", "W A S D", "Left stick"],
	["Look", "Right swipe", "Mouse", "Right stick"],
	["Jump", "Jump", "Space", "A"],
	["Interact", "Use", "E  /  Left click", "X"],
	["Choose law", "Tap a scope", "1 – 3  /  Wheel", "LB  /  RB"],
	["Apply law", "Apply", "F  /  Right click", "RT"],
	["Hint", "?", "H", "Y"],
	["Reset chamber", "Circular arrow", "R", "D-pad down"],
	["Pause", "Pause", "Esc", "Start"],
]

var _draw := Control.new()
var _font: Font
var _head := FontVariation.new()
var _caps := FontVariation.new()
var _shade := GradientTexture1D.new()
var _screen := Rect2()
var _bounds := Vector2(960, 438)
var _mode := "start"
var _return_mode := "start"
var _current := 0
var _titles: Array = []
var _music := true
var _focus := 0
var _buttons: Array[String] = []
var _targets: Array[Rect2] = []
var _press := -1
var _finger := -1
var _axis_x := 0
var _axis_y := 0
var _pad := false

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_draw)
	_font = ThemeDB.fallback_font.duplicate()
	if _font is FontFile:
		_font.oversampling = 2.5
	_caps.base_font = _font
	_caps.spacing_glyph = 2
	_head.base_font = _font
	_head.variation_embolden = 0.65
	_head.spacing_glyph = 1
	_shade.gradient = Gradient.new()
	_shade.gradient.offsets = PackedFloat32Array([0.0, 0.23, 0.55, 1.0])
	_shade.gradient.colors = PackedColorArray([
		Color("0a0c0ff7"), Color("090b0ece"), Color("0b0d1020"), Color("1013160b")])
	_draw.draw.connect(_render)
	get_viewport().size_changed.connect(_layout)
	_layout()
	visible = false

func show_menu(mode: String, current: int, _unlocked: int, titles: Array, music: bool) -> void:
	_current = current
	_titles = titles
	_music = music
	_pad = not Input.get_connected_joypads().is_empty()
	visible = true
	_set_mode(mode)

func _layout() -> void:
	var area := get_viewport().get_visible_rect()
	var safe := area
	if OS.has_feature("mobile"):
		var pixels := Rect2(DisplayServer.get_display_safe_area())
		if pixels.has_area():
			var inner := area.intersection(get_viewport().get_screen_transform().affine_inverse() * pixels)
			if inner.has_area():
				safe = inner
	var unit := minf(safe.size.x / 960.0, safe.size.y / 438.0)
	if unit <= 0.0:
		return
	offset = safe.position
	scale = Vector2.ONE * unit
	_bounds = safe.size / unit
	_screen = Rect2((area.position - offset) / unit, area.size / unit)
	_build_targets()
	_draw.queue_redraw()

func _set_mode(mode: String) -> void:
	_mode = mode
	_focus = _current if mode == "levels" else 0
	_press = -1
	_finger = -1
	_build_targets()
	_draw.queue_redraw()

func _origin() -> Vector2:
	return Vector2(48, (_bounds.y - 438) * 0.5)

func _target(id: String, box: Rect2) -> void:
	_buttons.append(id)
	_targets.append(box)

func _build_targets() -> void:
	_buttons.clear()
	_targets.clear()
	var o := _origin()
	if _mode in ["levels", "controls"]:
		if _mode == "levels":
			var cell := (_bounds.x - 96 - 164) / 3.0
			for i in _titles.size():
				var p := o + Vector2(164 + cell * (i % 3), 91 + floori(i / 3.0) * 52)
				_target("level%d" % i, Rect2(p, Vector2(cell - 5, 47)))
		_target("back", Rect2(_bounds.x - 155, o.y + 21, 107, 50))
		return
	var main := "next" if _mode == "clear" else ("level0" if _mode == "end" else "play")
	_target(main, Rect2(o + Vector2(0, 200), Vector2(278, 51)))
	_target("levels", Rect2(o + Vector2(0, 255), Vector2(278, 47)))
	if _mode != "start":
		_target("restart", Rect2(o + Vector2(0, 303), Vector2(278, 47)))
	_target("controls", Rect2(o + Vector2(0, 363), Vector2(129, 50)))
	_target("music", Rect2(o + Vector2(137, 363), Vector2(141, 50)))

func _select() -> void:
	var id := _buttons[_focus]
	match id:
		"levels", "controls":
			_return_mode = _mode
			_set_mode(id)
		"back":
			_back()
		"music":
			_music = not _music
			_draw.queue_redraw()
			action.emit(id)
		_:
			action.emit(id)

func _back() -> void:
	if _mode in ["levels", "controls"]:
		var id := _mode
		_set_mode(_return_mode)
		_focus = maxi(_buttons.find(id), 0)
	elif _mode == "pause":
		action.emit("play")

func _move(x: int, y: int) -> void:
	var n := _targets.size()
	if _mode == "levels":
		var last := n - 1
		if _focus == last:
			_focus = 2 if y > 0 else last - 1
		elif y != 0:
			var dest := _focus + 3 * y
			_focus = last if dest < 0 or dest >= last else dest
		else:
			_focus = posmod(_focus + x, n)
	else:
		_focus = posmod(_focus + x + y, n)
	_draw.queue_redraw()

func _pointer(point: Vector2, down: bool, hover := false) -> void:
	var p := (point - offset) / scale
	var hit := -1
	for i in _targets.size():
		if _targets[i].has_point(p):
			hit = i
			break
	if hit != -1 and hit != _focus:
		_focus = hit
		_draw.queue_redraw()
	if hover:
		return
	if down:
		_press = hit
	else:
		var submit := hit != -1 and hit == _press
		_press = -1
		if submit:
			_select()

func _input(event: InputEvent) -> void:
	if not visible or _titles.is_empty():
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger < 0:
			_finger = event.index
			_pointer(event.position, true)
		elif event.index == _finger and not event.pressed:
			_finger = -1
			if not event.canceled:
				_pointer(event.position, false)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pointer(event.position, event.pressed)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_pointer(event.position, false, true)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_BACKSPACE: _back()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _select()
			KEY_LEFT, KEY_A: _move(-1, 0)
			KEY_RIGHT, KEY_D: _move(1, 0)
			KEY_UP, KEY_W: _move(0, -1)
			KEY_DOWN, KEY_S, KEY_TAB: _move(0, 1)
	elif event is InputEventJoypadButton and event.pressed:
		_pad = true
		match event.button_index:
			JOY_BUTTON_A: _select()
			JOY_BUTTON_B: _back()
			JOY_BUTTON_START:
				if _mode == "pause": _back()
				elif _mode == "start": action.emit("play")
			JOY_BUTTON_DPAD_LEFT: _move(-1, 0)
			JOY_BUTTON_DPAD_RIGHT: _move(1, 0)
			JOY_BUTTON_DPAD_UP: _move(0, -1)
			JOY_BUTTON_DPAD_DOWN: _move(0, 1)
	elif event is InputEventJoypadMotion:
		var value := int(signf(event.axis_value)) if absf(event.axis_value) > 0.56 else 0
		if event.axis == JOY_AXIS_LEFT_X:
			if value and _axis_x != value: _move(value, 0)
			if value or absf(event.axis_value) < 0.25: _axis_x = value
		if event.axis == JOY_AXIS_LEFT_Y:
			if value and _axis_y != value: _move(0, value)
			if value or absf(event.axis_value) < 0.25: _axis_y = value
	else:
		return
	get_viewport().set_input_as_handled()

func _text(content: String, point: Vector2, size: int, color: Color, font: Font = null, max_width := 0.0) -> void:
	if font == null:
		font = _font
	if max_width:
		var w := font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		if w > max_width:
			size = maxi(10, int(size * max_width / w))
	_draw.draw_string(font, point.round(), content, HORIZONTAL_ALIGNMENT_LEFT, max_width if max_width else -1, size, color)

func _line(a: Vector2, b: Vector2, c: Color, width := 1.0) -> void:
	_draw.draw_line(a, b, c, width, true)

func _mark(p: Vector2) -> void:
	# Two interlocking wedges form the Institute monogram.
	_draw.draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, 21), p + Vector2(11, 0), p + Vector2(18, 0), p + Vector2(7, 21)]), RED)
	_draw.draw_colored_polygon(PackedVector2Array([
		p + Vector2(11, 21), p + Vector2(18.5, 7), p + Vector2(26, 21)]), RED)
	_text("INSTITUTE OF NECESSARY TRUTHS", p + Vector2(39, 15), 11, WHITE, _caps)

func _arrow(p: Vector2, direction: int, c: Color) -> void:
	var tail := Vector2(-direction * 17, 0)
	_line(p + tail, p, c, 2)
	_draw.draw_polyline(PackedVector2Array([
		p + Vector2(-direction * 7, -7), p, p + Vector2(-direction * 7, 7)]), c, 2, true)

func _render() -> void:
	if not visible or _titles.is_empty():
		return
	if _mode in ["levels", "controls"]:
		_draw.draw_rect(_screen, Color("0b0d10ee"))
		_render_panel()
		return
	_draw.draw_texture_rect(_shade, _screen, false)
	var o := _origin()
	_mark(o + Vector2(0, 28))
	var heading: String = {"start": "AXIOM", "pause": "PAUSED", "clear": "SOLVED", "end": "Q.E.D."}[_mode]
	_text(heading, o + Vector2(-4, 130), 80, WHITE, _head, 360)
	var chamber := "%02d   /   %s" % [_current + 1, str(_titles[_current]).to_upper()]
	if _mode == "end":
		chamber = "END OF STUDY"
	_text(chamber, o + Vector2(1, 169), 13, WHITE, _caps, 325)
	for i in _buttons.size():
		var box := _targets[i]
		var p := box.position
		var focused := i == _focus
		var id := _buttons[i]
		if focused:
			_draw.draw_rect(box, RED)
		if id == "controls" or id == "music":
			var label := "CONTROLS" if id == "controls" else ("MUSIC  ON" if _music else "MUSIC  OFF")
			_text(label, p + Vector2(17, 30), 11, WHITE if focused else MUTED, _caps)
		else:
			var label: String = {"play": "Resume" if _mode == "pause" else ("Continue" if _current else "Begin"),
				"level0": "Begin again", "restart": "Restart chamber", "next": "Next chamber", "levels": "Chambers"}[id]
			_text(label, p + Vector2(17, 32 if i == 0 else 30), 18, WHITE, _head)
			if focused:
				_arrow(p + Vector2(257, box.size.y / 2), 1, WHITE)
			else:
				_line(p + Vector2(0, box.size.y), box.end, RULE)
	if _pad:
		_text("A   SELECT", Vector2(_bounds.x - 150, _bounds.y - 37), 12, WHITE, _caps)

func _render_panel() -> void:
	var o := _origin()
	var levels := _mode == "levels"
	_text("Chambers" if levels else "Controls", o + Vector2(0, 57), 35, WHITE, _head)
	var back := _targets.back() as Rect2
	if _focus == _targets.size() - 1:
		_draw.draw_rect(back, RED)
	_arrow(back.position + Vector2(16, 25), -1, WHITE)
	_text("BACK", back.position + Vector2(46, 30), 13, WHITE, _caps)
	if levels:
		for chapter in 6:
			var p := o + Vector2(0, 91 + 52 * chapter)
			_text("%02d" % (chapter + 1), p + Vector2(0, 28), 12, RED, _head)
			_text(CHAPTERS[chapter], p + Vector2(29, 28), 12, WHITE, _caps)
		for i in _titles.size():
			var box := _targets[i]
			var p := box.position
			_draw.draw_rect(box, RED if _focus == i else Color("ffffff15"))
			_text("%02d" % (i + 1), p + Vector2(12, 29), 13, WHITE if _focus == i else MUTED)
			_text(_titles[i], p + Vector2(42, 29), 15, WHITE, _font, box.size.x - 78)
			var mark := box.end - Vector2(17, 24)
			if i in completed:
				_draw.draw_polyline(PackedVector2Array([mark + Vector2(-5, 0), mark + Vector2(-1, 4), mark + Vector2(6, -4)]), WHITE, 1.7, true)
			elif i == _current:
				_draw.draw_circle(mark, 4, WHITE, true, -1, true)
	else:
		var w := (_bounds.x - 96.0) / 4.0
		for j in 4:
			_text(["ACTION", "TOUCH", "KEYBOARD", "CONTROLLER"][j], o + Vector2(w * j, 103), 12, RED, _caps)
		for i in BINDINGS.size():
			var p := o + Vector2(0, 115 + i * 33)
			_line(p, p + Vector2(w * 4, 0), RULE)
			for j in 4:
				_text(BINDINGS[i][j], p + Vector2(w * j, 23), 15, WHITE if j == 0 else MUTED)

		_text("Godot Engine   ·   https://godotengine.org/license", o + Vector2(0, 435), 11, MUTED)
