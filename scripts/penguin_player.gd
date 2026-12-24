extends Node3D

signal grenade_thrown(start_pos: Vector3, velocity: Vector3, target_pos: Vector3, is_mega: bool, is_cluster: bool, is_freeze: bool)

@export var move_speed: float = 14.5
@export var ledge_limit_x: float = 9.6
@export var throw_cooldown: float = 0.46
@export var gravity_strength: float = 34.0

var aim_target: Vector3 = Vector3(0.0, 0.2, -16.0)
var touch_strafe_dir: float = 0.0

var _cooldown_timer: float = 0.0
var _throw_anim_t: float = 0.0
var _waddle_t: float = 0.0
var _celebrate_t: float = 0.0
var _flinch_t: float = 0.0
var _idle_t: float = 0.0
var _visual_root: Node3D
var _penguin_model: Node3D
var _hand_marker: Marker3D
var _skin_accessories: Node3D


func _ready() -> void:
	_visual_root = get_node_or_null("VisualRoot")
	if _visual_root != null:
		_penguin_model = _visual_root.get_node_or_null("PenguinModel")
		if _penguin_model != null:
			TexCache.enhance_model_with_texture(_penguin_model, TexCache.TEX_PENGUIN_GEAR, Vector3(0.9, 0.9, 0.9))
		_skin_accessories = Node3D.new()
		_skin_accessories.name = "SkinAccessories"
		_visual_root.add_child(_skin_accessories)
	_hand_marker = get_node_or_null("HandMarker")
	GameState.ledge_damaged_visual.connect(play_flinch)
	GameState.combo_celebrate_requested.connect(_on_combo_celebrate)
	GameState.skin_changed.connect(apply_skin)
	apply_skin(GameState.selected_skin)


func _on_combo_celebrate(_combo: int) -> void:
	play_celebration()


func play_celebration() -> void:
	_celebrate_t = 1.0


func play_flinch() -> void:
	_flinch_t = 1.0


func _set_model_material_recursive(node: Node, mat: Material) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_inside_tree():
		return
	if mat != null and (not is_instance_valid(mat) or not mat.get_rid().is_valid()):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override != mat:
			mi.material_override = mat
	for c in node.get_children():
		_set_model_material_recursive(c, mat)


func _make_acc_mat(cache_key: String, tex: Texture2D, albedo: Color, emission: Color = Color.BLACK, emission_str: float = 0.0, metallic: float = 0.1, roughness: float = 0.35) -> StandardMaterial3D:
	return TexCache.get_textured_material(
		cache_key, tex, albedo, roughness, metallic,
		Vector3(1.1, 1.1, 1.1), emission, emission_str
	)


