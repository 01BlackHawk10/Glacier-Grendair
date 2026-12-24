extends Node3D

signal reached_ledge(orca: Node3D, damage: int, hit_pos: Vector3)
signal defeated(orca: Node3D, points: int, pos: Vector3, is_chain: bool, pearl_reward: int, drop_crate: bool)
signal escaped(orca: Node3D)
signal boss_shard_fired(origin: Vector3, target: Vector3, speed: float)
signal boss_slam_impact(damage: int, hit_pos: Vector3)
signal boss_phase_changed(phase_num: int, pos: Vector3)
signal boss_summon_escorts(origin: Vector3, count: int)
signal boss_staggered(pos: Vector3)

enum OrcaKind { STANDARD, DART, BULL, MEGA_BOSS, GOLDEN, MUTANT_BOSS }
enum BossState { APPROACH, ORBIT, TELEGRAPH_SLAM, CHARGING_SLAM, RETREAT, STAGGERED }

const MODEL_ORCA: PackedScene = preload("res://assets/models/orca.glb")
const MODEL_DART: PackedScene = preload("res://assets/models/orca_dart.glb")
const MODEL_BULL: PackedScene = preload("res://assets/models/orca_bull.glb")
const MODEL_MUTANT_BOSS: PackedScene = preload("res://assets/models/mutant_boss_orca.glb")

static var _shared_ice_cube_mesh: BoxMesh
static var _shared_hp_bg_mat: StandardMaterial3D
static var _shared_unit_box_mesh: BoxMesh
static var _shared_warn_ring_mesh: TorusMesh


static func clear_shared() -> void:
	_shared_ice_cube_mesh = null
	_shared_hp_bg_mat = null
	_shared_unit_box_mesh = null
	_shared_warn_ring_mesh = null


@export var kind: OrcaKind = OrcaKind.STANDARD
@export var swim_speed: float = 4.8
@export var max_hp: int = 1
@export var ledge_damage: int = 16
@export var score_value: int = 100
@export var pearl_reward: int = 2

var hp: int = 1
var world_id_ref: int = 0
var _alive: bool = true
var _dying: bool = false
var _death_t: float = 0.0
var _death_vel: Vector3 = Vector3.ZERO
var _death_spin: Vector3 = Vector3.ZERO

var _age: float = 0.0
var _zig_phase: float = 0.0
var _zig_amp: float = 0.0
var _zig_freq: float = 2.4
var _base_x: float = 0.0
var _hit_flash: float = 0.0
var _knockback_z: float = 0.0
var _golden_dir: float = 1.0
var _was_frozen: bool = false
var _emp_stun_timer: float = 0.0
var _freeze_lock_timer: float = 0.0

# World-unique enemy behaviors
var _blink_timer: float = 2.1
var _ram_boosted: bool = false
var _target_seal: Node3D = null
var _hunts_seals: bool = false
var _seal_search_cd: float = 0.0

# Mutant Boss state machine (Multi-phase!)
var _boss_state: BossState = BossState.APPROACH
var _boss_state_timer: float = 0.0
var _boss_attack_cycle: int = 0
var _boss_telegraph_hits: int = 0
var _boss_wave_num: int = 5
var _boss_phase: int = 1
var _boss_telegraph_mat: StandardMaterial3D
var _boss_rage_mat: StandardMaterial3D
var _boss_warn_ring: MeshInstance3D

var _model_holder: Node3D
var _ice_block: MeshInstance3D
var _hp_bar_root: Node3D
var _hp_bar_bg: MeshInstance3D
var _hp_bar_fill: MeshInstance3D
var _hp_fill_mat: StandardMaterial3D
var _world_tint_mat: StandardMaterial3D
var _cryo_mat: StandardMaterial3D

# Distinct Borealis features (glowing dorsal crest, scars, eyes) & cutscene surfacing mode
var _borealis_features: Node3D
var _borealis_glow_mat: StandardMaterial3D
var _borealis_eye_mat: StandardMaterial3D
var _is_cutscene_actor: bool = false
var _cutscene_action: String = "surface"
var _cutscene_home_pos: Vector3 = Vector3(0.0, 0.2, -22.0)
var _cutscene_t: float = 0.0


func _ready() -> void:
	add_to_group("orcas")
	_model_holder = get_node_or_null("ModelHolder")
	_zig_phase = randf() * TAU


func is_boss() -> bool:
	return kind == OrcaKind.MEGA_BOSS or kind == OrcaKind.MUTANT_BOSS


func is_freeze_locked() -> bool:
	return _freeze_lock_timer > 0.0


func _ensure_shared_mats() -> void:
	if _cryo_mat == null or not is_instance_valid(_cryo_mat):
		_cryo_mat = TexCache.get_textured_material(
			"orca_cryo", TexCache.TEX_ICE_SNOW,
			Color(0.55, 0.95, 1.0, 0.95), 0.15, 0.08, Vector3(0.8, 0.8, 0.8),
			Color(0.24, 0.85, 1.0), 0.72
		)
	if _boss_telegraph_mat == null or not is_instance_valid(_boss_telegraph_mat):
		_boss_telegraph_mat = TexCache.get_textured_material(
			"orca_boss_telegraph", TexCache.TEX_ORCA_SKIN,
			Color(0.45, 0.05, 0.14), 0.25, 0.1, Vector3(0.6, 0.6, 0.6),
			Color(1.0, 0.14, 0.22), 1.65
		)
	if _boss_rage_mat == null or not is_instance_valid(_boss_rage_mat):
		_boss_rage_mat = TexCache.get_textured_material(
			"orca_boss_rage", TexCache.TEX_ORCA_SKIN,
			Color(0.28, 0.08, 0.22), 0.24, 0.18, Vector3(0.65, 0.65, 0.65),
			Color(1.0, 0.18, 0.56), 1.05
		)


func _get_normal_mat() -> Material:
	if kind == OrcaKind.MUTANT_BOSS and _boss_phase >= 2:
		_ensure_shared_mats()
		return _boss_rage_mat
	return _world_tint_mat


