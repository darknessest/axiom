extends CanvasLayer

## Camera remains live under this overlay. All controls share one hit map,
## independent of whether selection comes from a thumb, mouse or controller.
signal action(id: String)

var completed: Array = []
var in_hall:=false
var sensitivity := 1.0

const Glyphs := preload("res://game/glyphs.gd")
const WHITE := Color("fbfaf5")
const MUTED := Color("c2c6c6")
const RED := Color("ff422c")
const RULE := Color("ffffff3d")
const PAGE_SIZE := 15
const SENSITIVITY_MIN := 0.4
const SENSITIVITY_MAX := 2.0
enum Device { TOUCH, KEYS, PAD }
# Only the requested control guide shows labels. Reuse the actual HUD glyphs.
const BINDINGS := [
	["move", "Move", "Left thumb", "W A S D", "Left stick"],
	["look", "Look", "Right swipe", "Mouse", "Right stick"],
	["jump", "Jump", "", "Space", "A"],
	["choose", "Select", "Tap a symbol", "1 – 3  /  Wheel", "LB  /  RB"],
	["apply", "Toggle", "", "F  /  Right click", "RT"],
	["use", "Interact", "", "E  /  Left click", "X"],
	["hint", "Hint", "", "H", "Y"],
	["restart", "Restart", "", "R", "D-pad down"],
	["pause", "Pause", "", "Esc", "Start"],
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
var _device := Device.KEYS
var _page := 0
var _touch_start := Vector2.ZERO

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
	_device = Device.TOUCH if OS.has_feature("mobile") else Device.KEYS
	if not Input.get_connected_joypads().is_empty():
		_device = Device.PAD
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
	_page = floori(_current / float(PAGE_SIZE)) if mode == "levels" else 0
	_focus = _current % PAGE_SIZE if mode == "levels" else 0
	_press = -1
	_finger = -1
	_build_targets()
	if mode == "controls":
		_focus = _buttons.find("back")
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
			var cell := (_bounds.x - 96) / 3.0
			for i in _page_count():
				var p := o + Vector2(cell * (i % 3), 86 + floori(i / 3.0) * 65)
				_target("level%d" % (_page * PAGE_SIZE + i), Rect2(p, Vector2(cell - 5, 60)))
			if _pages() > 1:
				_target("prev_page", Rect2(_bounds.x - 375, o.y + 21, 54, 50))
				_target("next_page", Rect2(_bounds.x - 238, o.y + 21, 54, 50))
		else:
			_target("slower", Rect2(_bounds.x - 553, o.y + 21, 54, 50))
			_target("faster", Rect2(_bounds.x - 238, o.y + 21, 54, 50))
		_target("back", Rect2(_bounds.x - 155, o.y + 21, 107, 50))
		return
	var main := "next" if _mode == "clear" else ("level0" if _mode == "end" else "play")
	_target(main, Rect2(o + Vector2(0, 200), Vector2(278, 51)))
	_target("levels", Rect2(o + Vector2(0, 255), Vector2(278, 47)))
	if _mode != "start":
		_target("restart", Rect2(o + Vector2(0, 303), Vector2(278, 47)))
	_target("controls", Rect2(o + Vector2(0, 363), Vector2(55, 50)))
	_target("music", Rect2(o + Vector2(62, 363), Vector2(55, 50)))
	if not in_hall and _mode in ["pause","start"]:
		_target("atrium",Rect2(o+Vector2(123,363),Vector2(155,50)))

func _pages() -> int:
	return ceili(_titles.size() / float(PAGE_SIZE))

func _page_count() -> int:
	return mini(PAGE_SIZE, _titles.size() - _page * PAGE_SIZE)

func _page_by(step: int) -> void:
	if _mode != "levels" or _pages() <= 1:
		return
	var current_cell := _focus if _focus < _page_count() else 0
	_page = posmod(_page + step, _pages())
	_focus = mini(current_cell, _page_count() - 1)
	_press = -1
	_build_targets()
	_draw.queue_redraw()

func _adjust(step: int) -> void:
	var value := clampf(snappedf(sensitivity + 0.1 * step, 0.1), SENSITIVITY_MIN, SENSITIVITY_MAX)
	if not is_equal_approx(value, sensitivity):
		sensitivity = value
		_draw.queue_redraw()
		action.emit("sensitivity")

func _select() -> void:
	var id := _buttons[_focus]
	match id:
		"levels", "controls":
			_return_mode = _mode
			_set_mode(id)
		"back":
			_back()
		"prev_page", "next_page":
			_page_by(1 if id == "next_page" else -1)
		"slower", "faster":
			_adjust(1 if id == "faster" else -1)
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
		var cells := _page_count()
		var header_count := n - cells
		if _focus >= cells:
			if y != 0:
				var col := 2 if header_count == 1 else _focus - cells
				_focus = mini(cells - 1, col) if y > 0 else maxi(0, cells - 3 + col)
			else:
				_focus = cells + posmod(_focus - cells + x, header_count)
		elif y != 0:
			var dest := _focus + 3 * y
			_focus = cells + (_focus % header_count) if dest < 0 or dest >= cells else dest
		else:
			_focus = posmod(_focus + x, cells)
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

func _guide_for(device: Device) -> void:
	if device != _device:
		_device = device
		if _mode == "controls":
			_draw.queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible or _titles.is_empty():
		return
	if event is InputEventScreenTouch:
		_guide_for(Device.TOUCH)
		if event.pressed and _finger < 0:
			_finger = event.index
			_touch_start = event.position
			_pointer(event.position, true)
		elif event.index == _finger and not event.pressed:
			_finger = -1
			var swipe: Vector2 = (event.position - _touch_start) / scale
			if event.canceled:
				_press = -1
			elif _mode == "levels" and absf(swipe.x) > maxf(70, 1.5 * absf(swipe.y)):
				_page_by(-1 if swipe.x > 0 else 1)
			else:
				_pointer(event.position, false)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		_guide_for(Device.KEYS)
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pointer(event.position, event.pressed)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_page_by(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_pointer(event.position, false, true)
	elif event is InputEventKey and event.pressed and not event.echo:
		_guide_for(Device.KEYS)
		match event.keycode:
			KEY_ESCAPE, KEY_BACKSPACE: _back()
			KEY_PAGEUP: _page_by(-1)
			KEY_PAGEDOWN: _page_by(1)
			KEY_MINUS, KEY_KP_SUBTRACT:
				if _mode == "controls": _adjust(-1)
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				if _mode == "controls": _adjust(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _select()
			KEY_LEFT, KEY_A: _move(-1, 0)
			KEY_RIGHT, KEY_D: _move(1, 0)
			KEY_UP, KEY_W: _move(0, -1)
			KEY_DOWN, KEY_S, KEY_TAB: _move(0, 1)
	elif event is InputEventJoypadButton and event.pressed:
		_guide_for(Device.PAD)
		match event.button_index:
			JOY_BUTTON_A: _select()
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				var step := 1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1
				if _mode == "controls": _adjust(step)
				else: _page_by(step)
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
		if value: _guide_for(Device.PAD)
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

func _arrow(p: Vector2, direction: int, c: Color) -> void:
	var tail := Vector2(-direction * 17, 0)
	_line(p + tail, p, c, 2)
	_draw.draw_polyline(PackedVector2Array([
		p + Vector2(-direction * 7, -7), p, p + Vector2(-direction * 7, 7)]), c, 2, true)

func _utility(id: String, p: Vector2, c: Color) -> void:
	if id == "controls":
		for i in 3:
			var start := p + Vector2(-11, i * 8 - 8)
			_line(start, start + Vector2(22, 0), c, 2)
			_draw.draw_circle(start + Vector2(6 if i == 1 else 16, 0), 3.5, c, true, -1, true)
	else:
		var a := p + Vector2(-5, -8)
		var b := a + Vector2(14, -3)
		_line(a, b, c, 3)
		for point in [a, b]:
			_line(point, point + Vector2(0, 16), c, 2)
			_draw.draw_circle(point + Vector2(-3, 16), 4, c, true, -1, true)
		if not _music:
			_line(p + Vector2(-14, -14), p + Vector2(14, 14), RED if c == MUTED else WHITE, 2.5)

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
	# The thin strip records discoveries, leaving no target or pace to chase.
	var step := 278.0 / _titles.size()
	for i in _titles.size():
		var ink := RED if i == _current else (WHITE if i in completed else RULE)
		_draw.draw_rect(Rect2(o + Vector2(i * step, 156), Vector2(step - 2, 4)), ink)
	for i in _buttons.size():
		var box := _targets[i]
		var p := box.position
		var focused := i == _focus
		var id := _buttons[i]
		if focused:
			_draw.draw_rect(box, RED)
		if id == "atrium":
			_text("Atrium",p+Vector2(18,31),17,WHITE,_head)
			_arrow(p+Vector2(126,25),1,WHITE)
		elif id == "controls" or id == "music":
			_utility(id, box.get_center(), WHITE if focused else MUTED)
		else:
			var label: String = {"play": "Resume" if _mode == "pause" else ("Enter" if in_hall else "Continue"),
				"level0": "Start over", "restart": "Restart", "next": "Next", "levels": "Chambers"}[id]
			_text(label, p + Vector2(17, 32 if i == 0 else 30), 18, WHITE, _head)
			if focused:
				_arrow(p + Vector2(257, box.size.y / 2), 1, WHITE)
			else:
				_line(p + Vector2(0, box.size.y), box.end, RULE)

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
		_render_chambers(o)
	else:
		_render_controls(o)

func _render_chambers(o: Vector2) -> void:
	var progress := o + Vector2(225, 41)
	_text("%02d / %02d" % [completed.size(), _titles.size()], progress, 11, WHITE, _caps)
	var bar := Rect2(progress + Vector2(0, 10), Vector2(145, 3))
	_draw.draw_rect(bar, RULE)
	bar.size.x *= float(completed.size()) / _titles.size()
	_draw.draw_rect(bar, RED)
	if _pages() > 1:
		for i in 2:
			var index := _page_count() + i
			var box := _targets[index]
			var dir := 2 * i - 1
			_draw.draw_rect(box, RED if _focus == index else Color("ffffff15"))
			_arrow(box.get_center() + Vector2(8 * dir, 0), dir, WHITE)
		_text("%02d / %02d" % [_page + 1, _pages()], Vector2(_bounds.x - 306, o.y + 51), 14, WHITE)
	for loc in _page_count():
		var i := _page * PAGE_SIZE + loc
		var box := _targets[loc]
		var p := box.position
		var focused := loc == _focus
		var detail := WHITE if focused else MUTED
		_draw.draw_rect(box, RED if focused else Color("ffffff15"))
		if i == _current and not focused:
			_draw.draw_rect(Rect2(p, Vector2(3, box.size.y)), RED)
		_text("%02d" % (i + 1), p + Vector2(14, 35), 13, detail, _caps)
		_text(_titles[i], p + Vector2(50, 36), 16, WHITE, _font, box.size.x - 94)
		if i in completed:
			var mark := p + Vector2(box.size.x - 25, 30)
			_draw.draw_polyline(PackedVector2Array([mark + Vector2(-7, 0), mark + Vector2(-2, 5), mark + Vector2(7, -5)]), WHITE, 2, true)

func _guide_glyph(id: String, p: Vector2) -> void:
	match id:
		"move":
			_draw.draw_arc(p, 12, 0, TAU, 40, MUTED, 1.5, true)
			_draw.draw_circle(p, 5, WHITE, true, -1, true)
		"look":
			for sign_x in [-1, 1]:
				_arrow(p + Vector2(13 * sign_x, 0), sign_x, WHITE)
		"choose":
			for i in 3:
				_draw.draw_circle(p + Vector2(10 * (i - 1), 0), 4, Glyphs.COLORS[i], true, -1, true)
		_:
			Glyphs.draw(_draw, id, p, WHITE, 12)

func _render_controls(o: Vector2) -> void:
	for i in 2:
		var box := _targets[i]
		var p := box.get_center()
		_draw.draw_rect(box, RED if _focus == i else Color("ffffff15"))
		_line(p + Vector2(-7, 0), p + Vector2(7, 0), WHITE, 2)
		if i == 1:
			_line(p + Vector2(0, -7), p + Vector2(0, 7), WHITE, 2)
	var look := _targets[0].position + Vector2(70, 22)
	_text("LOOK SENSITIVITY", look, 11, WHITE, _caps)
	_text("%d%%" % roundi(100 * sensitivity), look + Vector2(180, 0), 14, WHITE, _head)
	var meter := Rect2(look + Vector2(0, 11), Vector2(227, 4))
	_draw.draw_rect(meter, RULE)
	meter.size.x *= inverse_lerp(SENSITIVITY_MIN, SENSITIVITY_MAX, sensitivity)
	_draw.draw_rect(meter, RED)
	var width := (_bounds.x - 96.0) / 3.0
	# Keep the three scope swatches distinct from the unrelated input grid.
	var key := Rect2(o + Vector2(0, 92), Vector2(width * 3, 54))
	_draw.draw_rect(key, Color("ffffff0b"))
	for i in 3:
		var p := key.get_center() + Vector2((i - 1) * 184 - 49, 0)
		var tint: Color = Glyphs.COLORS[i]
		Glyphs.draw(_draw, Glyphs.SCOPES[i], p, tint, 14)
		_text(Glyphs.SCOPES[i].to_upper(), p + Vector2(29, 5), 14, tint, _caps)
	for i in BINDINGS.size():
		var p := o + Vector2((i % 3) * width, 169 + floori(i / 3.0) * 74)
		var row: Array = BINDINGS[i]
		var binding: String = row[2 + _device]
		_guide_glyph(row[0], p + Vector2(21, 29))
		_text(row[1], p + Vector2(50, 35 if binding.is_empty() else 24), 17, WHITE, _head)
		_text(binding, p + Vector2(50, 46), 15, MUTED)
		if i < 6:
			_line(p + Vector2(0, 65), p + Vector2(width - 14, 65), RULE)
	_text("Godot Engine   ·   https://godotengine.org/license", o + Vector2(0, 425), 11, MUTED)
