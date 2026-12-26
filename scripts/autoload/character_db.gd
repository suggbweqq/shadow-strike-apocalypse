extends Node
## 5 Distinct Playable Soldier Classes — Each with ONE EXCLUSIVE Superpower.

const CHARACTER_IDS: Array[String] = ["assault", "heavy", "shadow", "tech", "medic"]
const POWER_IDS: Array[String] = ["overdrive", "shield", "phase_dash", "drone", "med_pulse"]

const CHARACTERS: Array[Dictionary] = [
	{
		"id": "assault", "row": 0, "name": "VEX-09 SPECTER", "role": "ASSAULT SOLDIER",
		"accent": Color(1.0, 0.25, 0.20),
		"desc": "Balanced frontline commando. Steady aim, reliable mobility & devastating firepower.",
		"max_hp": 100.0, "move_speed": 350.0, "jump_mult": 1.0, "fire_rate_mult": 1.0,
		"dmg_mult": 1.0, "cdr_mult": 1.0, "regen_hps": 0.0, "start_shield": 0.0,
		"default_power": "overdrive", "start_weapon": "assault",
		"stat_hp": 70, "stat_spd": 75, "stat_pwr": 80, "stat_sup": 60,
	},
	{
		"id": "heavy", "row": 1, "name": "BRUTUS-7 IRONWALL", "role": "HEAVY GUNNER",
		"accent": Color(1.0, 0.65, 0.14),
		"desc": "Armored juggernaut carrying heavy ordnance. +40% health and +18% weapon damage.",
		"max_hp": 140.0, "move_speed": 300.0, "jump_mult": 0.94, "fire_rate_mult": 1.05,
		"dmg_mult": 1.18, "cdr_mult": 1.0, "regen_hps": 0.0, "start_shield": 20.0,
		"default_power": "shield", "start_weapon": "hmg",
		"stat_hp": 100, "stat_spd": 50, "stat_pwr": 95, "stat_sup": 70,
	},
	{
		"id": "shadow", "row": 2, "name": "NYX-4 WRAITH", "role": "SHADOW OPERATIVE",
		"accent": Color(1.0, 0.22, 0.70),
		"desc": "Stealth-trained infiltrator. Fastest sprint, higher jump, rapid trigger speed.",
		"max_hp": 85.0, "move_speed": 420.0, "jump_mult": 1.10, "fire_rate_mult": 0.86,
		"dmg_mult": 1.08, "cdr_mult": 1.0, "regen_hps": 0.0, "start_shield": 0.0,
		"default_power": "phase_dash", "start_weapon": "spread",
		"stat_hp": 55, "stat_spd": 100, "stat_pwr": 85, "stat_sup": 65,
	},
	{
		"id": "tech", "row": 3, "name": "VOLT-2 CIPHER", "role": "TECH SPECIALIST",
		"accent": Color(0.0, 0.92, 1.0),
		"desc": "Battlefield engineer. Bonus starting shield, precision laser & autonomous combat drone.",
		"max_hp": 95.0, "move_speed": 355.0, "jump_mult": 1.0, "fire_rate_mult": 0.96,
		"dmg_mult": 1.0, "cdr_mult": 0.85, "regen_hps": 0.0, "start_shield": 35.0,
		"default_power": "drone", "start_weapon": "laser",
		"stat_hp": 65, "stat_spd": 75, "stat_pwr": 75, "stat_sup": 95,
	},
	{
		"id": "medic", "row": 4, "name": "AEGIS-5 VALKYRIE", "role": "COMBAT MEDIC",
		"accent": Color(0.20, 0.92, 0.45),
		"desc": "Field survival specialist. Passive health regeneration & emergency Medical Pulse.",
		"max_hp": 115.0, "move_speed": 340.0, "jump_mult": 1.0, "fire_rate_mult": 1.0,
		"dmg_mult": 0.95, "cdr_mult": 0.92, "regen_hps": 1.8, "start_shield": 15.0,
		"default_power": "med_pulse", "start_weapon": "assault",
		"stat_hp": 85, "stat_spd": 70, "stat_pwr": 65, "stat_sup": 100,
	},
]

const POWERS: Dictionary = {
	"overdrive": {
		"name": "OVERDRIVE", "short": "OVDR", "cooldown": 14.0, "owner": "assault",
		"color": Color(1.0, 0.48, 0.14), "sfx": "sfx_overdrive",
		"desc": "ASSAULT EXCLUSIVE — 6.5s surge: +45% fire rate, +25% speed, +30% weapon damage.",
	},
	"shield": {
		"name": "IRON SHIELD", "short": "SHLD", "cooldown": 15.0, "owner": "heavy",
		"color": Color(0.22, 0.82, 1.0), "sfx": "sfx_shield",
		"desc": "HEAVY EXCLUSIVE — 6s protective energy dome absorbing up to 80 damage.",
	},
	"phase_dash": {
		"name": "PHASE DASH", "short": "DASH", "cooldown": 8.0, "owner": "shadow",
		"color": Color(1.0, 0.24, 0.76), "sfx": "sfx_dash",
		"desc": "SHADOW EXCLUSIVE — Fast physics-safe evasive dash with 0.4s phase protection.",
	},
	"drone": {
		"name": "COMBAT DRONE", "short": "DRNE", "cooldown": 17.0, "owner": "tech",
		"color": Color(0.10, 0.95, 0.85), "sfx": "sfx_drone",
		"desc": "TECH EXCLUSIVE — Deploys an allied combat drone for 12s that tracks and fires at enemies.",
	},
	"med_pulse": {
		"name": "MEDICAL PULSE", "short": "HEAL", "cooldown": 16.0, "owner": "medic",
		"color": Color(0.20, 0.95, 0.48), "sfx": "sfx_med_pulse",
		"desc": "MEDIC EXCLUSIVE — Emits an emerald pulse restoring +45 HP, +15 Shield & clearing nearby bullets.",
	},
}

func get_character(idx: int) -> Dictionary:
	return CHARACTERS[clampi(idx, 0, CHARACTERS.size() - 1)]

func get_character_count() -> int:
	return CHARACTERS.size()

func get_power(pid: String) -> Dictionary:
	return POWERS.get(pid, POWERS["overdrive"])

func get_character_power(idx: int) -> String:
	return str(get_character(idx)["default_power"])