func apply_emp_stun(duration: float = 2.2) -> void:
	if not _alive or _dying:
		return
	_emp_stun_timer = maxf(_emp_stun_timer, duration)
	take_blast_damage(1, true, global_position)


func apply_freeze_lock(duration: float = 4.2) -> void:
	if not _alive or _dying:
		return
	_ensure_shared_mats()
	_freeze_lock_timer = maxf(_freeze_lock_timer, duration * (0.60 if is_boss() else 1.0))
	_ensure_ice_block()
	if _ice_block != null:
		_ice_block.visible = true
		var s := 2.45 if is_boss() else (1.55 if kind == OrcaKind.BULL else 1.15)
		_ice_block.scale = Vector3(s, s * 0.88, s * 1.45)
	if _model_holder != null and _boss_state != BossState.TELEGRAPH_SLAM:
		_set_material_recursive(_model_holder, _cryo_mat)
		_was_frozen = true
	GameState.popup_requested.emit(global_position + Vector3(0.0, 2.3, 0.0), "FROZEN!", Color(0.35, 0.96, 1.0), false)


func _ensure_ice_block() -> void:
	if _ice_block != null:
		return
	var ice_mat := TexCache.get_textured_material(
		"orca_freeze_block",
		TexCache.TEX_ICE_SNOW,
		Color(0.56, 0.94, 1.0, 0.56),
		0.10,
		0.12,
		Vector3(0.6, 0.6, 0.6),
		Color(0.24, 0.88, 1.0),
		0.45,
		true
	)
	if _shared_ice_cube_mesh == null:
		_shared_ice_cube_mesh = BoxMesh.new()
		_shared_ice_cube_mesh.size = Vector3(2.2, 1.85, 2.6)
		_shared_ice_cube_mesh.material = ice_mat
	_ice_block = MeshInstance3D.new()
	_ice_block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ice_block.mesh = _shared_ice_cube_mesh
	_ice_block.material_override = ice_mat
	_ice_block.position = Vector3(0.0, 0.78, 0.0)
	_ice_block.rotation = Vector3(0.06, 0.14, -0.05)
	_ice_block.visible = false
	add_child(_ice_block)


func _ensure_boss_warn_ring() -> void:
	if _boss_warn_ring != null:
		return
	if _shared_warn_ring_mesh == null:
		_shared_warn_ring_mesh = TorusMesh.new()
		_shared_warn_ring_mesh.inner_radius = 2.8
		_shared_warn_ring_mesh.outer_radius = 3.6
		_shared_warn_ring_mesh.rings = 18
		_shared_warn_ring_mesh.ring_segments = 6
		var wmat := StandardMaterial3D.new()
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wmat.disable_fog = true
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.albedo_color = Color(1.0, 0.18, 0.20, 0.92)
		_shared_warn_ring_mesh.material = wmat
	_boss_warn_ring = MeshInstance3D.new()
	_boss_warn_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_boss_warn_ring.mesh = _shared_warn_ring_mesh
	_boss_warn_ring.position = Vector3(0.0, 0.28, 0.0)
	_boss_warn_ring.visible = false
	add_child(_boss_warn_ring)


