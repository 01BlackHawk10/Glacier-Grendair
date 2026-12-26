extends Node3D

const GRENADE_SCENE: PackedScene = preload("res://scenes/fish_grenade.tscn")
const ORCA_SCENE: PackedScene = preload("res://scenes/orca_enemy.tscn")
const MINE_SCENE: PackedScene = preload("res://scenes/ice_mine.tscn")
const CRATE_SCENE: PackedScene = preload("res://scenes/powerup_crate.tscn")
const BABY_SEAL_SCENE: PackedScene = preload("res://scenes/baby_seal.tscn")
const BOSS_SHARD_SCENE: PackedScene = preload("res://scenes/boss_shard.tscn")
const WORLD_FEATURE_SCENE: PackedScene = preload("res://scenes/world_feature.tscn")
const STORY_COMPANION_SCENE: PackedScene = preload("res://scenes/story_companion.tscn")
const EXPLOSION_SCRIPT: GDScript = preload("res://scripts/explosion_vfx.gd")
const ORCA_SCRIPT: GDScript = preload("res://scripts/orca_enemy.gd")
const WORLD_FEATURE_SCRIPT: GDScript = preload("res://scripts/world_feature.gd")
const STORY_COMPANION_SCRIPT: GDScript = preload("res://scripts/story_companion.gd")

const MAX_ACTIVE_EXPLOSIONS := 3
const AMBIENT_MOTE_COUNT := 10
const ARC_DOT_COUNT := 8

@export var aim_min_z: float = -56.0
@export var aim_max_z: float = -3.8
@export var aim_limit_x: float = 24.0

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var ocean_mesh: MeshInstance3D = $ArcticOcean
@onready var ice_ledge: Node3D = $IceLedge
@onready var camera: Camera3D = $GameCamera
@onready var penguin: Node3D = $PenguinPlayer
@onready var entities_root: Node3D = $DynamicEntities
@onready var vfx_root: Node3D = $VfxRoot
@onready var arc_preview_root: Node3D = $ArcPreview
@onready var reticle_ring: MeshInstance3D = $TargetReticle
@onready var hud: CanvasLayer = $HUD

var _aim_world_pos: Vector3 = Vector3(0.0, 0.2, -22.0)
var _arc_mm_inst: MultiMeshInstance3D
var _arc_dot_scales: PackedFloat32Array = PackedFloat32Array()
var _arc_dot_mat: StandardMaterial3D
var _reticle_mat: StandardMaterial3D
var _active_touch_id: int = -1
var _is_holding_aim: bool = false
var _aim_from_mouse: bool = false
var _aim_from_touch: bool = false
var _aim_from_key: bool = false
var _aim_hold_time: float = 0.0
var _last_reticle_mode: int = -1
var _last_arc_aim: Vector3 = Vector3(999.0, 999.0, 999.0)
var _last_arc_px: float = 999.0
var _last_arc_holding: bool = false

# Juicy camera shake, roll kick, FOV punch, micro-zoom punch & hit-stop
var _shake_trauma: float = 0.0
var _shake_time: float = 0.0
var _fov_kick: float = 0.0
var _zoom_punch: float = 0.0
var _base_cam_pos: Vector3 = Vector3(0.0, 11.4, 13.6)
var _base_fov: float = 60.0
var _hitstop_end_usec: int = 0
var _hitstop_active: bool = false

# In-game Cutscene Director
var _cutscene_active: bool = false
var _cutscene_beats: Array[Dictionary] = []
var _cutscene_idx: int = 0
var _cutscene_cam_pos: Vector3 = Vector3(0.0, 11.4, 13.6)
var _cutscene_cam_look: Vector3 = Vector3(0.0, 1.0, -22.0)
var _cutscene_fov: float = 54.0
var _cutscene_auto_timer: float = 0.0
var _cutscene_on_finish: Callable
var _boss_intro_shown_this_wave: bool = false

# Wave / Blitz / Endless / Daily / Story spawner
var _wave_spawn_queue: Array[int] = []
var _spawn_timer: float = 0.0
var _spawn_interval: float = 1.6
var _mine_spawn_timer: float = 4.5
var _crate_spawn_timer: float = 8.5
var _event_timer: float = 14.0
var _wave_transition_timer: float = 0.0
var _active_orcas: int = 0
var _wave_total_orcas: int = 0
var _reticle_pulse: float = 0.0
var _last_event_idx: int = -1
var _safe_seals: int = 0
var _total_seals: int = 0
var _story_chapter_waves_total: int = 2
var _story_outro_playing: bool = false
var _story_active_lighting: String = "default"
var _story_boss_phase2_triggered: bool = false
var _story_objective_override: String = ""
var _story_mid_cutscene_wave: int = 0

# Physical Story Mode 3D characters & live banter cooldowns
var _story_barnaby: Node3D = null
var _story_pippin: Node3D = null
var _story_borealis_actor: Node3D = null
var _banter_combo_cd: float = 0.0
var _banter_low_hp_cd: float = 0.0

# Single-draw-call MultiMesh ambient particles
var _ambient_mm_inst: MultiMeshInstance3D
var _ambient_mat: StandardMaterial3D
var _mote_pos: PackedVector3Array = PackedVector3Array()
var _mote_speed: PackedFloat32Array = PackedFloat32Array()
var _mote_phase: PackedFloat32Array = PackedFloat32Array()
var _mote_drift: PackedFloat32Array = PackedFloat32Array()
var _mote_scale: PackedFloat32Array = PackedFloat32Array()
var _mote_rot: PackedFloat32Array = PackedFloat32Array()
var _mote_accum: float = 0.0
var _icebergs: Array[Node3D] = []


func _ready() -> void:
	for berg_name: String in ["IcebergLeftNear", "IcebergRightNear", "IcebergFarLeft", "IcebergFarCenter", "IcebergFarRight"]:
		var b: Node3D = get_node_or_null(berg_name)
		if b != null:
			_icebergs.append(b)

	TexCache.enhance_model_with_texture(ice_ledge, TexCache.TEX_ICE_SNOW, Vector3(0.28, 0.28, 0.28))
	for b in _icebergs:
		TexCache.enhance_model_with_texture(b, TexCache.TEX_ICE_SNOW, Vector3(0.22, 0.22, 0.22))
		if b.name.begins_with("IcebergFar"):
			TexCache.disable_shadows_recursive(b)

	_build_arc_preview()
	_setup_reticle()
	_build_ambient_particles()

	if penguin != null and penguin.has_signal("grenade_thrown"):
		penguin.grenade_thrown.connect(_on_grenade_thrown)
	GameState.skin_changed.connect(func(_sid: String) -> void: _last_reticle_mode = -1)

	GameState.game_started.connect(_on_game_started)
	GameState.game_over_triggered.connect(_on_game_over)
	GameState.returned_to_title.connect(_on_returned_to_title)
	GameState.screen_shake_requested.connect(_on_shake_requested)
	GameState.hitstop_requested.connect(_on_hitstop_requested)
	GameState.world_changed.connect(_on_world_changed)
	GameState.ultimate_triggered.connect(_on_ultimate_triggered)
	GameState.reload_completed.connect(_on_reload_completed)

	if hud != null:
		hud.set_strafe_callback(_on_touch_strafe)
		if hud.has_method("set_cutscene_callbacks"):
			hud.set_cutscene_callbacks(_advance_cutscene, _skip_cutscene)

	arc_preview_root.visible = false
	reticle_ring.visible = false
	if sun_light != null:
		sun_light.shadow_enabled = false
	if OS.has_feature("web"):
		get_viewport().scaling_3d_scale = 0.78
	_apply_world_theme(int(GameState.selected_world))


func _exit_tree() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	TexCache.clear_cache()
	EXPLOSION_SCRIPT.clear_shared()
	ORCA_SCRIPT.clear_shared()


func _build_arc_preview() -> void:
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.22
	dot_mesh.height = 0.44
	dot_mesh.radial_segments = 6
	dot_mesh.rings = 4

	_arc_dot_mat = StandardMaterial3D.new()
	_arc_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arc_dot_mat.disable_fog = true
	_arc_dot_mat.albedo_color = Color(1.0, 0.92, 0.14)
	dot_mesh.material = _arc_dot_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot_mesh
	mm.instance_count = ARC_DOT_COUNT

	_arc_mm_inst = MultiMeshInstance3D.new()
	_arc_mm_inst.name = "ArcPreviewMM"
	_arc_mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc_mm_inst.multimesh = mm
	_arc_mm_inst.material_override = _arc_dot_mat
	arc_preview_root.add_child(_arc_mm_inst)

	_arc_dot_scales.resize(ARC_DOT_COUNT)
	for i in range(ARC_DOT_COUNT):
		var t := float(i) / float(ARC_DOT_COUNT - 1)
		_arc_dot_scales[i] = lerpf(0.72, 1.30, sin(t * PI))
		mm.set_instance_transform(i, Transform3D.IDENTITY)


func _setup_reticle() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 1.38
	torus.outer_radius = 1.72
	torus.rings = 20
	torus.ring_segments = 6
	_reticle_mat = StandardMaterial3D.new()
	_reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticle_mat.disable_fog = true
	_reticle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_reticle_mat.albedo_color = Color(1.0, 0.34, 0.08, 0.95)
	torus.material = _reticle_mat
	reticle_ring.mesh = torus
	reticle_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_ambient_particles() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.24, 0.24)
	_ambient_mat = StandardMaterial3D.new()
	_ambient_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ambient_mat.disable_fog = true
	_ambient_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ambient_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.72)
	box.material = _ambient_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = AMBIENT_MOTE_COUNT

	_ambient_mm_inst = MultiMeshInstance3D.new()
	_ambient_mm_inst.name = "AmbientParticles"
	_ambient_mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ambient_mm_inst.multimesh = mm
	_ambient_mm_inst.material_override = _ambient_mat
	add_child(_ambient_mm_inst)

	_mote_pos.resize(AMBIENT_MOTE_COUNT)
	_mote_speed.resize(AMBIENT_MOTE_COUNT)
	_mote_phase.resize(AMBIENT_MOTE_COUNT)
	_mote_drift.resize(AMBIENT_MOTE_COUNT)
	_mote_scale.resize(AMBIENT_MOTE_COUNT)
	_mote_rot.resize(AMBIENT_MOTE_COUNT)

	for i in range(AMBIENT_MOTE_COUNT):
		_mote_pos[i] = Vector3(randf_range(-34.0, 34.0), randf_range(0.8, 17.0), randf_range(-58.0, 6.0))
		_mote_speed[i] = randf_range(1.4, 3.6)
		_mote_phase[i] = randf() * TAU
		_mote_drift[i] = randf_range(0.6, 1.8)
		_mote_scale[i] = randf_range(0.65, 1.45)
		_mote_rot[i] = randf() * TAU


func _on_world_changed(world_id: int) -> void:
	_apply_world_theme(world_id)


func _set_mesh_override_recursive(node: Node, mat: Material) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_inside_tree():
		return
	if mat != null and (not is_instance_valid(mat) or not mat.get_rid().is_valid()):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override != mat:
			mi.material_override = mat
	for c in node.get_children():
		_set_mesh_override_recursive(c, mat)


func _set_sky_colors(sky_mat: ProceduralSkyMaterial, top: Color, horizon: Color, g_bottom: Color, g_horizon: Color) -> void:
	if sky_mat == null or not is_instance_valid(sky_mat) or not sky_mat.get_rid().is_valid():
		return
	if not sky_mat.sky_top_color.is_equal_approx(top):
		sky_mat.sky_top_color = top
	if not sky_mat.sky_horizon_color.is_equal_approx(horizon):
		sky_mat.sky_horizon_color = horizon
	if not sky_mat.ground_bottom_color.is_equal_approx(g_bottom):
		sky_mat.ground_bottom_color = g_bottom
	if not sky_mat.ground_horizon_color.is_equal_approx(g_horizon):
		sky_mat.ground_horizon_color = g_horizon


