extends Control
## Offline Achievements screen displaying all 14 campaign milestones.

func _ready() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.055, 0.095)
	add_child(bg)

	var unlocked_count := (SaveSystem.data.get("achievements", []) as Array).size()
	var hdr := Label.new()
	hdr.text = "ACHIEVEMENTS  (%d / %d)" % [unlocked_count, GameState.ACHIEVEMENTS.size()]
	hdr.position = Vector2(48, 24)
	hdr.add_theme_font_size_override("font_size", 28)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	add_child(hdr)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.position = Vector2(48, 86)
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)

	for a in GameState.ACHIEVEMENTS:
		var done := GameState.is_achievement_unlocked(str(a["id"]))
		var panel := ColorRect.new()
		panel.custom_minimum_size = Vector2(580, 62)
		panel.color = Color(0.11, 0.24, 0.16, 0.92) if done else Color(0.09, 0.11, 0.16, 0.88)
		var lbl := Label.new()
		lbl.position = Vector2(16, 8)
		lbl.text = "%s  %s\n%s" % ["[UNLOCKED]" if done else "[LOCKED]", str(a["title"]), str(a["desc"])]
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.62) if done else Color(0.75, 0.78, 0.85))
		panel.add_child(lbl)
		grid.add_child(panel)

	var back := Button.new()
	back.text = "← BACK TO MENU"
	back.position = Vector2(48, 620)
	back.custom_minimum_size = Vector2(240, 52)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_back", 0.03)
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	add_child(back)