func apply_skin(skin_id: String) -> void:
	if _penguin_model == null or _skin_accessories == null:
		return
	for c in _skin_accessories.get_children():
		_skin_accessories.remove_child(c)
		c.queue_free()

	match skin_id:
		"aviator":
			_set_model_material_recursive(_penguin_model, null)

		"commando":
			var body_mat := _make_acc_mat("skin_commando_body", TexCache.TEX_PENGUIN_GEAR, Color(0.82, 0.94, 0.98), Color(0.24, 0.78, 1.0), 0.16, 0.15, 0.38)
			_set_model_material_recursive(_penguin_model, body_mat)

			var beret := MeshInstance3D.new()
			var b_cyl := CylinderMesh.new()
			b_cyl.top_radius = 0.72
			b_cyl.bottom_radius = 0.66
			b_cyl.height = 0.28
			b_cyl.radial_segments = 10
			b_cyl.material = _make_acc_mat("skin_commando_beret", TexCache.TEX_PENGUIN_GEAR, Color(0.12, 0.42, 0.68), Color(0.24, 0.85, 1.0), 0.22)
			beret.mesh = b_cyl
			beret.position = Vector3(0.08, 2.38, 0.0)
			beret.rotation.z = -0.18
			_skin_accessories.add_child(beret)

			for side in [-1.0, 1.0]:
				var tank := MeshInstance3D.new()
				var tc := CylinderMesh.new()
				tc.top_radius = 0.20
				tc.bottom_radius = 0.20
				tc.height = 0.92
				tc.radial_segments = 8
				tc.material = _make_acc_mat("skin_commando_tank", TexCache.TEX_METAL_HAZARD, Color(0.22, 0.88, 1.0), Color(0.22, 0.92, 1.0), 0.75, 0.35, 0.2)
				tank.mesh = tc
				tank.position = Vector3(side * 0.28, 1.25, 0.68)
				_skin_accessories.add_child(tank)

		"magma":
			var body_mat := _make_acc_mat("skin_magma_body", TexCache.TEX_VOLCANIC_ROCK, Color(0.24, 0.16, 0.16), Color(1.0, 0.30, 0.04), 0.42, 0.32, 0.45)
			_set_model_material_recursive(_penguin_model, body_mat)

			var crest := MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cbox.size = Vector3(0.20, 0.62, 0.92)
			cbox.material = _make_acc_mat("skin_magma_crest", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.42, 0.08), Color(1.0, 0.38, 0.04), 1.35)
			crest.mesh = cbox
			crest.position = Vector3(0.0, 2.52, 0.0)
			_skin_accessories.add_child(crest)

			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.04
				hc.bottom_radius = 0.16
				hc.height = 0.65
				hc.radial_segments = 6
				hc.material = _make_acc_mat("skin_magma_horn", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.56, 0.12), Color(1.0, 0.42, 0.06), 0.95)
				horn.mesh = hc
				horn.position = Vector3(side * 0.58, 2.38, 0.05)
				horn.rotation.z = -side * 0.65
				_skin_accessories.add_child(horn)

				var pauldron := MeshInstance3D.new()
				var pm := SphereMesh.new()
				pm.radius = 0.34
				pm.height = 0.52
				pm.radial_segments = 8
				pm.rings = 6
				pm.material = _make_acc_mat("skin_magma_pauldron", TexCache.TEX_VOLCANIC_ROCK, Color(0.28, 0.15, 0.15), Color(1.0, 0.32, 0.04), 0.65, 0.4, 0.3)
				pauldron.mesh = pm
				pauldron.position = Vector3(side * 0.82, 1.48, 0.0)
				_skin_accessories.add_child(pauldron)

		"cyber":
			var body_mat := _make_acc_mat("skin_cyber_body", TexCache.TEX_NEON_CIRCUIT, Color(0.18, 0.24, 0.40), Color(0.14, 0.92, 1.0), 0.52, 0.55, 0.22)
			_set_model_material_recursive(_penguin_model, body_mat)

			var halo := MeshInstance3D.new()
			var hm := TorusMesh.new()
			hm.inner_radius = 0.68
			hm.outer_radius = 0.80
			hm.rings = 16
			hm.ring_segments = 6
			hm.material = _make_acc_mat("skin_cyber_halo", TexCache.TEX_NEON_CIRCUIT, Color(1.0, 0.22, 0.92), Color(1.0, 0.20, 0.90), 1.6)
			halo.mesh = hm
			halo.position = Vector3(0.0, 1.55, 0.72)
			halo.rotation.x = PI * 0.5
			_skin_accessories.add_child(halo)

			for side in [-1.0, 1.0]:
				var ant := MeshInstance3D.new()
				var ac := CylinderMesh.new()
				ac.top_radius = 0.04
				ac.bottom_radius = 0.07
				ac.height = 0.72
				ac.radial_segments = 6
				ac.material = _make_acc_mat("skin_cyber_ant", TexCache.TEX_METAL_HAZARD, Color(0.18, 0.98, 1.0), Color(0.18, 0.98, 1.0), 1.5)
				ant.mesh = ac
				ant.position = Vector3(side * 0.42, 2.55, 0.0)
				ant.rotation.z = -side * 0.30
				_skin_accessories.add_child(ant)

		"golden":
			var body_mat := _make_acc_mat("skin_golden_body", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.84, 0.20), Color(1.0, 0.76, 0.12), 0.48, 0.78, 0.18)
			_set_model_material_recursive(_penguin_model, body_mat)

			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.52
			cm.bottom_radius = 0.42
			cm.height = 0.42
			cm.radial_segments = 6
			cm.material = _make_acc_mat("skin_golden_crown", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.92, 0.28), Color(1.0, 0.84, 0.14), 1.1, 0.85, 0.15)
			crown.mesh = cm
			crown.position = Vector3(0.0, 2.48, 0.0)
			_skin_accessories.add_child(crown)

			var star := MeshInstance3D.new()
			var sm := PrismMesh.new()
			sm.size = Vector3(0.72, 0.72, 0.22)
			sm.material = _make_acc_mat("skin_golden_star", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.96, 0.45), Color(1.0, 0.88, 0.22), 1.25, 0.7, 0.18)
			star.mesh = sm
			star.position = Vector3(0.0, 1.38, 0.72)
			_skin_accessories.add_child(star)