func _apply_world_theme(world_id: int) -> void:
	if world_env == null or world_env.environment == null:
		return
	var env := world_env.environment
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	var ocean_mat: ShaderMaterial = null
	if ocean_mesh != null and ocean_mesh.mesh != null and ocean_mesh.mesh.get_surface_count() > 0:
		var om: Variant = ocean_mesh.mesh.surface_get_material(0)
		if om is ShaderMaterial and is_instance_valid(om) and (om as ShaderMaterial).shader != null:
			ocean_mat = om as ShaderMaterial

	match world_id:
		GameState.WorldId.ANTARCTIC:
			_set_sky_colors(
				sky_mat,
				Color(0.10, 0.42, 0.82),
				Color(0.56, 0.82, 0.96),
				Color(0.03, 0.16, 0.34),
				Color(0.45, 0.74, 0.92)
			)
			env.ambient_light_color = Color(0.38, 0.62, 0.88)
			env.ambient_light_energy = 0.24
			env.fog_light_color = Color(0.54, 0.80, 0.96)
			env.fog_density = 0.0028
			sun_light.light_color = Color(1.0, 0.96, 0.88)
			sun_light.light_energy = 0.78
			if ocean_mat != null:
				ocean_mat.set_shader_parameter("shallow_color", Color(0.04, 0.44, 0.68))
				ocean_mat.set_shader_parameter("deep_color", Color(0.01, 0.14, 0.34))
				ocean_mat.set_shader_parameter("foam_color", Color(0.84, 0.96, 1.0))
				ocean_mat.set_shader_parameter("emission_color", Color(0.0, 0.0, 0.0))
				ocean_mat.set_shader_parameter("emission_strength", 0.0)
			_set_mesh_override_recursive(ice_ledge, null)
			for b in _icebergs:
				_set_mesh_override_recursive(b, null)
			if _ambient_mat != null:
				_ambient_mat.albedo_color = Color(0.95, 0.99, 1.0, 0.72)

		GameState.WorldId.VOLCANIC:
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.18, 0.05, 0.06)
				sky_mat.sky_horizon_color = Color(0.76, 0.28, 0.10)
				sky_mat.ground_bottom_color = Color(0.14, 0.04, 0.02)
				sky_mat.ground_horizon_color = Color(0.62, 0.22, 0.08)
			env.ambient_light_color = Color(0.76, 0.32, 0.16)
			env.ambient_light_energy = 0.32
			env.fog_light_color = Color(0.66, 0.24, 0.10)
			env.fog_density = 0.0042
			sun_light.light_color = Color(1.0, 0.72, 0.44)
			sun_light.light_energy = 0.92
			if ocean_mat != null:
				ocean_mat.set_shader_parameter("shallow_color", Color(0.42, 0.10, 0.04))
				ocean_mat.set_shader_parameter("deep_color", Color(0.14, 0.03, 0.03))
				ocean_mat.set_shader_parameter("foam_color", Color(1.0, 0.56, 0.12))
				ocean_mat.set_shader_parameter("emission_color", Color(1.0, 0.32, 0.04))
				ocean_mat.set_shader_parameter("emission_strength", 0.85)

			var basalt_ledge := TexCache.get_textured_material(
				"world_volcanic_ledge", TexCache.TEX_VOLCANIC_ROCK,
				Color(0.32, 0.26, 0.26), 0.82, 0.0, Vector3(0.28, 0.28, 0.28),
				Color(0.95, 0.26, 0.04), 0.18
			)
			_set_mesh_override_recursive(ice_ledge, basalt_ledge)

			var spire_mat := TexCache.get_textured_material(
				"world_volcanic_spire", TexCache.TEX_VOLCANIC_ROCK,
				Color(0.26, 0.20, 0.20), 0.78, 0.0, Vector3(0.20, 0.20, 0.20),
				Color(1.0, 0.30, 0.04), 0.30
			)
			for b in _icebergs:
				_set_mesh_override_recursive(b, spire_mat)
			if _ambient_mat != null:
				_ambient_mat.albedo_color = Color(1.0, 0.58, 0.14, 0.92)

		GameState.WorldId.NEON_ABYSS:
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.02, 0.02, 0.10)
				sky_mat.sky_horizon_color = Color(0.10, 0.08, 0.28)
				sky_mat.ground_bottom_color = Color(0.01, 0.02, 0.08)
				sky_mat.ground_horizon_color = Color(0.08, 0.16, 0.34)
			env.ambient_light_color = Color(0.24, 0.42, 0.84)
			env.ambient_light_energy = 0.34
			env.fog_light_color = Color(0.08, 0.10, 0.28)
			env.fog_density = 0.0045
			sun_light.light_color = Color(0.68, 0.84, 1.0)
			sun_light.light_energy = 0.65
			if ocean_mat != null:
				ocean_mat.set_shader_parameter("shallow_color", Color(0.03, 0.12, 0.28))
				ocean_mat.set_shader_parameter("deep_color", Color(0.01, 0.03, 0.12))
				ocean_mat.set_shader_parameter("foam_color", Color(0.18, 0.96, 1.0))
				ocean_mat.set_shader_parameter("emission_color", Color(0.14, 0.88, 1.0))
				ocean_mat.set_shader_parameter("emission_strength", 0.78)

			var neon_ledge := TexCache.get_textured_material(
				"world_neon_ledge", TexCache.TEX_NEON_CIRCUIT,
				Color(0.28, 0.38, 0.62), 0.32, 0.35, Vector3(0.32, 0.32, 0.32),
				Color(0.12, 0.82, 1.0), 0.32
			)
			_set_mesh_override_recursive(ice_ledge, neon_ledge)

			var neon_cyan := TexCache.get_textured_material(
				"world_neon_spire_cyan", TexCache.TEX_NEON_CIRCUIT,
				Color(0.16, 0.36, 0.56), 0.25, 0.3, Vector3(0.24, 0.24, 0.24),
				Color(0.12, 0.96, 1.0), 0.56
			)
			var neon_mag := TexCache.get_textured_material(
				"world_neon_spire_mag", TexCache.TEX_NEON_CIRCUIT,
				Color(0.32, 0.18, 0.48), 0.25, 0.3, Vector3(0.24, 0.24, 0.24),
				Color(1.0, 0.16, 0.82), 0.56
			)
			for idx in range(_icebergs.size()):
				_set_mesh_override_recursive(_icebergs[idx], neon_mag if (idx % 2 == 1) else neon_cyan)
			if _ambient_mat != null:
				_ambient_mat.albedo_color = Color(0.26, 0.96, 1.0, 0.88)


func _apply_cutscene_lighting(mood: String) -> void:
	if mood == "default":
		_apply_world_theme(int(GameState.selected_world))
		return
	if world_env == null or world_env.environment == null:
		return
	var env := world_env.environment
	var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial if env.sky != null else null
	match mood:
		"warm_morning":
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.16, 0.48, 0.86)
				sky_mat.sky_horizon_color = Color(0.95, 0.78, 0.58)
			sun_light.light_color = Color(1.0, 0.92, 0.74)
			sun_light.light_energy = 0.90
		"stormy":
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.06, 0.12, 0.24)
				sky_mat.sky_horizon_color = Color(0.22, 0.32, 0.48)
			env.fog_light_color = Color(0.18, 0.28, 0.44)
			sun_light.light_color = Color(0.68, 0.78, 0.96)
			sun_light.light_energy = 0.58
		"boss_crimson":
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.12, 0.02, 0.12)
				sky_mat.sky_horizon_color = Color(0.45, 0.10, 0.26)
			sun_light.light_color = Color(1.0, 0.45, 0.55)
			sun_light.light_energy = 0.82
		"dawn":
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.14, 0.22, 0.52)
				sky_mat.sky_horizon_color = Color(1.0, 0.58, 0.28)
			env.fog_light_color = Color(0.92, 0.60, 0.38)
			sun_light.light_color = Color(1.0, 0.78, 0.48)
			sun_light.light_energy = 0.88
		"pre_dawn":
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.06, 0.05, 0.22)
				sky_mat.sky_horizon_color = Color(0.46, 0.26, 0.58)
			env.fog_light_color = Color(0.28, 0.18, 0.44)
			sun_light.light_color = Color(0.92, 0.72, 1.0)
			sun_light.light_energy = 0.76
		"radiant_dawn":
			if sky_mat != null:
				sky_mat.sky_top_color = Color(0.18, 0.52, 0.92)
				sky_mat.sky_horizon_color = Color(1.0, 0.84, 0.46)
			env.fog_light_color = Color(0.98, 0.86, 0.62)
			sun_light.light_color = Color(1.0, 0.94, 0.72)
			sun_light.light_energy = 1.05


# ------------------------------------------------------------------
# In-Game Cutscene Director
# ------------------------------------------------------------------
func start_cutscene(beats: Array[Dictionary], on_finish: Callable) -> void:
	if beats.is_empty():
		if on_finish.is_valid():
			on_finish.call()
		return
	_cutscene_active = true
	_cutscene_beats = beats
	_cutscene_idx = 0
	_cutscene_on_finish = on_finish
	_active_touch_id = -1
	GameState.phase = GameState.Phase.CUTSCENE
	arc_preview_root.visible = false
	reticle_ring.visible = false
	AudioManager.set_cutscene_music(true)
	_show_cutscene_beat(0)


func _show_cutscene_beat(idx: int) -> void:
	if idx >= _cutscene_beats.size():
		_finish_cutscene()
		return
	_cutscene_idx = idx
	var beat: Dictionary = _cutscene_beats[idx]
	_cutscene_cam_pos = beat.get("cam_pos", _base_cam_pos) as Vector3
	_cutscene_cam_look = beat.get("cam_look", Vector3(0.0, 1.0, -16.0)) as Vector3
	_cutscene_fov = float(beat.get("fov", 50.0))
	_cutscene_auto_timer = float(beat.get("auto_advance", 0.0))
	var lighting := str(beat.get("lighting", "default"))
	_apply_cutscene_lighting(lighting)

	# Animate physical 3D companions on the ledge during cutscenes
	var anims: Variant = beat.get("actor_anims", {})
	if anims is Dictionary:
		var anim_dict := anims as Dictionary
		if is_instance_valid(_story_barnaby) and anim_dict.has("barnaby"):
			_story_barnaby.set_anim(str(anim_dict["barnaby"]), 3.5)
		if is_instance_valid(_story_pippin) and anim_dict.has("pippin"):
			_story_pippin.set_anim(str(anim_dict["pippin"]), 3.5)

	# Physically surface / animate Borealis in the water during key Story Mode cutscenes
	var borealis_action := str(beat.get("borealis_action", ""))
	if not borealis_action.is_empty():
		var b_pos: Vector3 = beat.get("borealis_pos", Vector3(0.0, 0.2, -21.0)) as Vector3
		var b_mode := str(beat.get("borealis_mode", "corrupted"))
		_ensure_cutscene_borealis(b_pos, b_mode)
		if is_instance_valid(_story_borealis_actor):
			_story_borealis_actor.set_cutscene_borealis_action(borealis_action, b_pos, b_mode)
			if borealis_action == "surface" or borealis_action == "roar":
				AudioManager.play_sfx("splash", -2.0, 0.72, 0.85)
				_spawn_explosion_vfx(b_pos + Vector3(0.0, 0.5, 0.0), 5.4, false, b_mode == "freed", false)

	if hud != null and hud.has_method("show_cutscene_beat"):
		hud.show_cutscene_beat(
			str(beat.get("speaker", "NARRATOR")),
			str(beat.get("mood", "")),
			beat.get("color", Color(0.45, 0.92, 1.0)) as Color,
			str(beat.get("text", "")),
			idx + 1,
			_cutscene_beats.size(),
			str(beat.get("speaker_id", "narrator"))
		)


func _ensure_cutscene_borealis(pos: Vector3, visual_mode: String) -> void:
	if is_instance_valid(_story_borealis_actor) and _story_borealis_actor.is_inside_tree():
		return
	var b_actor: Node3D = ORCA_SCENE.instantiate()
	entities_root.add_child(b_actor)
	b_actor.configure_cutscene_borealis(pos, visual_mode)
	_story_borealis_actor = b_actor


func _clear_cutscene_borealis() -> void:
	if is_instance_valid(_story_borealis_actor):
		_story_borealis_actor.queue_free()
	_story_borealis_actor = null


func _advance_cutscene() -> void:
	if not _cutscene_active:
		return
	AudioManager.play_sfx("click", -4.0, 1.02, 1.08)
	_show_cutscene_beat(_cutscene_idx + 1)


func _skip_cutscene() -> void:
	if not _cutscene_active:
		return
	AudioManager.play_sfx("click", -3.0, 0.94, 1.02)
	_finish_cutscene()


func _finish_cutscene() -> void:
	_cutscene_active = false
	_cutscene_beats.clear()
	_cutscene_auto_timer = 0.0
	_clear_cutscene_borealis()
	AudioManager.set_cutscene_music(false)
	_apply_world_theme(int(GameState.selected_world))
	if GameState.selected_mode == GameState.GameMode.STORY and _story_active_lighting != "default":
		_apply_cutscene_lighting(_story_active_lighting)
	if _cutscene_on_finish.is_valid():
		var cb := _cutscene_on_finish
		_cutscene_on_finish = Callable()
		cb.call()
	if hud != null and hud.has_method("hide_cutscene"):
		hud.hide_cutscene()


func _on_touch_strafe(dir: float) -> void:
	if penguin != null:
		penguin.touch_strafe_dir = dir


func _on_game_started() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	_hitstop_active = false
	_cutscene_active = false
	_story_outro_playing = false
	_story_boss_phase2_triggered = false
	_story_objective_override = ""
	_story_mid_cutscene_wave = 0
	_story_active_lighting = "default"
	_boss_intro_shown_this_wave = false
	_banter_combo_cd = 0.0
	_banter_low_hp_cd = 0.0
	_last_arc_aim = Vector3(999.0, 999.0, 999.0)
	_last_arc_px = 999.0
	_clear_dynamic_entities()
	if penguin != null:
		penguin.position = Vector3(0.0, 2.6, 0.2)
		penguin.touch_strafe_dir = 0.0
	_aim_world_pos = Vector3(0.0, 0.2, -22.0)
	_active_touch_id = -1
	_cancel_aim_hold()
	_wave_transition_timer = 0.0
	_mine_spawn_timer = 3.2
	_crate_spawn_timer = 9.0
	_event_timer = 13.0

	_apply_world_theme(int(GameState.selected_world))
	_spawn_world_features()

	if GameState.selected_mode == GameState.GameMode.STORY:
		var ch_data := StoryData.get_chapter(GameState.story_chapter)
		var stages_arr: Array = ch_data.get("stages", [])
		_story_chapter_waves_total = maxi(1, stages_arr.size() if not stages_arr.is_empty() else int(ch_data.get("waves", 2)))
		_story_active_lighting = str(ch_data.get("gameplay_lighting", "default"))
		_spawn_story_companions(ch_data)
		_spawn_wave_seals(int(ch_data.get("seals", 3)))
		var intro_raw: Array = ch_data.get("intro_beats", [])
		var intro_beats: Array[Dictionary] = []
		for b_item: Variant in intro_raw:
			if b_item is Dictionary:
				intro_beats.append(b_item as Dictionary)
		start_cutscene(intro_beats, func() -> void:
			GameState.phase = GameState.Phase.PLAYING
			arc_preview_root.visible = true
			reticle_ring.visible = true
			_start_wave(1)
		)
	else:
		arc_preview_root.visible = true
		reticle_ring.visible = true
		if GameState.selected_mode == GameState.GameMode.BLITZ:
			_start_blitz()
		else:
			_start_wave(1)


