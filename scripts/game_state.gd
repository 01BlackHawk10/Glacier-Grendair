extends Node

signal score_changed(score: int, best_score: int)
signal combo_changed(combo: int, combo_time_ratio: float)
signal wave_changed(wave: int, remaining: int, total: int)
signal hp_changed(hp: int, max_hp: int)
signal game_started()
signal game_over_triggered()
signal returned_to_title()
signal wave_cleared(wave: int)
signal popup_requested(world_pos: Vector3, text: String, color: Color, big: bool)
signal screen_shake_requested(amount: float)

signal pearls_changed(total_pearls: int, run_pearls: int)
signal upgrades_changed()
signal world_changed(world_id: int)
signal mode_changed(mode_id: int)
signal powerup_updated(triple_left: float, cryo_left: float, mega_charges: int, multi_left: float, cluster_left: float, freeze_charges: int)
signal blitz_time_changed(time_left: float)
signal event_banner_requested(title: String, subtitle: String, color: Color)
signal screen_flash_requested(color: Color, strength: float)
signal hitstop_requested(duration: float, scale: float)
signal ledge_damaged_visual()
signal combo_celebrate_requested(combo: int)
signal boss_hp_changed(active: bool, boss_name: String, hp: int, max_hp: int)
signal seals_changed(safe_count: int, total_count: int)
signal skin_changed(skin_id: String)
signal fever_updated(meter: float, active: bool, time_left: float, max_time: float)
signal announcer_callout_requested(text: String, color: Color)
signal ultimate_updated(charge: float, ready: bool)
signal ultimate_triggered()
signal ability_changed(ability_id: String)
signal daily_streak_popup_requested(streak_days: int, pearl_bonus: int)
signal badge_unlocked(badge_name: String, badge_desc: String)
signal mastery_updated()
signal story_progress_changed()
signal story_objective_changed(chapter_title: String, stage_title: String, objective_text: String, progress_text: String, accent: Color)
signal story_banter_requested(speaker_id: String, text: String, priority: int, vo_key: String)
signal fish_ammo_changed(in_mag: int, mag_size: int, reserve: int, reloading: bool, reload_progress: float)
signal reload_started()
signal reload_completed(perfect: bool)

enum Phase { TITLE, PLAYING, GAME_OVER, CUTSCENE }
enum WorldId { ANTARCTIC, VOLCANIC, NEON_ABYSS }
enum GameMode { CLASSIC, BLITZ, BOSS_RUSH, ENDLESS, DAILY, STORY }
enum PowerUpType { TRIPLE_FISH, CRYO_FREEZE, MEGA_BOMB, ICE_REPAIR, MULTI_THROW, CLUSTER_FISH, FREEZE_GRENADE }

const SAVE_KEY := "glacier_save_v2"
const LEGACY_SCORE_KEY := "high_score"
const BLITZ_DURATION := 90.0
const FEVER_DURATION := 7.5
const FISH_MAG_SIZE := 6
const FISH_RELOAD_TIME := 0.82
const RELOAD_SWEET_MIN := 0.44
const RELOAD_SWEET_MAX := 0.72
const FISH_INITIAL_RESERVE := 20
const FISH_RESERVE_MAX := 60

const UPGRADE_DEFS := {
	"blast": {
		"name": "BLAST RADIUS",
		"desc": "+12% explosion size per level",
		"base_cost": 25,
		"cost_step": 25,
		"max_level": 5,
	},
	"throw": {
		"name": "THROW SPEED",
		"desc": "6% faster fish grenade lobbing",
		"base_cost": 28,
		"cost_step": 28,
		"max_level": 5,
	},
	"armor": {
		"name": "LEDGE ARMOR",
		"desc": "+25 max ice ledge health",
		"base_cost": 25,
		"cost_step": 24,
		"max_level": 5,
	},
	"greed": {
		"name": "PEARL GREED",
		"desc": "+25% bonus Pearls from all sources",
		"base_cost": 32,
		"cost_step": 30,
		"max_level": 5,
	},
}

const ABILITY_ORDER: Array[String] = ["aegis_bubble", "cryo_nova", "fish_barrage", "orbital_cannon"]

const ABILITY_DEFS := {
	"aegis_bubble": {
		"name": "AEGIS SHIELD",
		"desc": "Heal +35% ledge HP, shatter shards & push nearby orcas back!",
		"cost": 180,
		"accent": Color(0.28, 1.0, 0.64),
	},
	"cryo_nova": {
		"name": "CRYO NOVA",
		"desc": "Deep-freeze every orca on screen for 5s and deal frost damage!",
		"cost": 260,
		"accent": Color(0.30, 0.92, 1.0),
	},
	"fish_barrage": {
		"name": "FISH BARRAGE",
		"desc": "Carpet-bomb the bay with 8 explosive fish & refill your mag!",
		"cost": 360,
		"accent": Color(1.0, 0.62, 0.16),
	},
	"orbital_cannon": {
		"name": "ORBITAL CANNON",
		"desc": "Call down 9 massive orbital blasts that shred waves & bosses!",
		"cost": 520,
		"accent": Color(0.96, 0.34, 0.94),
	},
}

const SKIN_ORDER: Array[String] = ["aviator", "commando", "viking", "ninja", "magma", "cyber", "starlight", "golden", "emperor"]

const SKIN_DEFS := {
	"aviator": {
		"name": "SKY ACE",
		"tag": "CLASSIC",
		"desc": "Leather flight cap, brass goggles, fluttering red scarf tail & spinning tail propeller.",
		"traits": "Spinning Propeller • Flutter Scarf • Brass Torpedo Fish",
		"cost": 0,
		"accent": Color(0.96, 0.56, 0.18),
		"blast_color": Color(1.0, 0.72, 0.24),
		"grenade_tex": "metal",
		"grenade_albedo": Color(1.0, 0.72, 0.28),
		"grenade_emission": Color(0.96, 0.48, 0.10),
		"grenade_emission_str": 0.42,
		"grenade_spin": 6.8,
	},
	"commando": {
		"name": "ARCTIC COMMANDO",
		"tag": "TACTICAL",
		"desc": "Snow-camo armor, frost beret, sweeping shoulder radar & pulsing twin cryo-tanks.",
		"traits": "Sweeping Radar • Cryo Coolant Pulse • Frost-Ops Fish",
		"cost": 55,
		"accent": Color(0.32, 0.88, 1.0),
		"blast_color": Color(0.38, 0.92, 1.0),
		"grenade_tex": "ice",
		"grenade_albedo": Color(0.46, 0.90, 1.0),
		"grenade_emission": Color(0.18, 0.82, 1.0),
		"grenade_emission_str": 0.65,
		"grenade_spin": 7.6,
	},
	"viking": {
		"name": "FROST VIKING",
		"tag": "WARRIOR",
		"desc": "Iron battle helm, curved ivory horns, rune back-shield, frost cape & spinning rune ring.",
		"traits": "Rune Shield • Swirling Frost Ring • Storm-Axe Fish",
		"cost": 90,
		"accent": Color(0.66, 0.84, 1.0),
		"blast_color": Color(0.64, 0.88, 1.0),
		"grenade_tex": "ice",
		"grenade_albedo": Color(0.76, 0.88, 1.0),
		"grenade_emission": Color(0.36, 0.72, 1.0),
		"grenade_emission_str": 0.58,
		"grenade_spin": 6.2,
	},
	"ninja": {
		"name": "SHADOW SHINOBI",
		"tag": "STEALTH",
		"desc": "Midnight suit, twin fluttering headband tails, crossed blades & orbiting shurikens.",
		"traits": "Orbiting Shurikens • Whipping Tails • Crimson Kunai Fish",
		"cost": 130,
		"accent": Color(1.0, 0.24, 0.34),
		"blast_color": Color(1.0, 0.26, 0.38),
		"grenade_tex": "metal",
		"grenade_albedo": Color(0.22, 0.16, 0.24),
		"grenade_emission": Color(1.0, 0.18, 0.30),
		"grenade_emission_str": 0.95,
		"grenade_spin": 11.2,
	},
	"magma": {
		"name": "MAGMA KNIGHT",
		"tag": "VOLCANIC",
		"desc": "Obsidian helm, blazing crest, ember pauldrons, lava core & 4 rising ember orbs.",
		"traits": "Rising Ember Orbs • Pulsing Core • Molten Fish",
		"cost": 180,
		"accent": Color(1.0, 0.36, 0.10),
		"blast_color": Color(1.0, 0.38, 0.08),
		"grenade_tex": "rock",
		"grenade_albedo": Color(0.34, 0.14, 0.10),
		"grenade_emission": Color(1.0, 0.34, 0.04),
		"grenade_emission_str": 1.15,
		"grenade_spin": 6.0,
	},
	"cyber": {
		"name": "NEON CYBER-UNIT",
		"tag": "SYNTH",
		"desc": "Chrome circuit suit, spinning magenta halo, pulsing twin antennas & orbiting holo-drone.",
		"traits": "Orbiting Drone • Spinning Halo • Laser-Synth Fish",
		"cost": 240,
		"accent": Color(0.92, 0.24, 1.0),
		"blast_color": Color(0.94, 0.28, 1.0),
		"grenade_tex": "neon",
		"grenade_albedo": Color(0.18, 0.96, 1.0),
		"grenade_emission": Color(0.98, 0.20, 0.94),
		"grenade_emission_str": 1.15,
		"grenade_spin": 9.8,
	},
	"starlight": {
		"name": "STARLIGHT COSMONAUT",
		"tag": "COSMIC",
		"desc": "Cosmic visor dome, nebula jetpack with glowing flames, tilted Saturn ring & orbiting moons.",
		"traits": "3 Orbiting Moons • Thruster Flames • Comet Fish",
		"cost": 320,
		"accent": Color(0.54, 0.68, 1.0),
		"blast_color": Color(0.58, 0.72, 1.0),
		"grenade_tex": "neon",
		"grenade_albedo": Color(0.54, 0.72, 1.0),
		"grenade_emission": Color(0.68, 0.50, 1.0),
		"grenade_emission_str": 1.05,
		"grenade_spin": 8.4,
	},
	"golden": {
		"name": "GOLDEN ACE",
		"tag": "PRESTIGE",
		"desc": "24k flight armor, spiked crown, counter-rotating sun rings & 4 orbiting gold stars.",
		"traits": "Orbiting Gold Stars • Sun Rings • Midas Bullion Fish",
		"cost": 420,
		"accent": Color(1.0, 0.86, 0.18),
		"blast_color": Color(1.0, 0.88, 0.24),
		"grenade_tex": "metal",
		"grenade_albedo": Color(1.0, 0.86, 0.22),
		"grenade_emission": Color(1.0, 0.76, 0.12),
		"grenade_emission_str": 1.0,
		"grenade_spin": 8.2,
	},
	"emperor": {
		"name": "ROYAL EMPEROR",
		"tag": "MYTHIC",
		"desc": "Sapphire-gold regalia, floating diamond crown, dual sacred halos & 4 orbiting aurora pearls.",
		"traits": "Floating Diamond • Aurora Pearls • Sovereign Fish",
		"cost": 580,
		"accent": Color(0.38, 1.0, 0.90),
		"blast_color": Color(0.36, 1.0, 0.90),
		"grenade_tex": "ice",
		"grenade_albedo": Color(0.28, 0.96, 0.90),
		"grenade_emission": Color(1.0, 0.86, 0.24),
		"grenade_emission_str": 1.25,
		"grenade_spin": 7.4,
	},
}


