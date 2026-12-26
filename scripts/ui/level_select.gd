extends Control
## 10-Stage Level Select screen with Difficulty Selector, Best Scores & Relics.

var _diff_btn: Button

func _ready() -> void:
	_build_bg()
	_build_ui()

func _build_bg() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.055, 0.095)
	add_child(bg)

func _build_ui() -> void:
	var hdr := Label.new()
	hdr.text = "SELECT MISSION  (10 CAMPAIGN STAGES)"
	hdr.position = Vector2(36, 20)
	hdr.add_theme_font_size_override("font_size", 28)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	add_child(hdr)

	_diff_btn = Button.new()
	_diff_btn.position = Vector2(960, 18)
	_diff_btn.custom_minimum_size = Vector2(280, 44)
	_diff_btn.add_theme_font_size_override("font_size", 16)
	_update_diff_label()
	_diff_btn.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_click", 0.03)
		GameState.set_difficulty((GameState.get_difficulty() + 1) % 3)
		_update_diff_label()
	)
	add_child(_diff_btn)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.position = Vector2(36, 84)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	add_child(grid)

	var unlocked := int(SaveSystem.data.get("unlocked_stage", 1))
	var completed: Array = SaveSystem.data.get("completed_stages", [])
	var best: Dictionary = SaveSystem.data.get("best_scores", {})
	var relics: Dictionary = SaveSystem.data.get("stage_relics", {})

	for i in range(1, 11):
		var st := LevelDB.get_stage(i)
		var is_done := completed.has(i)
		var card := Button.new()
		card.custom_minimum_size = Vector2(228, 224)
		var tag := " [CLEARED]" if is_done else (" [READY]" if i <= unlocked else "")
		card.text = "STAGE %d%s\n%s\n\n%s\n\nBOSS: %s\nBEST: %d  INTEL: %d" % [
			i, tag, str(st["name"]), str(st["env_label"]),
			str(st["boss_name"]), int(best.get(str(i), 0)), int(relics.get(str(i), 0))
		]
		card.add_theme_font_size_override("font_size", 13)
		card.modulate = st["accent"].lerp(Color.WHITE, 0.55)
		var stage_num := i
		card.pressed.connect(func():
			AudioManager.play_sfx("sfx_ui_click", 0.03)
			GameState.prepare_stage(stage_num)
			get_tree().change_scene_to_file("res://scenes/main/story_briefing.tscn")
		)
		grid.add_child(card)

	var back := Button.new()
	back.text = "← BACK TO MENU"
	back.position = Vector2(36, 616)
	back.custom_minimum_size = Vector2(240, 52)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_back", 0.03)
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	add_child(back)

func _update_diff_label() -> void:
	_diff_btn.text = "DIFFICULTY: %s" % GameState.DIFFICULTY_NAMES[GameState.get_difficulty()]
