extends CanvasLayer

## Landscape HUD. Controls are drawn in logical units inside the device safe area.
## The reticle stays on the camera axis even with an asymmetric safe area.
signal action(id: String)

var title := ""
var goal := ""
var gauge := ""
var fraction := 0.0
var budget := 1
var prompt := ""
var hint := ""
var laws: Array = ["", "", ""]
var active: Array = [false, false, false]
var selected := 0
var touch := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
var sensitivity := 1.0
var enabled := true:
	set(value):
		if enabled != value:
			enabled = value
			visible = value
			_clear_input()
			_ink.queue_redraw()

const WHITE := Color("fbfaf5")
const MUTED := Color("d2d5d4")
const SIGNAL := Color("ff5137")
const PANEL := Color("101316b8")
const LINE := Color("ffffff68")
const SCOPES := ["SELF", "OBJECT", "WORLD"]
const KEYS := {
	KEY_E: "use", KEY_SPACE: "jump", KEY_F: "apply", KEY_H: "hint",
	KEY_R: "restart", KEY_ESCAPE: "pause", KEY_1: "slot0",
	KEY_2: "slot1", KEY_3: "slot2",
}
const PAD := {
	JOY_BUTTON_A: "jump", JOY_BUTTON_X: "use", JOY_BUTTON_Y: "hint",
	JOY_BUTTON_DPAD_DOWN: "restart", JOY_BUTTON_START: "pause",
}
const STICK_RANGE := 49.0
const DEADZONE := 0.18
const SLOT := 127.0

var _ink := Control.new()
var _font: Font
var _caps := FontVariation.new()
var _bounds := Vector2(960, 438)
var _center := Vector2.ZERO
var _move_id := -1
var _look_id := -1
var _drag := Vector2.ZERO
var _stick := Vector2.ZERO
var _accum := Vector2.ZERO
var _held := {}
var _pad := -1
var _using_pad := false
var _trigger := false
var _cached_state: Array
var _cached_laws: Array
var _cached_active: Array

func _ready() -> void:
	layer = 5
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ink)
	_font = ThemeDB.fallback_font.duplicate()
	if _font is FontFile:
		_font.oversampling = 2.5
	_caps.base_font = _font
	_caps.spacing_glyph = 2
	_ink.draw.connect(_draw_hud)
	get_viewport().size_changed.connect(_layout)
	Input.joy_connection_changed.connect(_controller_changed)
	_controller_changed(0, false)
	_layout()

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
	_center = (area.get_center() - offset) / unit
	_clear_input()
	_ink.queue_redraw()

func _controller_changed(_device: int, _connected: bool) -> void:
	var ids := Input.get_connected_joypads()
	_pad = -1 if ids.is_empty() else ids[0]
	_trigger = false
	if _pad == -1 and _using_pad:
		_using_pad = false
		touch = OS.has_feature("mobile")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_input()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready():
		_layout()

func _clear_input() -> void:
	_move_id = -1
	_look_id = -1
	_held.clear()
	_stick = Vector2.ZERO
	_accum = Vector2.ZERO
	_trigger = false
	_ink.queue_redraw()

func _process(_delta: float) -> void:
	if not enabled:
		return
	# Compare the three-element arrays by value, so in-place mutations work too.
	var state := [title, goal, prompt, hint, selected, touch, _using_pad, gauge, roundi(fraction*80), budget]
	if state != _cached_state or laws != _cached_laws or active != _cached_active:
		_cached_state = state
		_cached_laws = laws.duplicate()
		_cached_active = active.duplicate()
		_ink.queue_redraw()

func _axis(x: JoyAxis, y: JoyAxis) -> Vector2:
	if _pad < 0:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(_pad, x), Input.get_joy_axis(_pad, y))
	var length := v.length()
	if length <= DEADZONE:
		return Vector2.ZERO
	return v.normalized() * minf((length - DEADZONE) / (1.0 - DEADZONE), 1.0)

func movement() -> Vector2:
	if not enabled:
		return Vector2.ZERO
	var keys := Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	)
	return (_stick + keys + _axis(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)).limit_length()