func _on_game_over() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	_hitstop_active = false
	_cutscene_active = false
	_clear_cutscene_borealis()
	_active_touch_id = -1
	_cancel_aim_hold()
	arc_preview_root.visible = false
	reticle_ring.visible = false
	if not GameState.story_victory:
		AudioManager.play_sfx("mega_boom", -1.0, 0.72, 0.84)


func _on_returned_to_title() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	_hitstop_active = false
	_cutscene_active = false
	_cutscene_beats.clear()
	_cutscene_auto_timer = 0.0
	_cutscene_on_finish = Callable()
	_story_outro_playing = false
	_story_boss_phase2_triggered = false
	_story_objective_override = ""
	_story_mid_cutscene_wave = 0
	_story_active_lighting = "default"
	_boss_intro_shown_this_wave = false
	_wave_transition_timer = 0.0
	_active_touch_id = -1
	_cancel_aim_hold()
	_zoom_punch = 0.0
	_fov_kick = 0.0
	_clear_cutscene_borealis()
	_clear_dynamic_entities()
	arc_preview_root.visible = false
	reticle_ring.visible = false
	_apply_world_theme(int(GameState.selected_world))


func _clear_dynamic_entities() -> void:
	for c in entities_root.get_children():
		c.queue_free()
	for c in vfx_root.get_children():
		c.queue_free()
	_story_barnaby = null
	_story_pippin = null
	_story_borealis_actor = null
	_active_orcas = 0
	_safe_seals = 0
	_total_seals = 0
	_wave_spawn_queue.clear()


func _spawn_story_companions(ch_data: Dictionary) -> void:
	var comps: Array = ch_data.get("companions", [])
	for cid_var: Variant in comps:
		var cid := str(cid_var)
		if cid == "barnaby":
			var b: Node3D = STORY_COMPANION_SCENE.instantiate()
			entities_root.add_child(b)
			b.configure(STORY_COMPANION_SCRIPT.CompanionRole.BARNABY, Vector3(-10.2, 2.6, 0.35))
			b.crate_toss_started.connect(_on_companion_crate_toss_started)
			b.crate_toss_landed.connect(_on_companion_crate_toss_landed)
			_story_barnaby = b
		elif cid == "pippin":
			var p: Node3D = STORY_COMPANION_SCENE.instantiate()
			entities_root.add_child(p)
			p.configure(STORY_COMPANION_SCRIPT.CompanionRole.PIPPIN, Vector3(10.2, 2.6, 0.35))
			p.crate_toss_started.connect(_on_companion_crate_toss_started)
			p.crate_toss_landed.connect(_on_companion_crate_toss_landed)
			_story_pippin = p


func _on_companion_crate_toss_started(thrower_id: String, powerup_type: int, _target_pos: Vector3) -> void:
	AudioManager.play_sfx("throw", -4.5, 1.05, 1.18)
	if thrower_id == "barnaby":
		if powerup_type == GameState.PowerUpType.ICE_REPAIR:
			GameState.emit_story_banter("barnaby", "Tossing an Ice Repair crate into the bay, Pip—blast it to patch the ledge!", 2, "barnaby_crate")
		else:
			GameState.emit_story_banter("barnaby", "Fresh supply crate coming your way, Pip! Put it to good use!", 1, "barnaby_crate")
	else:
		if powerup_type == GameState.PowerUpType.FREEZE_GRENADE:
			GameState.emit_story_banter("pippin", "Dropping Freeze Grenades out front! Chill 'em and shatter 'em!", 2, "pippin_crate")
		else:
			GameState.emit_story_banter("pippin", "Multi-Throw crate splashed in! Rain sardines on that pod, Pip!", 1, "pippin_crate")


func _on_companion_crate_toss_landed(thrower_id: String, powerup_type: int, target_pos: Vector3) -> void:
	if GameState.phase != GameState.Phase.PLAYING:
		return
	AudioManager.play_sfx("splash", -5.0, 1.0, 1.15)
	_spawn_specific_powerup_crate(powerup_type, target_pos)
	var label := "BARNABY'S SUPPLY!" if thrower_id == "barnaby" else "PIPPIN'S DROP!"
	if powerup_type == GameState.PowerUpType.ICE_REPAIR:
		label = "BARNABY'S ICE REPAIR!"
	elif powerup_type == GameState.PowerUpType.FREEZE_GRENADE:
		label = "PIPPIN'S FREEZE CRATE!"
	var col := Color(0.32, 1.0, 0.62) if thrower_id == "barnaby" else Color(0.34, 0.96, 1.0)
	GameState.popup_requested.emit(target_pos + Vector3(0.0, 2.5, 0.0), label, col, true)


func _companions_cheer() -> void:
	if is_instance_valid(_story_barnaby):
		_story_barnaby.play_cheer()
	if is_instance_valid(_story_pippin):
		_story_pippin.play_cheer()


func _companions_brace() -> void:
	if is_instance_valid(_story_barnaby):
		_story_barnaby.play_brace()
	if is_instance_valid(_story_pippin):
		_story_pippin.play_brace()


func _pick_active_companion_id(prefer: String = "pippin") -> String:
	if prefer == "barnaby" and is_instance_valid(_story_barnaby):
		return "barnaby"
	if prefer == "pippin" and is_instance_valid(_story_pippin):
		return "pippin"
	if is_instance_valid(_story_barnaby):
		return "barnaby"
	if is_instance_valid(_story_pippin):
		return "pippin"
	return "pip"


func _spawn_explosion_vfx(pos: Vector3, radius: float, is_mega: bool = false, is_freeze: bool = false, near_ledge: bool = false) -> void:
	if vfx_root.get_child_count() >= MAX_ACTIVE_EXPLOSIONS:
		var oldest := vfx_root.get_child(0)
		if is_instance_valid(oldest):
			oldest.queue_free()
	var fx := Node3D.new()
	fx.set_script(EXPLOSION_SCRIPT)
	vfx_root.add_child(fx)
	fx.global_position = pos
	fx.setup(radius, is_mega, is_freeze, near_ledge)


func _spawn_world_features() -> void:
	for feat in get_tree().get_nodes_in_group("world_features"):
		if is_instance_valid(feat):
			feat.queue_free()

	match GameState.selected_world:
		GameState.WorldId.ANTARCTIC:
			var positions: Array[Vector3] = [
				Vector3(-11.0, 0.05, -18.0),
				Vector3(12.0, 0.05, -30.0),
			]
			for p: Vector3 in positions:
				var f: Node3D = WORLD_FEATURE_SCENE.instantiate()
				entities_root.add_child(f)
				f.configure(WORLD_FEATURE_SCRIPT.FeatureType.ICE_FLOE, p)
		GameState.WorldId.VOLCANIC:
			var positions: Array[Vector3] = [
				Vector3(-12.5, 0.05, -20.0),
				Vector3(0.5, 0.05, -34.0),
				Vector3(13.0, 0.05, -22.0),
			]
			for p: Vector3 in positions:
				var f: Node3D = WORLD_FEATURE_SCENE.instantiate()
				entities_root.add_child(f)
				f.configure(WORLD_FEATURE_SCRIPT.FeatureType.MAGMA_VENT, p)
				f.vent_erupted.connect(_on_magma_vent_erupted)
		GameState.WorldId.NEON_ABYSS:
			var positions: Array[Vector3] = [
				Vector3(-12.0, 0.05, -23.0),
				Vector3(12.0, 0.05, -27.0),
			]
			if GameState.selected_mode == GameState.GameMode.STORY and GameState.story_chapter == 4:
				positions.append(Vector3(0.0, 0.05, -35.0))
			for p: Vector3 in positions:
				var f: Node3D = WORLD_FEATURE_SCENE.instantiate()
				entities_root.add_child(f)
				f.configure(WORLD_FEATURE_SCRIPT.FeatureType.NEON_PYLON, p)
				f.pylon_discharged.connect(_on_neon_pylon_discharged)


func _spawn_wave_seals(count: int = 3) -> void:
	for s in get_tree().get_nodes_in_group("baby_seals"):
		if is_instance_valid(s):
			s.queue_free()
	_safe_seals = count
	_total_seals = count
	var is_story := (GameState.selected_mode == GameState.GameMode.STORY)
	for i in range(count):
		var seal: Node3D = BABY_SEAL_SCENE.instantiate()
		entities_root.add_child(seal)
		var sx := -9.5 + float(i) * 9.5 + randf_range(-1.2, 1.2)
		var sz := randf_range(-10.2, -8.2)
		var sname := StoryData.SEAL_NAMES[i % StoryData.SEAL_NAMES.size()] if is_story else ""
		seal.configure(Vector3(sx, 0.14, sz), sname)
		seal.seal_scared.connect(_on_seal_scared)
		if is_story and seal.has_signal("seal_in_danger"):
			seal.seal_in_danger.connect(_on_seal_in_danger)
	GameState.seals_changed.emit(_safe_seals, _total_seals)


func _on_seal_in_danger(_seal: Node3D, seal_name: String) -> void:
	if GameState.selected_mode != GameState.GameMode.STORY:
		return
	var spk := _pick_active_companion_id("barnaby")
	if spk == "barnaby" and is_instance_valid(_story_barnaby):
		_story_barnaby.play_point()
		GameState.emit_story_banter("barnaby", "Watch out, Pip! An orca is closing in on %s!" % seal_name.capitalize(), 2, "barnaby_seal_danger")
	elif spk == "pippin" and is_instance_valid(_story_pippin):
		_story_pippin.play_point()
		GameState.emit_story_banter("pippin", "Heads up! %s is in trouble—blast that orca!" % seal_name.capitalize(), 2, "pippin_seal_danger")


func _on_seal_scared(seal: Node3D, pos: Vector3) -> void:
	_safe_seals = maxi(0, _safe_seals - 1)
	GameState.seals_changed.emit(_safe_seals, _total_seals)
	AudioManager.play_sfx("damage", -2.0, 1.35, 1.55)
	GameState.trigger_flash(Color(1.0, 0.36, 0.54), 0.25)
	var sname: String = str(seal.get("seal_name")) if is_instance_valid(seal) else ""
	var pop_txt := ("%s SCARED!" % sname) if not sname.is_empty() else "BABY SEAL SCARED!"
	GameState.popup_requested.emit(pos + Vector3(0.0, 2.2, 0.0), pop_txt, Color(1.0, 0.42, 0.56), true)
	if GameState.selected_mode == GameState.GameMode.STORY:
		_push_story_objective()
		var spk := _pick_active_companion_id("barnaby")
		var nice_name := sname.capitalize() if not sname.is_empty() else "a seal pup"
		if spk == "barnaby":
			if is_instance_valid(_story_barnaby):
				_story_barnaby.play_brace()
			GameState.emit_story_banter("barnaby", "Oh dear—%s dived for cover! Protect the others, Pip!" % nice_name, 3)
		elif spk == "pippin":
			if is_instance_valid(_story_pippin):
				_story_pippin.play_brace()
			GameState.emit_story_banter("pippin", "Aw man, %s got spooked! Keep the rest of the pups safe!" % nice_name, 3)


func _start_blitz() -> void:
	_wave_spawn_queue.clear()
	_active_orcas = 0
	_spawn_interval = 0.92
	_spawn_timer = 0.35
	GameState.set_wave_progress(1, 0, 0)
	_spawn_wave_seals(3)
	for m in range(2):
		_spawn_ice_mine()
	_spawn_powerup_crate()


