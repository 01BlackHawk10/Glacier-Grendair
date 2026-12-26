extends Node3D

signal detonated(pos: Vector3, blast_radius: float, is_mega: bool, is_chain: bool, is_cluster_split: bool, is_freeze: bool, is_direct_hit: bool, is_airshot: bool)

@export var blast_radius: float = 4.3
@export var gravity_strength: float = 34.0
@export var spin_speed: float = 10.5

var velocity: Vector3 = Vector3.ZERO
var is_mega_bomb: bool = false
var is_cluster_fish: bool = false
var is_mini_cluster: bool = false
var is_freeze_grenade: bool = false
var _bounced: bool = false
var _exploded: bool = false
var _direct_hit_orca: bool = false
var _is_airshot: bool = false
var _base_scale: Vector3 = Vector3.ONE
var _flight_t: float = 0.0
var _bounce_pop_t: float = 0.0
var _mesh_pivot: Node3D


func _ready() -> void:
	_mesh_pivot = get_node_or_null("MeshPivot")
	if _mesh_pivot != null:
		TexCache.enhance_model_with_texture(_mesh_pivot, TexCache.TEX_METAL_HAZARD, Vector3(1.1, 1.1, 1.1))


func launch(start_pos: Vector3, init_vel: Vector3, grav: float, mega: bool = false, cluster: bool = false, mini: bool = false, freeze: bool = false) -> void:
	global_position = start_pos
	velocity = init_vel
	gravity_strength = grav
	is_mega_bomb = mega
	is_cluster_fish = cluster
	is_mini_cluster = mini
	is_freeze_grenade = freeze

	var radius_mult := GameState.get_blast_radius_mult()
	if is_mini_cluster:
		blast_radius = 3.0 * radius_mult
		spin_speed = 8.5
		_base_scale = Vector3(0.68, 0.68, 0.68)
		if _mesh_pivot != null:
			_mesh_pivot.scale = _base_scale
			TexCache.disable_shadows_recursive(_mesh_pivot)
			var mat := TexCache.get_textured_material(
				"grenade_mini", TexCache.TEX_METAL_HAZARD,
				Color(1.0, 0.28, 0.88), 0.35, 0.2, Vector3(1.2, 1.2, 1.2),
				Color(1.0, 0.42, 0.92), 1.35
			)
			_apply_mat_recursive(_mesh_pivot, mat)
	elif is_mega_bomb:
		blast_radius = 7.8 * radius_mult
		spin_speed = 7.2
		_base_scale = Vector3(1.85, 1.85, 1.85)
		if _mesh_pivot != null:
			_mesh_pivot.scale = _base_scale
			var mat := TexCache.get_textured_material(
				"grenade_mega", TexCache.TEX_METAL_HAZARD,
				Color(1.0, 0.25, 0.08), 0.32, 0.28, Vector3(0.9, 0.9, 0.9),
				Color(1.0, 0.42, 0.08), 1.4
			)
			_apply_mat_recursive(_mesh_pivot, mat)
	elif is_freeze_grenade:
		blast_radius = 5.4 * radius_mult
		spin_speed = 6.8
		_base_scale = Vector3(1.32, 1.32, 1.32)
		if _mesh_pivot != null:
			_mesh_pivot.scale = _base_scale
			var mat := TexCache.get_textured_material(
				"grenade_freeze", TexCache.TEX_ICE_SNOW,
				Color(0.55, 0.96, 1.0), 0.16, 0.15, Vector3(1.2, 1.2, 1.2),
				Color(0.20, 0.88, 1.0), 1.35
			)
			_apply_mat_recursive(_mesh_pivot, mat)
	elif is_cluster_fish:
		blast_radius = 4.3 * radius_mult
		spin_speed = 7.5
		_base_scale = Vector3(1.25, 1.25, 1.25)
		if _mesh_pivot != null:
			_mesh_pivot.scale = _base_scale
			var mat := TexCache.get_textured_material(
				"grenade_cluster", TexCache.TEX_METAL_HAZARD,
				Color(0.88, 0.20, 1.0), 0.32, 0.22, Vector3(1.1, 1.1, 1.1),
				Color(0.95, 0.30, 1.0), 1.2
			)
			_apply_mat_recursive(_mesh_pivot, mat)
	else:
		blast_radius = 4.3 * radius_mult
		var sdef := GameState.get_skin_def(GameState.selected_skin)
		spin_speed = float(sdef.get("grenade_spin", 6.5))
		_base_scale = Vector3.ONE
		if _mesh_pivot != null:
			_mesh_pivot.scale = _base_scale
			var tkey := str(sdef.get("grenade_tex", "metal"))
			var gtex: Texture2D = TexCache.TEX_METAL_HAZARD
			match tkey:
				"ice": gtex = TexCache.TEX_ICE_SNOW
				"rock": gtex = TexCache.TEX_VOLCANIC_ROCK
				"neon": gtex = TexCache.TEX_NEON_CIRCUIT
				"gear": gtex = TexCache.TEX_PENGUIN_GEAR
			var gmat := TexCache.get_textured_material(
				"grenade_skin_" + GameState.selected_skin, gtex,
				sdef.get("grenade_albedo", Color(1.0, 0.72, 0.28)) as Color,
				0.26, 0.36, Vector3(1.05, 1.05, 1.05),
				sdef.get("grenade_emission", Color.BLACK) as Color,
				float(sdef.get("grenade_emission_str", 0.4))
			)
			_apply_mat_recursive(_mesh_pivot, gmat)