func _process(delta: float) -> void:
	_idle_t += delta
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)

	var move_axis := 0.0
	if GameState.phase == GameState.Phase.PLAYING:
		move_axis = Input.get_axis("move_left", "move_right")
		if absf(touch_strafe_dir) > 0.01:
			move_axis = touch_strafe_dir

		if absf(move_axis) > 0.01:
			var max_x := 8.0 if GameState.selected_mode == GameState.GameMode.STORY else ledge_limit_x
			position.x = clampf(position.x + move_axis * move_speed * delta, -max_x, max_x)
			_waddle_t += delta * 15.5
		else:
			_waddle_t = lerpf(_waddle_t, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	if _visual_root == null:
		return

	var to_target := aim_target - global_position
	var desired_yaw := atan2(-to_target.x, -to_target.z)
	desired_yaw = clampf(desired_yaw, -0.88, 0.88)

	var is_moving := absf(move_axis) > 0.05
	var waddle_roll := sin(_waddle_t) * 0.22 if is_moving else sin(_idle_t * 2.4) * 0.03
	var waddle_hop := absf(sin(_waddle_t)) * 0.22 if is_moving else 0.0

	var pitch := 0.0
	var extra_yaw := 0.0
	var extra_y := 0.0
	var extra_x := 0.0
	var sy := 1.0 + sin(_idle_t * 3.0) * 0.025
	var sxz := 1.0 - sin(_idle_t * 3.0) * 0.012

	if _throw_anim_t > 0.0:
		_throw_anim_t = maxf(0.0, _throw_anim_t - delta * 5.6)
		var p := 1.0 - _throw_anim_t
		if p < 0.22:
			var w := p / 0.22
			pitch = w * 0.34
			sy = 1.0 - w * 0.16
			sxz = 1.0 + w * 0.12
		else:
			var f := (p - 0.22) / 0.78
			var swing := sin(f * PI)
			pitch = -swing * 0.52
			sy = 1.0 + swing * 0.22
			sxz = 1.0 - swing * 0.11
			extra_yaw += swing * 0.24

	if _celebrate_t > 0.0:
		_celebrate_t = maxf(0.0, _celebrate_t - delta * 1.9)
		var cp := 1.0 - _celebrate_t
		extra_y += sin(cp * PI) * 1.15
		extra_yaw += cp * TAU
		sy *= 1.0 + sin(cp * PI * 2.0) * 0.14

	if _flinch_t > 0.0:
		_flinch_t = maxf(0.0, _flinch_t - delta * 2.8)
		extra_x += sin(_flinch_t * 48.0) * 0.22 * _flinch_t
		pitch += 0.38 * _flinch_t
		sy *= 1.0 - 0.18 * _flinch_t
		sxz *= 1.0 + 0.15 * _flinch_t

	_visual_root.rotation.y = lerpf(_visual_root.rotation.y, desired_yaw, clampf(delta * 14.0, 0.0, 1.0)) + extra_yaw
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, waddle_roll - move_axis * 0.10, clampf(delta * 16.0, 0.0, 1.0))
	_visual_root.rotation.x = pitch
	_visual_root.position = Vector3(extra_x, waddle_hop + extra_y, 0.0)
	_visual_root.scale = Vector3(sxz, sy, sxz)


func get_throw_origin() -> Vector3:
	if _hand_marker != null:
		return _hand_marker.global_position
	return global_position + Vector3(0.45, 1.35, -0.3)


var _throw_counter: int = 0


func get_effective_gravity() -> float:
	var dmod := GameState.get_active_daily_modifier()
	var gmult := float(dmod.get("gravity_mult", 1.0)) if not dmod.is_empty() else 1.0
	return gravity_strength * gmult


