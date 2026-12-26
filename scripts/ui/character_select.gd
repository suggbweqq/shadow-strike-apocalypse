extends Control
## Premium Character, Special Power & Difficulty Selection Screen.

var _selected_char: int = 0
var _selected_power: String = "airstrike"
var _selected_diff: int = 1
var _mode: String = "new" # "new" or "continue"

var _portrait: AtlasTexture
var _portrait_rect: TextureRect
var _name_lbl: Label
var _role_lbl: Label
var _desc_lbl: Label
var _bars: Array[ColorRect] = []
var _power_btns: Dictionary = {}
var _diff_btns: Array[Button] = []
var _char_btns: Array[Button] = []
var _power_desc: Label

func _ready() -> void:
	_selected_char = GameState.selected_character_idx
	_selected_power = GameState.selected_power_id
	_selected_diff = GameState.get_difficulty()
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.035, 0.048, 0.088)
	add_child(bg)

	var hdr := Label.new()
	hdr.text = "OPERATIVE LOADOUT  •  CHOOSE SOLDIER, POWER & DIFFICULTY"
	hdr.position = Vector2(36, 18)
	hdr.add_theme_font_size_override("font_size", 24)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	add_child(hdr)

	# Left column: 5 playable character buttons
	var cbox := VBoxContainer.new()
	cbox.position = Vector2(36, 68)
	cbox.add_theme_constant_override("separation", 10)
	add_child(cbox)

	var portraits_tex := load("res://assets/sprites/portraits_sheet.png") as Texture2D
	for i in CharacterDB.get_character_count():
		var ch := CharacterDB.get_character(i)
		var b := Button.new()
		b.custom_minimum_size = Vector2(320, 74)
		b.text = "%s\n%s" % [str(ch["name"]), str(ch["role"])]
		b.add_theme_font_size_override("font_size", 15)
		var idx := i
		b.pressed.connect(func():
			AudioManager.play_sfx("sfx_ui_click", 0.03)
			_selected_char = idx
			_selected_power = str(CharacterDB.get_character(idx)["default_power"])
			_refresh()
		)
		cbox.add_child(b)
		_char_btns.append(b)

	# Center card: selected soldier portrait + stats
	var card := ColorRect.new()
	card.position = Vector2(382, 68)
	card.size = Vector2(440, 416)
	card.color = Color(0.07, 0.095, 0.16, 0.96)
	add_child(card)

	_portrait = AtlasTexture.new()
	_portrait.atlas = portraits_tex
	_portrait.region = Rect2(0, 0, 128, 128)
	_portrait_rect = TextureRect.new()
	_portrait_rect.texture = _portrait
	_portrait_rect.position = Vector2(146, 16)
	_portrait_rect.size = Vector2(148, 148)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.add_child(_portrait_rect)

	_name_lbl = Label.new()
	_name_lbl.position = Vector2(16, 170)
	_name_lbl.custom_minimum_size = Vector2(408, 30)
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.add_theme_font_size_override("font_size", 22)
	card.add_child(_name_lbl)

	_role_lbl = Label.new()
	_role_lbl.position = Vector2(16, 198)
	_role_lbl.custom_minimum_size = Vector2(408, 22)
	_role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_role_lbl.add_theme_font_size_override("font_size", 14)
	card.add_child(_role_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.position = Vector2(22, 226)
	_desc_lbl.custom_minimum_size = Vector2(396, 54)
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_lbl.add_theme_font_size_override("font_size", 14)
	_desc_lbl.modulate = Color(0.86, 0.90, 0.98)
	card.add_child(_desc_lbl)

	var stat_names := ["HEALTH", "SPEED", "FIREPOWER", "SUPPORT"]
	var stat_cols := [Color(0.22,0.92,0.45), Color(0.0,0.9,1.0), Color(1.0,0.45,0.2), Color(1.0,0.82,0.22)]
	for s in 4:
		var sy := 294 + s * 28
		var sl := Label.new()
		sl.text = stat_names[s]
		sl.position = Vector2(26, sy)
		sl.add_theme_font_size_override("font_size", 13)
		card.add_child(sl)
		var bgb := ColorRect.new()
		bgb.position = Vector2(126, sy + 4); bgb.size = Vector2(280, 12)
		bgb.color = Color(0.14, 0.16, 0.24)
		card.add_child(bgb)
		var fill := ColorRect.new()
		fill.position = Vector2(0, 0); fill.size = Vector2(180, 12)
		fill.color = stat_cols[s]
		bgb.add_child(fill)
		_bars.append(fill)

	# Right column: 5 Special Powers + 3 Difficulty Modes
	var p_hdr := Label.new()
	p_hdr.text = "SPECIAL POWER (5)"
	p_hdr.position = Vector2(852, 68)
	p_hdr.add_theme_font_size_override("font_size", 16)
	p_hdr.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	add_child(p_hdr)

	var pbox := VBoxContainer.new()
	pbox.position = Vector2(852, 98)
	pbox.add_theme_constant_override("separation", 8)
	add_child(pbox)
	for pid in CharacterDB.POWER_IDS:
		var pdef := CharacterDB.get_power(pid)
		var pb := Button.new()
		pb.custom_minimum_size = Vector2(390, 44)
		pb.text = "%s  (CD: %ds)" % [str(pdef["name"]), int(pdef["cooldown"])]
		pb.add_theme_font_size_override("font_size", 15)
		var p_id := pid
		pb.pressed.connect(func():
			AudioManager.play_sfx("sfx_ui_click", 0.03)
			_selected_power = p_id
			_refresh()
		)
		pbox.add_child(pb)
		_power_btns[pid] = pb

	_power_desc = Label.new()
	_power_desc.position = Vector2(852, 366)
	_power_desc.custom_minimum_size = Vector2(390, 56)
	_power_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_power_desc.add_theme_font_size_override("font_size", 13)
	_power_desc.modulate = Color(0.75, 0.92, 1.0)
	add_child(_power_desc)

	var d_hdr := Label.new()
	d_hdr.text = "DIFFICULTY MODE"
	d_hdr.position = Vector2(852, 428)
	d_hdr.add_theme_font_size_override("font_size", 16)
	d_hdr.add_theme_color_override("font_color", Color(1.0, 0.72, 0.22))
	add_child(d_hdr)

	var dbox := HBoxContainer.new()
	dbox.position = Vector2(852, 456)
	dbox.add_theme_constant_override("separation", 10)
	add_child(dbox)
	for d in 3:
		var db := Button.new()
		db.text = GameState.DIFFICULTY_NAMES[d]
		db.custom_minimum_size = Vector2(124, 46)
		db.add_theme_font_size_override("font_size", 15)
		var d_idx := d
		db.pressed.connect(func():
			AudioManager.play_sfx("sfx_ui_click", 0.03)
			_selected_diff = d_idx
			_refresh()
		)
		dbox.add_child(db)
		_diff_btns.append(db)

	# Bottom actions
	var back := Button.new()
	back.text = "← BACK"
	back.position = Vector2(36, 566)
	back.custom_minimum_size = Vector2(220, 62)
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_back", 0.03)
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	add_child(back)

	var deploy := Button.new()
	deploy.text = "START STAGE %d  →" % GameState.current_stage
	deploy.position = Vector2(852, 566)
	deploy.custom_minimum_size = Vector2(390, 62)
	deploy.add_theme_font_size_override("font_size", 22)
	deploy.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_click", 0.03)
		GameState.set_character(_selected_char)
		GameState.set_power(_selected_power)
		GameState.set_difficulty(_selected_diff)
		if GameState.current_stage <= 1:
			GameState.start_new_campaign()
		else:
			GameState.prepare_stage(GameState.current_stage)
		get_tree().change_scene_to_file("res://scenes/main/story_briefing.tscn")
	)
	add_child(deploy)