func _apply_mat_recursive(node: Node, mat: Material) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_inside_tree():
		return
	if mat != null and (not is_instance_valid(mat) or not mat.get_rid().is_valid()):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override != mat:
			mi.material_override = mat
	for c in node.get_children():
		_apply_mat_recursive(c, mat)


func _physics_process(delta: float) -> void:
	if _exploded or GameState.phase != GameState.Phase.PLAYING:
		return

	_flight_t += delta
	velocity.y -= gravity_strength * delta
	global_position += velocity * delta

	if _mesh_pivot != null:
		if velocity.length_squared() > 0.1:
			var target_pt := global_position + velocity.normalized()
			if not target_pt.is_equal_approx(global_position):
				_mesh_pivot.look_at(target_pt, Vector3.UP)
		_mesh_pivot.rotate_object_local(Vector3.FORWARD, spin_speed * delta)
		var speed_stretch := clampf(velocity.length() / 55.0, 0.0, 0.24)
		var pulse := 1.0
		if is_mega_bomb or is_freeze_grenade or is_cluster_fish:
			pulse += sin(_flight_t * 20.0) * 0.08
		if _bounce_pop_t > 0.0:
			_bounce_pop_t = maxf(0.0, _bounce_pop_t - delta * 4.5)
			var b := sin(_bounce_pop_t * PI)
			pulse *= 1.0 + b * 0.30
			speed_stretch += b * 0.14
		var xz_s := pulse * (1.0 - speed_stretch * 0.45)
		var z_s := pulse * (1.0 + speed_stretch)
		_mesh_pivot.scale = Vector3(_base_scale.x * xz_s, _base_scale.y * xz_s, _base_scale.z * z_s)

	# Direct air/surface collision check against orcas, boss shards, mines, crates, and world features
	var gpos := global_position
	for orca in get_tree().get_nodes_in_group("orcas"):
		if is_instance_valid(orca) and orca.is_inside_tree():
			var hit_r_sq := 9.61 if orca.has_method("is_boss") and orca.is_boss() else 3.4225
			if gpos.distance_squared_to(orca.global_position + Vector3(0.0, 0.85, 0.0)) < hit_r_sq:
				_direct_hit_orca = true
				_is_airshot = (gpos.y > 1.30 or orca.global_position.y > 0.72)
				_explode()
				return

	for shard in get_tree().get_nodes_in_group("boss_shards"):
		if is_instance_valid(shard) and shard.is_inside_tree():
			if gpos.distance_squared_to(shard.global_position + Vector3(0.0, 0.9, 0.0)) < 4.84:
				_explode()
				return

	for mine in get_tree().get_nodes_in_group("ice_mines"):
		if is_instance_valid(mine) and mine.is_inside_tree():
			if gpos.distance_squared_to(mine.global_position + Vector3(0.0, 0.5, 0.0)) < 2.56:
				_explode()
				return

	for crate in get_tree().get_nodes_in_group("powerup_crates"):
		if is_instance_valid(crate) and crate.is_inside_tree():
			if gpos.distance_squared_to(crate.global_position + Vector3(0.0, 0.8, 0.0)) < 3.24:
				_explode()
				return

	# Check World Features: Ice Floe ricochet (Antarctic only)
	if not _bounced and velocity.y < 0.0 and gpos.y <= 1.35 and GameState.selected_world == GameState.WorldId.ANTARCTIC:
		for feat in get_tree().get_nodes_in_group("world_features"):
			if is_instance_valid(feat) and feat.is_inside_tree() and feat.feature_type == 0:
				var fdx: float = feat.global_position.x - gpos.x
				var fdz: float = feat.global_position.z - gpos.z
				if fdx * fdx + fdz * fdz < 6.76:
					_bounced = true
					_bounce_pop_t = 1.0
					velocity.y = absf(velocity.y) * 0.58 + 5.0
					velocity.x += randf_range(-2.2, 2.2)
					global_position.y = 1.4
					AudioManager.play_sfx("freeze", -5.0, 1.35, 1.55)
					GameState.popup_requested.emit(global_position + Vector3(0.0, 1.1, 0.0), "ICE BOUNCE!", Color(0.68, 0.96, 1.0), false)
					return

	# Water surface impact
	if global_position.y <= 0.2:
		global_position.y = 0.2
		_explode()


func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	detonated.emit(
		global_position,
		blast_radius,
		is_mega_bomb,
		is_mini_cluster,
		is_cluster_fish and not is_mini_cluster,
		is_freeze_grenade,
		_direct_hit_orca,
		_is_airshot
	)
	queue_free()
