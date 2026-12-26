extends Node
## Global campaign state, difficulty scaling, weapons, achievements & settings.

signal stats_changed
signal achievement_unlocked(ach_id: String, title: String)

const DIFFICULTY_NAMES: Array[String] = ["RECRUIT", "VETERAN", "NIGHTMARE"]
const DIFFICULTY_ENEMY_HP: Array[float] = [0.75, 1.0, 1.45]
const DIFFICULTY_ENEMY_DMG: Array[float] = [0.70, 1.0, 1.35]

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "first_blood",   "title": "FIRST BLOOD",       "desc": "Eliminate your first enemy unit."},
	{"id": "boss_hunter",   "title": "IRON BREAKER",      "desc": "Defeat your first campaign boss."},
	{"id": "stage_1",       "title": "JUNGLE GHOST",      "desc": "Clear Stage 1: Emerald Fang."},
	{"id": "stage_3",       "title": "DUNE RUNNER",       "desc": "Clear Stage 3: Red Dune."},
	{"id": "stage_5",       "title": "LAB RAT",           "desc": "Clear Stage 5: Bio-Vault 9."},
	{"id": "stage_8",       "title": "NEON PHANTOM",      "desc": "Clear Stage 8: Neon Spire."},
	{"id": "stage_10",      "title": "APOCALYPSE SLAYER", "desc": "Complete the entire 10-stage campaign."},
	{"id": "arsenal",       "title": "FULL ARSENAL",      "desc": "Unlock all 8 weapons in one run."},
	{"id": "max_upgrade",   "title": "OVERCLOCKED",       "desc": "Upgrade any weapon to Level 3."},
	{"id": "secret_1",      "title": "PATHFINDER",        "desc": "Discover a hidden secret Intel Relic."},
	{"id": "secret_5",      "title": "RELIC HUNTER",      "desc": "Discover 5 hidden Intel Relics."},
	{"id": "killer_100",    "title": "SHADOW REAPER",     "desc": "Defeat 100 hostile forces."},
	{"id": "nightmare",     "title": "ZERO MERCY",        "desc": "Clear any stage on Nightmare difficulty."},
	{"id": "combo_10",      "title": "UNSTOPPABLE",       "desc": "Reach a 10x kill combo."},
]

var current_stage: int = 1
var score: int = 0
var lives: int = 3
var max_hp: float = 100.0
var hp: float = 100.0
var shield: float = 0.0
var grenades: int = 3
var surge_energy: float = 100.0 # 0..100 for Shadow Surge overdrive
var stage_kills: int = 0
var stage_relics_found: int = 0
var combo_count: int = 0
var combo_timer: float = 0.0
var checkpoint_pos: Vector2 = Vector2.ZERO
var has_checkpoint: bool = false

var unlocked_weapons: Array[String] = ["assault"]
var current_weapon_idx: int = 0
var weapon_ammo: Dictionary = {}
var weapon_levels: Dictionary = {}

var active_touch_layout_edit: bool = false

func _ready() -> void:
	reset_weapon_inventory()

func _process(delta: float) -> void:
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_count = 0

func get_difficulty() -> int:
	return clampi(int(SaveSystem.data.get("difficulty", 1)), 0, 2)

func set_difficulty(d: int) -> void:
	SaveSystem.data["difficulty"] = clampi(d, 0, 2)
	SaveSystem.save_game()

func get_enemy_hp_mult() -> float:
	return DIFFICULTY_ENEMY_HP[get_difficulty()]

func get_enemy_dmg_mult() -> float:
	return DIFFICULTY_ENEMY_DMG[get_difficulty()]

func get_setting(key: String, default_val: Variant = null) -> Variant:
	var s: Dictionary = SaveSystem.data.get("settings", {})
	return s.get(key, default_val)

func set_setting(key: String, val: Variant) -> void:
	if not SaveSystem.data.has("settings"):
		SaveSystem.data["settings"] = {}
	SaveSystem.data["settings"][key] = val
	SaveSystem.save_game()

func start_new_campaign() -> void:
	current_stage = 1
	score = 0
	lives = 3
	reset_weapon_inventory()
	prepare_stage(1)

func prepare_stage(stage_num: int) -> void:
	current_stage = clampi(stage_num, 1, 10)
	max_hp = 100.0 if get_difficulty() != 0 else 125.0
	hp = max_hp
	shield = 25.0 if get_difficulty() == 0 else 0.0
	grenades = 3
	surge_energy = 100.0
	stage_kills = 0
	stage_relics_found = 0
	combo_count = 0
	combo_timer = 0.0
	has_checkpoint = false
	checkpoint_pos = Vector2(180, 460)
	if unlocked_weapons.is_empty():
		reset_weapon_inventory()
	emit_signal("stats_changed")

func reset_weapon_inventory() -> void:
	unlocked_weapons = ["assault", "spread"]
	current_weapon_idx = 0
	weapon_ammo.clear()
	weapon_levels.clear()
	for id in WeaponDB.WEAPON_IDS:
		weapon_levels[id] = 1
		weapon_ammo[id] = int(WeaponDB.get_def(id)["max_ammo"])

func get_current_weapon() -> String:
	if unlocked_weapons.is_empty():
		unlocked_weapons = ["assault"]
	current_weapon_idx = posmod(current_weapon_idx, unlocked_weapons.size())
	return unlocked_weapons[current_weapon_idx]