static func get_skin_def(sid: String) -> Dictionary:
	if SKIN_DEFS.has(sid):
		return SKIN_DEFS[sid]
	return SKIN_DEFS["aviator"]

const DAILY_MODIFIERS: Array[Dictionary] = [
	{
		"id": "low_grav_double_blast",
		"name": "LOW GRAVITY + DOUBLE BLAST",
		"desc": "Floaty moon-arc grenades with 1.55x massive blast radius!",
		"gravity_mult": 0.58,
		"blast_mult": 1.55,
		"orca_speed_mult": 1.08,
		"infinite_cluster": false,
		"auto_freeze_every": 0,
		"giant_bosses": false,
		"triple_permanent": false,
		"extra_mines": false,
		"glass_cannon": false,
		"bonus_damage": 0,
		"fever_mult": 1.0,
		"throw_speed_mult": 1.0,
		"golden_rush": false,
	},
	{
		"id": "hyper_orcas_cluster",
		"name": "HYPER ORCAS + INFINITE CLUSTER",
		"desc": "Orcas surge 35% faster, but EVERY throw splits into Cluster Fishlets!",
		"gravity_mult": 1.0,
		"blast_mult": 1.0,
		"orca_speed_mult": 1.35,
		"infinite_cluster": true,
		"auto_freeze_every": 0,
		"giant_bosses": false,
		"triple_permanent": false,
		"extra_mines": false,
		"glass_cannon": false,
		"bonus_damage": 0,
		"fever_mult": 1.15,
		"throw_speed_mult": 1.0,
		"golden_rush": false,
	},
	{
		"id": "frostbite_giant_bosses",
		"name": "FROSTBITE + GIANT BOSSES",
		"desc": "Every 3rd lob is a FREEZE GRENADE! Mutant Bosses arrive early with +30% HP!",
		"gravity_mult": 1.0,
		"blast_mult": 1.12,
		"orca_speed_mult": 1.0,
		"infinite_cluster": false,
		"auto_freeze_every": 3,
		"giant_bosses": true,
		"triple_permanent": false,
		"extra_mines": false,
		"glass_cannon": false,
		"bonus_damage": 0,
		"fever_mult": 1.25,
		"throw_speed_mult": 1.0,
		"golden_rush": false,
	},
	{
		"id": "triple_minefield_chaos",
		"name": "TRIPLE VOLLEY + MINEFIELD CHAOS",
		"desc": "Permanent Triple Fish spread! Rapid mines & aggressive pods!",
		"gravity_mult": 1.0,
		"blast_mult": 1.08,
		"orca_speed_mult": 1.18,
		"infinite_cluster": false,
		"auto_freeze_every": 0,
		"giant_bosses": false,
		"triple_permanent": true,
		"extra_mines": true,
		"glass_cannon": false,
		"bonus_damage": 0,
		"fever_mult": 1.0,
		"throw_speed_mult": 1.0,
		"golden_rush": false,
	},
	{
		"id": "glass_cannon_fever",
		"name": "GLASS CANNON + 2X FEVER",
		"desc": "60% Ledge HP, but +1 explosion damage & DOUBLE Fever charge speed!",
		"gravity_mult": 1.0,
		"blast_mult": 1.18,
		"orca_speed_mult": 1.12,
		"infinite_cluster": false,
		"auto_freeze_every": 0,
		"giant_bosses": false,
		"triple_permanent": false,
		"extra_mines": false,
		"glass_cannon": true,
		"bonus_damage": 1,
		"fever_mult": 2.0,
		"throw_speed_mult": 1.12,
		"golden_rush": false,
	},
	{
		"id": "turbo_golden_rush",
		"name": "TURBO ARMS + GOLDEN RUSH",
		"desc": "30% faster throws & frequent Golden Orcas for huge leaderboard scores!",
		"gravity_mult": 1.0,
		"blast_mult": 1.05,
		"orca_speed_mult": 1.20,
		"infinite_cluster": false,
		"auto_freeze_every": 0,
		"giant_bosses": false,
		"triple_permanent": false,
		"extra_mines": false,
		"glass_cannon": false,
		"bonus_damage": 0,
		"fever_mult": 1.25,
		"throw_speed_mult": 1.30,
		"golden_rush": true,
	},
]

const DAILY_RIVAL_NAMES: Array[String] = []

const MASTERY_RANKS: Array[Dictionary] = [
	{"name": "SNOWBALL ROOKIE", "xp": 0, "color": Color(0.75, 0.88, 1.0)},
	{"name": "ICE CORPORAL", "xp": 500, "color": Color(0.45, 0.94, 1.0)},
	{"name": "GLACIER SERGEANT", "xp": 1500, "color": Color(0.36, 1.0, 0.68)},
	{"name": "FROST CAPTAIN", "xp": 3500, "color": Color(1.0, 0.88, 0.28)},
	{"name": "POLAR COMMANDER", "xp": 7000, "color": Color(1.0, 0.56, 0.16)},
	{"name": "ARCTIC ADMIRAL", "xp": 12000, "color": Color(0.95, 0.42, 1.0)},
	{"name": "LEGEND OF ANTARCTICA", "xp": 20000, "color": Color(1.0, 0.92, 0.32)},
]

const BADGE_ORDER: Array[String] = [
	"first_blood", "combo_king", "boss_slayer", "endless_hero",
	"daily_champion", "orbital_ace", "seal_guardian", "dawn_bringer",
]

const BADGE_DEFS := {
	"first_blood": {"name": "FIRST BLOOD", "desc": "Blast 25 Orcas across all runs", "color": Color(1.0, 0.52, 0.22)},
	"combo_king": {"name": "COMBO KING", "desc": "Reach a x8 Combo streak", "color": Color(1.0, 0.86, 0.18)},
	"boss_slayer": {"name": "BOSS SLAYER", "desc": "Defeat the Mutant Boss Orca", "color": Color(0.32, 1.0, 0.58)},
	"endless_hero": {"name": "ENDLESS HERO", "desc": "Reach Wave 8 in Endless Survival", "color": Color(0.38, 0.88, 1.0)},
	"daily_champion": {"name": "DAILY CHAMPION", "desc": "Earn a Gold Medal in Daily Challenge", "color": Color(1.0, 0.90, 0.24)},
	"orbital_ace": {"name": "ORBITAL ACE", "desc": "Call down 3 Glacial Orbital Strikes", "color": Color(0.42, 0.96, 1.0)},
	"seal_guardian": {"name": "SEAL GUARDIAN", "desc": "Rescue 15 Baby Seals total", "color": Color(0.45, 1.0, 0.82)},
	"dawn_bringer": {"name": "DAWN BRINGER", "desc": "Complete all 5 Story Mode chapters", "color": Color(1.0, 0.78, 0.34)},
}

