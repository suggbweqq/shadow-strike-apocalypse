extends Node
## Handles fully offline local persistence using user://shadow_strike_save.json.

const SAVE_PATH := "user://shadow_strike_save.json"
const BACKUP_PATH := "user://shadow_strike_save.bak"

var data: Dictionary = {}

func _ready() -> void:
	load_game()

func get_default_data() -> Dictionary:
	return {
		"version": 1,
		"unlocked_stage": 1,
		"completed_stages": [],
		"best_scores": {},
		"stage_relics": {},
		"total_kills": 0,
		"bosses_defeated": 0,
		"total_secrets": 0,
		"achievements": [],
		"difficulty": 1, # 0=Recruit, 1=Veteran, 2=Nightmare
		"settings": {
			"music_volume": 0.75,
			"sfx_volume": 0.85,
			"graphics_quality": 2, # 0=Low, 1=Med, 2=High
			"screen_shake": true,
			"show_fps": false,
			"control_opacity": 0.80,
			"control_scale": 1.0,
			"control_offsets": {
				"joy": [0.0, 0.0],
				"fire": [0.0, 0.0],
				"jump": [0.0, 0.0],
				"crouch": [0.0, 0.0],
				"weapon": [0.0, 0.0],
				"special": [0.0, 0.0],
			},
		},
	}

func load_game() -> void:
	var loaded := _read_json(SAVE_PATH)
	if loaded.is_empty():
		loaded = _read_json(BACKUP_PATH)
	var defaults := get_default_data()
	if loaded.is_empty():
		data = defaults
		save_game()
		return
	data = _merge_dict(defaults, loaded)

func save_game() -> void:
	var json_str := JSON.stringify(data, "\t")
	if FileAccess.file_exists(SAVE_PATH):
		var prev := FileAccess.get_file_as_string(SAVE_PATH)
		if prev.length() > 10:
			var bak := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
			if bak:
				bak.store_string(prev)
				bak.close()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(json_str)
		f.close()

func reset_progress() -> void:
	var keep_settings: Dictionary = data.get("settings", get_default_data()["settings"])
	data = get_default_data()
	data["settings"] = keep_settings
	save_game()

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	if txt.is_empty():
		return {}
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed
	return {}

func _merge_dict(base: Dictionary, override: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k in override.keys():
		if out.has(k) and out[k] is Dictionary and override[k] is Dictionary:
			out[k] = _merge_dict(out[k], override[k])
		else:
			out[k] = override[k]
	return out
