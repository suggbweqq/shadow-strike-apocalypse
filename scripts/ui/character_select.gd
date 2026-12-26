extends Control
## Character Selection Screen — displays each soldier's EXCLUSIVE locked Superpower & Difficulty.

var _selected_char: int = 0
var _selected_diff: int = 1

var _portrait: AtlasTexture
var _portrait_rect: TextureRect
var _name_lbl: Label
var _role_lbl: Label
var _desc_lbl: Label
var _bars: Array[ColorRect] = []
var _diff_btns: Array[Button] = []
var _char_btns: Array[Button] = []
var _power_title: Label
var _power_cd: Label
var _power_desc: Label

func _ready() -> void:
	_selected_char = GameState.selected_character_idx
	_selected_diff = GameState.get_difficulty()
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.035, 0.048, 0.088)
	add_child(bg)

	var hdr := Label.new()
	hdr.text = "SELECT SOLDIER  •  UNIQUE SUPERPOWER & DIFFICULTY"
	hdr.position = Vector2(36, 18)
	hdr.add_theme_font_size_override("font_size", 24)
	hdr.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	add_child(hdr)

	var cbox := VBoxContainer.new()
	cbox.position = Vector2(36, 68)
	cbox.add_theme_constant_override("separation", 10)
	add_child(cbox)

	var portraits_tex := load("res://assets/sprites/portraits_sheet.png") as Texture2D
	for i in CharacterDB.get_character_count():
		var ch := CharacterDB.get_character(i)
		var pdef := CharacterDB.get_power(str(ch["default_power"]))
		var b := Button.new()
		b.custom_minimum_size = Vector2(330, 76)
		b.text = "%s\n%s  •  %s" % [str(ch["name"]), str(ch["role"]), str(pdef["name"])]
		b.add_theme_font_size_override("font_size", 14)
		var idx := i
		b.pressed.connect(func():
			AudioManager.play_sfx("sfx_ui_click", 0.03)
			_selected_char = idx
			_refresh()
		)
		cbox.add_child(b)
		_char_btns.append(b)

	# Center card: soldier portrait + stats
	var card := ColorRect.new()
	card.position = Vector2(392, 68)
	card.size = Vector2(440, 424)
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
	_name_lbl.position = Vector2(16, 172); _name_lbl.custom_minimum_size = Vector2(408, 30)
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.add_theme_font_size_override("font_size", 22)
	card.add_child(_name_lbl)

	_role_lbl = Label.new()
	_role_lbl.position = Vector2(16, 200); _role_lbl.custom_minimum_size = Vector2(408, 22)
	_role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_role_lbl.add_theme_font_size_override("font_size", 14)
	card.add_child(_role_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.position = Vector2(22, 228); _desc_lbl.custom_minimum_size = Vector2(396, 56)
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_lbl.add_theme_font_size_override("font_size", 14)
	_desc_lbl.modulate = Color(0.86, 0.90, 0.98)
	card.add_child(_desc_lbl)

	var stat_names := ["HEALTH", "SPEED", "FIREPOWER", "SUPPORT"]
	var stat_cols := [Color(0.22,0.92,0.45), Color(0.0,0.9,1.0), Color(1.0,0.45,0.2), Color(1.0,0.82,0.22)]
	for s in 4:
		var sy := 298 + s * 28
		var sl := Label.new()
		sl.text = stat_names[s]; sl.position = Vector2(26, sy)
		sl.add_theme_font_size_override("font_size", 13)
		card.add_child(sl)
		var bgb := ColorRect.new()
		bgb.position = Vector2(126, sy + 4); bgb.size = Vector2(280, 12)
		bgb.color = Color(0.14, 0.16, 0.24)
		card.add_child(bgb)
		var fill := ColorRect.new()
		fill.size = Vector2(180, 12); fill.color = stat_cols[s]
		bgb.add_child(fill)
		_bars.append(fill)

	# Right column: Signature Locked Superpower Card + Difficulty Modes
	var pcard := ColorRect.new()
	pcard.position = Vector2(858, 68)
	pcard.size = Vector2(386, 260)
	pcard.color = Color(0.07, 0.09, 0.18, 0.96)
	add_child(pcard)

	var picon := TextureRect.new()
	picon.texture = load("res://assets/ui/btn_superpower.png")
	picon.position = Vector2(145, 16); picon.size = Vector2(96, 96)
	picon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pcard.add_child(picon)

	_power_title = Label.new()
	_power_title.position = Vector2(16, 120); _power_title.custom_minimum_size = Vector2(354, 28)
	_power_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_power_title.add_theme_font_size_override("font_size", 22)
	pcard.add_child(_power_title)

	_power_cd = Label.new()
	_power_cd.position = Vector2(16, 150); _power_cd.custom_minimum_size = Vector2(354, 22)
	_power_cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_power_cd.add_theme_font_size_override("font_size", 14)
	_power_cd.modulate = Color(0.75, 0.92, 1.0)
	pcard.add_child(_power_cd)

	_power_desc = Label.new()
	_power_desc.position = Vector2(18, 178); _power_desc.custom_minimum_size = Vector2(350, 72)
	_power_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_power_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_power_desc.add_theme_font_size_override("font_size", 14)
	_power_desc.modulate = Color(0.90, 0.94, 1.0)
	pcard.add_child(_power_desc)

	var d_hdr := Label.new()
	d_hdr.text = "DIFFICULTY MODE"
	d_hdr.position = Vector2(858, 356)
	d_hdr.add_theme_font_size_override("font_size", 16)
	d_hdr.add_theme_color_override("font_color", Color(1.0, 0.72, 0.22))
	add_child(d_hdr)

	var dbox := HBoxContainer.new()
	dbox.position = Vector2(858, 386)
	dbox.add_theme_constant_override("separation", 10)
	add_child(dbox)
	for d in 3:
		var db := Button.new()
		db.text = GameState.DIFFICULTY_NAMES[d]
		db.custom_minimum_size = Vector2(122, 48)
		db.add_theme_font_size_override("font_size", 15)
		var d_idx := d
		db.pressed.connect(func():
			AudioManager.play_sfx("sfx_ui_click", 0.03)
			_selected_diff = d_idx
			_refresh()
		)
		dbox.add_child(db)
		_diff_btns.append(db)

	var tip := Label.new()
	tip.text = "TIP: Hold DOWN on joystick + JUMP to drop through elevated platforms!"
	tip.position = Vector2(392, 514)
	tip.custom_minimum_size = Vector2(852, 24)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 14)
	tip.modulate = Color(0.62, 0.92, 1.0)
	add_child(tip)

	var back := Button.new()
	back.text = "← BACK"
	back.position = Vector2(36, 568); back.custom_minimum_size = Vector2(220, 62)
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_back", 0.03)
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	add_child(back)

	var deploy := Button.new()
	deploy.text = "START STAGE %d  →" % GameState.current_stage
	deploy.position = Vector2(858, 568); deploy.custom_minimum_size = Vector2(386, 62)
	deploy.add_theme_font_size_override("font_size", 22)
	deploy.pressed.connect(func():
		AudioManager.play_sfx("sfx_ui_click", 0.03)
		GameState.set_character(_selected_char)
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
	var pid := str(ch["default_power"])
	var pdef := CharacterDB.get_power(pid)
	var cd := float(pdef["cooldown"]) * float(ch["cdr_mult"])
	_portrait.region = Rect2(int(ch["row"]) * 128, 0, 128, 128)
	_name_lbl.text = str(ch["name"])
	_name_lbl.modulate = ch["accent"]
	_role_lbl.text = str(ch["role"])
	_desc_lbl.text = str(ch["desc"])
	_bars[0].size.x = 280.0 * (float(ch["stat_hp"]) / 100.0)
	_bars[1].size.x = 280.0 * (float(ch["stat_spd"]) / 100.0)
	_bars[2].size.x = 280.0 * (float(ch["stat_pwr"]) / 100.0)
	_bars[3].size.x = 280.0 * (float(ch["stat_sup"]) / 100.0)

	_power_title.text = str(pdef["name"])
	_power_title.modulate = pdef["color"]
	_power_cd.text = "SIGNATURE SUPERPOWER  •  COOLDOWN: %.1fs" % cd
	_power_desc.text = str(pdef["desc"])

	for i in _char_btns.size():
		_char_btns[i].modulate = Color(1.0, 0.92, 0.55) if i == _selected_char else Color(0.8, 0.85, 0.95)
	var dcols := [Color(0.35, 1.0, 0.55), Color(1.0, 0.85, 0.28), Color(1.0, 0.3, 0.25)]
	for d in 3:
		_diff_btns[d].modulate = dcols[d] if d == _selected_diff else Color(0.7, 0.72, 0.8)
