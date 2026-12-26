extends Control
## Polished 20-Stage Level Select with styled mission cards & glowing Difficulty toggle.

var _diff_btn: Button

func _ready() -> void:
	UITheme.apply_to(self)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.032, 0.044, 0.082)
	add_child(bg)

	var hdr := Label.new()
	hdr.text = "CAMPAIGN MISSIONS  (20 STAGES  •  4 ACTS)"
	hdr.position = Vector2(36, 18)
	hdr.add_theme_font_size_override("font_size", 26)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	add_child(hdr)

	_diff_btn = Button.new()
	_diff_btn.position = Vector2(960, 14)
	_diff_btn.custom_minimum_size = Vector2(280, 46)
	_diff_btn.add_theme_font_size_override("font_size", 16)
	_update_diff_label()
	_diff_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_click", 0.03)
		GameState.set_difficulty((GameState.get_difficulty() + 1) % 3)
		_update_diff_label()
	)
	add_child(_diff_btn)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(32, 74)
	scroll.size = Vector2(1216, 526)
	add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)

	var unlocked := int(SaveSystem.data.get("unlocked_stage", 1))
	var completed: Array = SaveSystem.data.get("completed_stages", [])
	var best: Dictionary = SaveSystem.data.get("best_scores", {})
	var relics: Dictionary = SaveSystem.data.get("stage_relics", {})

	for i in range(1, LevelDB.get_stage_count() + 1):
		var st := LevelDB.get_stage(i)
		var is_done := completed.has(i)
		var card := Button.new()
		card.custom_minimum_size = Vector2(228, 122)
		var tag := " [DONE]" if is_done else (" [NEXT]" if i == unlocked else "")
		card.text = "STG %d%s  •  %s\n%s\nBOSS: %s\nBEST: %d   INTEL: %d" % [
			i, tag, str(st["name"]), str(st["env_label"]),
			str(st["boss_name"]), int(best.get(str(i), 0)), int(relics.get(str(i), 0))
		]
		card.add_theme_font_size_override("font_size", 12)
		var border_col: Color = Color(0.22, 0.92, 0.45) if is_done else (Color(0.0, 0.92, 1.0) if i == unlocked else st["accent"])
		card.add_theme_stylebox_override("normal", UITheme.make_card(Color(0.065, 0.085, 0.15, 0.94), border_col.darkened(0.25), 10, 2))
		card.add_theme_stylebox_override("hover", UITheme.make_card(Color(0.11, 0.15, 0.26, 0.98), border_col, 10, 2))
		var stage_num := i
		card.pressed.connect(func():
			AudioManager.play_sfx("sfx_ui_click", 0.03)
			GameState.prepare_stage(stage_num)
			get_tree().change_scene_to_file("res://scenes/main/character_select.tscn")
		)
		grid.add_child(card)

	var back := Button.new()
	back.text = "← BACK TO MENU"
	back.position = Vector2(36, 620)
	back.custom_minimum_size = Vector2(240, 52)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_back", 0.03)
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	add_child(back)

func _update_diff_label() -> void:
	var d := GameState.get_difficulty()
	var cols := [Color(0.18, 0.82, 0.38), Color(0.95, 0.65, 0.12), Color(0.95, 0.22, 0.20)]
	_diff_btn.text = "DIFFICULTY: %s" % GameState.DIFFICULTY_NAMES[d]
	UITheme.style_primary_button(_diff_btn, cols[d])