func _refresh() -> void:
	var ch := CharacterDB.get_character(_selected_char)
	_portrait.region = Rect2(int(ch["row"]) * 128, 0, 128, 128)
	_name_lbl.text = str(ch["name"])
	_name_lbl.modulate = ch["accent"]
	_role_lbl.text = str(ch["role"])
	_desc_lbl.text = str(ch["desc"])
	_bars[0].size.x = 280.0 * (float(ch["stat_hp"]) / 100.0)
	_bars[1].size.x = 280.0 * (float(ch["stat_spd"]) / 100.0)
	_bars[2].size.x = 280.0 * (float(ch["stat_pwr"]) / 100.0)
	_bars[3].size.x = 280.0 * (float(ch["stat_sup"]) / 100.0)

	for i in _char_btns.size():
		_char_btns[i].modulate = Color(1.0, 0.92, 0.55) if i == _selected_char else Color(0.8, 0.85, 0.95)
	for pid in _power_btns.keys():
		var b: Button = _power_btns[pid]
		b.modulate = CharacterDB.get_power(pid)["color"] if pid == _selected_power else Color(0.75, 0.78, 0.88)
	_power_desc.text = str(CharacterDB.get_power(_selected_power)["desc"])

	var dcols := [Color(0.35, 1.0, 0.55), Color(1.0, 0.85, 0.28), Color(1.0, 0.3, 0.25)]
	for d in 3:
		_diff_btns[d].modulate = dcols[d] if d == _selected_diff else Color(0.7, 0.72, 0.8)
