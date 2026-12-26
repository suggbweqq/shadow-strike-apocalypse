class_name TouchControls
extends CanvasLayer
## Responsive multi-touch Android controls with adjustable position, scale & opacity.

signal pause_pressed

var player: PlayerController = null
var _joy_base: TextureRect
var _joy_knob: TextureRect
var _btn_fire: TextureRect
var _btn_jump: TextureRect
var _btn_crouch: TextureRect
var _btn_weapon: TextureRect
var _btn_special: TextureRect
var _btn_pause: TextureRect

var _joy_finger: int = -1
var _fire_finger: int = -1
var _crouch_finger: int = -1
var _joy_center: Vector2 = Vector2.ZERO
const JOY_RADIUS := 78.0

func _ready() -> void:
	layer = 20
	_build_ui()
	apply_layout()

func _build_ui() -> void:
	_joy_base = _make_icon("res://assets/ui/joy_base.png", Vector2(200, 200))
	_joy_knob = _make_icon("res://assets/ui/joy_knob.png", Vector2(98, 98))
	_btn_fire = _make_icon("res://assets/ui/btn_fire.png", Vector2(138, 138))
	_btn_jump = _make_icon("res://assets/ui/btn_jump.png", Vector2(118, 118))
	_btn_crouch = _make_icon("res://assets/ui/btn_crouch.png", Vector2(100, 100))
	_btn_weapon = _make_icon("res://assets/ui/btn_weapon.png", Vector2(96, 96))
	_btn_special = _make_icon("res://assets/ui/btn_special.png", Vector2(106, 106))
	_btn_pause = _make_icon("res://assets/ui/btn_pause.png", Vector2(72, 72))

	_add_tag(_btn_fire, "FIRE")
	_add_tag(_btn_jump, "JUMP")
	_add_tag(_btn_crouch, "CROUCH")
	_add_tag(_btn_weapon, "WPN")
	_add_tag(_btn_special, "EMP")

func _make_icon(path: String, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size = sz
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	return tr

func _add_tag(parent: Control, text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(0, parent.size.y - 20)
	lbl.size = Vector2(parent.size.x, 18)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.modulate = Color(1, 1, 1, 0.85)
	parent.add_child(lbl)

func apply_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 100.0:
		vp = Vector2(1280, 720)
	var sc := clampf(float(GameState.get_setting("control_scale", 1.0)), 0.75, 1.35)
	var op := clampf(float(GameState.get_setting("control_opacity", 0.80)), 0.25, 1.0)
	var ofs: Dictionary = GameState.get_setting("control_offsets", {})

	for c in [_joy_base, _joy_knob, _btn_fire, _btn_jump, _btn_crouch, _btn_weapon, _btn_special, _btn_pause]:
		c.modulate.a = op
		c.scale = Vector2(sc, sc)
		c.pivot_offset = c.size * 0.5

	_place(_joy_base, Vector2(46, vp.y - 236), ofs.get("joy", [0, 0]))
	_joy_center = _joy_base.position + _joy_base.size * 0.5
	_joy_knob.position = _joy_center - _joy_knob.size * 0.5

	_place(_btn_fire, Vector2(vp.x - 196, vp.y - 196), ofs.get("fire", [0, 0]))
	_place(_btn_jump, Vector2(vp.x - 166, vp.y - 332), ofs.get("jump", [0, 0]))
	_place(_btn_crouch, Vector2(vp.x - 320, vp.y - 140), ofs.get("crouch", [0, 0]))
	_place(_btn_special, Vector2(vp.x - 318, vp.y - 266), ofs.get("special", [0, 0]))
	_place(_btn_weapon, Vector2(vp.x - 426, vp.y - 146), ofs.get("weapon", [0, 0]))
	_btn_pause.position = Vector2(vp.x - 94, 18)

func _place(ctrl: Control, base: Vector2, offset_arr: Variant) -> void:
	var ox := 0.0
	var oy := 0.0
	if offset_arr is Array and offset_arr.size() >= 2:
		ox = float(offset_arr[0])
		oy = float(offset_arr[1])
	ctrl.position = base + Vector2(ox, oy)

func _hit(ctrl: Control, pos: Vector2, pad: float = 16.0) -> bool:
	var center := ctrl.position + ctrl.size * 0.5
	var rad := maxf(ctrl.size.x, ctrl.size.y) * 0.5 * ctrl.scale.x + pad
	return pos.distance_to(center) <= rad

func _input(event: InputEvent) -> void:
	if player == null:
		return
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			if _hit(_btn_pause, ev.position, 14):
				emit_signal("pause_pressed")
			elif _hit(_joy_base, ev.position, 48) and _joy_finger == -1:
				_joy_finger = ev.index
				_update_joy(ev.position)
			elif _hit(_btn_fire, ev.position, 22) and _fire_finger == -1:
				_fire_finger = ev.index
				player.touch_fire = true
				_btn_fire.modulate = Color(1.4, 1.1, 1.1, 1.0)
			elif _hit(_btn_jump, ev.position, 22):
				player.touch_jump_pressed = true
			elif _hit(_btn_crouch, ev.position, 18) and _crouch_finger == -1:
				_crouch_finger = ev.index
				player.touch_crouch = true
			elif _hit(_btn_weapon, ev.position, 18):
				player.switch_weapon(1)
			elif _hit(_btn_special, ev.position, 18):
				player.trigger_special()
		else:
			if ev.index == _joy_finger:
				_joy_finger = -1
				player.touch_move = Vector2.ZERO
				_joy_knob.position = _joy_center - _joy_knob.size * 0.5
			if ev.index == _fire_finger:
				_fire_finger = -1
				player.touch_fire = false
				_btn_fire.modulate = Color(1, 1, 1, float(GameState.get_setting("control_opacity", 0.8)))
			if ev.index == _crouch_finger:
				_crouch_finger = -1
				player.touch_crouch = false
	elif event is InputEventScreenDrag:
		var dr := event as InputEventScreenDrag
		if dr.index == _joy_finger:
			_update_joy(dr.position)

func _update_joy(pos: Vector2) -> void:
	var vec := pos - _joy_center
	var dist := vec.length()
	if dist > JOY_RADIUS:
		vec = vec / dist * JOY_RADIUS
	_joy_knob.position = _joy_center + vec - _joy_knob.size * 0.5
	var norm := vec / JOY_RADIUS
	if norm.length() < 0.16:
		player.touch_move = Vector2.ZERO
	else:
		player.touch_move = norm