func configure(orca_kind: OrcaKind, wave_num: int, spawn_pos: Vector3, world_id: int = 0) -> void:
	kind = orca_kind
	world_id_ref = world_id
	_boss_wave_num = wave_num
	_boss_phase = 1
	global_position = spawn_pos
	_base_x = spawn_pos.x

	var speed_scale := 1.0 + float(wave_num - 1) * 0.125
	if GameState.selected_mode == GameState.GameMode.BLITZ:
		speed_scale *= 1.24
	elif GameState.selected_mode == GameState.GameMode.ENDLESS:
		speed_scale *= 1.0 + float(maxi(0, wave_num - 2)) * 0.05

	var dmod := GameState.get_active_daily_modifier()
	if not dmod.is_empty():
		speed_scale *= float(dmod.get("orca_speed_mult", 1.0))

	if world_id == GameState.WorldId.VOLCANIC:
		speed_scale *= 1.24
	elif world_id == GameState.WorldId.NEON_ABYSS:
		_blink_timer = randf_range(1.6, 2.6)

	var model_scene: PackedScene = MODEL_ORCA
	var base_scale := Vector3(1.18, 1.18, 1.18)
	var flip_model_y := false

	var story_stage := GameState.get_current_story_stage()
	var story_seal_chance := float(story_stage.get("seal_hunt_chance", -1.0)) if not story_stage.is_empty() else -1.0

	match kind:
		OrcaKind.STANDARD:
			max_hp = 1 if wave_num < 5 else 2
			swim_speed = randf_range(5.6, 7.0) * speed_scale
			ledge_damage = 22
			score_value = 100
			pearl_reward = 2
			_zig_amp = randf_range(1.0, 2.2)
			_zig_freq = randf_range(1.8, 2.8)
			_hunts_seals = randf() < (story_seal_chance if story_seal_chance >= 0.0 else 0.55)
			model_scene = MODEL_ORCA
			base_scale = Vector3(1.18, 1.18, 1.18)
		OrcaKind.DART:
			max_hp = 1
			swim_speed = randf_range(8.8, 10.8) * speed_scale
			ledge_damage = 18
			score_value = 160
			pearl_reward = 3
			_zig_amp = randf_range(3.2, 5.2)
			_zig_freq = randf_range(3.5, 4.6)
			_hunts_seals = randf() < (story_seal_chance if story_seal_chance >= 0.0 else 0.62)
			model_scene = MODEL_DART
			base_scale = Vector3(1.05, 1.08, 1.24)
		OrcaKind.BULL:
			max_hp = 3 if wave_num < 4 else 4
			swim_speed = randf_range(4.2, 5.2) * speed_scale
			ledge_damage = 34
			score_value = 280
			pearl_reward = 6
			_zig_amp = 0.8
			_zig_freq = 1.5
			model_scene = MODEL_BULL
			base_scale = Vector3(1.52, 1.52, 1.52)
		OrcaKind.MEGA_BOSS:
			max_hp = 12 + wave_num * 3
			if GameState.selected_mode == GameState.GameMode.STORY:
				max_hp = 16 + GameState.story_chapter * 3
			if not dmod.is_empty() and bool(dmod.get("giant_bosses", false)):
				max_hp = int(round(float(max_hp) * 1.35))
			swim_speed = randf_range(2.8, 3.5) * (1.0 + float(wave_num - 1) * 0.05)
			ledge_damage = 50
			score_value = 1400 + wave_num * 280
			pearl_reward = 30 + wave_num * 5
			_zig_amp = 2.4
			_zig_freq = 1.1
			model_scene = MODEL_BULL
			base_scale = Vector3(2.35, 2.35, 2.35)
		OrcaKind.MUTANT_BOSS:
			if GameState.selected_mode == GameState.GameMode.STORY:
				max_hp = 34
			else:
				max_hp = 24 + wave_num * 3
				if GameState.selected_mode == GameState.GameMode.ENDLESS and wave_num > 5:
					max_hp += (wave_num - 5) * 3
				if not dmod.is_empty() and bool(dmod.get("giant_bosses", false)):
					max_hp = int(round(float(max_hp) * 1.35))
			swim_speed = 6.2
			ledge_damage = 38
			score_value = 4000 + wave_num * 500
			pearl_reward = 90 + wave_num * 10
			_zig_amp = 9.0
			_zig_freq = 0.95
			_boss_state = BossState.APPROACH
			_boss_state_timer = 0.0
			model_scene = MODEL_MUTANT_BOSS
			base_scale = Vector3(2.05, 2.05, 2.05)
			flip_model_y = true
			_ensure_boss_warn_ring()
		OrcaKind.GOLDEN:
			max_hp = 1
			swim_speed = 13.0
			ledge_damage = 0
			score_value = 550
			pearl_reward = 35
			_zig_amp = 2.4
			_zig_freq = 3.8
			_golden_dir = 1.0 if spawn_pos.x < 0.0 else -1.0
			model_scene = MODEL_DART
			base_scale = Vector3(1.38, 1.38, 1.48)

	hp = max_hp
	if _model_holder != null:
		# Detach before queue_free so material overrides never touch dying meshes
		for c in _model_holder.get_children():
			_model_holder.remove_child(c)
			c.queue_free()
		_borealis_features = null
		if model_scene != null:
			var inst := model_scene.instantiate()
			inst.scale = base_scale
			if flip_model_y:
				inst.rotation.y = PI
			_model_holder.add_child(inst)
			TexCache.enhance_model_with_texture(inst, TexCache.TEX_ORCA_SKIN, Vector3(0.75, 0.75, 0.75), 0.85)
		if kind == OrcaKind.MUTANT_BOSS:
			_attach_borealis_features("corrupted")

	_ensure_shared_mats()
	_apply_world_and_kind_tint(world_id)

	if max_hp > 1:
		_build_hp_bar()

	if kind == OrcaKind.MEGA_BOSS:
		var mega_name := str(story_stage.get("boss_name", "")) if not story_stage.is_empty() else ""
		if mega_name.is_empty():
			mega_name = "MEGA-ORCA (WAVE %d)" % wave_num
		GameState.boss_hp_changed.emit(true, mega_name, hp, max_hp)
	elif kind == OrcaKind.MUTANT_BOSS:
		var bname := str(story_stage.get("boss_name", "BOREALIS — MUTANT LEVIATHAN")) if GameState.selected_mode == GameState.GameMode.STORY else ("MUTANT BOSS ORCA (WAVE %d)" % wave_num)
		GameState.boss_hp_changed.emit(true, bname, hp, max_hp)


func configure_cutscene_borealis(spawn_pos: Vector3, visual_mode: String = "corrupted") -> void:
	_is_cutscene_actor = true
	_alive = false
	remove_from_group("orcas")
	kind = OrcaKind.MUTANT_BOSS
	_cutscene_home_pos = spawn_pos
	_cutscene_t = 0.0
	_cutscene_action = "surface"
	global_position = spawn_pos + Vector3(0.0, -4.2, 0.0)

	if _model_holder != null:
		for c in _model_holder.get_children():
			_model_holder.remove_child(c)
			c.queue_free()
		_borealis_features = null
		var inst := MODEL_MUTANT_BOSS.instantiate()
		inst.scale = Vector3(2.15, 2.15, 2.15)
		inst.rotation.y = PI
		_model_holder.add_child(inst)
		TexCache.enhance_model_with_texture(inst, TexCache.TEX_ORCA_SKIN, Vector3(0.75, 0.75, 0.75), 0.85)
		_attach_borealis_features(visual_mode)


func set_cutscene_borealis_action(action: String, target_pos: Vector3 = Vector3.ZERO, visual_mode: String = "") -> void:
	_cutscene_action = action
	_cutscene_t = 0.0
	if target_pos != Vector3.ZERO:
		_cutscene_home_pos = target_pos
	if not visual_mode.is_empty():
		set_borealis_visual_mode(visual_mode)