const LORE_ENTRIES: Array[Dictionary] = [
	{
		"title": "THE GLACIER GRENADIER",
		"tag": "STORY",
		"color": Color(1.0, 0.88, 0.24),
		"body": "When toxic canisters ruptured beneath the Southern Shelf, the ancient Guardian Whale Borealis absorbed the poison to protect the reef—driving it and its pod into madness. Armed with High-Explosive Sardine Grenades, Commander Pip stands with Elder Barnaby and Scout Pippin to save the Baby Seals and free their old friend!",
	},
	{
		"title": "GLACIAL ORBITAL STRIKE",
		"tag": "ULTIMATE",
		"color": Color(0.38, 0.96, 1.0),
		"body": "Every orca you blast charges your GLACIAL ORBITAL STRIKE meter! At 100%, press E or SPACE (or tap the glowing button) to summon 7 Supernova Fish meteors from orbit with slow-mo impact—vaporizing waves and shattering boss armor!",
	},
	{
		"title": "FEVER MODE & FREEZE GRENADES",
		"tag": "TACTICS",
		"color": Color(1.0, 0.48, 0.88),
		"body": "Chain hits and combos to charge your FEVER METER! At 100%, FEVER MODE unleashes hyper-speed throws, 2x Score & Pearls, and explosive golden chain-reactions! Grab icy cyan Freeze Grenade crates to encase orcas in solid ice blocks—then blast them for a massive FROST SHATTER bonus!",
	},
	{
		"title": "ENDLESS SURVIVAL & DAILY CHALLENGE",
		"tag": "MODES",
		"color": Color(0.42, 1.0, 0.68),
		"body": "Test your limits in Endless Survival as waves escalate without stop! Or tackle the Daily Challenge: every day features a brand-new modifier combo and Daily Leaderboard with Gold, Silver, and Bronze Pearl medals!",
	},
	{
		"title": "WORLD I: ANTARCTIC LEDGE",
		"tag": "WORLD",
		"color": Color(0.38, 0.88, 1.0),
		"body": "Home turf of the Polar Defense Force. Massive drifting ice floes glide across the bay and can ricochet incoming fish grenades! Watch out for Frost Orcas and armored Ice-Rammer Orcas that surge forward at close range.",
	},
	{
		"title": "WORLD II: VOLCANIC CALDERA",
		"tag": "WORLD",
		"color": Color(1.0, 0.44, 0.14),
		"body": "A boiling magma basin deep beneath Mount Erebus. Bubbling thermal vents periodically erupt into scorching lava geysers—blast a vent to trigger a molten shockwave! Fast, ember-trailing Magma-Fin Orcas prowl these fiery waters.",
	},
	{
		"title": "WORLD III: NEON ABYSS",
		"tag": "WORLD",
		"color": Color(0.88, 0.30, 1.0),
		"body": "A sunken cyber-trench lit by bioluminescent currents and ancient Energy Pylons. Blast a charged pylon to unleash a chain-lightning EMP stun! Beware the Cyber-Orca Abyssal Stalkers—they phase-blink sideways to dodge incoming arcs.",
	},
	{
		"title": "THE MUTANT BOSS ORCA (BOREALIS)",
		"tag": "BOSS",
		"color": Color(0.30, 1.0, 0.52),
		"body": "Once a noble guardian whale, now twisted by deep-sea toxins. At 50% HP it enters PHASE 2 ABYSSAL RAGE—unleashing sweeping 5-shard Glacial Barrages, faster Ice-Breaker Charges (hit it during its crimson telegraph to STAGGER!), and summoning mini-orca escorts.",
	},
]

const WORLD_NAMES := {
	WorldId.ANTARCTIC: "Antarctic Ledge",
	WorldId.VOLCANIC: "Volcanic Caldera",
	WorldId.NEON_ABYSS: "Neon Abyss",
}

const WORLD_DESCS := {
	WorldId.ANTARCTIC: "Drifting Ice Floes ricochet grenades • Frost & Ice-Rammer Orcas",
	WorldId.VOLCANIC: "Erupting Magma Vents blast foes • Fast glowing Magma-Fin Orcas",
	WorldId.NEON_ABYSS: "EMP Energy Pylons stun pods • Blink-dashing Cyber-Orca Stalkers",
}

const MODE_NAMES := {
	GameMode.CLASSIC: "Classic Waves",
	GameMode.BLITZ: "90s Blitz",
	GameMode.BOSS_RUSH: "Boss Rush",
	GameMode.ENDLESS: "Endless Survival",
	GameMode.DAILY: "Daily Challenge",
	GameMode.STORY: "Story Mode",
}

var phase: Phase = Phase.TITLE
var selected_world: WorldId = WorldId.ANTARCTIC
var selected_mode: GameMode = GameMode.CLASSIC

var score: int = 0
var best_score: int = 0
var _run_start_best: int = 0
var run_set_new_best: bool = false
var best_scores: Dictionary = {"0": 0, "1": 0, "2": 0, "3": 0, "4": 0, "5": 0}
var endless_best_wave: int = 0
var pearls: int = 0
var run_pearls: int = 0
var upgrades: Dictionary = {"blast": 0, "throw": 0, "armor": 0, "greed": 0}
var unlocked_skins: Array[String] = ["aviator"]
var selected_skin: String = "aviator"
var unlocked_abilities: Array[String] = []
var selected_ability: String = ""
var has_seen_how_to_play: bool = false

# Daily Challenge state
var daily_best_date: String = ""
var daily_best_score: int = 0
var daily_medals_claimed: Array[String] = [] # ["bronze", "silver", "gold"] for daily_best_date
var last_daily_medal_earned: String = ""
var last_daily_medal_pearls: int = 0

# Story Mode state
var story_chapter: int = 1
var story_unlocked_chapter: int = 1
var story_chapters_cleared: Array[int] = []
var story_victory: bool = false

# Retention: Daily Streak & Mastery Ranks / Badges
var last_play_date: String = ""
var daily_streak: int = 1
var total_runs: int = 0
var total_kills: int = 0
var bosses_defeated: int = 0
var seals_saved_total: int = 0
var best_combo_ever: int = 1
var daily_golds_earned: int = 0
var ultimates_used_total: int = 0
var mastery_xp: int = 0
var run_mastery_xp: int = 0
var unlocked_badges: Array[String] = []

# Run state
var wave: int = 1
var combo: int = 1
var max_combo: int = 1
var combo_timer: float = 0.0
var combo_duration: float = 2.6
var ledge_hp: int = 100
var max_ledge_hp: int = 100
var orcas_blasted: int = 0
var wave_remaining: int = 0
var wave_total: int = 0

var blitz_time_left: float = BLITZ_DURATION
var blitz_completed: bool = false

# Active powerups
var triple_fish_timer: float = 0.0
var cryo_freeze_timer: float = 0.0
var mega_bomb_charges: int = 0
var multi_throw_timer: float = 0.0
var cluster_fish_timer: float = 0.0
var freeze_grenade_charges: int = 0

# Fever Mode combo rush
var fever_meter: float = 0.0
var fever_active: bool = false
var fever_time_left: float = 0.0
var _time_since_kill: float = 0.0

# Ultimate Ability: Glacial Orbital Strike
var ultimate_charge: float = 0.0
var _ultimate_ready_announced: bool = false

# Limited Fish Ammo & Reload system
var fish_in_mag: int = FISH_MAG_SIZE
var fish_reserve: int = FISH_INITIAL_RESERVE
var fish_reloading: bool = false
var reload_active_attempted: bool = false
var _fish_reload_timer: float = 0.0
var _fish_auto_reload_delay: float = 0.0

var _unsub_auto_save: Callable


func _ready() -> void:
	_load_save_data()
	_unsub_auto_save = PillowfortStorage.on_auto_save(func(_reason: String) -> Dictionary:
		_sync_best_score()
		return {
			LEGACY_SCORE_KEY: best_score,
			SAVE_KEY: _build_save_dict(),
		}
	, {"intervalMs": 12000})


func _exit_tree() -> void:
	if _unsub_auto_save.is_valid():
		_unsub_auto_save.call()


func _finite_int(val: Variant, fallback: int, min_val: int = 0, max_val: int = 999999999) -> int:
	if val is int or val is float:
		var f := float(val)
		if not is_nan(f) and not is_inf(f):
			return clampi(int(f), min_val, max_val)
	return fallback


func _build_save_dict() -> Dictionary:
	return {
		"schemaVersion": 4,
		"pearls": pearls,
		"upgrades": upgrades.duplicate(),
		"bestScores": best_scores.duplicate(),
		"endlessBestWave": endless_best_wave,
		"selectedWorld": int(selected_world),
		"selectedMode": int(selected_mode),
		"unlockedSkins": unlocked_skins.duplicate(),
		"selectedSkin": selected_skin,
		"unlockedAbilities": unlocked_abilities.duplicate(),
		"selectedAbility": selected_ability,
		"hasSeenHowToPlay": has_seen_how_to_play,
		"dailyBestDate": daily_best_date,
		"dailyBestScore": daily_best_score,
		"dailyMedalsClaimed": daily_medals_claimed.duplicate(),
		"storyUnlockedChapter": story_unlocked_chapter,
		"storyChaptersCleared": story_chapters_cleared.duplicate(),
		"lastPlayDate": last_play_date,
		"dailyStreak": daily_streak,
		"totalRuns": total_runs,
		"totalKills": total_kills,
		"bossesDefeated": bosses_defeated,
		"sealsSavedTotal": seals_saved_total,
		"bestComboEver": best_combo_ever,
		"dailyGoldsEarned": daily_golds_earned,
		"ultimatesUsedTotal": ultimates_used_total,
		"masteryXp": mastery_xp,
		"unlockedBadges": unlocked_badges.duplicate(),
	}


