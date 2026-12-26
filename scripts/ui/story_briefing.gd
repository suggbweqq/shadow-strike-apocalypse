extends Control
## Mission Briefing cutscene card introducing each stage's original storyline & boss.

func _ready() -> void:
	var st := LevelDB.get_stage(GameState.current_stage)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/backgrounds/bg_%s_sky.png" % str(st["theme"]))
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -420
	box.offset_top = -210
	box.offset_right = 420
	box.offset_bottom = 210
	box.add_theme_constant_override("separation", 20)
	add_child(box)

	var tag := Label.new()
	tag.text = "MISSION %d OF 20  •  %s  •  %s" % [GameState.current_stage, str(st["env_label"]), GameState.DIFFICULTY_NAMES[GameState.get_difficulty()]]
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 18)
	tag.add_theme_color_override("font_color", st["accent"])
	box.add_child(tag)

	var title := Label.new()
	title.text = str(st["name"])
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(title)

	var desc := Label.new()
	desc.text = str(st["briefing"])
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(780, 110)
	desc.add_theme_font_size_override("font_size", 22)
	desc.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))
	box.add_child(desc)

	var boss_lbl := Label.new()
	boss_lbl.text = "PRIMARY TARGET: %s" % str(st["boss_name"])
	boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_lbl.add_theme_font_size_override("font_size", 22)
	boss_lbl.add_theme_color_override("font_color", Color(1.0, 0.32, 0.24))
	box.add_child(boss_lbl)

	var btn := Button.new()
	btn.text = "DEPLOY  →"
	btn.custom_minimum_size = Vector2(320, 62)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 24)
	btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_click", 0.03)
		get_tree().change_scene_to_file("res://scenes/game/game_world.tscn")
	)
	box.add_child(btn)