func _start_wave(wave_num: int) -> void:
	_wave_spawn_queue.clear()
	_active_orcas = 0
	_boss_intro_shown_this_wave = false

	var mode := GameState.selected_mode
	var is_boss_rush := mode == GameState.GameMode.BOSS_RUSH
	var is_endless := mode == GameState.GameMode.ENDLESS
	var is_daily := mode == GameState.GameMode.DAILY
	var is_story := mode == GameState.GameMode.STORY
	var dmod := GameState.get_active_daily_modifier()

	if is_story:
		var stage := StoryData.get_stage(GameState.story_chapter, wave_num)
		var mid_raw: Array = stage.get("mid_beats", [])
		if not mid_raw.is_empty() and _story_mid_cutscene_wave != wave_num:
			_story_mid_cutscene_wave = wave_num
			_story_active_lighting = str(stage.get("lighting", _story_active_lighting))
			var mid_beats: Array[Dictionary] = []
			for b_item: Variant in mid_raw:
				if b_item is Dictionary:
					mid_beats.append(b_item as Dictionary)
			start_cutscene(mid_beats, func() -> void:
				GameState.phase = GameState.Phase.PLAYING
				arc_preview_root.visible = true
				reticle_ring.visible = true
				_begin_story_stage(wave_num)
			)
			return
		_begin_story_stage(wave_num)
		return

	var total := 8 + wave_num * 4
	var has_mutant_boss := false
	var has_mega_boss := false

	if is_boss_rush:
		total = 7 + wave_num * 3
		has_mutant_boss = (wave_num % 2 == 1)
		has_mega_boss = not has_mutant_boss
	elif is_endless:
		total = 10 + wave_num * 4 + int(wave_num / 2) * 3
		has_mutant_boss = (wave_num % 5 == 0)
		has_mega_boss = (not has_mutant_boss) and (wave_num % 3 == 0)
	elif is_daily:
		total = 9 + wave_num * 4
		if not dmod.is_empty() and bool(dmod.get("giant_bosses", false)):
			has_mutant_boss = (wave_num % 2 == 0)
			has_mega_boss = (not has_mutant_boss) and (wave_num >= 3)
		else:
			has_mutant_boss = (wave_num % 5 == 0)
			has_mega_boss = (not has_mutant_boss) and (wave_num % 3 == 0)
	else:
		# Classic Waves
		total = 8 + wave_num * 4
		has_mutant_boss = (wave_num % 5 == 0)
		has_mega_boss = (not has_mutant_boss) and (wave_num % 3 == 0)

	if has_mutant_boss or has_mega_boss:
		total += 1

	_wave_total_orcas = total
	var min_interval := 0.30 if is_endless else 0.40
	_spawn_interval = maxf(min_interval, 1.24 - float(wave_num - 1) * 0.14)
	_spawn_timer = 0.40

	var escort_count := total - (1 if (has_mutant_boss or has_mega_boss) else 0)
	for i in range(escort_count):
		var r := randf()
		if wave_num >= 2 and r < minf(0.22 + float(wave_num - 2) * 0.05, 0.42):
			_wave_spawn_queue.append(ORCA_SCRIPT.OrcaKind.BULL)
		elif r < minf(0.25 + float(wave_num - 1) * 0.06, 0.72):
			_wave_spawn_queue.append(ORCA_SCRIPT.OrcaKind.DART)
		else:
			_wave_spawn_queue.append(ORCA_SCRIPT.OrcaKind.STANDARD)

	if has_mutant_boss:
		if is_boss_rush:
			var insert_idx := mini(1, _wave_spawn_queue.size())
			_wave_spawn_queue.insert(insert_idx, ORCA_SCRIPT.OrcaKind.MUTANT_BOSS)
		else:
			_wave_spawn_queue.append(ORCA_SCRIPT.OrcaKind.MUTANT_BOSS)
	elif has_mega_boss:
		var insert_idx := mini(2, _wave_spawn_queue.size())
		_wave_spawn_queue.insert(insert_idx, ORCA_SCRIPT.OrcaKind.MEGA_BOSS)

	GameState.set_wave_progress(wave_num, total, total)
	_spawn_wave_seals(3)

	var initial_mines := mini(1 + int(wave_num / 2), 3)
	if not dmod.is_empty() and bool(dmod.get("extra_mines", false)):
		initial_mines += 2
	for m in range(initial_mines):
		_spawn_ice_mine()
	if wave_num >= 2 or is_boss_rush or is_daily:
		_spawn_powerup_crate()


func _begin_story_stage(wave_num: int) -> void:
	var ch_data := StoryData.get_chapter(GameState.story_chapter)
	var stage := StoryData.get_stage(GameState.story_chapter, wave_num)
	_story_objective_override = ""
	_story_active_lighting = str(stage.get("lighting", ch_data.get("gameplay_lighting", "default")))

	_apply_world_theme(int(GameState.selected_world))
	if _story_active_lighting != "default":
		_apply_cutscene_lighting(_story_active_lighting)

	var enemies_raw: Array = stage.get("enemies", [])
	for e_item: Variant in enemies_raw:
		var ename := str(e_item)
		match ename:
			"dart":
				_wave_spawn_queue.append(ORCA_SCRIPT.OrcaKind.DART)
			"bull":
				_wave_spawn_queue.append(ORCA_SCRIPT.OrcaKind.BULL)
			"mega":
				_wave_spawn_queue.append(ORCA_SCRIPT.OrcaKind.MEGA_BOSS)
			"mutant":
				_wave_spawn_queue.append(ORCA_SCRIPT.OrcaKind.MUTANT_BOSS)
			_:
				_wave_spawn_queue.append(ORCA_SCRIPT.OrcaKind.STANDARD)

	if _wave_spawn_queue.is_empty():
		for _i in range(6):
			_wave_spawn_queue.append(ORCA_SCRIPT.OrcaKind.STANDARD)

	var total := _wave_spawn_queue.size()
	_wave_total_orcas = total
	_spawn_interval = float(stage.get("spawn_interval", 1.32))
	_spawn_timer = 0.45

	GameState.set_wave_progress(wave_num, total, total)
	if wave_num > 1:
		_spawn_wave_seals(int(ch_data.get("seals", 3)))

	var initial_mines := int(stage.get("initial_mines", 2))
	for _m in range(initial_mines):
		_spawn_ice_mine()

	var drops_raw: Array = stage.get("supply_drops", [])
	for d_idx in range(drops_raw.size()):
		var ptype := int(drops_raw[d_idx])
		var drop_x := -8.0 + float(d_idx) * 16.0 if drops_raw.size() > 1 else randf_range(-8.0, 8.0)
		var drop_z := randf_range(-22.0, -14.0)
		_spawn_specific_powerup_crate(ptype, Vector3(drop_x, 0.15, drop_z))

	var fever_boost := float(stage.get("fever_boost", 0.0))
	if fever_boost > 0.0:
		GameState.add_fever(fever_boost)

	var orbital_boost := float(stage.get("orbital_boost", 0.0))
	if orbital_boost > 0.0:
		GameState.add_ultimate_charge(orbital_boost)

	var accent: Color = ch_data.get("accent", Color(0.45, 0.96, 1.0)) as Color
	var b_title := str(stage.get("banner_title", str(ch_data.get("short_title", "STORY"))))
	var b_sub := str(stage.get("banner_sub", str(stage.get("objective", ""))))
	GameState.announce_event(b_title, b_sub, accent)
	_push_story_objective()

	var start_b: Variant = stage.get("start_banter", {})
	if start_b is Dictionary and not (start_b as Dictionary).is_empty():
		var sb_dict := start_b as Dictionary
		var spk_id := str(sb_dict.get("speaker_id", _pick_active_companion_id()))
		GameState.emit_story_banter(spk_id, str(sb_dict.get("text", "")), 2)
		if spk_id == "pippin" and is_instance_valid(_story_pippin):
			_story_pippin.play_point()
		elif spk_id == "barnaby" and is_instance_valid(_story_barnaby):
			_story_barnaby.play_speak(2.4)


func _push_story_objective() -> void:
	if GameState.selected_mode != GameState.GameMode.STORY:
		return
	var ch_data := StoryData.get_chapter(GameState.story_chapter)
	var stage := StoryData.get_stage(GameState.story_chapter, GameState.wave)
	var ch_short := str(ch_data.get("short_title", "CH %d" % GameState.story_chapter))
	var st_title := str(stage.get("stage_title", "ACT %d" % GameState.wave))
	var obj_text := _story_objective_override if not _story_objective_override.is_empty() else str(stage.get("objective", ""))
	var remaining := _wave_spawn_queue.size() + _active_orcas
	var prog_text := "ACT %d/%d  •  %d LEFT" % [GameState.wave, _story_chapter_waves_total, remaining]
	if GameState.story_chapter == 2:
		prog_text = "ACT %d/%d  •  SEALS %d/%d  •  %d LEFT" % [GameState.wave, _story_chapter_waves_total, _safe_seals, _total_seals, remaining]
	elif GameState.story_chapter == 5:
		prog_text = "FINAL PHASE 2  •  %d LEFT" % remaining if _story_boss_phase2_triggered else "FINAL PHASE 1  •  %d LEFT" % remaining
	var accent: Color = ch_data.get("accent", Color(0.45, 0.96, 1.0)) as Color
	GameState.update_story_objective(ch_short, st_title, obj_text, prog_text, accent)


func _unhandled_input(event: InputEvent) -> void:
	if _cutscene_active:
		if event is InputEventMouseButton and event.pressed:
			_advance_cutscene()
		elif event is InputEventScreenTouch and event.pressed:
			_advance_cutscene()
		elif event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
				_advance_cutscene()
			elif event.keycode == KEY_ESCAPE:
				_skip_cutscene()
		return

	if get_tree().paused or GameState.phase != GameState.Phase.PLAYING:
		return

	# Reload & Ultimate hotkeys
	if event is InputEventKey and not event.echo:
		if event.pressed:
			if event.keycode == KEY_E or event.keycode == KEY_Q:
				if GameState.try_trigger_ultimate():
					return
			elif event.keycode == KEY_SPACE:
				if GameState.is_ultimate_ready() and GameState.try_trigger_ultimate():
					return
				_begin_aim_hold("key")
				return
		else:
			if event.keycode == KEY_SPACE and _is_holding_aim and _aim_from_key:
				_release_and_throw()
				return
	if event.is_action_pressed("reload_fish") and not event.is_echo():
		GameState.start_fish_reload(true)
		return
	if event.is_action_pressed("throw_grenade") and not event.is_echo():
		if not (event is InputEventKey and event.keycode == KEY_SPACE):
			_begin_aim_hold("key")
			return
	if event.is_action_released("throw_grenade"):
		if not (event is InputEventKey and event.keycode == KEY_SPACE) and _is_holding_aim and _aim_from_key:
			_release_and_throw()
			return

	if event is InputEventMouseMotion:
		_update_aim_from_screen(event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_update_aim_from_screen(event.position)
				_begin_aim_hold("mouse")
			elif _is_holding_aim and _aim_from_mouse:
				_update_aim_from_screen(event.position)
				_release_and_throw()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if _is_holding_aim:
				_cancel_aim_hold()
				AudioManager.play_sfx("click", -5.0, 0.72, 0.80)
				GameState.popup_requested.emit(penguin.global_position + Vector3(0.0, 2.7, 0.0), "AIM CANCELLED", Color(0.76, 0.86, 1.0), false)
			else:
				GameState.start_fish_reload(true)
	elif event is InputEventScreenTouch:
		if event.pressed and _active_touch_id == -1:
			_active_touch_id = event.index
			_update_aim_from_screen(event.position)
			_begin_aim_hold("touch")
		elif not event.pressed and event.index == _active_touch_id:
			_active_touch_id = -1
			if _is_holding_aim and _aim_from_touch:
				_update_aim_from_screen(event.position)
				_release_and_throw()
	elif event is InputEventScreenDrag:
		if event.index == _active_touch_id:
			_update_aim_from_screen(event.position)


func _begin_aim_hold(source: String) -> void:
	_is_holding_aim = true
	_aim_hold_time = 0.0
	_aim_from_mouse = (source == "mouse")
	_aim_from_touch = (source == "touch")
	_aim_from_key = (source == "key")
	_last_reticle_mode = -1
	if penguin != null:
		penguin.is_holding_aim = GameState.can_consume_fish()


func _release_and_throw() -> void:
	_cancel_aim_hold()
	_fire_grenade()


func _cancel_aim_hold() -> void:
	_is_holding_aim = false
	_aim_from_mouse = false
	_aim_from_touch = false
	_aim_from_key = false
	_aim_hold_time = 0.0
	_last_reticle_mode = -1
	if penguin != null:
		penguin.is_holding_aim = false


func _update_aim_from_screen(screen_pos: Vector2) -> void:
	if camera == null:
		return
	var ray_origin := camera.project_ray_origin(screen_pos)
	var ray_dir := camera.project_ray_normal(screen_pos)
	if ray_dir.y >= -0.02:
		return
	var t := (0.2 - ray_origin.y) / ray_dir.y
	if t <= 0.0:
		return
	var hit := ray_origin + ray_dir * t
	hit.x = clampf(hit.x, -aim_limit_x, aim_limit_x)
	hit.z = clampf(hit.z, aim_min_z, aim_max_z)
	hit.y = 0.2
	_aim_world_pos = hit


func _fire_grenade() -> void:
	if penguin != null:
		penguin.try_throw(_aim_world_pos)


func _process(delta: float) -> void:
	if _hitstop_active and Time.get_ticks_usec() >= _hitstop_end_usec:
		Engine.time_scale = 1.0
		_hitstop_active = false

	_update_camera(delta)
	_update_ambient_particles(delta)

	if _cutscene_active:
		if _cutscene_auto_timer > 0.0:
			_cutscene_auto_timer -= delta
			if _cutscene_auto_timer <= 0.0:
				_advance_cutscene()
		return

	if GameState.phase != GameState.Phase.PLAYING:
		if _is_holding_aim:
			_cancel_aim_hold()
		return

	if _is_holding_aim:
		_aim_hold_time += delta

	if penguin != null:
		penguin.is_holding_aim = _is_holding_aim and GameState.can_consume_fish()

	if _banter_combo_cd > 0.0:
		_banter_combo_cd = maxf(0.0, _banter_combo_cd - delta)
	if _banter_low_hp_cd > 0.0:
		_banter_low_hp_cd = maxf(0.0, _banter_low_hp_cd - delta)

	var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(rx) > 0.2 or absf(ry) > 0.2:
		_aim_world_pos.x = clampf(_aim_world_pos.x + rx * 24.0 * delta, -aim_limit_x, aim_limit_x)
		_aim_world_pos.z = clampf(_aim_world_pos.z + ry * 24.0 * delta, aim_min_z, aim_max_z)

	if penguin != null:
		penguin.aim_target = _aim_world_pos

	_update_arc_preview(delta)
	_update_spawners(delta)


func _update_ambient_particles(delta: float) -> void:
	if _ambient_mm_inst == null:
		return
	_mote_accum += delta
	if _mote_accum < 0.066:
		return
	var step := _mote_accum
	_mote_accum = 0.0
	var mm := _ambient_mm_inst.multimesh
	var wid := GameState.selected_world
	var t_sec := float(Time.get_ticks_msec()) * 0.001

	for i in range(AMBIENT_MOTE_COUNT):
		var p := _mote_pos[i]
		var spd := _mote_speed[i]
		var ph := _mote_phase[i]
		var drift := _mote_drift[i]
		if wid == GameState.WorldId.ANTARCTIC:
			p.y -= spd * step
			p.x += sin(t_sec + ph) * drift * step
			if p.y < 0.4:
				p.y = 17.0
				p.x = randf_range(-34.0, 34.0)
		elif wid == GameState.WorldId.VOLCANIC:
			p.y += spd * 1.15 * step
			p.x += sin(t_sec * 2.0 + ph) * drift * 1.4 * step
			if p.y > 17.5:
				p.y = 0.5
				p.x = randf_range(-34.0, 34.0)
		else:
			p.y += spd * 0.45 * step
			p.x += cos(t_sec * 1.2 + ph) * drift * step
			if p.y > 17.0:
				p.y = 0.6
				p.x = randf_range(-34.0, 34.0)
		_mote_pos[i] = p
		var r := _mote_rot[i] + step * 1.6
		_mote_rot[i] = r
		var sc := _mote_scale[i]
		var cs := cos(r) * sc
		var sn := sin(r) * sc
		var b := Basis(Vector3(cs, 0.0, -sn), Vector3(0.0, sc, 0.0), Vector3(sn, 0.0, cs))
		mm.set_instance_transform(i, Transform3D(b, p))


func _update_camera(delta: float) -> void:
	if camera == null:
		return

	if _cutscene_active:
		camera.position = camera.position.lerp(_cutscene_cam_pos, clampf(delta * 3.4, 0.0, 1.0))
		camera.fov = lerpf(camera.fov, _cutscene_fov, clampf(delta * 3.4, 0.0, 1.0))
		if not camera.position.is_equal_approx(_cutscene_cam_look):
			camera.look_at(_cutscene_cam_look, Vector3.UP)
		return

	var px := penguin.position.x if penguin != null else 0.0
	var target_cam := Vector3(px * 0.42, _base_cam_pos.y, _base_cam_pos.z)
	if GameState.phase == GameState.Phase.TITLE:
		var sway := sin(Time.get_ticks_msec() * 0.0005) * 3.0
		target_cam = Vector3(sway, 11.8, 14.8)

	var shake_offset := Vector3.ZERO
	var shake_roll := 0.0
	if _shake_trauma > 0.0:
		_shake_time += delta * 42.0
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.05)
		var mag := _shake_trauma * _shake_trauma * 1.05
		shake_offset = Vector3(
			sin(_shake_time * 1.13) * mag + randf_range(-mag * 0.35, mag * 0.35),
			cos(_shake_time * 1.47) * mag * 0.85,
			sin(_shake_time * 0.89) * mag * 0.45
		)
		shake_roll = sin(_shake_time * 1.31) * _shake_trauma * _shake_trauma * 0.055

	if _fov_kick > 0.0:
		_fov_kick = maxf(0.0, _fov_kick - delta * 18.0)
	if _zoom_punch > 0.0:
		_zoom_punch = maxf(0.0, _zoom_punch - delta * 24.0)
	var fever_fov := 2.4 if GameState.fever_active else 0.0
	camera.fov = lerpf(camera.fov, _base_fov + _fov_kick - _zoom_punch + fever_fov, clampf(delta * 14.0, 0.0, 1.0))

	camera.position = camera.position.lerp(target_cam, clampf(delta * 6.5, 0.0, 1.0)) + shake_offset
	var look_pt := Vector3(px * 0.30, 1.0, -22.5)
	camera.look_at(look_pt, Vector3.UP)
	if absf(shake_roll) > 0.0001:
		camera.rotate_object_local(Vector3.FORWARD, shake_roll)