func cycle_weapon(dir: int = 1) -> String:
	if unlocked_weapons.size() <= 1:
		return get_current_weapon()
	var tries := unlocked_weapons.size()
	while tries > 0:
		current_weapon_idx = posmod(current_weapon_idx + dir, unlocked_weapons.size())
		var id := unlocked_weapons[current_weapon_idx]
		var def := WeaponDB.get_def(id)
		if bool(def["infinite"]) or int(weapon_ammo.get(id, 0)) > 0:
			break
		tries -= 1
	emit_signal("stats_changed")
	return get_current_weapon()

func grant_weapon(id: String) -> String:
	var def := WeaponDB.get_def(id)
	var is_new := not unlocked_weapons.has(id)
	if is_new:
		unlocked_weapons.append(id)
		weapon_levels[id] = 1
		weapon_ammo[id] = int(def["max_ammo"])
		if unlocked_weapons.size() >= WeaponDB.WEAPON_IDS.size():
			unlock_achievement("arsenal")
	else:
		# Already owned: refill ammo & upgrade up to Lv 3!
		weapon_ammo[id] = mini(int(def["max_ammo"]), int(weapon_ammo.get(id, 0)) + int(def["max_ammo"]) / 2)
		var lv := int(weapon_levels.get(id, 1))
		if lv < 3:
			weapon_levels[id] = lv + 1
			if lv + 1 >= 3:
				unlock_achievement("max_upgrade")
	current_weapon_idx = unlocked_weapons.find(id)
	emit_signal("stats_changed")
	return "NEW" if is_new else "UPGRADED"

func upgrade_current_weapon() -> bool:
	var id := get_current_weapon()
	var lv := int(weapon_levels.get(id, 1))
	var def := WeaponDB.get_def(id)
	if not bool(def["infinite"]):
		weapon_ammo[id] = int(def["max_ammo"])
	if lv < 3:
		weapon_levels[id] = lv + 1
		if lv + 1 >= 3:
			unlock_achievement("max_upgrade")
		emit_signal("stats_changed")
		return true
	emit_signal("stats_changed")
	return false

func consume_ammo(id: String, amount: int = 1) -> bool:
	var def := WeaponDB.get_def(id)
	if bool(def["infinite"]):
		return true
	var cur := int(weapon_ammo.get(id, 0))
	if cur <= 0:
		current_weapon_idx = 0
		emit_signal("stats_changed")
		return false
	weapon_ammo[id] = maxi(0, cur - amount)
	if int(weapon_ammo[id]) == 0:
		cycle_weapon(1)
	emit_signal("stats_changed")
	return true

func add_score(pts: int) -> void:
	var mult := 1.0 + minf(combo_count, 10) * 0.1
	score += int(round(pts * mult))
	emit_signal("stats_changed")

func register_kill(is_boss: bool = false) -> void:
	stage_kills += 1
	combo_count += 1
	combo_timer = 3.2
	surge_energy = minf(100.0, surge_energy + (30.0 if is_boss else 6.0))
	SaveSystem.data["total_kills"] = int(SaveSystem.data.get("total_kills", 0)) + 1
	unlock_achievement("first_blood")
	if int(SaveSystem.data["total_kills"]) >= 100:
		unlock_achievement("killer_100")
	if combo_count >= 10:
		unlock_achievement("combo_10")
	if is_boss:
		SaveSystem.data["bosses_defeated"] = int(SaveSystem.data.get("bosses_defeated", 0)) + 1
		unlock_achievement("boss_hunter")
	emit_signal("stats_changed")

func register_secret_relic() -> void:
	stage_relics_found += 1
	var key := str(current_stage)
	var relics: Dictionary = SaveSystem.data.get("stage_relics", {})
	relics[key] = maxi(int(relics.get(key, 0)), stage_relics_found)
	SaveSystem.data["stage_relics"] = relics
	SaveSystem.data["total_secrets"] = int(SaveSystem.data.get("total_secrets", 0)) + 1
	unlock_achievement("secret_1")
	if int(SaveSystem.data["total_secrets"]) >= 5:
		unlock_achievement("secret_5")
	SaveSystem.save_game()
	emit_signal("stats_changed")

func complete_current_stage() -> void:
	var completed: Array = SaveSystem.data.get("completed_stages", [])
	if not completed.has(current_stage):
		completed.append(current_stage)
	SaveSystem.data["completed_stages"] = completed
	var unlocked := int(SaveSystem.data.get("unlocked_stage", 1))
	SaveSystem.data["unlocked_stage"] = maxi(unlocked, mini(10, current_stage + 1))
	var best: Dictionary = SaveSystem.data.get("best_scores", {})
	var k := str(current_stage)
	best[k] = maxi(int(best.get(k, 0)), score)
	SaveSystem.data["best_scores"] = best
	if current_stage == 1: unlock_achievement("stage_1")
	if current_stage == 3: unlock_achievement("stage_3")
	if current_stage == 5: unlock_achievement("stage_5")
	if current_stage == 8: unlock_achievement("stage_8")
	if current_stage == 10: unlock_achievement("stage_10")
	if get_difficulty() == 2: unlock_achievement("nightmare")
	SaveSystem.save_game()

func unlock_achievement(ach_id: String) -> void:
	var achs: Array = SaveSystem.data.get("achievements", [])
	if achs.has(ach_id):
		return
	achs.append(ach_id)
	SaveSystem.data["achievements"] = achs
	SaveSystem.save_game()
	for a in ACHIEVEMENTS:
		if a["id"] == ach_id:
			emit_signal("achievement_unlocked", ach_id, str(a["title"]))
			return

func is_achievement_unlocked(ach_id: String) -> bool:
	var achs: Array = SaveSystem.data.get("achievements", [])
	return achs.has(ach_id)