func _attach_borealis_features(visual_mode: String = "corrupted") -> void:
	if _model_holder == null:
		return
	if _borealis_features != null and is_instance_valid(_borealis_features):
		_borealis_features.queue_free()

	_borealis_features = Node3D.new()
	_borealis_features.name = "BorealisFeatures"
	_model_holder.add_child(_borealis_features)

	_borealis_glow_mat = StandardMaterial3D.new()
	_borealis_glow_mat.roughness = 0.18
	_borealis_glow_mat.metallic = 0.25
	_borealis_glow_mat.emission_enabled = true

	_borealis_eye_mat = StandardMaterial3D.new()
	_borealis_eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 3 Glowing Dorsal Crest Spines along Borealis's back
	var crest_specs: Array[Dictionary] = [
		{"pos": Vector3(0.0, 2.35, 0.65), "size": Vector3(0.42, 1.35, 0.95), "rot_x": -0.24},
		{"pos": Vector3(0.0, 2.65, -0.55), "size": Vector3(0.48, 1.85, 1.15), "rot_x": -0.32},
		{"pos": Vector3(0.0, 2.15, -1.85), "size": Vector3(0.36, 1.20, 0.85), "rot_x": -0.38},
	]
	for spec: Dictionary in crest_specs:
		var spine := MeshInstance3D.new()
		spine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pm := PrismMesh.new()
		pm.size = spec["size"] as Vector3
		pm.material = _borealis_glow_mat
		spine.mesh = pm
		spine.position = spec["pos"] as Vector3
		spine.rotation.x = float(spec["rot_x"])
		_borealis_features.add_child(spine)

	# Glowing Toxic Scars along both flanks
	for side: float in [-1.0, 1.0]:
		for scar_idx in range(2):
			var scar := MeshInstance3D.new()
			scar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sbox := BoxMesh.new()
			sbox.size = Vector3(0.14, 0.22, 1.55 if scar_idx == 0 else 1.20)
			sbox.material = _borealis_glow_mat
			scar.mesh = sbox
			scar.position = Vector3(
				side * (1.58 if scar_idx == 0 else 1.48),
				1.05 if scar_idx == 0 else 1.48,
				0.35 - float(scar_idx) * 1.15
			)
			scar.rotation = Vector3(0.18 if scar_idx == 0 else -0.22, side * 0.14, side * 0.28)
			_borealis_features.add_child(scar)

		# Glowing Eyes on front sides of head
		var eye := MeshInstance3D.new()
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var em := SphereMesh.new()
		em.radius = 0.24
		em.height = 0.36
		em.radial_segments = 8
		em.rings = 6
		em.material = _borealis_eye_mat
		eye.mesh = em
		eye.position = Vector3(side * 1.12, 1.18, 2.35)
		_borealis_features.add_child(eye)

	set_borealis_visual_mode(visual_mode)


func set_borealis_visual_mode(visual_mode: String) -> void:
	if _borealis_glow_mat == null or _borealis_eye_mat == null:
		return
	match visual_mode:
		"rage":
			_borealis_glow_mat.albedo_color = Color(0.95, 0.14, 0.52)
			_borealis_glow_mat.emission = Color(1.0, 0.12, 0.48)
			_borealis_glow_mat.emission_energy_multiplier = 1.25
			_borealis_eye_mat.albedo_color = Color(1.0, 0.22, 0.36)
		"freed":
			_borealis_glow_mat.albedo_color = Color(0.18, 0.78, 1.0)
			_borealis_glow_mat.emission = Color(0.16, 0.72, 1.0)
			_borealis_glow_mat.emission_energy_multiplier = 1.15
			_borealis_eye_mat.albedo_color = Color(0.35, 0.88, 1.0)
		_:
			# Corrupted emerald glow (saturated green under AgX tonemapping)
			_borealis_glow_mat.albedo_color = Color(0.12, 0.92, 0.38)
			_borealis_glow_mat.emission = Color(0.10, 0.96, 0.36)
			_borealis_glow_mat.emission_energy_multiplier = 1.20
			_borealis_eye_mat.albedo_color = Color(0.24, 1.0, 0.44)


func _apply_world_and_kind_tint(world_id: int) -> void:
	if _model_holder == null:
		return
	if kind == OrcaKind.MUTANT_BOSS:
		_world_tint_mat = null
		return

	if kind == OrcaKind.GOLDEN:
		_world_tint_mat = TexCache.get_textured_material(
			"orca_golden", TexCache.TEX_ORCA_SKIN,
			Color(1.0, 0.84, 0.14), 0.22, 0.65, Vector3(0.8, 0.8, 0.8),
			Color(1.0, 0.72, 0.08), 0.95
		)
		_set_material_recursive(_model_holder, _world_tint_mat)
		return

	if kind == OrcaKind.MEGA_BOSS:
		_world_tint_mat = TexCache.get_textured_material(
			"orca_mega_boss", TexCache.TEX_ORCA_SKIN,
			Color(0.26, 0.08, 0.14), 0.30, 0.12, Vector3(0.6, 0.6, 0.6),
			Color(1.0, 0.22, 0.12), 0.65
		)
		_set_material_recursive(_model_holder, _world_tint_mat)
		return

	var story_stage := GameState.get_current_story_stage()
	if kind == OrcaKind.BULL and not story_stage.is_empty() and bool(story_stage.get("toxic_bulls", false)):
		_world_tint_mat = TexCache.get_textured_material(
			"orca_toxic_bull", TexCache.TEX_ORCA_SKIN,
			Color(0.16, 0.32, 0.28), 0.26, 0.12, Vector3(0.75, 0.75, 0.75),
			Color(0.22, 1.0, 0.52), 0.95
		)
		_set_material_recursive(_model_holder, _world_tint_mat)
		return

	if world_id == GameState.WorldId.ANTARCTIC and kind == OrcaKind.BULL:
		_world_tint_mat = TexCache.get_textured_material(
			"orca_ice_rammer", TexCache.TEX_ORCA_SKIN,
			Color(0.24, 0.45, 0.66), 0.22, 0.10, Vector3(0.75, 0.75, 0.75),
			Color(0.32, 0.86, 1.0), 0.38
		)
		_set_material_recursive(_model_holder, _world_tint_mat)
	elif world_id == GameState.WorldId.VOLCANIC:
		_world_tint_mat = TexCache.get_textured_material(
			"orca_volcanic", TexCache.TEX_VOLCANIC_ROCK,
			Color(0.24, 0.14, 0.14), 0.36, 0.10, Vector3(0.7, 0.7, 0.7),
			Color(1.0, 0.34, 0.04), 0.72
		)
		_set_material_recursive(_model_holder, _world_tint_mat)
	elif world_id == GameState.WorldId.NEON_ABYSS:
		var is_dart := (kind == OrcaKind.DART)
		var key := "orca_neon_dart" if is_dart else "orca_neon_std"
		var em_col := Color(1.0, 0.18, 0.88) if is_dart else Color(0.10, 0.96, 1.0)
		_world_tint_mat = TexCache.get_textured_material(
			key, TexCache.TEX_NEON_CIRCUIT,
			Color(0.10, 0.16, 0.32), 0.22, 0.35, Vector3(0.85, 0.85, 0.85),
			em_col, 0.82
		)
		_set_material_recursive(_model_holder, _world_tint_mat)


