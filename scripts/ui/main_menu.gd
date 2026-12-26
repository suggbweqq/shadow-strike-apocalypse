extends Control
## Premium Main Menu — atmospheric apocalypse parallax, ember particles,
## glowing logo aura, bevelled tactical buttons & crisp offline badge.

var _mid: TextureRect
var _logo: TextureRect
var _t: float = 0.0

func _ready() -> void:
	UITheme.apply_to(self)
	AudioManager.play_music("music_menu")
	_build_bg()
	_build_ui()

func _build_bg() -> void:
	for layer_name in ["sky", "mid", "near"]:
		var tr := TextureRect.new()
		tr.texture = load("res://assets/backgrounds/bg_apocalypse_%s.png" % layer_name)
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(tr)
		if layer_name == "mid":
			_mid = tr

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.025, 0.055, 0.48)
	add_child(shade)

	var p := CPUParticles2D.new()
	p.position = Vector2(640, 740)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(780, 10)
	p.amount = 44
	p.lifetime = 4.6
	p.direction = Vector2(0.12, -1.0)
	p.initial_velocity_min = 48
	p.initial_velocity_max = 125
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.8
	p.color = Color(1.0, 0.42, 0.14, 0.72)
	add_child(p)

func _build_ui() -> void:
	var glow := TextureRect.new()
	glow.texture = load("res://assets/vfx/glow_circle.png")
	glow.modulate = Color(1.0, 0.22, 0.12, 0.26)
	glow.set_anchors_preset(Control.PRESET_CENTER_TOP)
	glow.offset_left = -420; glow.offset_right = 420; glow.offset_top = -10; glow.offset_bottom = 260
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(glow)

	_logo = TextureRect.new()
	_logo.texture = load("res://assets/icons/splash_logo.png")
	_logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_logo.offset_left = -360; _logo.offset_top = 24; _logo.offset_right = 360; _logo.offset_bottom = 204
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_logo)

	# Sleek centered glass menu panel (clean margin above footer!)
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -210; panel.offset_top = -118; panel.offset_right = 210; panel.offset_bottom = 248
	panel.add_theme_stylebox_override("panel", UITheme.make_card(Color(0.04, 0.055, 0.10, 0.78), Color(1.0, 0.30, 0.20, 0.55), 14, 2))
	add_child(panel)

	var box := VBoxContainer.new()
	box.position = Vector2(24, 20)
	box.size = Vector2(372, 326)
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var unlocked := int(SaveSystem.data.get("unlocked_stage", 1))
	var entries := [
		["PLAY CAMPAIGN  (20 STAGES)", Callable(self, "_on_play_campaign"), true],
		["CONTINUE  (STAGE %d/20)" % unlocked, Callable(self, "_on_continue"), false],
		["SOLDIERS & POWERS  (5)", Callable(self, "_on_char_select"), false],
		["LEVEL SELECT  (20)", Callable(self, "_on_level_select"), false],
		["ACHIEVEMENTS", Callable(self, "_on_achievements"), false],
		["SETTINGS & CONTROLS", Callable(self, "_on_settings"), false],
	]
	for item in entries:
		var btn := Button.new()
		btn.text = str(item[0])
		btn.custom_minimum_size = Vector2(360, 46)
		btn.add_theme_font_size_override("font_size", 17)
		if bool(item[2]):
			UITheme.style_primary_button(btn, Color(0.95, 0.22, 0.16))
		var cb: Callable = item[1]
		btn.pressed.connect(_on_menu_btn.bind(cb))
		box.add_child(btn)

	# Bottom info strip
	var strip := Panel.new()
	strip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	strip.offset_left = -350; strip.offset_top = -44; strip.offset_right = 350; strip.offset_bottom = -12
	strip.add_theme_stylebox_override("panel", UITheme.make_card(Color(0.03, 0.045, 0.08, 0.72), Color(0.25, 0.55, 0.80, 0.45), 14, 1))
	add_child(strip)

	var foot := Label.new()
	foot.text = "v2.5  •  OFFLINE ARM64  •  20 STAGES  •  5 SOLDIERS  •  8 WEAPONS  •  12 BOSSES"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.set_anchors_preset(Control.PRESET_FULL_RECT)
	foot.add_theme_font_size_override("font_size", 12)
	foot.modulate = Color(0.84, 0.90, 1.0, 0.88)
	strip.add_child(foot)

func _on_menu_btn(cb: Callable) -> void:
	AudioManager.play_sfx("sfx_ui_click", 0.03)
	cb.call()

func _on_play_campaign() -> void:
	GameState.current_stage = 1
	get_tree().change_scene_to_file("res://scenes/main/character_select.tscn")

func _on_continue() -> void:
	var unlocked := int(SaveSystem.data.get("unlocked_stage", 1))
	GameState.prepare_stage(unlocked)
	get_tree().change_scene_to_file("res://scenes/main/character_select.tscn")

func _on_char_select() -> void:
	get_tree().change_scene_to_file("res://scenes/main/character_select.tscn")

func _on_level_select() -> void:
	get_tree().change_scene_to_file("res://scenes/main/level_select.tscn")

func _on_achievements() -> void:
	get_tree().change_scene_to_file("res://scenes/main/achievements_menu.tscn")

func _on_settings() -> void:
	get_tree().change_scene_to_file("res://scenes/main/settings_menu.tscn")

func _process(delta: float) -> void:
	_t += delta
	if _mid:
		_mid.position.x = sin(_t * 0.25) * 16.0
	if _logo:
		_logo.offset_top = 24.0 + sin(_t * 1.4) * 3.0
		_logo.offset_bottom = 204.0 + sin(_t * 1.4) * 3.0