func save_progress() -> void:
	_sync_best_score()
	PillowfortStorage.set_value(LEGACY_SCORE_KEY, best_score)
	PillowfortStorage.set_value(SAVE_KEY, _build_save_dict())


func _load_save_data() -> void:
	var legacy_res: Dictionary = await PillowfortStorage.get_value(LEGACY_SCORE_KEY, 0)
	if not is_inside_tree():
		return
	if legacy_res.get("ok", false):
		var legacy_best := _finite_int(legacy_res.get("data", 0), 0)
		best_scores["0"] = maxi(int(best_scores["0"]), legacy_best)
		best_score = maxi(best_score, legacy_best)

	var res: Dictionary = await PillowfortStorage.get_value(SAVE_KEY, null)
	if not is_inside_tree():
		return
	if res.get("ok", false) and res.get("data") is Dictionary:
		var raw: Dictionary = res["data"]
		pearls = _finite_int(raw.get("pearls", 0), 0)
		if raw.get("upgrades") is Dictionary:
			var raw_u: Dictionary = raw["upgrades"]
			for k: String in upgrades.keys():
				var max_lv: int = int(UPGRADE_DEFS[k]["max_level"])
				upgrades[k] = _finite_int(raw_u.get(k, 0), 0, 0, max_lv)
		if raw.get("bestScores") is Dictionary:
			var raw_b: Dictionary = raw["bestScores"]
			for mk: String in ["0", "1", "2", "3", "4", "5"]:
				best_scores[mk] = maxi(int(best_scores.get(mk, 0)), _finite_int(raw_b.get(mk, 0), 0))
		endless_best_wave = _finite_int(raw.get("endlessBestWave", 0), 0)
		selected_world = _finite_int(raw.get("selectedWorld", 0), 0, 0, 2) as WorldId
		var saved_mode := _finite_int(raw.get("selectedMode", 0), 0, 0, 5)
		selected_mode = saved_mode as GameMode
		if raw.get("unlockedSkins") is Array:
			var raw_skins: Array = raw["unlockedSkins"]
			var cleaned: Array[String] = ["aviator"]
			for s_item: Variant in raw_skins:
				var sid := str(s_item)
				if SKIN_DEFS.has(sid) and not cleaned.has(sid):
					cleaned.append(sid)
			unlocked_skins = cleaned
		var saved_skin := str(raw.get("selectedSkin", "aviator"))
		if SKIN_DEFS.has(saved_skin) and unlocked_skins.has(saved_skin):
			selected_skin = saved_skin
		else:
			selected_skin = "aviator"

		if raw.get("unlockedAbilities") is Array:
			var raw_ab: Array = raw["unlockedAbilities"]
			var cleaned_ab: Array[String] = []
			for a_item: Variant in raw_ab:
				var aid := str(a_item)
				if ABILITY_DEFS.has(aid) and not cleaned_ab.has(aid):
					cleaned_ab.append(aid)
			unlocked_abilities = cleaned_ab
		var saved_ab := str(raw.get("selectedAbility", ""))
		if ABILITY_DEFS.has(saved_ab) and unlocked_abilities.has(saved_ab):
			selected_ability = saved_ab
		elif not unlocked_abilities.is_empty():
			selected_ability = unlocked_abilities[0]
		else:
			selected_ability = ""
		has_seen_how_to_play = bool(raw.get("hasSeenHowToPlay", false))

		daily_best_date = str(raw.get("dailyBestDate", ""))
		daily_best_score = _finite_int(raw.get("dailyBestScore", 0), 0)
		if daily_best_date != get_today_date_str():
			daily_best_score = 0
			daily_medals_claimed.clear()
		elif raw.get("dailyMedalsClaimed") is Array:
			daily_medals_claimed.clear()
			for m_item: Variant in raw["dailyMedalsClaimed"]:
				var ms := str(m_item)
				if ms in ["bronze", "silver", "gold"] and not daily_medals_claimed.has(ms):
					daily_medals_claimed.append(ms)

		story_unlocked_chapter = _finite_int(raw.get("storyUnlockedChapter", 1), 1, 1, 5)
		if raw.get("storyChaptersCleared") is Array:
			story_chapters_cleared.clear()
			for ch_v: Variant in raw["storyChaptersCleared"]:
				var ch_i := _finite_int(ch_v, 0, 1, 5)
				if ch_i >= 1 and not story_chapters_cleared.has(ch_i):
					story_chapters_cleared.append(ch_i)

		last_play_date = str(raw.get("lastPlayDate", ""))
		daily_streak = _finite_int(raw.get("dailyStreak", 0), 0, 0, 9999)
		total_runs = _finite_int(raw.get("totalRuns", 0), 0)
		total_kills = _finite_int(raw.get("totalKills", 0), 0)
		bosses_defeated = _finite_int(raw.get("bossesDefeated", 0), 0)
		seals_saved_total = _finite_int(raw.get("sealsSavedTotal", 0), 0)
		best_combo_ever = _finite_int(raw.get("bestComboEver", 1), 1, 1, 99)
		daily_golds_earned = _finite_int(raw.get("dailyGoldsEarned", 0), 0)
		ultimates_used_total = _finite_int(raw.get("ultimatesUsedTotal", 0), 0)
		mastery_xp = _finite_int(raw.get("masteryXp", 0), 0)
		if raw.get("unlockedBadges") is Array:
			unlocked_badges.clear()
			for b_item: Variant in raw["unlockedBadges"]:
				var bid := str(b_item)
				if BADGE_DEFS.has(bid) and not unlocked_badges.has(bid):
					unlocked_badges.append(bid)

	_check_daily_streak_login()

	max_ledge_hp = get_max_ledge_hp()
	ledge_hp = max_ledge_hp
	best_score = get_mode_best_score()
	score_changed.emit(score, best_score)
	pearls_changed.emit(pearls, run_pearls)
	upgrades_changed.emit()
	world_changed.emit(int(selected_world))
	mode_changed.emit(int(selected_mode))
	skin_changed.emit(selected_skin)
	ability_changed.emit(selected_ability)
	hp_changed.emit(ledge_hp, max_ledge_hp)
	mastery_updated.emit()
	story_progress_changed.emit()


func get_today_date_str() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d.get("year", 2026)), int(d.get("month", 1)), int(d.get("day", 1))]


func _date_to_day_number(date_str: String) -> int:
	var parts := date_str.split("-")
	if parts.size() != 3:
		return -1
	var y := int(parts[0])
	var m := int(parts[1])
	var day := int(parts[2])
	return y * 366 + m * 31 + day


func _check_daily_streak_login() -> void:
	var today := get_today_date_str()
	if last_play_date == today:
		if daily_streak < 1:
			daily_streak = 1
		return
	var bonus := 0
	if last_play_date.is_empty():
		daily_streak = 1
		bonus = 20
	else:
		var prev_num := _date_to_day_number(last_play_date)
		var today_num := _date_to_day_number(today)
		var diff := today_num - prev_num
		if diff >= 1 and diff <= 2:
			daily_streak += 1
		else:
			daily_streak = 1
		bonus = 15 + mini(daily_streak, 7) * 10
	last_play_date = today
	pearls += bonus
	save_progress()
	# Emit slightly deferred so HUD is connected
	call_deferred("_emit_streak_popup", daily_streak, bonus)


func _emit_streak_popup(streak_days: int, bonus: int) -> void:
	daily_streak_popup_requested.emit(streak_days, bonus)


func get_daily_seed() -> int:
	var d := Time.get_date_dict_from_system()
	var y := int(d.get("year", 2026))
	var m := int(d.get("month", 1))
	var day := int(d.get("day", 1))
	return y * 10000 + m * 100 + day


func get_daily_challenge_info() -> Dictionary:
	var seed_val := get_daily_seed()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 2654435761
	var mod_idx: int = absi(rng.randi()) % DAILY_MODIFIERS.size()
	var world_id: int = absi(rng.randi()) % 3
	var mod_def: Dictionary = DAILY_MODIFIERS[mod_idx]

	var bronze_score: int = 3500 + (absi(rng.randi()) % 1200)
	var silver_score: int = bronze_score + 3200 + (absi(rng.randi()) % 1500)
	var gold_score: int = silver_score + 4200 + (absi(rng.randi()) % 2000)

	return {
		"date_str": get_today_date_str(),
		"seed": seed_val,
		"world_id": world_id,
		"modifier": mod_def,
		"bronze_score": bronze_score,
		"silver_score": silver_score,
		"gold_score": gold_score,
	}


