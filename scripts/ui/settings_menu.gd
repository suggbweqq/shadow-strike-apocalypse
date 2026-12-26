extends Control
## Polished Settings & Controls screen with 2 glass cards, live % readouts & toggle colors.

var _gfx_btn: Button
var _shake_btn: Button
var _fps_btn: Button

func _ready() -> void:
	UITheme.apply_to(self)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.032, 0.044, 0.082)
	add_child(bg)

	var hdr := Label.new()
	hdr.text = "SETTINGS  &  MOBILE CONTROLS"
	hdr.position = Vector2(44, 22)
	hdr.add_theme_font_size_override("font_size", 26)
	hdr.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	add_child(hdr)

	var left_card := UITheme.make_pill_panel(self, Vector2(44, 78), Vector2(580, 504), Color(0.055, 0.075, 0.14, 0.94), Color(0.0, 0.82, 1.0, 0.55), 14, 2)
	var vbox := VBoxContainer.new()
	vbox.position = Vector2(28, 26); vbox.size = Vector2(524, 452)
	vbox.add_theme_constant_override("separation", 18)
	left_card.add_child(vbox)

	_add_slider(vbox, "MUSIC VOLUME", float(GameState.get_setting("music_volume", 0.75)), func(v: float):
		GameState.set_setting("music_volume", v)
		AudioManager.apply_volumes()
	)
	_add_slider(vbox, "SFX VOLUME", float(GameState.get_setting("sfx_volume", 0.85)), func(v: float):
		GameState.set_setting("sfx_volume", v)
		AudioManager.play_sfx("sfx_ui_click", 0.03, 0.6)
	)
	_add_slider(vbox, "TOUCH CONTROL OPACITY", float(GameState.get_setting("control_opacity", 0.82)), func(v: float):
		GameState.set_setting("control_opacity", maxf(0.25, v))
	)
	_add_slider(vbox, "TOUCH CONTROL SCALE", (float(GameState.get_setting("control_scale", 1.0)) - 0.75) / 0.50, func(v: float):
		GameState.set_setting("control_scale", 0.75 + v * 0.50)
	)

	var right_card := UITheme.make_pill_panel(self, Vector2(656, 78), Vector2(580, 504), Color(0.055, 0.075, 0.14, 0.94), Color(1.0, 0.72, 0.22, 0.55), 14, 2)
	var rbox := VBoxContainer.new()
	rbox.position = Vector2(28, 26); rbox.size = Vector2(524, 452)
	rbox.add_theme_constant_override("separation", 14)
	right_card.add_child(rbox)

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
	_mk_btn(rbox, "SHIFT JOYSTICK OFFSET (+24px)", func():
		var ofs: Dictionary = GameState.get_setting("control_offsets", {})
		var j: Array = ofs.get("joy", [0.0, 0.0])
		j[0] = fmod(float(j[0]) + 24.0, 96.0)
		ofs["joy"] = j
		GameState.set_setting("control_offsets", ofs)
	)
	_mk_btn(rbox, "RESET CONTROL POSITIONS", func():
		GameState.set_setting("control_offsets", {
			"joy": [0.0, 0.0], "fire": [0.0, 0.0], "jump": [0.0, 0.0],
			"crouch": [0.0, 0.0], "weapon": [0.0, 0.0], "special": [0.0, 0.0],
		})
		GameState.set_setting("control_scale", 1.0)
		GameState.set_setting("control_opacity", 0.82)
	)
	var rst := _mk_btn(rbox, "RESET CAMPAIGN PROGRESS", func():
		SaveSystem.reset_progress()
		AudioManager.play_sfx("sfx_explosion", 0.04, 0.5)
	)
	UITheme.style_primary_button(rst, Color(0.75, 0.16, 0.18))

	_refresh_toggles()

	var back := Button.new()
	back.text = "← SAVE & BACK"
	back.position = Vector2(44, 608)
	back.custom_minimum_size = Vector2(240, 52)
	back.add_theme_font_size_override("font_size", 18)
	UITheme.style_primary_button(back, Color(0.14, 0.58, 0.88))
	back.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_back", 0.03)
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	add_child(back)

func _add_slider(parent: Control, label_text: String, val: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 16)
	row.add_child(lbl)
	var pct := Label.new()
	pct.text = "%d%%" % int(round(clampf(val, 0.0, 1.0) * 100.0))
	pct.add_theme_font_size_override("font_size", 16)
	pct.modulate = Color(0.0, 0.92, 1.0)
	row.add_child(pct)

	var sl := HSlider.new()
	sl.min_value = 0.0; sl.max_value = 1.0; sl.step = 0.05
	sl.value = clampf(val, 0.0, 1.0)
	sl.custom_minimum_size = Vector2(510, 32)
	sl.value_changed.connect(func(v: float):
		pct.text = "%d%%" % int(round(v * 100.0))
		cb.call(v)
	)
	parent.add_child(sl)

func _mk_btn(parent: Control, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(510, 52)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_click", 0.03)
		cb.call()
	)
	parent.add_child(b)
	return b

func _refresh_toggles() -> void:
	var gfx_names := ["LOW (MAX FPS)", "MEDIUM", "HIGH (HD FX)"]
	var gfx := clampi(int(GameState.get_setting("graphics_quality", 2)), 0, 2)
	_gfx_btn.text = "GRAPHICS: %s" % gfx_names[gfx]
	var shake := bool(GameState.get_setting("screen_shake", true))
	_shake_btn.text = "SCREEN SHAKE: %s" % ("ON" if shake else "OFF")
	var fps := bool(GameState.get_setting("show_fps", false))
	_fps_btn.text = "FPS & PHYSICS DEBUG: %s" % ("ON" if fps else "OFF")
	_shake_btn.modulate = Color(0.55, 1.0, 0.72) if shake else Color(0.85, 0.85, 0.90)
	_fps_btn.modulate = Color(0.55, 1.0, 0.72) if fps else Color(0.85, 0.85, 0.90)