func _update_arc_preview(delta: float) -> void:
	if penguin == null or _arc_mm_inst == null:
		return
	var px: float = penguin.position.x
	var holding := _is_holding_aim and GameState.can_consume_fish()
	if not _aim_world_pos.is_equal_approx(_last_arc_aim) or absf(px - _last_arc_px) > 0.01 or holding != _last_arc_holding:
		_last_arc_aim = _aim_world_pos
		_last_arc_px = px
		_last_arc_holding = holding
		var arc: Dictionary = penguin.compute_arc_velocity(_aim_world_pos)
		var start: Vector3 = arc["start"]
		var vel: Vector3 = arc["velocity"]
		var total_t: float = arc["flight_time"]
		var grav: float = float(arc.get("gravity", penguin.gravity_strength))
		var hold_mult := 1.24 if holding else 0.88

		var mm := _arc_mm_inst.multimesh
		for i in range(ARC_DOT_COUNT):
			var frac := float(i + 1) / float(ARC_DOT_COUNT + 1)
			var t := frac * total_t
			var p := start + vel * t + Vector3(0.0, -0.5 * grav * t * t, 0.0)
			var s := _arc_dot_scales[i] * hold_mult
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), arc_preview_root.to_local(p)))

	_reticle_pulse += delta * (12.0 if holding else (9.5 if GameState.fever_active else 5.2))
	var base_scale := 1.55 if GameState.has_mega_bomb() else (1.28 if GameState.has_freeze_grenade() else 1.0)
	var lock_scale := 1.08 if holding else 0.94
	var pulse := (1.0 + sin(_reticle_pulse) * (0.07 if holding else 0.12)) * base_scale * lock_scale
	reticle_ring.global_position = Vector3(_aim_world_pos.x, 0.26, _aim_world_pos.z)
	reticle_ring.scale = Vector3(pulse, 0.5, pulse)

	if _reticle_mat != null and _arc_dot_mat != null:
		var hold_tag := 10 if holding else 0
		if GameState.has_mega_bomb():
			if _last_reticle_mode != 1 + hold_tag:
				_last_reticle_mode = 1 + hold_tag
				_reticle_mat.albedo_color = Color(1.0, 0.34, 0.14, 1.0) if holding else Color(1.0, 0.20, 0.10, 0.72)
				_arc_dot_mat.albedo_color = Color(1.0, 0.56, 0.18) if holding else Color(1.0, 0.42, 0.12)
		elif GameState.has_freeze_grenade():
			if _last_reticle_mode != 2 + hold_tag:
				_last_reticle_mode = 2 + hold_tag
				_reticle_mat.albedo_color = Color(0.55, 0.99, 1.0, 1.0) if holding else Color(0.22, 0.94, 1.0, 0.72)
				_arc_dot_mat.albedo_color = Color(0.72, 1.0, 1.0) if holding else Color(0.42, 0.96, 1.0)
		elif GameState.fever_active:
			_last_reticle_mode = 3 + hold_tag
			var f_col := Color(1.0, 0.92, 0.22).lerp(Color(1.0, 0.26, 0.86), 0.5 + 0.5 * sin(_reticle_pulse))
			_reticle_mat.albedo_color = Color(f_col.r, f_col.g, f_col.b, 1.0 if holding else 0.78)
			_arc_dot_mat.albedo_color = f_col.lightened(0.15) if holding else f_col
		elif _last_reticle_mode != 0 + hold_tag:
			_last_reticle_mode = 0 + hold_tag
			var sk_acc: Color = GameState.get_skin_def(GameState.selected_skin).get("accent", Color(1.0, 0.86, 0.24)) as Color
			var r_hold := sk_acc.lightened(0.28)
			var r_idle := Color(1.0, 0.34, 0.08).lerp(sk_acc, 0.55)
			var d_hold := sk_acc.lightened(0.42)
			var d_idle := Color(1.0, 0.88, 0.22).lerp(sk_acc, 0.45)
			_reticle_mat.albedo_color = Color(r_hold.r, r_hold.g, r_hold.b, 1.0) if holding else Color(r_idle.r, r_idle.g, r_idle.b, 0.72)
			_arc_dot_mat.albedo_color = d_hold if holding else d_idle


func _update_spawners(delta: float) -> void:
	var dmod := GameState.get_active_daily_modifier()
	var mine_cap := 6 if (not dmod.is_empty() and bool(dmod.get("extra_mines", false))) else 4

	_mine_spawn_timer -= delta
	if _mine_spawn_timer <= 0.0:
		_mine_spawn_timer = randf_range(3.8, 6.5) if mine_cap > 4 else randf_range(5.5, 9.5)
		if get_tree().get_nodes_in_group("ice_mines").size() < mine_cap:
			_spawn_ice_mine()

	_crate_spawn_timer -= delta
	if _crate_spawn_timer <= 0.0:
		_crate_spawn_timer = randf_range(12.5, 17.5)
		if get_tree().get_nodes_in_group("powerup_crates").size() < 2:
			_spawn_powerup_crate()

	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = randf_range(12.0, 17.0) if (not dmod.is_empty() and bool(dmod.get("golden_rush", false))) else randf_range(17.0, 23.0)
		if GameState.selected_mode != GameState.GameMode.STORY:
			_trigger_random_live_event()

	if GameState.selected_mode == GameState.GameMode.BLITZ:
		var elapsed := GameState.BLITZ_DURATION - GameState.blitz_time_left
		var intensity := 1 + int(elapsed / 15.0)
		_spawn_interval = maxf(0.32, 0.86 - elapsed * 0.006)
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			var r := randf()
			var kind_int: int = ORCA_SCRIPT.OrcaKind.STANDARD
			if r < 0.22 and elapsed > 14.0:
				kind_int = ORCA_SCRIPT.OrcaKind.BULL
			elif r < 0.60:
				kind_int = ORCA_SCRIPT.OrcaKind.DART
			_spawn_orca(kind_int, intensity)
			_spawn_timer = _spawn_interval * randf_range(0.7, 1.2)
		return

	if _wave_transition_timer > 0.0:
		_wave_transition_timer -= delta
		if _wave_transition_timer <= 0.0:
			_start_wave(GameState.wave + 1)
		return

	if not _wave_spawn_queue.is_empty():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			var kind_int: int = _wave_spawn_queue.pop_front()
			_spawn_orca(kind_int, GameState.wave)
			_spawn_timer = _spawn_interval * randf_range(0.75, 1.25)

	if _wave_spawn_queue.is_empty() and _active_orcas <= 0:
		if _safe_seals > 0:
			var seal_pts := _safe_seals * 350
			var seal_pearls := _safe_seals * 6
			GameState.register_seals_saved(_safe_seals)
			GameState.add_bonus_points(seal_pts, Vector3(0.0, 2.6, -6.0), "SEALS SAVED (%d/%d)! +%d" % [_safe_seals, _total_seals, seal_pts], Color(0.42, 1.0, 0.82))
			GameState.add_pearls(seal_pearls, Vector3(0.0, 3.6, -6.0), true)
			AudioManager.play_sfx("coin", -1.5, 1.08, 1.18)
			if GameState.selected_mode == GameState.GameMode.STORY:
				_companions_cheer()
				if GameState.wave < _story_chapter_waves_total:
					var spk := _pick_active_companion_id("barnaby")
					if spk == "barnaby":
						GameState.emit_story_banter("barnaby", "Puddles and the pups are safe! Splendid defending, Pip!", 2, "barnaby_seal_safe")
					else:
						GameState.emit_story_banter("pippin", "Awesome! All the seal pups made it through that wave!", 2, "pippin_seal_safe")

		if GameState.selected_mode == GameState.GameMode.STORY and GameState.wave >= _story_chapter_waves_total:
			if not _story_outro_playing:
				_story_outro_playing = true
				AudioManager.play_sfx("wave_clear", -2.0, 1.0, 1.05)
				var ch_data := StoryData.get_chapter(GameState.story_chapter)
				var outro_raw: Array = ch_data.get("outro_beats", [])
				var outro_beats: Array[Dictionary] = []
				for b_item: Variant in outro_raw:
					if b_item is Dictionary:
						outro_beats.append(b_item as Dictionary)
				start_cutscene(outro_beats, func() -> void:
					GameState.complete_story_chapter(GameState.story_chapter)
				)
			return

		GameState.notify_wave_cleared(GameState.wave)
		AudioManager.play_sfx("wave_clear", -2.5, 1.0, 1.04)
		_wave_transition_timer = 2.4