func get_active_daily_modifier() -> Dictionary:
	if selected_mode != GameMode.DAILY:
		return {}
	var info := get_daily_challenge_info()
	return info["modifier"] as Dictionary


func get_daily_player_best() -> int:
	return daily_best_score if daily_best_date == get_today_date_str() else 0


func get_daily_claimed_medals() -> Array[String]:
	if daily_best_date != get_today_date_str():
		return []
	return daily_medals_claimed.duplicate()


func evaluate_daily_result(run_score: int) -> Dictionary:
	var today := get_today_date_str()
	if daily_best_date != today:
		daily_best_date = today
		daily_best_score = 0
		daily_medals_claimed.clear()
	if run_score > daily_best_score:
		daily_best_score = run_score

	var info := get_daily_challenge_info()
	var gold_req := int(info["gold_score"])
	var silver_req := int(info["silver_score"])
	var bronze_req := int(info["bronze_score"])

	var highest_medal := "NONE"
	var newly_awarded_pearls := 0
	if run_score >= bronze_req:
		highest_medal = "BRONZE"
		if not daily_medals_claimed.has("bronze"):
			daily_medals_claimed.append("bronze")
			newly_awarded_pearls += 15
	if run_score >= silver_req:
		highest_medal = "SILVER"
		if not daily_medals_claimed.has("silver"):
			daily_medals_claimed.append("silver")
			newly_awarded_pearls += 30
	if run_score >= gold_req:
		highest_medal = "GOLD"
		if not daily_medals_claimed.has("gold"):
			daily_medals_claimed.append("gold")
			newly_awarded_pearls += 50
			daily_golds_earned += 1

	if newly_awarded_pearls > 0:
		pearls += newly_awarded_pearls
		run_pearls += newly_awarded_pearls
		pearls_changed.emit(pearls, run_pearls)

	last_daily_medal_earned = highest_medal
	last_daily_medal_pearls = newly_awarded_pearls
	_check_badges()
	return {"medal": highest_medal, "bonus_pearls": newly_awarded_pearls}


func get_mastery_rank_info() -> Dictionary:
	var cur_idx := 0
	for i in range(MASTERY_RANKS.size()):
		if mastery_xp >= int(MASTERY_RANKS[i]["xp"]):
			cur_idx = i
	var cur: Dictionary = MASTERY_RANKS[cur_idx]
	var is_max := (cur_idx >= MASTERY_RANKS.size() - 1)
	var next_xp: int = int(cur["xp"]) if is_max else int(MASTERY_RANKS[cur_idx + 1]["xp"])
	var prev_xp: int = int(cur["xp"])
	var progress := 1.0 if is_max else clampf(float(mastery_xp - prev_xp) / float(maxi(1, next_xp - prev_xp)), 0.0, 1.0)
	return {
		"index": cur_idx,
		"name": str(cur["name"]),
		"color": cur["color"] as Color,
		"xp": mastery_xp,
		"next_xp": next_xp,
		"progress": progress,
		"is_max": is_max,
	}


func add_mastery_xp(amount: int) -> void:
	if amount <= 0:
		return
	mastery_xp += amount
	run_mastery_xp += amount
	mastery_updated.emit()


func _unlock_badge(badge_id: String) -> void:
	if not BADGE_DEFS.has(badge_id) or unlocked_badges.has(badge_id):
		return
	unlocked_badges.append(badge_id)
	var def: Dictionary = BADGE_DEFS[badge_id]
	pearls += 25
	pearls_changed.emit(pearls, run_pearls)
	badge_unlocked.emit(str(def["name"]), str(def["desc"]))
	mastery_updated.emit()


func _check_badges() -> void:
	if total_kills >= 25:
		_unlock_badge("first_blood")
	if best_combo_ever >= 8:
		_unlock_badge("combo_king")
	if bosses_defeated >= 1:
		_unlock_badge("boss_slayer")
	if endless_best_wave >= 8:
		_unlock_badge("endless_hero")
	if daily_golds_earned >= 1:
		_unlock_badge("daily_champion")
	if ultimates_used_total >= 3:
		_unlock_badge("orbital_ace")
	if seals_saved_total >= 15:
		_unlock_badge("seal_guardian")
	if story_chapters_cleared.size() >= 5:
		_unlock_badge("dawn_bringer")


var _ui_emit_accum: float = 0.0
const UI_EMIT_INTERVAL := 0.066


func _process(delta: float) -> void:
	if phase != Phase.PLAYING:
		return

	_ui_emit_accum += delta
	var emit_ui := _ui_emit_accum >= UI_EMIT_INTERVAL
	if emit_ui:
		_ui_emit_accum = 0.0

	# Combo decay
	if combo > 1:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 1
			combo_timer = 0.0
			combo_changed.emit(combo, 0.0)
		elif emit_ui:
			combo_changed.emit(combo, clampf(combo_timer / combo_duration, 0.0, 1.0))

	# Fever Mode update
	if fever_active:
		fever_time_left -= delta
		if fever_time_left <= 0.0:
			fever_active = false
			fever_time_left = 0.0
			fever_meter = 0.0
			AudioManager.set_fever_music(false)
			fever_updated.emit(0.0, false, 0.0, FEVER_DURATION)
		else:
			fever_meter = (fever_time_left / FEVER_DURATION) * 100.0
			if emit_ui:
				fever_updated.emit(fever_meter, true, fever_time_left, FEVER_DURATION)
	else:
		_time_since_kill += delta
		if _time_since_kill > 3.6 and fever_meter > 0.0:
			fever_meter = maxf(0.0, fever_meter - delta * 4.5)
			if emit_ui or fever_meter <= 0.0:
				fever_updated.emit(fever_meter, false, 0.0, FEVER_DURATION)

	# Power-up timers
	var pu_dirty := false
	var pu_expired := false
	if triple_fish_timer > 0.0:
		triple_fish_timer = maxf(0.0, triple_fish_timer - delta)
		pu_dirty = true
		if triple_fish_timer <= 0.0:
			pu_expired = true
	if cryo_freeze_timer > 0.0:
		cryo_freeze_timer = maxf(0.0, cryo_freeze_timer - delta)
		pu_dirty = true
		if cryo_freeze_timer <= 0.0:
			pu_expired = true
	if multi_throw_timer > 0.0:
		multi_throw_timer = maxf(0.0, multi_throw_timer - delta)
		pu_dirty = true
		if multi_throw_timer <= 0.0:
			pu_expired = true
	if cluster_fish_timer > 0.0:
		cluster_fish_timer = maxf(0.0, cluster_fish_timer - delta)
		pu_dirty = true
		if cluster_fish_timer <= 0.0:
			pu_expired = true
	if pu_expired or (pu_dirty and emit_ui):
		_emit_powerups()

	# Fish reload timer
	if fish_reloading:
		_fish_reload_timer -= delta
		if _fish_reload_timer <= 0.0:
			_finish_fish_reload(false)
		elif emit_ui:
			emit_fish_ammo()
	elif _fish_auto_reload_delay > 0.0:
		_fish_auto_reload_delay -= delta
		if _fish_auto_reload_delay <= 0.0 and fish_in_mag <= 0 and fish_reserve > 0:
			start_fish_reload(false)

	# Blitz countdown timer
	if selected_mode == GameMode.BLITZ:
		blitz_time_left = maxf(0.0, blitz_time_left - delta)
		if emit_ui or blitz_time_left <= 0.0:
			blitz_time_changed.emit(blitz_time_left)
		if blitz_time_left <= 0.0:
			blitz_completed = true
			add_pearls(30, Vector3(0.0, 3.0, -8.0), false)
			_trigger_game_over()


func _emit_powerups() -> void:
	powerup_updated.emit(
		triple_fish_timer,
		cryo_freeze_timer,
		mega_bomb_charges,
		multi_throw_timer,
		cluster_fish_timer,
		freeze_grenade_charges
	)


func select_world(world_id: int) -> void:
	selected_world = clampi(world_id, 0, 2) as WorldId
	world_changed.emit(int(selected_world))
	save_progress()


func select_mode(mode_id: int) -> void:
	selected_mode = clampi(mode_id, 0, 5) as GameMode
	if selected_mode == GameMode.DAILY:
		var info := get_daily_challenge_info()
		selected_world = clampi(int(info["world_id"]), 0, 2) as WorldId
		world_changed.emit(int(selected_world))
	best_score = get_mode_best_score()
	mode_changed.emit(int(selected_mode))
	score_changed.emit(score, best_score)
	save_progress()


func start_story_chapter(chapter_num: int) -> void:
	story_chapter = clampi(chapter_num, 1, 5)
	selected_mode = GameMode.STORY
	var ch_data := StoryData.get_chapter(story_chapter)
	selected_world = clampi(int(ch_data["world_id"]), 0, 2) as WorldId
	world_changed.emit(int(selected_world))
	mode_changed.emit(int(selected_mode))
	start_new_run()


func complete_story_chapter(chapter_num: int) -> void:
	var ch_num := clampi(chapter_num, 1, 5)
	if not story_chapters_cleared.has(ch_num):
		story_chapters_cleared.append(ch_num)
	story_unlocked_chapter = mini(5, maxi(story_unlocked_chapter, ch_num + 1))
	var ch_data := StoryData.get_chapter(ch_num)
	var reward: int = int(ch_data.get("pearl_reward", 40))
	add_pearls(reward, Vector3.ZERO, false)
	add_mastery_xp(250 + ch_num * 80)
	story_victory = true
	_check_badges()
	story_progress_changed.emit()
	_trigger_game_over()


