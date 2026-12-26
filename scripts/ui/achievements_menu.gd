extends Control
## Polished Achievements screen with scrollable glass cards & unlock progress bar.

func _ready() -> void:
	UITheme.apply_to(self)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.032, 0.044, 0.082)
	add_child(bg)

	var unlocked_count := (SaveSystem.data.get("achievements", []) as Array).size()
	var total := GameState.ACHIEVEMENTS.size()
	var hdr := Label.new()
	hdr.text = "ACHIEVEMENTS  (%d / %d)" % [unlocked_count, total]
	hdr.position = Vector2(44, 20)
	hdr.add_theme_font_size_override("font_size", 26)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	add_child(hdr)

	var bar_bg := ColorRect.new()
	bar_bg.position = Vector2(44, 62); bar_bg.size = Vector2(1192, 12)
	bar_bg.color = Color(0.12, 0.15, 0.24)
	add_child(bar_bg)
	var bar_fill := ColorRect.new()
	bar_fill.size = Vector2(1192.0 * float(unlocked_count) / maxf(1.0, float(total)), 12)
	bar_fill.color = Color(0.22, 0.95, 0.50)
	bar_bg.add_child(bar_fill)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(44, 88); scroll.size = Vector2(1192, 504)
	add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)

	for a in GameState.ACHIEVEMENTS:
		var done := GameState.is_achievement_unlocked(str(a["id"]))
		var bcol := Color(0.22, 0.95, 0.50, 0.9) if done else Color(0.28, 0.36, 0.52, 0.65)
		var bgc := Color(0.07, 0.18, 0.12, 0.94) if done else Color(0.06, 0.08, 0.14, 0.90)
		var panel := Panel.new()
		panel.custom_minimum_size = Vector2(582, 64)
		panel.add_theme_stylebox_override("panel", UITheme.make_card(bgc, bcol, 10, 2))
		var lbl := Label.new()
		lbl.position = Vector2(18, 9)
		lbl.text = "%s  %s\n%s" % ["[UNLOCKED]" if done else "[LOCKED]", str(a["title"]), str(a["desc"])]
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.72) if done else Color(0.78, 0.82, 0.90))
		panel.add_child(lbl)
		grid.add_child(panel)

	var back := Button.new()
	back.text = "← BACK TO MENU"
	back.position = Vector2(44, 616)
	back.custom_minimum_size = Vector2(240, 52)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_back", 0.03)
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	add_child(back)