func _trigger_random_live_event() -> void:
	var dmod := GameState.get_active_daily_modifier()
	var pick := 0
	if not dmod.is_empty() and bool(dmod.get("golden_rush", false)) and randf() < 0.65:
		pick = 2
	else:
		var choices := [0, 1, 2]
		choices.erase(_last_event_idx)
		pick = choices[randi() % choices.size()]
	_last_event_idx = pick
	AudioManager.play_sfx("event", -1.5, 0.96, 1.05)

	match pick:
		0:
			GameState.announce_event("ORCA STAMPEDE!", "Fast Dart pod rushing the ledge!", Color(1.0, 0.42, 0.16))
			for i in range(6):
				var sx := -16.5 + float(i) * 6.6
				var sz := -52.0 - absf(float(i) - 2.5) * 2.5
				_spawn_orca(ORCA_SCRIPT.OrcaKind.DART, GameState.wave, Vector3(sx, 0.1, sz), true)
		1:
			GameState.announce_event("MINEFIELD DROP!", "Blast mines for massive chain reactions!", Color(0.28, 0.95, 1.0))
			for i in range(5):
				_spawn_ice_mine()
		2:
			GameState.announce_event("GOLDEN ORCA SPOTTED!", "Blast it for a HUGE Pearl jackpot!", Color(1.0, 0.88, 0.18))
			var from_left := randf() < 0.5
			var sx := -27.5 if from_left else 27.5
			var sz := randf_range(-34.0, -16.0)
			_spawn_orca(ORCA_SCRIPT.OrcaKind.GOLDEN, GameState.wave, Vector3(sx, 0.2, sz), true)


func _spawn_orca(kind_int: int, wave_num: int, custom_pos: Vector3 = Vector3.ZERO, is_bonus_spawn: bool = false) -> void:
	var orca: Node3D = ORCA_SCENE.instantiate()
	entities_root.add_child(orca)
	var pos := custom_pos
	if pos == Vector3.ZERO:
		if kind_int == ORCA_SCRIPT.OrcaKind.MUTANT_BOSS:
			pos = Vector3(0.0, 0.1, -44.0)
		else:
			pos = Vector3(randf_range(-21.5, 21.5), 0.1, randf_range(-56.0, -48.0))
	orca.configure(kind_int, wave_num, pos, int(GameState.selected_world))
	orca.defeated.connect(_on_orca_defeated)
	orca.reached_ledge.connect(_on_orca_reached_ledge)
	orca.escaped.connect(_on_orca_escaped)
	if kind_int == ORCA_SCRIPT.OrcaKind.MUTANT_BOSS:
		orca.boss_shard_fired.connect(_on_boss_shard_fired)
		orca.boss_slam_impact.connect(_on_boss_slam_impact)
		orca.boss_phase_changed.connect(_on_boss_phase_changed)
		orca.boss_summon_escorts.connect(_on_boss_summon_escorts)
		orca.boss_staggered.connect(_on_boss_staggered)
		AudioManager.play_sfx("event", 0.0, 0.68, 0.76)
		GameState.trigger_announcer("boss_incoming", "BOSS INCOMING!", Color(0.30, 1.0, 0.54), 3)
		if not _boss_intro_shown_this_wave and GameState.selected_mode != GameState.GameMode.STORY:
			_boss_intro_shown_this_wave = true
			var b_beats := StoryData.get_boss_intro_beats(pos, "MUTANT BOSS ORCA")
			start_cutscene(b_beats, func() -> void:
				GameState.phase = GameState.Phase.PLAYING
				arc_preview_root.visible = true
				reticle_ring.visible = true
				GameState.announce_event("MUTANT BOSS ORCA!", "Hit 2x during Charge to STAGGER! Watch for Phase 2 Rage at 50% HP!", Color(0.30, 1.0, 0.54))
			)
		else:
			GameState.announce_event("BOREALIS — MUTANT LEVIATHAN!", "Shatter its toxic armor! Hit during Charge to STAGGER!", Color(0.30, 1.0, 0.54))
	elif kind_int == ORCA_SCRIPT.OrcaKind.MEGA_BOSS:
		AudioManager.play_sfx("event", -0.5, 0.78, 0.84)
		GameState.trigger_announcer("boss_incoming", "BOSS INCOMING!", Color(1.0, 0.24, 0.26), 3)
		var st := GameState.get_current_story_stage()
		var mega_title := ("WARNING: " + str(st.get("boss_name", "MEGA-ORCA")) + "!") if not st.is_empty() else "WARNING: MEGA-ORCA!"
		GameState.announce_event(mega_title, "Armored Boss incoming! Focus fire!", Color(1.0, 0.24, 0.26))

	if kind_int != ORCA_SCRIPT.OrcaKind.GOLDEN:
		_active_orcas += 1
		if is_bonus_spawn and GameState.selected_mode != GameState.GameMode.BLITZ:
			_wave_total_orcas += 1
			GameState.set_wave_progress(GameState.wave, _wave_spawn_queue.size() + _active_orcas, _wave_total_orcas)
			if GameState.selected_mode == GameState.GameMode.STORY:
				_push_story_objective()


func _on_boss_phase_changed(phase_num: int, pos: Vector3) -> void:
	if phase_num != 2:
		return
	AudioManager.play_sfx("mega_boom", 0.0, 0.68, 0.78)
	GameState.trigger_announcer("boss_rage", "BOSS ENRAGED! PHASE 2!", Color(1.0, 0.24, 0.64), 3)
	GameState.trigger_shake(1.25)
	GameState.trigger_flash(Color(1.0, 0.18, 0.52), 0.45)
	GameState.trigger_hitstop(0.06, 0.18)
	_fov_kick = maxf(_fov_kick, 4.5)
	_spawn_explosion_vfx(pos + Vector3(0.0, 1.8, 0.0), 8.2, true, false, false)
	_companions_brace()

	if GameState.selected_mode == GameState.GameMode.STORY and GameState.story_chapter == 5 and not _story_boss_phase2_triggered:
		_story_boss_phase2_triggered = true
		_story_active_lighting = "boss_crimson"
		var ch_data := StoryData.get_chapter(5)
		var p2_raw: Array = ch_data.get("boss_phase2_beats", [])
		var p2_beats: Array[Dictionary] = []
		for b_item: Variant in p2_raw:
			if b_item is Dictionary:
				p2_beats.append(b_item as Dictionary)
		start_cutscene(p2_beats, func() -> void:
			GameState.phase = GameState.Phase.PLAYING
			arc_preview_root.visible = true
			reticle_ring.visible = true
			GameState.add_ultimate_charge(100.0)
			if is_instance_valid(_story_barnaby):
				_story_barnaby.trigger_support_toss(int(GameState.PowerUpType.ICE_REPAIR), Vector3(-4.0, 0.15, -16.0))
			else:
				_spawn_specific_powerup_crate(int(GameState.PowerUpType.ICE_REPAIR), Vector3(0.0, 0.15, -16.0))
			_story_objective_override = "PHASE 2: Unleash ORBITAL STRIKE [E] & shatter the final toxic armor to free Borealis!"
			_push_story_objective()
			GameState.announce_event("PHASE 2: BREAK FREE, BOREALIS!", "ORBITAL STRIKE 100% CHARGED! Shatter the final toxic armor!", Color(1.0, 0.32, 0.68))
			GameState.emit_story_banter("pippin", "Borealis is going full rage—hit [E] for Orbital Strike, Pip!", 3)
		)
	else:
		GameState.announce_event("ABYSSAL RAGE — PHASE 2!", "5-Shard Sweeps, Faster Charges & Mini-Orca Escorts!", Color(1.0, 0.28, 0.68))


func _on_boss_summon_escorts(origin: Vector3, count: int) -> void:
	for i in range(count):
		var side := -1.0 if (i % 2 == 0) else 1.0
		var spawn_p := Vector3(clampf(origin.x + side * 6.5, -20.0, 20.0), 0.1, clampf(origin.z - 2.5, -48.0, -18.0))
		_spawn_orca(ORCA_SCRIPT.OrcaKind.DART, GameState.wave, spawn_p, true)


func _on_boss_staggered(pos: Vector3) -> void:
	AudioManager.play_sfx("direct_hit", -0.5, 0.85, 0.95)
	GameState.trigger_shake(1.18)
	GameState.trigger_flash(Color(0.32, 1.0, 0.68), 0.36)
	GameState.trigger_hitstop(0.075, 0.12)
	_zoom_punch = maxf(_zoom_punch, 5.2)
	_spawn_explosion_vfx(pos + Vector3(0.0, 1.6, 0.0), 6.2, false, true, false)
	_companions_cheer()
	if GameState.selected_mode == GameState.GameMode.STORY and _banter_combo_cd <= 0.0:
		_banter_combo_cd = 9.0
		var spk := _pick_active_companion_id("pippin")
		if spk == "barnaby":
			GameState.emit_story_banter("barnaby", "Brilliant counter-blast, Pip! Borealis is staggered—press the attack!", 3, "barnaby_combo")
		else:
			GameState.emit_story_banter("pippin", "BOOM! You staggered it mid-charge! Pour on the fish grenades, Pip!", 3, "pippin_combo")


func _on_boss_shard_fired(origin: Vector3, target: Vector3, speed: float = 11.5) -> void:
	var shard: Node3D = BOSS_SHARD_SCENE.instantiate()
	entities_root.add_child(shard)
	shard.launch(origin, target, speed)
	shard.shard_hit_ledge.connect(_on_boss_shard_hit_ledge)
	shard.shard_countered.connect(_on_boss_shard_countered)


func _on_boss_shard_hit_ledge(damage: int, pos: Vector3) -> void:
	AudioManager.play_sfx("damage", -1.5, 1.05, 1.2)
	GameState.damage_ledge(damage, pos)
	_companions_brace()
	_check_low_hp_banter()
	_spawn_explosion_vfx(pos + Vector3(0.0, 0.8, 0.2), 3.4, false, true, true)


func _on_boss_shard_countered(pos: Vector3) -> void:
	AudioManager.play_sfx("freeze", -2.5, 1.25, 1.4)
	GameState.add_bonus_points(150, pos + Vector3(0.0, 1.4, 0.0), "SHARD COUNTERED! +150", Color(0.35, 1.0, 0.78))


func _on_boss_slam_impact(damage: int, hit_pos: Vector3) -> void:
	AudioManager.play_sfx("mega_boom", 0.0, 0.68, 0.78)
	AudioManager.play_sfx("damage", -0.5, 0.75, 0.85)
	GameState.damage_ledge(damage, hit_pos)
	_companions_brace()
	_check_low_hp_banter()
	GameState.trigger_shake(1.35)
	_fov_kick = maxf(_fov_kick, 4.5)
	_spawn_explosion_vfx(hit_pos + Vector3(0.0, 1.2, 0.3), 7.0, true, false, true)


# ------------------------------------------------------------------
# Unlockable Special Abilities
# ------------------------------------------------------------------
func _on_ultimate_triggered() -> void:
	var ab_id: String = GameState.selected_ability
	if penguin != null:
		penguin.play_celebration()
	match ab_id:
		"aegis_bubble":
			_execute_aegis_shield()
		"cryo_nova":
			_execute_cryo_nova()
		"fish_barrage":
			_execute_fish_barrage()
		_:
			AudioManager.play_sfx("mega_boom", 0.5, 0.78, 0.88)
			GameState.trigger_announcer("orbital_strike", "ORBITAL CANNON!", Color(0.96, 0.34, 0.94), 3)
			GameState.trigger_flash(Color(0.95, 0.38, 1.0), 0.50)
			GameState.trigger_shake(1.30)
			_fov_kick = maxf(_fov_kick, 5.2)
			GameState.trigger_hitstop(0.14, 0.28)
			_run_orbital_barrage()


func _execute_aegis_shield() -> void:
	var heal_amt := maxi(25, int(round(float(GameState.max_ledge_hp) * 0.35)))
	GameState.heal_ledge(heal_amt)
	AudioManager.play_sfx("powerup", 0.0, 0.90, 1.02)
	AudioManager.play_sfx("freeze", -1.5, 0.95, 1.10)
	GameState.trigger_announcer("aegis_shield", "AEGIS SHIELD! +%d HP" % heal_amt, Color(0.28, 1.0, 0.64), 3)
	GameState.trigger_flash(Color(0.28, 1.0, 0.64), 0.42)
	GameState.trigger_shake(0.85)
	_spawn_explosion_vfx(Vector3(0.0, 1.2, -9.0), 8.2, false, true, true)

	for shard in get_tree().get_nodes_in_group("boss_shards"):
		if is_instance_valid(shard) and shard.is_inside_tree():
			shard.take_blast_counter()

	for orca in get_tree().get_nodes_in_group("orcas"):
		if is_instance_valid(orca) and orca.is_inside_tree() and orca.global_position.z > -28.0:
			orca.global_position.z = maxf(orca.global_position.z - 14.0, -52.0)
			if orca.has_method("apply_emp_stun"):
				orca.apply_emp_stun(1.4)
			GameState.popup_requested.emit(orca.global_position + Vector3(0.0, 2.5, 0.0), "PUSHED BACK!", Color(0.28, 1.0, 0.64), false)


func _execute_cryo_nova() -> void:
	GameState.cryo_freeze_timer = maxf(GameState.cryo_freeze_timer, 5.0)
	AudioManager.play_sfx("freeze", 0.5, 0.78, 0.90)
	GameState.trigger_announcer("cryo_nova", "CRYO NOVA!", Color(0.30, 0.92, 1.0), 3)
	GameState.trigger_flash(Color(0.30, 0.92, 1.0), 0.50)
	GameState.trigger_shake(1.05)
	_fov_kick = maxf(_fov_kick, 4.0)
	_spawn_explosion_vfx(Vector3(0.0, 1.4, -22.0), 10.0, true, true, true)

	for orca in get_tree().get_nodes_in_group("orcas"):
		if is_instance_valid(orca) and orca.is_inside_tree():
			if orca.has_method("apply_freeze_lock"):
				orca.apply_freeze_lock(5.0)
			orca.take_blast_damage(1, true, Vector3(0.0, 0.2, -22.0))