func get_current_story_stage() -> Dictionary:
	if selected_mode != GameMode.STORY:
		return {}
	return StoryData.get_stage(story_chapter, wave)


func update_story_objective(chapter_title: String, stage_title: String, objective_text: String, progress_text: String, accent: Color) -> void:
	story_objective_changed.emit(chapter_title, stage_title, objective_text, progress_text, accent)


func emit_story_banter(speaker_id: String, text: String, priority: int = 1, vo_key: String = "") -> void:
	if selected_mode != GameMode.STORY or phase != Phase.PLAYING:
		return
	story_banter_requested.emit(speaker_id, text, priority, vo_key)


func is_skin_unlocked(skin_id: String) -> bool:
	return unlocked_skins.has(skin_id)


func select_or_unlock_skin(skin_id: String) -> bool:
	if not SKIN_DEFS.has(skin_id):
		return false
	if unlocked_skins.has(skin_id):
		selected_skin = skin_id
		skin_changed.emit(selected_skin)
		save_progress()
		return true
	var cost: int = int(SKIN_DEFS[skin_id]["cost"])
	if pearls < cost:
		return false
	pearls -= cost
	unlocked_skins.append(skin_id)
	selected_skin = skin_id
	pearls_changed.emit(pearls, run_pearls)
	skin_changed.emit(selected_skin)
	save_progress()
	return true


func get_mode_best_score() -> int:
	return int(best_scores.get(str(int(selected_mode)), 0))


func _sync_best_score() -> void:
	var mk := str(int(selected_mode))
	var cur := int(best_scores.get(mk, 0))
	if score > cur:
		best_scores[mk] = score
	if score > _run_start_best and score > 0:
		run_set_new_best = true
	best_score = int(best_scores.get(mk, 0))
	if selected_mode == GameMode.ENDLESS and wave > endless_best_wave:
		endless_best_wave = wave


func get_upgrade_level(key: String) -> int:
	return int(upgrades.get(key, 0))


func get_upgrade_cost(key: String) -> int:
	if not UPGRADE_DEFS.has(key):
		return 999999
	var def: Dictionary = UPGRADE_DEFS[key]
	var lv := get_upgrade_level(key)
	if lv >= int(def["max_level"]):
		return -1
	return int(def["base_cost"]) + lv * int(def["cost_step"])


func buy_upgrade(key: String) -> bool:
	if not UPGRADE_DEFS.has(key):
		return false
	var cost := get_upgrade_cost(key)
	if cost < 0 or pearls < cost:
		return false
	pearls -= cost
	upgrades[key] = get_upgrade_level(key) + 1
	max_ledge_hp = get_max_ledge_hp()
	if phase == Phase.TITLE:
		ledge_hp = max_ledge_hp
	pearls_changed.emit(pearls, run_pearls)
	upgrades_changed.emit()
	hp_changed.emit(ledge_hp, max_ledge_hp)
	save_progress()
	return true


func get_blast_radius_mult() -> float:
	var m := 1.0 + float(get_upgrade_level("blast")) * 0.12
	if fever_active:
		m += 0.22
	var dmod := get_active_daily_modifier()
	if not dmod.is_empty():
		m *= float(dmod.get("blast_mult", 1.0))
	return m


func get_throw_cooldown() -> float:
	var base := 0.48 * pow(0.94, float(get_upgrade_level("throw")))
	if selected_mode == GameMode.BLITZ:
		base *= 0.90
	if fever_active:
		base *= 0.80
	var dmod := get_active_daily_modifier()
	if not dmod.is_empty():
		var spd := float(dmod.get("throw_speed_mult", 1.0))
		if spd > 0.1:
			base /= spd
	return maxf(0.28, base)


func emit_fish_ammo() -> void:
	var prog := 0.0
	if fish_reloading:
		prog = clampf(1.0 - (_fish_reload_timer / FISH_RELOAD_TIME), 0.0, 1.0)
	fish_ammo_changed.emit(fish_in_mag, FISH_MAG_SIZE, fish_reserve, fish_reloading, prog)


func can_consume_fish() -> bool:
	return phase == Phase.PLAYING and (not fish_reloading) and fish_in_mag > 0


func consume_fish() -> bool:
	if not can_consume_fish():
		return false
	fish_in_mag = maxi(0, fish_in_mag - 1)
	if fish_in_mag <= 0 and fish_reserve > 0:
		_fish_auto_reload_delay = 0.10
	emit_fish_ammo()
	return true


func _finish_fish_reload(perfect: bool) -> void:
	_fish_reload_timer = 0.0
	fish_reloading = false
	reload_active_attempted = false
	var need := FISH_MAG_SIZE - fish_in_mag
	var take := mini(need, fish_reserve)
	fish_in_mag += take
	fish_reserve -= take
	if perfect:
		fish_reserve = mini(FISH_RESERVE_MAX, fish_reserve + 2)
		add_fever(8.0)
		AudioManager.play_sfx("coin", -1.5, 1.24, 1.36)
		screen_flash_requested.emit(Color(1.0, 0.90, 0.25), 0.22)
	else:
		AudioManager.play_sfx("click", -2.5, 1.15, 1.25)
	reload_completed.emit(perfect)
	emit_fish_ammo()


func attempt_active_reload() -> bool:
	if phase != Phase.PLAYING or not fish_reloading or reload_active_attempted:
		return false
	var prog := clampf(1.0 - (_fish_reload_timer / FISH_RELOAD_TIME), 0.0, 1.0)
	reload_active_attempted = true
	if prog >= RELOAD_SWEET_MIN and prog <= RELOAD_SWEET_MAX:
		_finish_fish_reload(true)
		return true
	_fish_reload_timer += 0.12
	AudioManager.play_sfx("click", -3.0, 0.50, 0.58)
	emit_fish_ammo()
	return false


func start_fish_reload(manual: bool = true) -> bool:
	if phase != Phase.PLAYING:
		return false
	if fish_reloading:
		if manual:
			return attempt_active_reload()
		return false
	if fish_in_mag >= FISH_MAG_SIZE or fish_reserve <= 0:
		if manual and fish_reserve <= 0 and fish_in_mag <= 0:
			AudioManager.play_sfx("click", -4.0, 0.55, 0.62)
		return false
	fish_reloading = true
	reload_active_attempted = false
	_fish_reload_timer = FISH_RELOAD_TIME
	_fish_auto_reload_delay = 0.0
	AudioManager.play_sfx("click", -3.0, 0.86, 0.96)
	reload_started.emit()
	emit_fish_ammo()
	return true


func add_fish_ammo(amount: int, show_popup: bool = false, world_pos: Vector3 = Vector3.ZERO) -> void:
	if amount <= 0:
		return
	var prev_total := fish_in_mag + fish_reserve
	fish_reserve = mini(FISH_RESERVE_MAX, fish_reserve + amount)
	if fish_in_mag <= 0 and not fish_reloading and fish_reserve > 0:
		_fish_auto_reload_delay = 0.08
	emit_fish_ammo()
	if show_popup and (fish_in_mag + fish_reserve) > prev_total:
		popup_requested.emit(world_pos + Vector3(0.0, 2.8, 0.0), "+%d FISH" % amount, Color(1.0, 0.88, 0.34), false)


func get_max_ledge_hp() -> int:
	var base_hp := 100 + get_upgrade_level("armor") * 25
	var dmod := get_active_daily_modifier()
	if not dmod.is_empty() and bool(dmod.get("glass_cannon", false)):
		base_hp = maxi(50, int(round(float(base_hp) * 0.60)))
	return base_hp


func get_pearl_mult() -> float:
	var m := 1.0 + float(get_upgrade_level("greed")) * 0.25
	if fever_active:
		m *= 2.0
	return m


func is_triple_fish_active() -> bool:
	var dmod := get_active_daily_modifier()
	if not dmod.is_empty() and bool(dmod.get("triple_permanent", false)):
		return true
	return triple_fish_timer > 0.0


func is_cryo_active() -> bool:
	return cryo_freeze_timer > 0.0


func is_multi_throw_active() -> bool:
	return multi_throw_timer > 0.0


func is_cluster_fish_active() -> bool:
	var dmod := get_active_daily_modifier()
	if not dmod.is_empty() and bool(dmod.get("infinite_cluster", false)):
		return true
	return cluster_fish_timer > 0.0


func has_mega_bomb() -> bool:
	return mega_bomb_charges > 0


func has_freeze_grenade() -> bool:
	return freeze_grenade_charges > 0


func consume_mega_bomb() -> bool:
	if mega_bomb_charges <= 0:
		return false
	mega_bomb_charges -= 1
	_emit_powerups()
	return true


func consume_freeze_grenade() -> bool:
	if freeze_grenade_charges <= 0:
		return false
	freeze_grenade_charges -= 1
	_emit_powerups()
	return true


