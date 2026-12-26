extends Control
## Independent Audio, Graphics Quality, Screen Shake, FPS, and Touch Control Settings.

var _gfx_btn: Button
var _shake_btn: Button
var _fps_btn: Button

func _ready() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.055, 0.095)
	add_child(bg)

	var hdr := Label.new()
	hdr.text = "SETTINGS  &  MOBILE CONTROLS"
	hdr.position = Vector2(48, 28)
	hdr.add_theme_font_size_override("font_size", 28)
	hdr.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	add_child(hdr)

	var vbox := VBoxContainer.new()
	vbox.position = Vector2(48, 96)
	vbox.custom_minimum_size = Vector2(560, 480)
	vbox.add_theme_constant_override("separation", 18)
	add_child(vbox)

	_add_slider(vbox, "MUSIC VOLUME", float(GameState.get_setting("music_volume", 0.75)), func(v: float):
		GameState.set_setting("music_volume", v)
		AudioManager.apply_volumes()
	)
	_add_slider(vbox, "SFX VOLUME", float(GameState.get_setting("sfx_volume", 0.85)), func(v: float):
		GameState.set_setting("sfx_volume", v)
		AudioManager.play_sfx("sfx_ui_click", 0.03, 0.6)
	)
	_add_slider(vbox, "TOUCH CONTROL OPACITY", float(GameState.get_setting("control_opacity", 0.80)), func(v: float):
		GameState.set_setting("control_opacity", maxf(0.25, v))
	)
	_add_slider(vbox, "TOUCH CONTROL SCALE", (float(GameState.get_setting("control_scale", 1.0)) - 0.75) / 0.60, func(v: float):
		GameState.set_setting("control_scale", 0.75 + v * 0.60)
	)

	var rbox := VBoxContainer.new()
	rbox.position = Vector2(680, 96)
	rbox.custom_minimum_size = Vector2(520, 480)
	rbox.add_theme_constant_override("separation", 18)
	add_child(rbox)

	_gfx_btn = _mk_btn(rbox, "", func():
		var cur := (int(GameState.get_setting("graphics_quality", 2)) + 1) % 3
		GameState.set_setting("graphics_quality", cur)
		_refresh_toggles()
	)
	_shake_btn = _mk_btn(rbox, "", func():
		GameState.set_setting("screen_shake", not bool(GameState.get_setting("screen_shake", true)))
		_refresh_toggles()
	)
	_fps_btn = _mk_btn(rbox, "", func():
		GameState.set_setting("show_fps", not bool(GameState.get_setting("show_fps", false)))
		_refresh_toggles()
	)
	_mk_btn(rbox, "MOVE JOYSTICK LEFT / RIGHT (+24px)", func():
		var ofs: Dictionary = GameState.get_setting("control_offsets", {})
		var j: Array = ofs.get("joy", [0.0, 0.0])
		j[0] = fmod(float(j[0]) + 24.0, 96.0)
		ofs["joy"] = j
		GameState.set_setting("control_offsets", ofs)
		AudioManager.play_sfx("sfx_ui_click", 0.03)
	)
	_mk_btn(rbox, "RESET CONTROL POSITIONS", func():
		GameState.set_setting("control_offsets", {
			"joy": [0.0, 0.0], "fire": [0.0, 0.0], "jump": [0.0, 0.0],
			"crouch": [0.0, 0.0], "weapon": [0.0, 0.0], "special": [0.0, 0.0],
		})
		GameState.set_setting("control_scale", 1.0)
		GameState.set_setting("control_opacity", 0.80)
		AudioManager.play_sfx("sfx_pickup", 0.03)
	)
	_mk_btn(rbox, "RESET CAMPAIGN PROGRESS", func():
		SaveSystem.reset_progress()
		AudioManager.play_sfx("sfx_explosion", 0.04, 0.6)
	)

	_refresh_toggles()

	var back := Button.new()
	back.text = "← SAVE & BACK"
	back.position = Vector2(48, 616)
	back.custom_minimum_size = Vector2(240, 52)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_back", 0.03)
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	add_child(back)

func _add_slider(parent: Control, label_text: String, val: float, cb: Callable) -> void:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 17)
	parent.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = clampf(val, 0.0, 1.0)
	sl.custom_minimum_size = Vector2(520, 32)
	sl.value_changed.connect(cb)
	parent.add_child(sl)

func _mk_btn(parent: Control, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(480, 52)
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_click", 0.03)
		cb.call()
	)
	parent.add_child(b)
	return b

func _refresh_toggles() -> void:
	var gfx_names := ["LOW (MAX FPS)", "MEDIUM", "HIGH (HD FX)"]
	_gfx_btn.text = "GRAPHICS: %s" % gfx_names[clampi(int(GameState.get_setting("graphics_quality", 2)), 0, 2)]
	_shake_btn.text = "SCREEN SHAKE: %s" % ("ON" if bool(GameState.get_setting("screen_shake", true)) else "OFF")
	_fps_btn.text = "SHOW FPS COUNTER: %s" % ("ON" if bool(GameState.get_setting("show_fps", false)) else "OFF")
