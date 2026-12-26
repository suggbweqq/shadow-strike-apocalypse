extends Control
## Professional Main Menu with animated apocalypse parallax background,
## floating ember particles, and 100% offline campaign navigation.

var _mid: TextureRect
var _t: float = 0.0

func _ready() -> void:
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
	shade.color = Color(0.02, 0.02, 0.05, 0.42)
	add_child(shade)

	var p := CPUParticles2D.new()
	p.position = Vector2(640, 740)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(700, 10)
	p.amount = 42
	p.lifetime = 4.5
	p.direction = Vector2(0.1, -1.0)
	p.initial_velocity_min = 50
	p.initial_velocity_max = 120
	p.scale_amount_min = 2.5
	p.scale_amount_max = 5.0
	p.color = Color(1.0, 0.42, 0.14, 0.72)
	add_child(p)

func _build_ui() -> void:
	var logo := TextureRect.new()
	logo.texture = load("res://assets/icons/splash_logo.png")
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -380
	logo.offset_top = 34
	logo.offset_right = 380
	logo.offset_bottom = 228
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(logo)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -190
	box.offset_top = -64
	box.offset_right = 190
	box.offset_bottom = 276
	box.add_theme_constant_override("separation", 12)
	add_child(box)

	var unlocked := int(SaveSystem.data.get("unlocked_stage", 1))
	var entries := [
		["PLAY CAMPAIGN (20 STAGES)", Callable(self, "_on_play_campaign")],
		["CONTINUE (STAGE %d/20)" % unlocked, Callable(self, "_on_continue")],
		["SOLDIERS & POWERS (5)", Callable(self, "_on_char_select")],
		["LEVEL SELECT (20)", Callable(self, "_on_level_select")],
		["ACHIEVEMENTS", Callable(self, "_on_achievements")],
		["SETTINGS & CONTROLS", Callable(self, "_on_settings")],
	]
	for item in entries:
		var btn := Button.new()
		btn.text = str(item[0])
		btn.custom_minimum_size = Vector2(360, 52)
		btn.add_theme_font_size_override("font_size", 20)
		var cb: Callable = item[1]
		btn.pressed.connect(_on_menu_btn.bind(cb))
		box.add_child(btn)

	var foot := Label.new()
	foot.text = "v2.0  •  100% OFFLINE  •  20 STAGES  •  5 SOLDIERS  •  5 POWERS  •  12 BOSSES"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	foot.offset_left = -340
	foot.offset_top = -36
	foot.offset_right = 340
	foot.offset_bottom = -12
	foot.add_theme_font_size_override("font_size", 13)
	foot.modulate = Color(0.8, 0.85, 0.95, 0.72)
	add_child(foot)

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
		_mid.position.x = sin(_t * 0.25) * 18.0