func mark_how_to_play_seen() -> void:
	if not has_seen_how_to_play:
		has_seen_how_to_play = true
		save_progress()


func is_ability_unlocked(ability_id: String) -> bool:
	return unlocked_abilities.has(ability_id)


func has_any_ability() -> bool:
	return not selected_ability.is_empty() and unlocked_abilities.has(selected_ability) and ABILITY_DEFS.has(selected_ability)


func get_selected_ability_def() -> Dictionary:
	if has_any_ability():
		return ABILITY_DEFS[selected_ability]
	return {}


func select_or_unlock_ability(ability_id: String) -> bool:
	if not ABILITY_DEFS.has(ability_id):
		return false
	if is_ability_unlocked(ability_id):
		selected_ability = ability_id
		ability_changed.emit(selected_ability)
		ultimate_updated.emit(ultimate_charge, is_ultimate_ready())
		save_progress()
		return true
	var cost: int = int(ABILITY_DEFS[ability_id]["cost"])
	if pearls < cost:
		return false
	pearls -= cost
	unlocked_abilities.append(ability_id)
	selected_ability = ability_id
	pearls_changed.emit(pearls, run_pearls)
	ability_changed.emit(selected_ability)
	ultimate_updated.emit(ultimate_charge, is_ultimate_ready())
	save_progress()
	return true


func add_ultimate_charge(amount: float) -> void:
	if phase != Phase.PLAYING or not has_any_ability():
		return
	var prev := ultimate_charge
	ultimate_charge = clampf(ultimate_charge + amount, 0.0, 100.0)
	if ultimate_charge >= 100.0 and prev < 100.0 and not _ultimate_ready_announced:
		_ultimate_ready_announced = true
		var ab_name := str(get_selected_ability_def().get("name", "SPECIAL ABILITY"))
		AudioManager.play_sfx("powerup", -0.5, 1.20, 1.30)
		announce_event("%s READY!" % ab_name, "Press E (or click button) to unleash!", get_selected_ability_def().get("accent", Color(0.32, 0.96, 1.0)))
	ultimate_updated.emit(ultimate_charge, ultimate_charge >= 100.0)


func is_ultimate_ready() -> bool:
	return phase == Phase.PLAYING and has_any_ability() and ultimate_charge >= 100.0


func try_trigger_ultimate() -> bool:
	if not is_ultimate_ready():
		return false
	ultimate_charge = 0.0
	_ultimate_ready_announced = false
	ultimates_used_total += 1
	add_mastery_xp(45)
	_check_badges()
	ultimate_updated.emit(0.0, false)
	ultimate_triggered.emit()
	return true


func add_fever(amount: float) -> void:
	if phase != Phase.PLAYING:
		return
	_time_since_kill = 0.0
	var dmod := get_active_daily_modifier()
	var fmult := float(dmod.get("fever_mult", 1.0)) if not dmod.is_empty() else 1.0
	var scaled_amt := amount * fmult
	if fever_active:
		fever_time_left = minf(fever_time_left + scaled_amt * 0.022, FEVER_DURATION)
		fever_meter = (fever_time_left / FEVER_DURATION) * 100.0
		fever_updated.emit(fever_meter, true, fever_time_left, FEVER_DURATION)
		return
	fever_meter = clampf(fever_meter + scaled_amt, 0.0, 100.0)
	if fever_meter >= 100.0:
		fever_active = true
		fever_time_left = FEVER_DURATION
		AudioManager.set_fever_music(true)
		AudioManager.play_sfx("powerup", 0.0, 1.15, 1.24)
		trigger_announcer("fever_mode", "FEVER MODE! 2X SCORE & SPEED!", Color(1.0, 0.88, 0.16), 3)
		screen_flash_requested.emit(Color(1.0, 0.72, 0.18), 0.42)
		screen_shake_requested.emit(0.75)
		combo_celebrate_requested.emit(combo)
		fever_updated.emit(100.0, true, fever_time_left, FEVER_DURATION)
	else:
		fever_updated.emit(fever_meter, false, 0.0, FEVER_DURATION)


func trigger_announcer(vo_key: String, callout_text: String, color: Color, priority: int = 1) -> void:
	AudioManager.play_announcer(vo_key, priority)
	announcer_callout_requested.emit(callout_text, color)


func start_new_run() -> void:
	if selected_mode == GameMode.DAILY:
		var info := get_daily_challenge_info()
		selected_world = clampi(int(info["world_id"]), 0, 2) as WorldId
		world_changed.emit(int(selected_world))
	phase = Phase.PLAYING
	score = 0
	run_pearls = 0
	run_mastery_xp = 0
	wave = 1
	combo = 1
	max_combo = 1
	combo_timer = 0.0
	combo_duration = 2.6 if selected_mode == GameMode.BLITZ else 2.1
	max_ledge_hp = get_max_ledge_hp()
	ledge_hp = max_ledge_hp
	orcas_blasted = 0
	wave_remaining = 0
	wave_total = 0
	blitz_time_left = BLITZ_DURATION
	blitz_completed = false
	story_victory = false
	last_daily_medal_earned = ""
	last_daily_medal_pearls = 0
	triple_fish_timer = 0.0
	cryo_freeze_timer = 0.0
	mega_bomb_charges = 0
	multi_throw_timer = 0.0
	cluster_fish_timer = 0.0
	freeze_grenade_charges = 0
	fever_meter = 0.0
	fever_active = false
	fever_time_left = 0.0
	_time_since_kill = 0.0
	ultimate_charge = 0.0
	_ultimate_ready_announced = false
	fish_in_mag = FISH_MAG_SIZE
	if selected_mode == GameMode.BLITZ:
		fish_reserve = 36
	elif selected_mode == GameMode.BOSS_RUSH:
		fish_reserve = 32
	else:
		fish_reserve = FISH_INITIAL_RESERVE
	fish_reloading = false
	reload_active_attempted = false
	_fish_reload_timer = 0.0
	_fish_auto_reload_delay = 0.0
	AudioManager.set_fever_music(false)
	AudioManager.set_cutscene_music(false)
	AudioManager.stop_radio()
	best_score = get_mode_best_score()
	_run_start_best = best_score
	run_set_new_best = false

	score_changed.emit(score, best_score)
	pearls_changed.emit(pearls, run_pearls)
	combo_changed.emit(combo, 0.0)
	hp_changed.emit(ledge_hp, max_ledge_hp)
	_emit_powerups()
	fever_updated.emit(0.0, false, 0.0, FEVER_DURATION)
	ultimate_updated.emit(0.0, false)
	emit_fish_ammo()
	boss_hp_changed.emit(false, "", 0, 1)
	if selected_mode == GameMode.BLITZ:
		blitz_time_changed.emit(blitz_time_left)
	game_started.emit()


func return_to_title() -> void:
	phase = Phase.TITLE
	combo = 1
	combo_timer = 0.0
	triple_fish_timer = 0.0
	cryo_freeze_timer = 0.0
	mega_bomb_charges = 0
	multi_throw_timer = 0.0
	cluster_fish_timer = 0.0
	freeze_grenade_charges = 0
	fever_meter = 0.0
	fever_active = false
	fever_time_left = 0.0
	ultimate_charge = 0.0
	_ultimate_ready_announced = false
	AudioManager.set_fever_music(false)
	AudioManager.set_cutscene_music(false)
	AudioManager.stop_radio()
	combo_changed.emit(1, 0.0)
	boss_hp_changed.emit(false, "", 0, 1)
	_emit_powerups()
	fever_updated.emit(0.0, false, 0.0, FEVER_DURATION)
	ultimate_updated.emit(0.0, false)
	returned_to_title.emit()
	save_progress()


func add_pearls(base_amount: int, world_pos: Vector3 = Vector3.ZERO, show_popup: bool = true) -> int:
	var gained := maxi(1, int(round(float(base_amount) * get_pearl_mult())))
	pearls += gained
	run_pearls += gained
	pearls_changed.emit(pearls, run_pearls)
	if show_popup and world_pos != Vector3.ZERO:
		popup_requested.emit(world_pos + Vector3(0.0, 2.5, 0.0), "+%d PEARLS" % gained, Color(0.58, 0.96, 1.0), gained >= 10)
	return gained