func _execute_fish_barrage() -> void:
	GameState.fish_in_mag = GameState.FISH_MAG_SIZE
	GameState.fish_reloading = false
	GameState.emit_fish_ammo()
	AudioManager.play_sfx("throw", 0.0, 0.92, 1.05)
	GameState.trigger_announcer("fish_barrage", "FISH BARRAGE!", Color(1.0, 0.62, 0.16), 3)
	GameState.trigger_flash(Color(1.0, 0.68, 0.22), 0.36)
	GameState.trigger_shake(0.90)
	_run_fish_barrage()


func _run_fish_barrage() -> void:
	if penguin == null:
		return
	for i in range(8):
		if not is_inside_tree() or GameState.phase != GameState.Phase.PLAYING:
			return
		var tx := lerpf(-18.0, 18.0, float(i) / 7.0)
		var tz := -16.0 - float((i % 3) * 8.5)
		var target := Vector3(tx, 0.2, tz)
		var arc: Dictionary = penguin.compute_arc_velocity(target)
		var start_p: Vector3 = arc["start"] + Vector3(0.0, 1.2, 0.0)
		var vel: Vector3 = arc["velocity"]
		var g: Node3D = GRENADE_SCENE.instantiate()
		entities_root.add_child(g)
		var eff_grav: float = penguin.get_effective_gravity() if penguin.has_method("get_effective_gravity") else penguin.gravity_strength
		g.launch(start_p, vel, eff_grav, true, false, false, false)
		g.detonated.connect(_on_explosion_triggered)
		AudioManager.play_sfx("throw", -4.0, 1.0 + float(i) * 0.03, 1.08 + float(i) * 0.03)
		await get_tree().create_timer(0.10, false).timeout


func _run_orbital_barrage() -> void:
	var strike_targets: Array[Vector3] = [
		Vector3(-18.0, 0.2, -16.0),
		Vector3(18.0, 0.2, -19.0),
		Vector3(0.0, 0.2, -24.0),
		Vector3(-11.0, 0.2, -34.0),
		Vector3(11.0, 0.2, -34.0),
		Vector3(-16.0, 0.2, -44.0),
		Vector3(16.0, 0.2, -44.0),
		Vector3(0.0, 0.2, -14.0),
		Vector3(0.0, 0.2, -48.0),
	]
	for idx in range(strike_targets.size()):
		if not is_inside_tree() or GameState.phase != GameState.Phase.PLAYING:
			return
		var target := strike_targets[idx]
		_spawn_orbital_meteor_impact(target)
		await get_tree().create_timer(0.12, false).timeout


