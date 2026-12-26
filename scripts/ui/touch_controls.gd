class_name TouchControls
extends CanvasLayer
## Multi-touch mobile controls:
## - CROUCH button REMOVED (use Joystick DOWN to crouch, DOWN + JUMP to drop through platforms!)
## - Dedicated glowing SUPER POWER button with cooldown progress bar & pulse animation
## - Full reset_all_touches() for Android screen OFF/ON recovery (never sticks!)

signal pause_pressed

var player: PlayerController = null
var _joy_base: TextureRect
var _joy_knob: TextureRect
var _btn_fire: TextureRect
var _btn_jump: TextureRect
var _btn_weapon: TextureRect
var _btn_super: TextureRect
var _btn_slide: TextureRect
var _btn_pause: TextureRect
var _super_lbl: Label
var _cd_bg: ColorRect
var _cd_fill: ColorRect

var _joy_finger: int = -1
var _fire_finger: int = -1
var _super_finger: int = -1
var _joy_center: Vector2 = Vector2.ZERO
const JOY_RADIUS := 78.0

func _ready() -> void:
	layer = 20
	_build_ui()
	apply_layout()
	get_viewport().size_changed.connect(apply_layout)

func _build_ui() -> void:
	_joy_base = _make_icon("res://assets/ui/joy_base.png", Vector2(200, 200))
	_joy_knob = _make_icon("res://assets/ui/joy_knob.png", Vector2(96, 96))
	_btn_fire = _make_icon("res://assets/ui/btn_fire.png", Vector2(138, 138))
	_btn_jump = _make_icon("res://assets/ui/btn_jump.png", Vector2(118, 118))
	_btn_super = _make_icon("res://assets/ui/btn_superpower.png", Vector2(116, 116))
	_btn_slide = _make_icon("res://assets/ui/btn_crouch.png", Vector2(96, 96))
	_btn_weapon = _make_icon("res://assets/ui/btn_weapon.png", Vector2(92, 92))
	_btn_pause = _make_icon("res://assets/ui/btn_pause.png", Vector2(68, 68))

	_add_tag(_btn_fire, "FIRE")
	_add_tag(_btn_jump, "JUMP")
	_add_tag(_btn_slide, "SLIDE")
	_add_tag(_btn_weapon, "WPN")
	_super_lbl = _add_tag(_btn_super, "SUPER")

	# Cooldown progress bar mounted cleanly under Super Power button
	_cd_bg = ColorRect.new()
	_cd_bg.position = Vector2(14, 118)
	_cd_bg.size = Vector2(88, 7)
	_cd_bg.color = Color(0.08, 0.10, 0.16, 0.85)
	_btn_super.add_child(_cd_bg)
	_cd_fill = ColorRect.new()
	_cd_fill.position = Vector2(1, 1)
	_cd_fill.size = Vector2(86, 5)
	_cd_fill.color = Color(0.0, 0.95, 1.0)
	_cd_bg.add_child(_cd_fill)

