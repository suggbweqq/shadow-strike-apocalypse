extends Node
## Complete 10-stage campaign definitions with unique environments, stories,
## weather, level geometry, secrets, checkpoints, enemy waves, mini-bosses & bosses.

const STAGES: Array[Dictionary] = [
	{
		"num": 1, "theme": "jungle", "name": "EMERALD FANG",
		"env_label": "TROPICAL MILITARY JUNGLE",
		"music": "music_combat_1", "weather": "spores",
		"length": 4400.0, "accent": Color(0.35, 1.0, 0.62),
		"briefing": "2049. The Iron Dominion has seized the equatorial relay. Drop into the Emerald Fang jungle canopy, breach the outpost perimeter, and destroy the IRON HYDRA MK-I heavy tank.",
		"boss_id": 0, "boss_name": "IRON HYDRA MK-I", "boss_hp": 720.0, "boss_pattern": "tank",
		"boss_weapon_reward": "spread",
		"enemies": ["soldier", "soldier", "turret", "flyer", "heavy"],
		"miniboss_type": "heavy", "miniboss_x": 2350.0,
		"platforms": [
			[560, 445, 280], [980, 380, 260], [1480, 440, 240], [1860, 360, 300],
			[2580, 430, 280], [3020, 365, 240], [3440, 440, 260], [3920, 405, 220]
		],
		"secret_x": 1620.0, "checkpoint_x": 2160.0,
		"weapon_drops": [["spread", 720], ["hmg", 1980], ["flame", 3220]]
	},
	{
		"num": 2, "theme": "base", "name": "BASTION ZERO",
		"env_label": "ENEMY MILITARY BASE",
		"music": "music_combat_1", "weather": "ash",
		"length": 4600.0, "accent": Color(1.0, 0.45, 0.25),
		"briefing": "Forward radar confirms armored reserves inside Bastion Zero. Fight through fortified bunkers, neutralize automated defense turrets, and dismantle the FORTRESS AEGIS gatehouse.",
		"boss_id": 1, "boss_name": "FORTRESS AEGIS", "boss_hp": 900.0, "boss_pattern": "fortress",
		"boss_weapon_reward": "rocket",
		"enemies": ["soldier", "turret", "heavy", "turret", "mech"],
		"miniboss_type": "mech", "miniboss_x": 2450.0,
		"platforms": [
			[480, 435, 260], [880, 360, 280], [1340, 445, 300], [1820, 350, 260],
			[2680, 435, 260], [3120, 355, 300], [3580, 435, 240], [4080, 395, 220]
		],
		"secret_x": 2080.0, "checkpoint_x": 2280.0,
		"weapon_drops": [["laser", 800], ["rocket", 2040], ["spread", 3420]]
	},
	{
		"num": 3, "theme": "desert", "name": "RED DUNE",
		"env_label": "DESERT BATTLEFIELD",
		"music": "music_combat_1", "weather": "sand",
		"length": 4800.0, "accent": Color(1.0, 0.72, 0.28),
		"briefing": "Crossing the scorched Red Dune sector under sandstorm cover. Destroy Dominion supply lines and topple SCORPION DREAD, their experimental desert siege walker.",
		"boss_id": 2, "boss_name": "SCORPION DREAD", "boss_hp": 1080.0, "boss_pattern": "walker",
		"boss_weapon_reward": "laser",
		"enemies": ["soldier", "flyer", "heavy", "mech", "turret"],
		"miniboss_type": "mech", "miniboss_x": 2580.0,
		"platforms": [
			[520, 440, 240], [920, 370, 280], [1380, 430, 220], [1760, 345, 320],
			[2740, 425, 280], [3220, 360, 260], [3680, 435, 280], [4280, 405, 240]
		],
		"secret_x": 1440.0, "checkpoint_x": 2400.0,
		"weapon_drops": [["explosive", 860], ["rocket", 2200], ["plasma", 3580]]
	},
	{
		"num": 4, "theme": "snow", "name": "CRYO SPEAR",
		"env_label": "SNOW-COVERED FACILITY",
		"music": "music_combat_2", "weather": "snow",
		"length": 4800.0, "accent": Color(0.35, 0.92, 1.0),
		"briefing": "Sub-zero blizzard sweeps the northern cryo silos. Infiltrate the ridge installation before the launch clock hits zero and shoot down the GLACIER VALKYRIE gunship.",
		"boss_id": 3, "boss_name": "GLACIER VALKYRIE", "boss_hp": 1240.0, "boss_pattern": "gunship",
		"boss_weapon_reward": "plasma",
		"enemies": ["soldier", "flyer", "turret", "flyer", "heavy", "mech"],
		"miniboss_type": "flyer", "miniboss_x": 2560.0,
		"platforms": [
			[500, 435, 240], [880, 355, 240], [1280, 290, 220], [1680, 385, 300],
			[2760, 430, 280], [3200, 345, 280], [3660, 425, 260], [4220, 385, 240]
		],
		"secret_x": 2920.0, "checkpoint_x": 2380.0,
		"weapon_drops": [["flame", 760], ["laser", 2060], ["hmg", 3460]]
	},
	{
		"num": 5, "theme": "lab", "name": "BIO-VAULT 9",
		"env_label": "UNDERGROUND LABORATORY",
		"music": "music_combat_2", "weather": "spores",
		"length": 5000.0, "accent": Color(0.30, 1.0, 0.58),
		"briefing": "Containment failure inside Bio-Vault 9. Dominion scientists spliced off-world tissue with cybernetic armor. Purge the subterranean chambers and terminate SPECIMEN OMEGA.",
		"boss_id": 4, "boss_name": "SPECIMEN OMEGA", "boss_hp": 1450.0, "boss_pattern": "mutant",
		"boss_weapon_reward": "flame",
		"enemies": ["alien", "alien", "turret", "soldier", "alien", "heavy"],
		"miniboss_type": "alien", "miniboss_x": 2700.0,
		"platforms": [
			[540, 430, 260], [960, 360, 260], [1400, 440, 240], [1820, 350, 300],
			[2860, 435, 280], [3340, 360, 280], [3820, 430, 260], [4420, 395, 240]
		],
		"secret_x": 1920.0, "checkpoint_x": 2500.0,
		"weapon_drops": [["plasma", 880], ["flame", 2180], ["explosive", 3680]]
	},
	{
		"num": 6, "theme": "factory", "name": "MOLTEN CORE",
		"env_label": "INDUSTRIAL FACTORY",
		"music": "music_combat_2", "weather": "embers",
		"length": 5000.0, "accent": Color(1.0, 0.50, 0.14),
		"briefing": "The Dominion war machine runs straight out of the Molten Core foundry. Fight across overhead iron gantries, shatter their munitions lines, and melt down the SMELTER TITAN.",
		"boss_id": 5, "boss_name": "SMELTER TITAN", "boss_hp": 1680.0, "boss_pattern": "titan",
		"boss_weapon_reward": "explosive",
		"enemies": ["mech", "heavy", "turret", "flyer", "mech"],
		"miniboss_type": "mech", "miniboss_x": 2720.0,
		"platforms": [
			[480, 440, 280], [920, 355, 260], [1340, 285, 260], [1780, 375, 280],
			[2900, 430, 260], [3320, 345, 280], [3800, 425, 280], [4420, 390, 240]
		],
		"secret_x": 3440.0, "checkpoint_x": 2520.0,
		"weapon_drops": [["rocket", 820], ["explosive", 2240], ["hmg", 3640]]
	},
	{
		"num": 7, "theme": "alien", "name": "HIVE ECLIPSE",
		"env_label": "ALIEN INVASION ZONE",
		"music": "music_combat_3", "weather": "spores",
		"length": 5200.0, "accent": Color(0.86, 0.35, 1.0),
		"briefing": "An alien eclipse has cracked the sky wide open. Bio-drones are swarming the ruined suburbs. Cut straight into the hive heart and slay the XENO MATRIARCH before the brood spreads.",
		"boss_id": 6, "boss_name": "XENO MATRIARCH", "boss_hp": 1900.0, "boss_pattern": "queen",
		"boss_weapon_reward": "plasma",
		"enemies": ["alien", "flyer", "alien", "mech", "alien", "turret"],
		"miniboss_type": "alien", "miniboss_x": 2820.0,
		"platforms": [
			[560, 435, 240], [960, 360, 280], [1420, 440, 260], [1860, 345, 280],
			[3000, 430, 280], [3460, 350, 280], [3940, 425, 260], [4620, 390, 260]
		],
		"secret_x": 1520.0, "checkpoint_x": 2600.0,
		"weapon_drops": [["laser", 840], ["plasma", 2280], ["rocket", 3800]]
	},
	{
		"num": 8, "theme": "city", "name": "NEON SPIRE",
		"env_label": "FUTURISTIC CITY",
		"music": "music_combat_3", "weather": "rain",
		"length": 5200.0, "accent": Color(0.0, 0.94, 1.0),
		"briefing": "Midnight rain hammers the megacity skyline. Dominion synths hold the mag-rail highway leading to the orbital elevator. Break through and dismantle the CYBER REAPER assassin.",
		"boss_id": 7, "boss_name": "CYBER REAPER", "boss_hp": 2120.0, "boss_pattern": "reaper",
		"boss_weapon_reward": "laser",
		"enemies": ["flyer", "mech", "soldier", "turret", "flyer", "heavy"],
		"miniboss_type": "flyer", "miniboss_x": 2840.0,
		"platforms": [
			[500, 430, 260], [940, 345, 260], [1380, 280, 260], [1840, 370, 280],
			[3020, 425, 260], [3460, 340, 280], [3960, 420, 280], [4640, 385, 260]
		],
		"secret_x": 2320.0, "checkpoint_x": 2620.0,
		"weapon_drops": [["hmg", 860], ["laser", 2300], ["plasma", 3840]]
	},
	{
		"num": 9, "theme": "station", "name": "ORBITAL CROWN",
		"env_label": "SPACE STATION",
		"music": "music_combat_3", "weather": "stars",
		"length": 5400.0, "accent": Color(0.45, 0.78, 1.0),
		"briefing": "Aboard the Orbital Crown defense ring above Earth. Low-gravity thrusters engaged. Fight past the airlock corridors and disable the SOLAR SENTINEL beam satellite before it fires.",
		"boss_id": 8, "boss_name": "SOLAR SENTINEL", "boss_hp": 2380.0, "boss_pattern": "satellite",
		"boss_weapon_reward": "rocket",
		"enemies": ["flyer", "turret", "mech", "heavy", "alien", "flyer"],
		"miniboss_type": "mech", "miniboss_x": 2920.0,
		"platforms": [
			[520, 420, 280], [980, 335, 260], [1460, 415, 280], [1940, 325, 300],
			[3120, 420, 280], [3600, 330, 300], [4120, 415, 260], [4820, 380, 280]
		],
		"secret_x": 3680.0, "checkpoint_x": 2720.0,
		"weapon_drops": [["plasma", 920], ["rocket", 2420], ["explosive", 3980]]
	},
	{
		"num": 10, "theme": "apocalypse", "name": "GROUND ZERO",
		"env_label": "FINAL APOCALYPSE BATTLEFIELD",
		"music": "music_combat_3", "weather": "embers",
		"length": 5600.0, "accent": Color(1.0, 0.24, 0.18),
		"briefing": "Final deployment. The sky burns crimson over the shattered citadel. Everything ends here, Specter. Push through the last elite legion and annihilate the APOCALYPSE OVERLORD.",
		"boss_id": 9, "boss_name": "APOCALYPSE OVERLORD", "boss_hp": 2900.0, "boss_pattern": "overlord",
		"boss_weapon_reward": "explosive",
		"enemies": ["heavy", "mech", "alien", "flyer", "turret", "heavy"],
		"miniboss_type": "mech", "miniboss_x": 3040.0,
		"platforms": [
			[520, 435, 260], [960, 355, 260], [1420, 425, 260], [1880, 335, 300],
			[3240, 430, 280], [3720, 345, 280], [4220, 420, 280], [5000, 380, 300]
		],
		"secret_x": 2180.0, "checkpoint_x": 2840.0,
		"weapon_drops": [["rocket", 880], ["plasma", 2480], ["laser", 4100]]
	},
]

func get_stage(num: int) -> Dictionary:
	var idx := clampi(num - 1, 0, STAGES.size() - 1)
	return STAGES[idx]

func get_stage_count() -> int:
	return STAGES.size()