func _set_material_recursive(node: Node, mat: Material) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_inside_tree():
		return
	if node == _borealis_features:
		return
	if mat != null and (not is_instance_valid(mat) or not mat.get_rid().is_valid()):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override != mat:
			mi.material_override = mat
	for c in node.get_children():
		_set_material_recursive(c, mat)


func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.name = "HpBar"
	_hp_bar_root.position = Vector3(0.0, 5.4 if kind == OrcaKind.MUTANT_BOSS else (4.4 if kind == OrcaKind.MEGA_BOSS else 2.8), 0.0)
	add_child(_hp_bar_root)

	var bar_w := 4.6 if kind == OrcaKind.MUTANT_BOSS else (3.8 if kind == OrcaKind.MEGA_BOSS else 2.0)
	var bar_h := 0.44 if is_boss() else 0.24

	if _shared_hp_bg_mat == null or not is_instance_valid(_shared_hp_bg_mat):
		_shared_hp_bg_mat = StandardMaterial3D.new()
		_shared_hp_bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_hp_bg_mat.albedo_color = Color(0.08, 0.10, 0.16)
	if _shared_unit_box_mesh == null:
		_shared_unit_box_mesh = BoxMesh.new()
		_shared_unit_box_mesh.size = Vector3.ONE

	_hp_bar_bg = MeshInstance3D.new()
	_hp_bar_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_bg.mesh = _shared_unit_box_mesh
	_hp_bar_bg.material_override = _shared_hp_bg_mat
	_hp_bar_bg.scale = Vector3(bar_w, bar_h, 0.14)
	_hp_bar_root.add_child(_hp_bar_bg)

	_hp_bar_fill = MeshInstance3D.new()
	_hp_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_fill.mesh = _shared_unit_box_mesh
	_hp_fill_mat = StandardMaterial3D.new()
	_hp_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if kind == OrcaKind.MUTANT_BOSS:
		_hp_fill_mat.albedo_color = Color(0.28, 1.0, 0.52)
	elif kind == OrcaKind.MEGA_BOSS:
		_hp_fill_mat.albedo_color = Color(1.0, 0.22, 0.24)
	else:
		_hp_fill_mat.albedo_color = Color(1.0, 0.72, 0.12)
	_hp_bar_fill.material_override = _hp_fill_mat
	_hp_bar_fill.scale = Vector3(bar_w - 0.14, bar_h - 0.08, 0.18)
	_hp_bar_root.add_child(_hp_bar_fill)