func activate_powerup(ptype: PowerUpType, world_pos: Vector3) -> void:
	if phase != Phase.PLAYING:
		return
	match ptype:
		PowerUpType.TRIPLE_FISH:
			triple_fish_timer = minf(triple_fish_timer + 8.5, 16.0)
			AudioManager.play_sfx("powerup", -1.5, 1.0, 1.08)
			popup_requested.emit(world_pos + Vector3(0.0, 2.2, 0.0), "TRIPLE FISH!", Color(1.0, 0.72, 0.14), true)
			screen_flash_requested.emit(Color(1.0, 0.72, 0.14), 0.25)
		PowerUpType.CRYO_FREEZE:
			cryo_freeze_timer = minf(cryo_freeze_timer + 6.5, 12.0)
			AudioManager.play_sfx("freeze", -1.0, 0.96, 1.06)
			popup_requested.emit(world_pos + Vector3(0.0, 2.2, 0.0), "CRYO FREEZE!", Color(0.32, 0.94, 1.0), true)
			screen_flash_requested.emit(Color(0.36, 0.92, 1.0), 0.35)
		PowerUpType.MEGA_BOMB:
			mega_bomb_charges = mini(mega_bomb_charges + 2, 6)
			AudioManager.play_sfx("powerup", -1.0, 0.86, 0.94)
			popup_requested.emit(world_pos + Vector3(0.0, 2.2, 0.0), "MEGA BOMB x2!", Color(1.0, 0.28, 0.18), true)
			screen_flash_requested.emit(Color(1.0, 0.35, 0.12), 0.28)
		PowerUpType.ICE_REPAIR:
			var heal_amt := int(round(float(max_ledge_hp) * 0.30))
			heal_ledge(heal_amt)
			AudioManager.play_sfx("powerup", -1.5, 1.12, 1.20)
			popup_requested.emit(world_pos + Vector3(0.0, 2.2, 0.0), "ICE REPAIR +%d!" % heal_amt, Color(0.28, 1.0, 0.56), true)
			screen_flash_requested.emit(Color(0.26, 1.0, 0.62), 0.24)
		PowerUpType.MULTI_THROW:
			multi_throw_timer = minf(multi_throw_timer + 8.5, 16.0)
			AudioManager.play_sfx("powerup", -1.0, 1.08, 1.16)
			popup_requested.emit(world_pos + Vector3(0.0, 2.2, 0.0), "5x MULTI-THROW!", Color(0.68, 1.0, 0.16), true)
			screen_flash_requested.emit(Color(0.68, 1.0, 0.16), 0.28)
		PowerUpType.CLUSTER_FISH:
			cluster_fish_timer = minf(cluster_fish_timer + 9.0, 16.0)
			AudioManager.play_sfx("powerup", -1.0, 0.92, 1.04)
			popup_requested.emit(world_pos + Vector3(0.0, 2.2, 0.0), "CLUSTER FISH!", Color(0.92, 0.26, 1.0), true)
			screen_flash_requested.emit(Color(0.92, 0.26, 1.0), 0.28)
		PowerUpType.FREEZE_GRENADE:
			freeze_grenade_charges = mini(freeze_grenade_charges + 3, 9)
			AudioManager.play_sfx("freeze", -0.8, 1.08, 1.18)
			popup_requested.emit(world_pos + Vector3(0.0, 2.2, 0.0), "FREEZE GRENADE x3!", Color(0.22, 0.92, 1.0), true)
			screen_flash_requested.emit(Color(0.22, 0.90, 1.0), 0.32)
	add_fish_ammo(4, false)
	_emit_powerups()


func register_kill(base_points: int, world_pos: Vector3, is_chain: bool = false, base_pearls: int = 2, is_boss_kill: bool = false) -> int:
	if phase != Phase.PLAYING:
		return 0
	orcas_blasted += 1
	total_kills += 1
	if is_boss_kill:
		bosses_defeated += 1

	var prev_combo := combo
	var max_c := 15 if selected_mode == GameMode.BLITZ else 10
	if combo_timer > 0.0:
		var step := 2 if (selected_mode == GameMode.BLITZ and is_chain) else 1
		combo = mini(combo + step, max_c)
	else:
		combo = 1
	combo_timer = combo_duration
	max_combo = maxi(max_combo, combo)
	best_combo_ever = maxi(best_combo_ever, combo)

	var pts: int = base_points * combo
	if is_chain:
		pts = int(round(float(pts) * 1.5))
	if fever_active:
		pts *= 2
	score += pts
	_sync_best_score()
	score_changed.emit(score, best_score)
	combo_changed.emit(combo, 1.0)

	# Build Fever Mode meter & Glacial Orbital Strike charge!
	var fever_gain := 6.5 + float(mini(combo, 8)) * 1.5 + (4.5 if is_chain else 0.0)
	add_fever(fever_gain)
	var ult_gain := (20.0 if is_boss_kill else 4.5) + (3.0 if is_chain else 0.0) + float(mini(combo, 6)) * 0.5
	add_ultimate_charge(ult_gain)
	add_mastery_xp(60 if is_boss_kill else 8)
	_check_badges()

	add_pearls(base_pearls, world_pos, base_pearls >= 10)

	var label := "+%d" % pts
	var col := Color(1.0, 0.94, 0.25)
	var big := false
	if is_chain:
		label = "CHAIN BOOM! +%d" % pts
		col = Color(1.0, 0.42, 0.14)
		big = true
	elif combo >= 5:
		label = "MEGA COMBO x%d! +%d" % [combo, pts]
		col = Color(1.0, 0.42, 0.88)
		big = true
	elif combo >= 3:
		label = "SUPER x%d! +%d" % [combo, pts]
		col = Color(1.0, 0.56, 0.14)
		big = true
	elif combo >= 2:
		label = "COMBO x%d! +%d" % [combo, pts]
		col = Color(0.32, 0.96, 1.0)
		big = true

	if combo >= 3 and combo % 3 == 0:
		combo_celebrate_requested.emit(combo)

	if combo > prev_combo and (combo == 5 or combo == 10 or combo == 15 or combo == 20):
		add_fish_ammo(3, false)
		popup_requested.emit(world_pos + Vector3(0.0, 2.9, 0.0), "STREAK REFILL! +3 FISH", Color(1.0, 0.90, 0.26), true)

	if (combo >= 5 and prev_combo < 5) or (combo >= 8 and prev_combo < 8):
		trigger_announcer("unstoppable", "UNSTOPPABLE! x%d COMBO!" % combo, Color(1.0, 0.42, 0.92), 2)

	popup_requested.emit(world_pos + Vector3(0.0, 1.6, 0.0), label, col, big)
	return pts


func add_bonus_points(pts: int, world_pos: Vector3, label: String, color: Color) -> void:
	if phase != Phase.PLAYING:
		return
	var final_pts := pts * (2 if fever_active else 1)
	score += final_pts
	_sync_best_score()
	score_changed.emit(score, best_score)
	popup_requested.emit(world_pos + Vector3(0.0, 1.8, 0.0), label, color, true)


func register_seals_saved(count: int) -> void:
	if count <= 0:
		return
	seals_saved_total += count
	add_mastery_xp(count * 12)
	_check_badges()


func damage_ledge(amount: int, hit_pos: Vector3) -> void:
	if phase != Phase.PLAYING:
		return
	ledge_hp = maxi(ledge_hp - amount, 0)
	combo = 1
	combo_timer = 0.0
	combo_changed.emit(combo, 0.0)
	if not fever_active and fever_meter > 0.0:
		fever_meter = maxf(0.0, fever_meter - 16.0)
		fever_updated.emit(fever_meter, false, 0.0, FEVER_DURATION)
	hp_changed.emit(ledge_hp, max_ledge_hp)
	screen_shake_requested.emit(1.05)
	screen_flash_requested.emit(Color(1.0, 0.14, 0.12), 0.42)
	ledge_damaged_visual.emit()
	popup_requested.emit(hit_pos + Vector3(0.0, 2.2, 0.0), "-%d ICE!" % amount, Color(1.0, 0.22, 0.24), true)
	if ledge_hp <= 0:
		blitz_completed = false
		story_victory = false
		_trigger_game_over()


func _trigger_game_over() -> void:
	if phase == Phase.GAME_OVER:
		return
	phase = Phase.GAME_OVER
	total_runs += 1
	fever_active = false
	fever_time_left = 0.0
	AudioManager.set_fever_music(false)
	AudioManager.set_cutscene_music(false)
	AudioManager.stop_radio()
	boss_hp_changed.emit(false, "", 0, 1)
	if selected_mode == GameMode.DAILY:
		evaluate_daily_result(score)
	_sync_best_score()
	_check_badges()
	save_progress()
	game_over_triggered.emit()


func heal_ledge(amount: int) -> void:
	ledge_hp = mini(ledge_hp + amount, max_ledge_hp)
	hp_changed.emit(ledge_hp, max_ledge_hp)


func set_wave_progress(w: int, remaining: int, total: int) -> void:
	wave = w
	wave_remaining = remaining
	wave_total = total
	if selected_mode == GameMode.ENDLESS and wave > endless_best_wave:
		endless_best_wave = wave
		_check_badges()
	wave_changed.emit(wave, wave_remaining, wave_total)


func notify_wave_cleared(w: int) -> void:
	heal_ledge(10)
	add_fish_ammo(10, false)
	var pearl_bonus := 8 + w * 2
	add_pearls(pearl_bonus, Vector3.ZERO, false)
	add_mastery_xp(35 + w * 8)
	save_progress()
	trigger_announcer("wave_cleared", "WAVE %d CLEARED!" % w, Color(0.32, 1.0, 0.64), 3)
	wave_cleared.emit(w)


func trigger_shake(amount: float) -> void:
	screen_shake_requested.emit(amount)


func trigger_flash(color: Color, strength: float) -> void:
	screen_flash_requested.emit(color, strength)


func trigger_hitstop(duration: float = 0.045, scale: float = 0.16) -> void:
	hitstop_requested.emit(duration, scale)


func announce_event(title: String, subtitle: String, color: Color) -> void:
	event_banner_requested.emit(title, subtitle, color)