func compute_arc_velocity(target: Vector3) -> Dictionary:
	var start := get_throw_origin()
	var delta_vec := target - start
	var horiz_dist := Vector2(delta_vec.x, delta_vec.z).length()
	var eff_grav := get_effective_gravity()
	var grav_time_mult := 1.24 if eff_grav < gravity_strength * 0.8 else 1.0
	var flight_time := clampf((0.46 + horiz_dist * 0.023) * grav_time_mult, 0.44, 1.85)
	var vx := delta_vec.x / flight_time
	var vz := delta_vec.z / flight_time
	var vy := (delta_vec.y + 0.5 * eff_grav * flight_time * flight_time) / flight_time
	return {
		"start": start,
		"velocity": Vector3(vx, vy, vz),
		"flight_time": flight_time,
		"gravity": eff_grav,
	}


var _empty_sfx_cd: float = 0.0


func can_throw() -> bool:
	return GameState.phase == GameState.Phase.PLAYING and _cooldown_timer <= 0.0 and GameState.can_consume_fish()


func try_throw(target: Vector3) -> bool:
	if GameState.phase != GameState.Phase.PLAYING or _cooldown_timer > 0.0:
		return false
	if not GameState.consume_fish():
		var now_ms := float(Time.get_ticks_msec()) * 0.001
		if now_ms >= _empty_sfx_cd:
			_empty_sfx_cd = now_ms + 0.32
			AudioManager.play_sfx("click", -4.5, 0.56, 0.64)
			var msg := "RELOADING!" if GameState.fish_reloading else ("OUT OF FISH!" if GameState.fish_reserve <= 0 else "PRESS R TO RELOAD!")
			GameState.popup_requested.emit(global_position + Vector3(0.0, 2.8, 0.0), msg, Color(1.0, 0.34, 0.28), false)
		return false
	aim_target = target
	_cooldown_timer = GameState.get_throw_cooldown()
	_throw_anim_t = 1.0
	_throw_counter += 1

	var is_mega := GameState.consume_mega_bomb()
	var is_freeze := (not is_mega) and GameState.consume_freeze_grenade()
	var dmod := GameState.get_active_daily_modifier()
	if not is_mega and not is_freeze and not dmod.is_empty():
		var auto_frz := int(dmod.get("auto_freeze_every", 0))
		if auto_frz > 0 and (_throw_counter % auto_frz == 0):
			is_freeze = true

	var is_multi := GameState.is_multi_throw_active()
	var is_triple := GameState.is_triple_fish_active()
	var is_cluster := GameState.is_cluster_fish_active()

	if is_mega:
		AudioManager.play_sfx("throw", -1.5, 0.72, 0.84)
	elif is_freeze:
		AudioManager.play_sfx("throw", -2.5, 1.18, 1.32)
	else:
		AudioManager.play_sfx("throw", -4.0, 0.94, 1.14)

	if is_multi:
		var offsets: Array[Vector3] = [
			Vector3(-6.2, 0.0, -1.6),
			Vector3(-3.1, 0.0, -0.6),
			Vector3.ZERO,
			Vector3(3.1, 0.0, -0.6),
			Vector3(6.2, 0.0, -1.6),
		]
		for off: Vector3 in offsets:
			var t_pos := target + off
			t_pos.x = clampf(t_pos.x, -25.5, 25.5)
			var arc: Dictionary = compute_arc_velocity(t_pos)
			grenade_thrown.emit(arc["start"], arc["velocity"], t_pos, is_mega, is_cluster, is_freeze)
	elif is_triple:
		var offsets: Array[Vector3] = [
			Vector3(-3.8, 0.0, -0.8),
			Vector3.ZERO,
			Vector3(3.8, 0.0, -0.8),
		]
		for off: Vector3 in offsets:
			var t_pos := target + off
			t_pos.x = clampf(t_pos.x, -25.5, 25.5)
			var arc: Dictionary = compute_arc_velocity(t_pos)
			grenade_thrown.emit(arc["start"], arc["velocity"], t_pos, is_mega, is_cluster, is_freeze)
	else:
		var arc: Dictionary = compute_arc_velocity(target)
		grenade_thrown.emit(arc["start"], arc["velocity"], target, is_mega, is_cluster, is_freeze)
	return true