func _physics_process(delta: float) -> void:
	if _is_cutscene_actor:
		_process_cutscene_borealis(delta)
		return

	if _dying:
		_death_t += delta
		_death_vel.y -= 32.0 * delta
		global_position += _death_vel * delta
		if _model_holder != null:
			_model_holder.rotation += _death_spin * delta
			var s := maxf(0.05, 1.0 - _death_t * 1.15)
			if _death_t < 0.12:
				var pop := 1.0 + sin((_death_t / 0.12) * PI) * 0.28
				s *= pop
			_model_holder.scale = Vector3(s, s, s)
		if _death_t >= 0.72 or global_position.y < -3.0:
			queue_free()
		return

	if not _alive or GameState.phase != GameState.Phase.PLAYING:
		return

	if _freeze_lock_timer > 0.0:
		_freeze_lock_timer = maxf(0.0, _freeze_lock_timer - delta)
		if _freeze_lock_timer <= 0.0 and _ice_block != null:
			_ice_block.visible = false
		elif _ice_block != null and _freeze_lock_timer < 0.8:
			_ice_block.position.x = sin(_freeze_lock_timer * 48.0) * 0.08

	if _emp_stun_timer > 0.0:
		_emp_stun_timer = maxf(0.0, _emp_stun_timer - delta)

	var is_locked := _freeze_lock_timer > 0.0
	var frozen := is_locked or GameState.is_cryo_active() or _emp_stun_timer > 0.0
	if frozen != _was_frozen:
		_was_frozen = frozen
		if _model_holder != null and _boss_state != BossState.TELEGRAPH_SLAM:
			_ensure_shared_mats()
			_set_material_recursive(_model_holder, _cryo_mat if frozen else _get_normal_mat())

	var time_mult := 1.0
	if is_locked:
		time_mult = 0.18 if is_boss() else 0.0
	elif frozen:
		time_mult = 0.22

	_age += delta * time_mult

	if kind == OrcaKind.MUTANT_BOSS:
		_process_mutant_boss(delta, time_mult)
		return

	if time_mult <= 0.001:
		if _hit_flash > 0.0 and _model_holder != null:
			_hit_flash = maxf(0.0, _hit_flash - delta * 4.5)
			var k := sin(_hit_flash * PI) * 0.28
			_model_holder.scale = Vector3(1.0 + k, 1.0 - k * 0.65, 1.0 + k)
			_model_holder.rotation.x = sin(_hit_flash * PI) * 0.22
		return

	var prev_x := global_position.x
	var prev_z := global_position.z

	if kind == OrcaKind.GOLDEN:
		global_position.x += _golden_dir * swim_speed * delta * time_mult
		global_position.z += sin(_age * 3.4) * 3.5 * delta * time_mult
		var bob := sin(_age * 6.0 + _zig_phase) * 0.38
		global_position.y = 0.28 + bob
		if _model_holder != null:
			_model_holder.rotation.y = (PI * 0.5) if _golden_dir > 0.0 else (-PI * 0.5)
			_model_holder.rotation.x = cos(_age * 6.0 + _zig_phase) * 0.22
			_model_holder.rotation.z = sin(_age * 8.0) * 0.18
		if absf(global_position.x) > 30.0:
			_alive = false
			remove_from_group("orcas")
			escaped.emit(self)
			queue_free()
		return

	var ram_mult := 1.0
	if world_id_ref == GameState.WorldId.ANTARCTIC and kind == OrcaKind.BULL and global_position.z > -22.0:
		ram_mult = 1.80
		if not _ram_boosted:
			_ram_boosted = true
			GameState.popup_requested.emit(global_position + Vector3(0.0, 2.4, 0.0), "ICE RAM!", Color(0.45, 0.92, 1.0), false)

	if world_id_ref == GameState.WorldId.NEON_ABYSS and not is_boss() and not frozen and global_position.z > -44.0 and global_position.z < -8.0:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_timer = randf_range(1.9, 3.0)
			var shift := (4.8 if randf() < 0.5 else -4.8)
			_base_x = clampf(_base_x + shift, -20.0, 20.0)
			global_position.x = clampf(global_position.x + shift, -21.0, 21.0)
			GameState.popup_requested.emit(global_position + Vector3(0.0, 2.0, 0.0), "BLINK!", Color(0.24, 0.98, 1.0), false)

	var target_z_step := swim_speed * ram_mult * delta * time_mult
	if _knockback_z > 0.0:
		global_position.z -= _knockback_z * delta
		_knockback_z = maxf(0.0, _knockback_z - delta * 24.0)
	else:
		global_position.z += target_z_step

	if _hunts_seals and global_position.z > -28.0:
		if not is_instance_valid(_target_seal) or not _target_seal.is_inside_tree():
			_seal_search_cd -= delta
			if _seal_search_cd <= 0.0:
				_seal_search_cd = 0.30
				var seals := get_tree().get_nodes_in_group("baby_seals")
				if not seals.is_empty():
					_target_seal = seals[randi() % seals.size()] as Node3D

	if is_instance_valid(_target_seal) and _target_seal.is_inside_tree():
		var to_seal_x := _target_seal.global_position.x - global_position.x
		global_position.x += clampf(to_seal_x, -1.0, 1.0) * 5.2 * delta * time_mult
		var sdx := global_position.x - _target_seal.global_position.x
		var sdz := global_position.z - _target_seal.global_position.z
		if sdx * sdx + sdz * sdz < 5.0625:
			if _target_seal.has_method("scare_seal"):
				_target_seal.scare_seal()
			_target_seal = null
			_hunts_seals = false
	else:
		var close_t := clampf((global_position.z + 50.0) / 47.0, 0.0, 1.0)
		var clamped_base := lerpf(_base_x, clampf(_base_x, -11.2, 11.2), close_t)
		var wave_x := sin(_age * _zig_freq + _zig_phase) * _zig_amp * (1.0 - close_t * 0.55)
		global_position.x = clampf(clamped_base + wave_x, -23.5, 23.5)

	var leap_y := 0.0
	var leap_pitch := 0.0
	if global_position.z > -10.5:
		var lt := clampf((global_position.z + 10.5) / 7.45, 0.0, 1.0)
		leap_y = sin(lt * PI) * (2.6 if not is_boss() else 1.8)
		leap_pitch = cos(lt * PI) * 0.52

	var bob := sin(_age * 4.6 + _zig_phase) * 0.25
	global_position.y = 0.05 + bob + leap_y

	if _model_holder != null:
		var dx := (global_position.x - prev_x) / maxf(delta, 0.001)
		var dz := (global_position.z - prev_z) / maxf(delta, 0.001)
		var tail_sway := sin(_age * 9.5 + _zig_phase) * 0.11
		_model_holder.rotation.y = lerpf(_model_holder.rotation.y, clampf(dx * 0.08, -0.55, 0.55), clampf(delta * 8.0, 0.0, 1.0)) + tail_sway
		_model_holder.rotation.x = cos(_age * 4.6 + _zig_phase) * 0.16 - leap_pitch
		_model_holder.rotation.z = clampf(-dx * 0.06, -0.35, 0.35) + sin(_age * 6.0 + _zig_phase) * 0.07

		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta * 4.5)
			var k := sin(_hit_flash * PI) * 0.30
			_model_holder.scale = Vector3(1.0 + k, 1.0 - k * 0.65, 1.0 + k)
			_model_holder.rotation.x += sin(_hit_flash * PI) * 0.24
		else:
			_model_holder.scale = Vector3.ONE
		if dz < -0.5:
			_model_holder.rotation.x -= 0.25

	if global_position.z >= -3.05:
		_alive = false
		remove_from_group("orcas")
		if is_boss():
			GameState.boss_hp_changed.emit(false, "", 0, 1)
		reached_ledge.emit(self, ledge_damage, global_position)
		queue_free()