func look_delta(delta: float) -> Vector2:
	if not enabled:
		return Vector2.ZERO
	var right := _axis(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	var change := _accum + right * right.length() * Vector2(3.35, 2.45) * delta
	_accum = Vector2.ZERO
	return change * sensitivity

func jump_held() -> bool:
	return enabled and (Input.is_physical_key_pressed(KEY_SPACE) or _held.values().has("jump")
		or (_pad >= 0 and Input.is_joy_button_pressed(_pad, JOY_BUTTON_A)))

func _cycle(step: int) -> void:
	for i in range(1, 4):
		var slot := posmod(selected + i * step, 3)
		if laws[slot] != "":
			action.emit("slot%d" % slot)
			return

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		_using_pad = false
		touch = true
		_finger(event)
	elif event is InputEventScreenDrag:
		if event.index == _move_id:
			_stick = ((_local(event.position) - _drag) / STICK_RANGE).limit_length()
			_ink.queue_redraw()
		elif event.index == _look_id:
			_accum += event.relative * (0.005 / scale.x)
	elif event is InputEventJoypadMotion or event is InputEventJoypadButton:
		if event is InputEventJoypadMotion and absf(event.axis_value) < DEADZONE and not _trigger:
			return
		_using_pad = true
		touch = false
		_pad = event.device
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_RIGHT:
			if event.axis_value >= 0.55 and not _trigger:
				_trigger = true
				action.emit("apply")
			elif event.axis_value < 0.35:
				_trigger = false
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
				_cycle(-1)
			elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				_cycle(1)
			elif PAD.has(event.button_index):
				action.emit(PAD[event.button_index])
	elif event is InputEventKey and event.pressed and not event.echo:
		_using_pad = false
		var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if KEYS.has(code):
			action.emit(KEYS[code])
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_accum += event.screen_relative * 0.0024
		elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_using_pad = false
			match event.button_index:
				MOUSE_BUTTON_LEFT: action.emit("use")
				MOUSE_BUTTON_RIGHT: action.emit("apply")
				MOUSE_BUTTON_WHEEL_UP: _cycle(-1)
				MOUSE_BUTTON_WHEEL_DOWN: _cycle(1)

func _local(point: Vector2) -> Vector2:
	return (point - offset) / scale

func _joystick() -> Vector2:
	return Vector2(105, _bounds.y - 100)

func _button(id: String) -> Vector2:
	match id:
		"pause": return Vector2(_bounds.x - 39, 39)
		"restart": return Vector2(_bounds.x - 97, 39)
		"hint": return Vector2(_bounds.x - 155, 39)
		"apply": return _bounds - Vector2(85, 88)
		"jump": return _bounds - Vector2(62, 187)
		"use": return _bounds - Vector2(181, 65)
	return Vector2.ZERO

func _slot_rect(i: int) -> Rect2:
	# On compact landscape and foldable displays leave a clear center strip.
	if _bounds.x / _bounds.y < 1.65:
		var x:float = _bounds.x * 0.5 + [-279, -152, 28][i]
		return Rect2(x, _bounds.y - 86, SLOT - 3, 58)
	return Rect2(_bounds.x * 0.5 + SLOT * (i - 1.5), _bounds.y - 73, SLOT - 3, 58)

func _finger(event: InputEventScreenTouch) -> void:
	var p := _local(event.position)
	if not event.pressed or event.canceled:
		if event.index == _move_id:
			_move_id = -1
			_stick = Vector2.ZERO
		if event.index == _look_id:
			_look_id = -1
		_held.erase(event.index)
		_ink.queue_redraw()
		return
	for id in ["apply", "jump", "use", "pause", "hint", "restart"]:
		var radius := 30 if id in ["pause", "hint", "restart"] else (53 if id == "apply" else 44)
		if p.distance_to(_button(id)) <= radius:
			_held[event.index] = id
			_ink.queue_redraw()
			action.emit(id)
			return
	for i in 3:
		if _slot_rect(i).grow(4).has_point(p) and laws[i] != "":
			action.emit("slot%d" % i)
			return
	if p.x < _bounds.x * 0.4 and p.y > _bounds.y * 0.3 and _move_id == -1:
		_move_id = event.index
		_drag = p.clamp(Vector2(58, 95), Vector2(_bounds.x * 0.4, _bounds.y - 58))
		_stick = ((p - _drag) / STICK_RANGE).limit_length()
		_ink.queue_redraw()
	elif _look_id == -1:
		_look_id = event.index

func _ring(p: Vector2, radius: float, color: Color, width := 1.3, a := 0.0, b := TAU) -> void:
	_ink.draw_arc(p, radius, a, b, 48, color, width, true)

func _line(a: Vector2, b: Vector2, color: Color, width := 1.6) -> void:
	_ink.draw_line(a, b, color, width, true)

func _label(text: String, p: Vector2, size: int, color: Color, centered := false, caps := false, max_width := 0.0, shadow := false) -> void:
	var font: Font = _caps if caps else _font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if max_width > 0 and width > max_width:
		size = maxi(10, int(size * max_width / width))
		width = minf(max_width, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	if centered:
		p.x -= width * 0.5
	if shadow:
		_ink.draw_string_outline(font, p.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color("00000092"))
	_ink.draw_string(font, p.round(), text, HORIZONTAL_ALIGNMENT_LEFT, max_width if max_width > 0 else -1, size, color)

func _scope_icon(i: int, p: Vector2, c: Color) -> void:
	match i:
		0:
			_ring(p + Vector2.UP * 4, 3, c)
			_ring(p + Vector2.DOWN * 7, 6, c, 1.3, PI, TAU)
		1:
			var a := p + Vector2(0, -7)
			var b := p + Vector2(6, -3.5)
			var d := p + Vector2(-6, -3.5)
			var s := Vector2(0, 7)
			_ink.draw_polyline(PackedVector2Array([p, b, a, d, p, a + s * 2, b + s, b]), c, 1.25, true)
			_ink.draw_polyline(PackedVector2Array([d, d + s, p + s]), c, 1.25, true)
		2:
			_ring(p, 7, c)
			_line(p + Vector2(-7, 0), p + Vector2(7, 0), c, 1)
			var points := PackedVector2Array()
			for j in 17:
				points.append(p + Vector2.from_angle(j * TAU / 16) * Vector2(3, 7))
			_ink.draw_polyline(points, c, 1, true)

func _draw_slots() -> void:
	for i in 3:
		var box := _slot_rect(i)
		var p := box.position
		var available: bool = laws[i] != ""
		var focus := i == selected and available
		var color := WHITE if available else Color("ffffff72")
		var status := SIGNAL if active[i] else color
		_ink.draw_rect(box, Color("131519e4") if focus else PANEL)
		if focus:
			_ink.draw_rect(Rect2(p, Vector2(box.size.x, 3)), SIGNAL)
		if not touch and not _using_pad:
			_label(str(i + 1), p + Vector2(10, 23), 12, color)
		else:
			_scope_icon(i, p + Vector2(17, 18), color)
		_label(SCOPES[i], p + Vector2(31, 23), 11, color, false, true)
		var dot := p + Vector2(box.size.x - 13, 18)
		if available:
			if active[i]:
				_ink.draw_circle(dot, 4, status, true, -1, true)
			else:
				_ring(dot, 3.4, LINE)
		_label(str(laws[i]) if available else "—", p + Vector2(11, 45), 15, color, false, false, box.size.x - 19)

func _draw_touch() -> void:
	var stick := _joystick() if _move_id == -1 else _drag
	_ink.draw_circle(stick, 65, Color("0a0c0f42"), true, -1, true)
	for i in 4:
		var a := i * PI / 2
		_ring(stick, 65, LINE, 1.4, a + 0.07, a + PI / 2 - 0.07)
		_line(stick + Vector2.from_angle(a) * 55, stick + Vector2.from_angle(a) * 62, MUTED)
	var knob := stick + _stick * STICK_RANGE
	_ink.draw_circle(knob, 23, Color("ffffff4d"), true, -1, true)
	_ring(knob, 23, WHITE)
	for id in ["apply", "use", "jump", "pause", "hint", "restart"]:
		var p := _button(id)
		var small: bool = id in ["pause", "hint", "restart"]
		var r := 22.0 if small else (46.0 if id == "apply" else 36.0)
		var c := SIGNAL if (id == "apply" and laws[selected] != "") else MUTED
		_ink.draw_circle(p, r, Color("bc362ed4") if id in _held.values() else PANEL, true, -1, true)
		if not small:
			_ring(p, r, c, 2.3 if id == "apply" else 1.2)
		match id:
			"hint": _label("?", p + Vector2(0, 7), 21, WHITE, true)
			"pause":
				for side in [-4, 4]:
					_line(p + Vector2(side, -7), p + Vector2(side, 7), WHITE, 3.2)
			"restart":
				_ring(p, 8, WHITE, 2, -PI * 0.9, PI * 0.77)
				_ink.draw_polyline(PackedVector2Array([p + Vector2(-8, -9), p + Vector2(-8, -2), p + Vector2(-1, -2)]), WHITE, 2, true)
			"apply":
				var a := p + Vector2(0, -11)
				var d := Vector2(10, 0)
				var v := Vector2(0, 10)
				_ink.draw_polyline(PackedVector2Array([a - d, a - v, a + d, a + v, a - d]), WHITE, 2, true)
				_ink.draw_circle(a, 2.5, c, true, -1, true)
				_label("APPLY", p + Vector2(0, 19), 12, WHITE, true, true)
			"jump":
				var a := p + Vector2(0, -15)
				_ink.draw_polyline(PackedVector2Array([a + Vector2(-9, 8), a, a + Vector2(9, 8)]), WHITE, 2, true)
				_label("JUMP", p + Vector2(0, 15), 11, WHITE, true, true)
			"use":
				_label("USE", p + Vector2(0, 5), 14, WHITE, true, true)

func _draw_hud() -> void:
	var room_width := minf(610, _bounds.x - 240)
	_ink.draw_rect(Rect2(24, 23, 4, 40), SIGNAL)
	_label(title.to_upper(), Vector2(41, 37), 15, WHITE, false, true, room_width, true)
	_label(goal, Vector2(41, 61), 17, WHITE, false, false, room_width, true)
	if budget>1:
		var b:=Vector2(_bounds.x/2,_bounds.y-91)
		if _bounds.x/_bounds.y<1.65: b+=Vector2(-63,-14)
		_ink.draw_rect(Rect2(b-Vector2(70,11),Vector2(140,22)),PANEL)
		_label("LAWS   %d / %d" % [active.count(true),budget],b+Vector2(0,5),12,WHITE,true,true)
	if not gauge.is_empty() and hint.is_empty():
		var origin:=Vector2(24,78)
		_ink.draw_rect(Rect2(origin,Vector2(291,36)),PANEL)
		_label(gauge,origin+Vector2(11,21),14,WHITE,false,false,270)
		_ink.draw_rect(Rect2(origin+Vector2(0,33),Vector2(291*clampf(fraction,0,1),3)),SIGNAL)
	if not hint.is_empty():
		var length := minf(_font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 4, room_width)
		var lines := _font.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, length, 16)
		_ink.draw_rect(Rect2(24, 78, length + 28, lines.y + 18), Color("101316de"))
		_ink.draw_multiline_string(_font, Vector2(38, 103), hint, HORIZONTAL_ALIGNMENT_LEFT, length, 16, -1, MUTED)
	for i in 4:
		var d := Vector2.from_angle(i * PI / 2)
		_line(_center + d * 5, _center + d * 10, Color("00000066"), 4)
		_line(_center + d * 5, _center + d * 10, WHITE)
	_ink.draw_circle(_center, 1.6, SIGNAL if not prompt.is_empty() else WHITE)
	if not prompt.is_empty():
		var w := minf(_font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24, 440)
		_ink.draw_rect(Rect2(_center + Vector2(-w / 2, 32), Vector2(w, 33)), PANEL)
		_label(prompt, _center + Vector2(0, 54), 16, WHITE, true, false, w - 20)
	_draw_slots()
	if touch:
		_draw_touch()
	else:
		var top := "Y  Hint     ↓  Reset     Menu  Pause" if _using_pad else "H  Hint     R  Reset     Esc  Pause"
		_label(top, Vector2(_bounds.x - 146, 36), 14, WHITE, true, false, 244, true)
		var left := "LB / RB   Select law" if _using_pad else "WASD   Move     1–3   Select law"
		var right := "A   Jump     X   Use     RT   Apply" if _using_pad else "Space   Jump     E   Use     F   Apply"
		_label(left, Vector2(24, _bounds.y - 37), 14, WHITE, false, false, 240, true)
		_label(right, _bounds - Vector2(146, 37), 14, WHITE, true, false, 244, true)
