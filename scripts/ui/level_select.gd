extends Control
## 20-Stage Level Select screen with scrollable grid, Difficulty Selector, Best Scores & Relics.

var _diff_btn: Button

func _ready() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.055, 0.095)
	add_child(bg)

	var hdr := Label.new()
	hdr.text = "SELECT MISSION  (20 CAMPAIGN STAGES)"
	hdr.position = Vector2(36, 18)
	hdr.add_theme_font_size_override("font_size", 26)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	add_child(hdr)

	_diff_btn = Button.new()
	_diff_btn.position = Vector2(960, 14)
	_diff_btn.custom_minimum_size = Vector2(280, 44)
	_diff_btn.add_theme_font_size_override("font_size", 16)
	_update_diff_label()
	_diff_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_click", 0.03)
		GameState.set_difficulty((GameState.get_difficulty() + 1) % 3)
		_update_diff_label()
	)
	add_child(_diff_btn)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(32, 72)
	scroll.size = Vector2(1216, 530)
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
		card.text = "STG %d%s: %s\n%s\nBOSS: %s\nBEST: %d  INTEL: %d" % [
			i, tag, str(st["name"]), str(st["env_label"]),
			str(st["boss_name"]), int(best.get(str(i), 0)), int(relics.get(str(i), 0))
		]
		card.add_theme_font_size_override("font_size", 12)
		card.modulate = st["accent"].lerp(Color.WHITE, 0.55)
		var stage_num := i
		card.pressed.connect(func():
			AudioManager.play_sfx("sfx_ui_click", 0.03)
			GameState.prepare_stage(stage_num)
			get_tree().change_scene_to_file("res://scenes/main/character_select.tscn")
		)
		grid.add_child(card)

	var back := Button.new()
	back.text = "← BACK TO MENU"
	back.position = Vector2(36, 622)
	back.custom_minimum_size = Vector2(240, 52)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_back", 0.03)
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	add_child(back)

func _update_diff_label() -> void:
	_diff_btn.text = "DIFFICULTY: %s" % GameState.DIFFICULTY_NAMES[GameState.get_difficulty()]