func _process_mutant_boss(delta: float, time_mult: float) -> void:
	var prev_x := global_position.x
	_boss_state_timer += delta * time_mult
	var is_rage := _boss_phase >= 2
	var orbit_dur := 1.75 if is_rage else 2.45
	var telegraph_dur := 1.40 if is_rage else 1.80
	var charge_spd := 32.0 if is_rage else 26.0

	if _boss_warn_ring != null:
		_boss_warn_ring.visible = (_boss_state == BossState.TELEGRAPH_SLAM)
		if _boss_warn_ring.visible:
			var p := 1.0 + sin(_age * 22.0) * 0.18
			_boss_warn_ring.scale = Vector3(p, 0.5, p)
			_boss_warn_ring.rotation.y += delta * 4.5

	match _boss_state:
		BossState.APPROACH:
			global_position.z += 7.4 * delta * time_mult
			global_position.x = lerpf(global_position.x, sin(_age * 1.0) * 7.5, clampf(delta * 2.2, 0.0, 1.0))
			global_position.y = 0.2 + sin(_age * 3.8) * 0.32
			if global_position.z >= -22.5:
				_boss_state = BossState.ORBIT
				_boss_state_timer = 0.0

		BossState.ORBIT:
			var sway_freq := 1.45 if is_rage else 1.0
			global_position.z = lerpf(global_position.z, -22.5 + sin(_age * 1.3) * 2.8, clampf(delta * 3.0, 0.0, 1.0))
			global_position.x = lerpf(global_position.x, sin(_age * sway_freq) * 14.0, clampf(delta * 3.0, 0.0, 1.0))
			global_position.y = 0.25 + sin(_age * 4.5) * 0.35
			if _boss_state_timer >= orbit_dur:
				_boss_state_timer = 0.0
				_boss_attack_cycle += 1
				if is_rage and _boss_attack_cycle % 3 == 0:
					_summon_boss_escorts()
					_fire_glacial_shards()
				elif _boss_attack_cycle % 2 == 1:
					_fire_glacial_shards()
				else:
					_boss_state = BossState.TELEGRAPH_SLAM
					_boss_telegraph_hits = 0
					if _model_holder != null:
						_ensure_shared_mats()
						_set_material_recursive(_model_holder, _boss_telegraph_mat)
					AudioManager.play_sfx("event", -0.8, 0.72, 0.80)
					var req := 4 if is_rage else 3
					GameState.popup_requested.emit(
						global_position + Vector3(0.0, 4.4, 0.0),
						"ICE-BREAKER CHARGE! HIT %dx TO STAGGER!" % req,
						Color(1.0, 0.24, 0.24),
						true
					)

		BossState.TELEGRAPH_SLAM:
			global_position.y = 1.0 + sin(_age * 24.0) * 0.24
			global_position.x += sin(_age * 42.0) * 0.09
			if _boss_state_timer >= telegraph_dur:
				_boss_state = BossState.CHARGING_SLAM
				_boss_state_timer = 0.0

		BossState.CHARGING_SLAM:
			global_position.z += charge_spd * delta * time_mult
			global_position.y = 0.55 + sin(_age * 14.0) * 0.25
			if global_position.z >= -3.5:
				if _model_holder != null:
					_ensure_shared_mats()
					_set_material_recursive(_model_holder, _cryo_mat if _was_frozen else _get_normal_mat())
				boss_slam_impact.emit(ledge_damage + (10 if is_rage else 0), global_position)
				_boss_state = BossState.RETREAT
				_boss_state_timer = 0.0

		BossState.RETREAT:
			global_position.z -= 13.5 * delta * time_mult
			global_position.y = 0.2 + sin(_age * 4.0) * 0.28
			if global_position.z <= -22.5:
				_boss_state = BossState.ORBIT
				_boss_state_timer = 0.0

		BossState.STAGGERED:
			global_position.z = maxf(global_position.z - 2.4 * delta, -27.0)
			global_position.y = 0.1 + sin(_age * 16.0) * 0.18
			if _boss_state_timer >= 1.8:
				_boss_state = BossState.ORBIT
				_boss_state_timer = 0.0

	if _model_holder != null:
		var dx := (global_position.x - prev_x) / maxf(delta, 0.001)
		_model_holder.rotation.y = lerpf(_model_holder.rotation.y, clampf(dx * 0.06, -0.45, 0.45), clampf(delta * 6.0, 0.0, 1.0)) + sin(_age * 7.0) * 0.08
		if _boss_state == BossState.TELEGRAPH_SLAM:
			_model_holder.rotation.x = -0.45
		elif _boss_state == BossState.STAGGERED:
			_model_holder.rotation.z = sin(_age * 14.0) * 0.38
			_model_holder.rotation.x = 0.18
		else:
			_model_holder.rotation.x = cos(_age * 4.0) * 0.14
			_model_holder.rotation.z = clampf(-dx * 0.04, -0.28, 0.28)

		var base_rage_s := (1.07 + sin(_age * 8.0) * 0.03) if is_rage else 1.0
		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta * 4.5)
			var k := sin(_hit_flash * PI) * 0.24
			_model_holder.scale = Vector3(base_rage_s + k, base_rage_s - k * 0.60, base_rage_s + k)
			_model_holder.rotation.x += sin(_hit_flash * PI) * 0.16
		else:
			_model_holder.scale = Vector3(base_rage_s, base_rage_s, base_rage_s)


func _fire_glacial_shards() -> void:
	var is_rage := _boss_phase >= 2
	AudioManager.play_sfx("freeze", -0.8, 0.72, 0.85)
	var label := "SWEEPING SHARD VOLLEY!" if is_rage else "GLACIAL SHARD BARRAGE!"
	GameState.popup_requested.emit(global_position + Vector3(0.0, 4.0, 0.0), label, Color(0.28, 1.0, 0.72) if not is_rage else Color(1.0, 0.34, 0.78), true)
	var targets: Array[float] = [-10.5, -5.2, 0.0, 5.2, 10.5] if is_rage else [-8.2, 0.0, 8.2]
	var spd := 17.5 if is_rage else 15.0
	for tx: float in targets:
		var origin := global_position + Vector3(tx * 0.22, 1.2, 2.2)
		var target := Vector3(tx, 0.4, -2.5)
		boss_shard_fired.emit(origin, target, spd)


func _summon_boss_escorts() -> void:
	AudioManager.play_sfx("event", -1.2, 1.05, 1.18)
	GameState.popup_requested.emit(global_position + Vector3(0.0, 4.6, 0.0), "ESCORT POD SUMMONED!", Color(1.0, 0.42, 0.86), true)
	boss_summon_escorts.emit(global_position, 3)