func _spawn_orbital_meteor_impact(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var blast_r := 11.5 * GameState.get_blast_radius_mult()
	_spawn_explosion_vfx(pos + Vector3(0.0, 0.8, 0.0), blast_r, true, idx_is_frost(pos), pos.z > -15.0)
	AudioManager.play_sfx("mega_boom", -1.5, 0.84, 1.08)
	GameState.trigger_shake(0.85)
	GameState.trigger_flash(Color(0.45, 0.94, 1.0), 0.22)

	for shard in get_tree().get_nodes_in_group("boss_shards"):
		if is_instance_valid(shard) and shard.is_inside_tree():
			shard.take_blast_counter()

	var blast_r_sq := blast_r * blast_r
	for orca in get_tree().get_nodes_in_group("orcas"):
		if is_instance_valid(orca) and orca.is_inside_tree():
			var odx: float = orca.global_position.x - pos.x
			var odz: float = orca.global_position.z - pos.z
			if odx * odx + odz * odz <= blast_r_sq:
				var dmg := 3 if (orca.has_method("is_boss") and orca.is_boss()) else 6
				orca.take_blast_damage(dmg, true, pos)

	for mine in get_tree().get_nodes_in_group("ice_mines"):
		if is_instance_valid(mine) and mine.is_inside_tree():
			var mdx: float = mine.global_position.x - pos.x
			var mdz: float = mine.global_position.z - pos.z
			if mdx * mdx + mdz * mdz <= blast_r_sq:
				mine.trigger_chain_detonation()


func idx_is_frost(pos: Vector3) -> bool:
	return absf(pos.x) > 5.0


func _on_magma_vent_erupted(pos: Vector3, radius: float) -> void:
	AudioManager.play_sfx("explosion", -3.0, 0.76, 0.88)
	_spawn_explosion_vfx(pos + Vector3(0.0, 0.8, 0.0), radius, false, false, pos.z > -15.0)
	var r_sq := radius * radius
	for orca in get_tree().get_nodes_in_group("orcas"):
		if is_instance_valid(orca) and orca.is_inside_tree():
			var dx: float = orca.global_position.x - pos.x
			var dz: float = orca.global_position.z - pos.z
			if dx * dx + dz * dz <= r_sq:
				orca.take_blast_damage(1, true, pos)


func _on_neon_pylon_discharged(pos: Vector3, radius: float) -> void:
	AudioManager.play_sfx("freeze", -1.5, 1.15, 1.32)
	GameState.trigger_flash(Color(0.20, 0.96, 1.0), 0.24)
	GameState.popup_requested.emit(pos + Vector3(0.0, 3.2, 0.0), "EMP SHOCKWAVE!", Color(0.22, 0.96, 1.0), true)
	_spawn_explosion_vfx(pos + Vector3(0.0, 1.0, 0.0), radius, false, true, pos.z > -15.0)
	var r_sq := radius * radius
	for orca in get_tree().get_nodes_in_group("orcas"):
		if is_instance_valid(orca) and orca.is_inside_tree():
			var dx: float = orca.global_position.x - pos.x
			var dz: float = orca.global_position.z - pos.z
			if dx * dx + dz * dz <= r_sq and orca.has_method("apply_emp_stun"):
				orca.apply_emp_stun(2.4)


func _spawn_ice_mine() -> void:
	var mine: Node3D = MINE_SCENE.instantiate()
	entities_root.add_child(mine)
	mine.global_position = Vector3(randf_range(-19.5, 19.5), 0.1, randf_range(-44.0, -10.5))
	mine.mine_exploded.connect(_on_mine_exploded)


func _spawn_powerup_crate(custom_pos: Vector3 = Vector3.ZERO) -> void:
	var crate: Node3D = CRATE_SCENE.instantiate()
	entities_root.add_child(crate)
	var pos := custom_pos
	if pos == Vector3.ZERO:
		pos = Vector3(randf_range(-17.5, 17.5), 0.15, randf_range(-38.0, -11.5))
	else:
		pos.y = 0.15
		pos.z = clampf(pos.z, -44.0, -10.0)
	var ptype := randi() % 7
	if float(GameState.ledge_hp) / float(maxi(GameState.max_ledge_hp, 1)) < 0.55 and randf() < 0.34:
		ptype = GameState.PowerUpType.ICE_REPAIR
	elif randf() < 0.18:
		ptype = GameState.PowerUpType.FREEZE_GRENADE
	crate.configure(ptype, pos)


func _spawn_specific_powerup_crate(ptype: int, custom_pos: Vector3) -> void:
	var crate: Node3D = CRATE_SCENE.instantiate()
	entities_root.add_child(crate)
	var pos := custom_pos
	pos.y = 0.15
	pos.z = clampf(pos.z, -44.0, -10.0)
	crate.configure(clampi(ptype, 0, 6), pos)


func _on_grenade_thrown(start_pos: Vector3, vel: Vector3, _target_pos: Vector3, is_mega: bool, is_cluster: bool = false, is_freeze: bool = false) -> void:
	var g: Node3D = GRENADE_SCENE.instantiate()
	entities_root.add_child(g)
	var eff_grav: float = penguin.get_effective_gravity() if penguin.has_method("get_effective_gravity") else penguin.gravity_strength
	g.launch(start_pos, vel, eff_grav, is_mega, is_cluster, false, is_freeze)
	g.detonated.connect(_on_explosion_triggered)


func _spawn_cluster_fishlets(origin: Vector3) -> void:
	var base_ang := randf() * TAU
	var eff_grav: float = penguin.get_effective_gravity() if penguin.has_method("get_effective_gravity") else penguin.gravity_strength
	for i in range(4):
		var ang := base_ang + float(i) * (TAU / 4.0)
		var g: Node3D = GRENADE_SCENE.instantiate()
		entities_root.add_child(g)
		var hop_vel := Vector3(cos(ang) * randf_range(6.8, 9.2), randf_range(10.5, 13.5), sin(ang) * randf_range(6.8, 9.2))
		g.launch(origin + Vector3(0.0, 0.7, 0.0), hop_vel, eff_grav, false, false, true, false)
		g.detonated.connect(_on_explosion_triggered)


func _on_mine_exploded(pos: Vector3, radius: float) -> void:
	_on_explosion_triggered(pos, radius * GameState.get_blast_radius_mult(), true, true, false, false, false, false)


func _on_explosion_triggered(pos: Vector3, radius: float, is_mega: bool, is_chain: bool, is_cluster_split: bool = false, is_freeze: bool = false, is_direct_hit: bool = false, is_airshot: bool = false) -> void:
	var ledge_dist := maxf(0.0, -pos.z - 2.6)
	var prox_mult := lerpf(1.75, 0.72, clampf(ledge_dist / 36.0, 0.0, 1.0))
	var near_ledge := pos.z > -18.0

	_spawn_explosion_vfx(pos, radius, is_mega, is_freeze, near_ledge)

	if is_freeze:
		AudioManager.play_sfx("freeze", -0.5, 0.90, 1.08)
		AudioManager.play_sfx("splash", -5.0, 1.05, 1.22)
		GameState.trigger_shake(0.55 * prox_mult)
		GameState.trigger_flash(Color(0.28, 0.94, 1.0), 0.24)
	elif is_mega:
		AudioManager.play_sfx("mega_boom", -0.5, 0.86, 1.02)
		AudioManager.play_sfx("splash", -4.0, 0.85, 1.0)
		GameState.trigger_shake(1.15 * prox_mult)
		_fov_kick = maxf(_fov_kick, 4.2 if near_ledge else 2.8)
		GameState.trigger_flash(Color(1.0, 0.85, 0.45), 0.26)
		GameState.trigger_hitstop(0.045, 0.18)
	else:
		AudioManager.play_sfx("explosion", -2.5, 0.90, 1.12)
		AudioManager.play_sfx("splash", -6.5, 0.95, 1.18)
		var base_shake := 0.68 if is_cluster_split else 0.54
		if GameState.fever_active:
			base_shake += 0.10
		GameState.trigger_shake(base_shake * prox_mult)
		if near_ledge:
			_fov_kick = maxf(_fov_kick, 1.8)

	if is_cluster_split:
		_spawn_cluster_fishlets(pos)

	var shard_r_sq := (radius + 1.2) * (radius + 1.2)
	for shard in get_tree().get_nodes_in_group("boss_shards"):
		if is_instance_valid(shard) and shard.is_inside_tree():
			var sdx: float = shard.global_position.x - pos.x
			var sdz: float = shard.global_position.z - pos.z
			if sdx * sdx + sdz * sdz <= shard_r_sq:
				shard.take_blast_counter()

	var radius_sq := radius * radius
	if is_freeze:
		var frozen_count := 0
		for orca in get_tree().get_nodes_in_group("orcas"):
			if is_instance_valid(orca) and orca.is_inside_tree():
				var odx: float = orca.global_position.x - pos.x
				var odz: float = orca.global_position.z - pos.z
				if odx * odx + odz * odz <= radius_sq and orca.has_method("apply_freeze_lock"):
					orca.apply_freeze_lock(4.4)
					frozen_count += 1
		if frozen_count >= 2:
			GameState.add_fever(12.0)
			GameState.add_ultimate_charge(8.0)
			GameState.trigger_announcer("frozen", "FROZEN SOLID! x%d" % frozen_count, Color(0.32, 0.96, 1.0), 1)
		elif frozen_count == 1:
			GameState.add_fever(5.0)
	else:
		var kills_this_blast := 0
		var shattered_count := 0
		var dmod := GameState.get_active_daily_modifier()
		var bonus_dmg := int(dmod.get("bonus_damage", 0)) if not dmod.is_empty() else 0
		var base_dmg := (4 if is_mega else 1) + bonus_dmg
		for orca in get_tree().get_nodes_in_group("orcas"):
			if is_instance_valid(orca) and orca.is_inside_tree():
				var odx: float = orca.global_position.x - pos.x
				var odz: float = orca.global_position.z - pos.z
				if odx * odx + odz * odz <= radius_sq:
					var was_frozen: bool = orca.has_method("is_freeze_locked") and orca.is_freeze_locked()
					var dmg := base_dmg + (1 if was_frozen else 0)
					var killed: bool = orca.take_blast_damage(dmg, is_chain or was_frozen, pos)
					if was_frozen:
						shattered_count += 1
						_spawn_explosion_vfx(orca.global_position + Vector3(0.0, 0.8, 0.0), 3.4, false, true, false)
						GameState.add_bonus_points(150, orca.global_position + Vector3(0.0, 2.4, 0.0), "FROST SHATTER! +150", Color(0.45, 0.98, 1.0))
						GameState.add_fever(12.0)
						GameState.add_ultimate_charge(6.0)
					if killed:
						kills_this_blast += 1
						if GameState.fever_active and not is_chain:
							_trigger_fever_chain_burst(orca.global_position)

		if is_direct_hit and not is_chain:
			if is_airshot:
				AudioManager.play_sfx("direct_hit", -1.5, 1.16, 1.26)
				GameState.add_bonus_points(250, pos + Vector3(0.0, 2.4, 0.0), "AIRSHOT BULLSEYE! +250", Color(0.32, 1.0, 0.92))
				GameState.add_fever(12.0)
				GameState.add_ultimate_charge(8.0)
				GameState.add_fish_ammo(2, true, pos)
				_zoom_punch = maxf(_zoom_punch, 2.8)
			else:
				AudioManager.play_sfx("direct_hit", -2.5, 0.98, 1.08)
				GameState.add_bonus_points(120, pos + Vector3(0.0, 2.1, 0.0), "DIRECT HIT! +120", Color(1.0, 0.88, 0.22))
				GameState.add_fever(6.0)
				GameState.add_ultimate_charge(4.0)
				GameState.add_fish_ammo(1, true, pos)
				_zoom_punch = maxf(_zoom_punch, 1.5)

		if shattered_count > 0:
			AudioManager.play_sfx("freeze", -1.0, 1.25, 1.42)
			GameState.trigger_announcer("shatter", "FROST SHATTER!", Color(0.42, 0.98, 1.0), 2)

		if kills_this_blast >= 2:
			AudioManager.play_sfx("combo", -3.0, 1.0 + float(kills_this_blast) * 0.06, 1.08 + float(kills_this_blast) * 0.06)
			var bonus := kills_this_blast * 150
			GameState.add_fever(14.0 + float(kills_this_blast) * 4.0)
			GameState.add_ultimate_charge(6.0 + float(kills_this_blast) * 2.5)
			if kills_this_blast >= 4 or (is_mega and kills_this_blast >= 2):
				GameState.add_bonus_points(bonus, pos + Vector3(0.0, 1.2, 0.0), "MEGA BLAST! +%d" % bonus, Color(1.0, 0.56, 0.14))
				GameState.trigger_announcer("mega_blast", "MEGA BLAST!", Color(1.0, 0.48, 0.12), 2)
				GameState.trigger_hitstop(0.072, 0.14)
				_zoom_punch = maxf(_zoom_punch, 5.4)
			elif kills_this_blast == 3:
				GameState.add_bonus_points(bonus, pos + Vector3(0.0, 1.2, 0.0), "TRIPLE KILL! +%d" % bonus, Color(1.0, 0.84, 0.16))
				GameState.trigger_announcer("triple_kill", "TRIPLE KILL!", Color(1.0, 0.82, 0.16), 2)
				GameState.trigger_hitstop(0.058, 0.17)
				_zoom_punch = maxf(_zoom_punch, 4.1)
			else:
				GameState.add_bonus_points(bonus, pos + Vector3(0.0, 1.2, 0.0), "DOUBLE KILL! +%d" % bonus, Color(1.0, 0.92, 0.24))
				GameState.trigger_announcer("double_kill", "DOUBLE KILL!", Color(1.0, 0.92, 0.24), 1)
				GameState.trigger_hitstop(0.042, 0.22)
				_zoom_punch = maxf(_zoom_punch, 2.6)
			GameState.trigger_shake(0.95 * prox_mult)
			if penguin != null and kills_this_blast >= 3:
				penguin.play_celebration()
			_check_combo_banter(kills_this_blast)
		elif kills_this_blast == 1 and GameState.combo >= 2:
			AudioManager.play_sfx("combo", -5.5, 0.96, 1.12)
			if GameState.combo >= 4:
				_check_combo_banter(1)

	for mine in get_tree().get_nodes_in_group("ice_mines"):
		if is_instance_valid(mine) and mine.is_inside_tree():
			var mdx: float = mine.global_position.x - pos.x
			var mdz: float = mine.global_position.z - pos.z
			if mdx * mdx + mdz * mdz <= shard_r_sq:
				mine.trigger_chain_detonation()

	var feat_r_sq := (radius + 1.1) * (radius + 1.1)
	for feat in get_tree().get_nodes_in_group("world_features"):
		if is_instance_valid(feat) and feat.is_inside_tree():
			var fdx: float = feat.global_position.x - pos.x
			var fdz: float = feat.global_position.z - pos.z
			if fdx * fdx + fdz * fdz <= feat_r_sq:
				if feat.feature_type == WORLD_FEATURE_SCRIPT.FeatureType.MAGMA_VENT:
					feat.trigger_magma_eruption()
				elif feat.feature_type == WORLD_FEATURE_SCRIPT.FeatureType.NEON_PYLON:
					feat.trigger_pylon_emp()

	var crate_r_sq := (radius + 1.35) * (radius + 1.35)
	for crate in get_tree().get_nodes_in_group("powerup_crates"):
		if is_instance_valid(crate) and crate.is_inside_tree():
			var cdx: float = crate.global_position.x - pos.x
			var cdz: float = crate.global_position.z - pos.z
			if cdx * cdx + cdz * cdz <= crate_r_sq:
				crate.trigger_pickup()


func _trigger_fever_chain_burst(origin: Vector3) -> void:
	var hit_any := false
	for orca in get_tree().get_nodes_in_group("orcas"):
		if is_instance_valid(orca) and orca.is_inside_tree():
			var dx: float = orca.global_position.x - origin.x
			var dz: float = orca.global_position.z - origin.z
			var d_sq := dx * dx + dz * dz
			if d_sq > 0.04 and d_sq <= 17.64:
				orca.take_blast_damage(1, true, origin)
				hit_any = true
	if hit_any:
		_spawn_explosion_vfx(origin + Vector3(0.0, 0.6, 0.0), 4.0, false, false, false)


func _on_orca_defeated(orca: Node3D, points: int, pos: Vector3, is_chain: bool, pearl_reward: int, drop_crate: bool) -> void:
	var is_golden: bool = orca.kind == ORCA_SCRIPT.OrcaKind.GOLDEN
	var is_mutant_boss: bool = orca.kind == ORCA_SCRIPT.OrcaKind.MUTANT_BOSS
	var is_boss: bool = orca.kind == ORCA_SCRIPT.OrcaKind.MEGA_BOSS or is_mutant_boss

	if not is_golden:
		_active_orcas = maxi(0, _active_orcas - 1)

	GameState.register_kill(points, pos, is_chain, pearl_reward, is_mutant_boss)

	if is_mutant_boss:
		GameState.add_fever(45.0)
		GameState.add_fish_ammo(10, true, pos)
		_play_mutant_boss_defeat_celebration(pos)
		_spawn_powerup_crate(pos + Vector3(-2.5, 0.0, 0.0))
		_spawn_powerup_crate(pos + Vector3(2.5, 0.0, 0.0))
	elif is_boss:
		GameState.add_fever(30.0)
		GameState.add_fish_ammo(10, true, pos)
		AudioManager.play_sfx("mega_boom", 0.0, 0.72, 0.82)
		AudioManager.play_sfx("coin", -1.0, 0.95, 1.05)
		GameState.trigger_shake(1.30)
		_fov_kick = maxf(_fov_kick, 4.5)
		_zoom_punch = maxf(_zoom_punch, 4.8)
		GameState.trigger_flash(Color(1.0, 0.92, 0.35), 0.45)
		GameState.trigger_hitstop(0.065, 0.12)
		GameState.popup_requested.emit(pos + Vector3(0.0, 3.2, 0.0), "BOSS CRUSHED!", Color(1.0, 0.86, 0.14), true)
		if penguin != null:
			penguin.play_celebration()
		if drop_crate:
			_spawn_powerup_crate(pos)
	elif is_golden:
		GameState.add_fever(25.0)
		GameState.add_fish_ammo(6, true, pos)
		AudioManager.play_sfx("coin", -0.5, 1.05, 1.15)
		GameState.trigger_flash(Color(1.0, 0.90, 0.20), 0.32)
		GameState.popup_requested.emit(pos + Vector3(0.0, 3.2, 0.0), "GOLDEN JACKPOT!", Color(1.0, 0.92, 0.18), true)
		if penguin != null:
			penguin.play_celebration()
	elif drop_crate:
		_spawn_powerup_crate(pos)

	if not is_boss and not is_golden:
		var kill_pitch := minf(1.65, 0.92 + float(GameState.combo) * 0.045)
		AudioManager.play_sfx("coin", -6.5, kill_pitch, minf(1.75, kill_pitch + 0.06))
		if pos.z > -11.5:
			GameState.add_bonus_points(200, pos + Vector3(0.0, 2.9, 0.0), "CLUTCH SAVE! +200", Color(0.32, 1.0, 0.86))
			GameState.add_fish_ammo(1, false)
			GameState.add_fever(8.0)
			GameState.add_ultimate_charge(5.0)
			_zoom_punch = maxf(_zoom_punch, 2.4)

	if GameState.selected_mode != GameState.GameMode.BLITZ:
		GameState.set_wave_progress(GameState.wave, _wave_spawn_queue.size() + _active_orcas, _wave_total_orcas)
		if GameState.selected_mode == GameState.GameMode.STORY:
			_push_story_objective()


func _play_mutant_boss_defeat_celebration(pos: Vector3) -> void:
	AudioManager.play_sfx("mega_boom", 0.5, 0.65, 0.75)
	AudioManager.play_sfx("wave_clear", -1.0, 1.0, 1.06)
	AudioManager.play_sfx("coin", -0.5, 0.95, 1.08)
	GameState.trigger_shake(1.45)
	_fov_kick = maxf(_fov_kick, 5.5)
	_zoom_punch = maxf(_zoom_punch, 6.0)
	GameState.trigger_flash(Color(0.35, 1.0, 0.62), 0.55)
	GameState.trigger_hitstop(0.075, 0.10)
	var msg := "BOREALIS FREED!" if GameState.selected_mode == GameState.GameMode.STORY else "MUTANT BOSS OBLITERATED!"
	GameState.popup_requested.emit(pos + Vector3(0.0, 3.6, 0.0), msg, Color(0.32, 1.0, 0.56), true)
	if penguin != null:
		penguin.play_celebration()
	var offsets: Array[Vector3] = [
		Vector3(-2.6, 0.6, -1.0),
		Vector3(2.8, 1.0, 1.2),
		Vector3(0.0, 1.4, -0.5),
	]
	for off: Vector3 in offsets:
		_spawn_explosion_vfx(pos + off, 8.8, true, false, true)


func _on_orca_escaped(_orca: Node3D) -> void:
	pass


func _on_orca_reached_ledge(_orca: Node3D, damage: int, hit_pos: Vector3) -> void:
	_active_orcas = maxi(0, _active_orcas - 1)
	AudioManager.play_sfx("damage", -1.5, 0.88, 1.05)
	GameState.damage_ledge(damage, hit_pos)
	_companions_brace()
	_check_low_hp_banter()
	_spawn_explosion_vfx(hit_pos + Vector3(0.0, 1.1, 0.3), 3.6, false, false, true)

	if GameState.selected_mode != GameState.GameMode.BLITZ:
		GameState.set_wave_progress(GameState.wave, _wave_spawn_queue.size() + _active_orcas, _wave_total_orcas)
		if GameState.selected_mode == GameState.GameMode.STORY:
			_push_story_objective()


func _check_combo_banter(kills_in_blast: int) -> void:
	if GameState.selected_mode != GameState.GameMode.STORY or GameState.phase != GameState.Phase.PLAYING:
		return
	if _banter_combo_cd > 0.0:
		return
	_banter_combo_cd = 10.5
	_companions_cheer()
	var prefer := "pippin" if (kills_in_blast >= 2 and randf() < 0.55) else "barnaby"
	var spk := _pick_active_companion_id(prefer)
	if spk == "barnaby":
		GameState.emit_story_banter("barnaby", "Splendid lob, Pip! That's the spirit of the Southern Shelf!", 2, "barnaby_combo")
	elif spk == "pippin":
		GameState.emit_story_banter("pippin", "Whoa, what a combo! You're lighting up the whole bay, Pip!", 2, "pippin_combo")


func _check_low_hp_banter() -> void:
	if GameState.selected_mode != GameState.GameMode.STORY or GameState.phase != GameState.Phase.PLAYING:
		return
	var hp_ratio := float(GameState.ledge_hp) / float(maxi(GameState.max_ledge_hp, 1))
	if hp_ratio <= 0.50 and _banter_low_hp_cd <= 0.0:
		_banter_low_hp_cd = 11.0
		var spk := _pick_active_companion_id("barnaby")
		if spk == "barnaby":
			GameState.emit_story_banter("barnaby", "The ice ledge is cracking! Hold fast—I'm readying an Ice Repair crate!", 3, "barnaby_low_hp")
		else:
			GameState.emit_story_banter("pippin", "Whoa, the ledge is taking heavy hits! Push them back, Pip!", 3, "pippin_low_hp")


func _on_shake_requested(amount: float) -> void:
	_shake_trauma = minf(_shake_trauma + amount, 1.45)


func _on_hitstop_requested(duration: float, scale: float) -> void:
	Engine.time_scale = clampf(scale, 0.08, 1.0)
	_hitstop_active = true
	_hitstop_end_usec = Time.get_ticks_usec() + int(duration * 1000000.0)


func _on_reload_completed(perfect: bool) -> void:
	if not perfect:
		return
	_zoom_punch = maxf(_zoom_punch, 2.0)
	GameState.trigger_shake(0.32)
	GameState.trigger_hitstop(0.025, 0.35)