func _make_icon(path: String, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size = sz
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	return tr

func _add_tag(parent: Control, text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(0, parent.size.y - 20)
	lbl.size = Vector2(parent.size.x, 18)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.modulate = Color(1, 1, 1, 0.95)
	parent.add_child(lbl)
	return lbl

func apply_layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 100.0: vp = Vector2(1280, 720)
	var sc := clampf(float(GameState.get_setting("control_scale", 1.0)), 0.75, 1.25)
	var op := clampf(float(GameState.get_setting("control_opacity", 0.82)), 0.25, 1.0)
	var ofs: Dictionary = GameState.get_setting("control_offsets", {})

	for c in [_joy_base, _joy_knob, _btn_fire, _btn_jump, _btn_super, _btn_slide, _btn_weapon, _btn_pause]:
		c.modulate = Color(1, 1, 1, op)
		c.scale = Vector2(sc, sc)
		c.pivot_offset = c.size * 0.5

	_place(_joy_base, Vector2(44, vp.y - 236), ofs.get("joy", [0, 0]), vp)
	_joy_center = _joy_base.position + _joy_base.size * 0.5
	_joy_knob.position = _joy_center - _joy_knob.size * 0.5

	# Left-below SLIDE / ROLL button right beside joystick for sliding underneath platforms & bullets!
	_place(_btn_slide,  Vector2(262, vp.y - 134), ofs.get("crouch", [0, 0]), vp)
	# Right-side layout: FIRE (primary thumb), JUMP (upper right), SUPER POWER, WPN
	_place(_btn_fire,   Vector2(vp.x - 186, vp.y - 190), ofs.get("fire", [0, 0]), vp)
	_place(_btn_jump,   Vector2(vp.x - 166, vp.y - 332), ofs.get("jump", [0, 0]), vp)
	_place(_btn_super,  Vector2(vp.x - 324, vp.y - 168), ofs.get("special", [0, 0]), vp)
	_place(_btn_weapon, Vector2(vp.x - 434, vp.y - 140), ofs.get("weapon", [0, 0]), vp)
	_btn_pause.position = Vector2(vp.x - 86, 16)

func _place(ctrl: Control, base: Vector2, offset_arr: Variant, vp: Vector2) -> void:
	var ox := 0.0
	var oy := 0.0
	if offset_arr is Array and offset_arr.size() >= 2:
		ox = float(offset_arr[0])
		oy = float(offset_arr[1])
	ctrl.position = Vector2(
		clampf(base.x + ox, 8.0, vp.x - ctrl.size.x - 8.0),
		clampf(base.y + oy, 8.0, vp.y - ctrl.size.y - 26.0)
	)

func reset_all_touches() -> void:
	# Prevents stuck virtual joystick / fire / super buttons after Android screen OFF/ON or pause!
	_joy_finger = -1
	_fire_finger = -1
	_super_finger = -1
	_joy_knob.position = _joy_center - _joy_knob.size * 0.5
	if player != null:
		player.reset_input_state()

func _process(_delta: float) -> void:
	var pid := GameState.get_selected_power()
	var pdef := CharacterDB.get_power(pid)
	var ready := GameState.power_cooldown <= 0.0
	var frac := 1.0 if ready else clampf(1.0 - GameState.power_cooldown / maxf(1.0, GameState.power_max_cooldown), 0.0, 1.0)
	_cd_fill.size.x = 86.0 * frac
	_cd_fill.color = pdef["color"] if ready else Color(0.55, 0.58, 0.68)
	_super_lbl.text = str(pdef["short"]) if ready else "%ds" % int(ceil(GameState.power_cooldown))
	var base_op := clampf(float(GameState.get_setting("control_opacity", 0.82)), 0.25, 1.0)
	_btn_super.modulate = Color(1.0, 1.0, 1.0, base_op if ready else maxf(0.38, base_op * 0.55))

func _animate_super_tap() -> void:
	var sc := clampf(float(GameState.get_setting("control_scale", 1.0)), 0.75, 1.25)
	var tw := create_tween()
	tw.tween_property(_btn_super, "scale", Vector2(sc * 1.18, sc * 1.18), 0.09)
	tw.tween_property(_btn_super, "scale", Vector2(sc, sc), 0.14)

func _hit(ctrl: Control, pos: Vector2, pad: float = 14.0) -> bool:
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
			elif _hit(_joy_base, ev.position, 44) and _joy_finger == -1:
				_joy_finger = ev.index
				_update_joy(ev.position)
			elif _hit(_btn_fire, ev.position, 18) and _fire_finger == -1:
				_fire_finger = ev.index
				player.touch_fire = true
			elif _hit(_btn_jump, ev.position, 18):
				player.touch_jump_pressed = true
			elif _hit(_btn_slide, ev.position, 16):
				player.touch_slide_pressed = true
			elif _hit(_btn_super, ev.position, 16) and _super_finger == -1:
				_super_finger = ev.index
				if GameState.power_cooldown <= 0.0:
					player.touch_super_pressed = true
					_animate_super_tap()
			elif _hit(_btn_weapon, ev.position, 14):
				player.switch_weapon(1)
		else:
			if ev.index == _joy_finger:
				_joy_finger = -1
				player.touch_move = Vector2.ZERO
				_joy_knob.position = _joy_center - _joy_knob.size * 0.5
			if ev.index == _fire_finger:
				_fire_finger = -1
				player.touch_fire = false
			if ev.index == _super_finger:
				_super_finger = -1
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
	player.touch_move = Vector2.ZERO if norm.length() < 0.16 else norm