func take_blast_damage(damage: int, is_chain: bool = false, blast_origin: Vector3 = Vector3.ZERO) -> bool:
	if not _alive or _dying:
		return false
	var final_dmg := damage
	if kind == OrcaKind.MUTANT_BOSS and _boss_state == BossState.STAGGERED:
		final_dmg += 1
	hp -= final_dmg
	_hit_flash = 1.0
	if is_boss():
		GameState.add_fever(7.5)
		GameState.add_ultimate_charge(5.5)

	if kind != OrcaKind.MUTANT_BOSS:
		_knockback_z = 4.2 if kind == OrcaKind.MEGA_BOSS else 8.8
	else:
		# Trigger Phase 2 Abyssal Rage at 50% HP!
		if _boss_phase == 1 and hp > 0 and hp <= int(ceil(float(max_hp) * 0.5)):
			_boss_phase = 2
			_ensure_shared_mats()
			set_borealis_visual_mode("rage")
			if _model_holder != null and _boss_state != BossState.TELEGRAPH_SLAM:
				_set_material_recursive(_model_holder, _cryo_mat if _was_frozen else _boss_rage_mat)
			if _hp_fill_mat != null:
				_hp_fill_mat.albedo_color = Color(1.0, 0.22, 0.64)
			boss_phase_changed.emit(2, global_position)

		if _boss_state == BossState.TELEGRAPH_SLAM:
			_boss_telegraph_hits += maxi(1, final_dmg)
			var req_hits := 4 if _boss_phase >= 2 else 3
			if _boss_telegraph_hits >= req_hits:
				_boss_state = BossState.STAGGERED
				_boss_state_timer = 0.0
				if _model_holder != null:
					_ensure_shared_mats()
					_set_material_recursive(_model_holder, _cryo_mat if _was_frozen else _get_normal_mat())
				AudioManager.play_sfx("combo", -1.2, 1.1, 1.2)
				var bonus := 500 if _boss_phase >= 2 else 350
				GameState.add_bonus_points(bonus, global_position + Vector3(0.0, 3.6, 0.0), "CHARGE STAGGERED! +%d" % bonus, Color(0.32, 1.0, 0.68))
				boss_staggered.emit(global_position)

	if _hp_bar_fill != null and max_hp > 1:
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		var full_w := 4.46 if kind == OrcaKind.MUTANT_BOSS else (3.66 if kind == OrcaKind.MEGA_BOSS else 1.86)
		_hp_bar_fill.scale.x = maxf(ratio * full_w, 0.02)

	if kind == OrcaKind.MEGA_BOSS:
		var st := GameState.get_current_story_stage()
		var m_name := str(st.get("boss_name", "MEGA-ORCA")) if not st.is_empty() else "MEGA-ORCA"
		GameState.boss_hp_changed.emit(hp > 0, m_name, maxi(hp, 0), max_hp)
	elif kind == OrcaKind.MUTANT_BOSS:
		var base_n := "BOREALIS" if GameState.selected_mode == GameState.GameMode.STORY else "MUTANT BOSS ORCA"
		var phase_tag := " [PHASE 2 RAGE]" if _boss_phase >= 2 else ""
		GameState.boss_hp_changed.emit(hp > 0, base_n + phase_tag, maxi(hp, 0), max_hp)

	if hp <= 0:
		_alive = false
		_dying = true
		_freeze_lock_timer = 0.0
		if _ice_block != null:
			_ice_block.visible = false
		if _boss_warn_ring != null:
			_boss_warn_ring.visible = false
		remove_from_group("orcas")
		if _hp_bar_root != null:
			_hp_bar_root.visible = false

		var away := global_position - blast_origin
		away.y = 0.0
		if away.length_squared() < 0.05:
			away = Vector3(randf_range(-1.0, 1.0), 0.0, -1.0)
		away = away.normalized()
		_death_vel = Vector3(away.x * randf_range(5.5, 10.5), randf_range(13.5, 19.5), away.z * randf_range(5.5, 10.5) - 3.5)
		_death_spin = Vector3(randf_range(-14.0, 14.0), randf_range(-12.0, 12.0), randf_range(-14.0, 14.0))

		var drop_crate := is_boss() or (kind == OrcaKind.BULL and randf() < 0.45)
		defeated.emit(self, score_value, global_position, is_chain, pearl_reward, drop_crate)
		return true
	else:
		var hit_txt := "STAGGER CRIT!" if (kind == OrcaKind.MUTANT_BOSS and _boss_state == BossState.STAGGERED) else "ARMOR CRACK!"
		GameState.popup_requested.emit(global_position + Vector3(0.0, 2.2, 0.0), hit_txt, Color(0.55, 0.92, 1.0), false)
		return false


func _process_cutscene_borealis(delta: float) -> void:
	_cutscene_t += delta
	_age += delta
	var target_pos := _cutscene_home_pos
	var pitch := 0.0
	var yaw := sin(_age * 0.8) * 0.14
	var roll := sin(_age * 1.4) * 0.06
	var sc := 1.0

	match _cutscene_action:
		"surface":
			var rise := clampf(_cutscene_t / 1.4, 0.0, 1.0)
			var inv_r := 1.0 - rise
			var ease_rise := 1.0 - inv_r * inv_r * inv_r
			target_pos.y = lerpf(-3.8, 0.65, ease_rise) + sin(_age * 2.8) * 0.25
			pitch = lerpf(-0.42, 0.05, ease_rise)
		"roar":
			target_pos.y = 1.45 + sin(_age * 16.0) * 0.16
			pitch = -0.34 + sin(_age * 12.0) * 0.08
			roll = sin(_age * 22.0) * 0.09
			sc = 1.06 + sin(_age * 10.0) * 0.03
		"freed_bow":
			target_pos.y = 0.75 + sin(_age * 2.2) * 0.18
			pitch = 0.28 + sin(_age * 1.8) * 0.08
			yaw = sin(_age * 0.6) * 0.08
		"dive":
			var d := clampf(_cutscene_t / 1.8, 0.0, 1.0)
			target_pos.y = lerpf(0.65, -4.6, d * d)
			target_pos.z -= d * 5.0
			pitch = lerpf(0.10, 0.58, d)
		_:
			target_pos.y = 0.45 + sin(_age * 2.5) * 0.24

	global_position = global_position.lerp(target_pos, clampf(delta * 4.2, 0.0, 1.0))
	if _model_holder != null:
		_model_holder.rotation.x = lerpf(_model_holder.rotation.x, pitch, clampf(delta * 4.5, 0.0, 1.0))
		_model_holder.rotation.y = lerpf(_model_holder.rotation.y, yaw, clampf(delta * 4.5, 0.0, 1.0))
		_model_holder.rotation.z = lerpf(_model_holder.rotation.z, roll, clampf(delta * 4.5, 0.0, 1.0))
		_model_holder.scale = _model_holder.scale.lerp(Vector3(sc, sc, sc), clampf(delta * 6.0, 0.0, 1.0))
