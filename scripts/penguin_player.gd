extends Node3D

signal grenade_thrown(start_pos: Vector3, velocity: Vector3, target_pos: Vector3, is_mega: bool, is_cluster: bool, is_freeze: bool)

const HELD_FISH_SCENE: PackedScene = preload("res://assets/models/fish_grenade.glb")

@export var move_speed: float = 14.5
@export var ledge_limit_x: float = 9.6
@export var throw_cooldown: float = 0.46
@export var gravity_strength: float = 34.0

var aim_target: Vector3 = Vector3(0.0, 0.2, -16.0)
var touch_strafe_dir: float = 0.0
var is_holding_aim: bool = false

var _cooldown_timer: float = 0.0
var _throw_anim_t: float = 0.0
var _aim_hold_blend: float = 0.0
var _throw_power_mult: float = 1.0
var _waddle_t: float = 0.0
var _celebrate_t: float = 0.0
var _flinch_t: float = 0.0
var _reload_done_t: float = 0.0
var _reload_perfect: bool = false
var _empty_t: float = 0.0
var _held_fish_pop_t: float = 0.0
var _held_fish_base_pos: Vector3 = Vector3(0.62, 1.28, -0.38)
var _idle_t: float = 0.0
var _visual_root: Node3D
var _penguin_model: Node3D
var _held_fish: Node3D
var _held_fish_mat_key: String = ""
var _hand_marker: Marker3D
var _skin_accessories: Node3D
var _aim_pitch_smooth: float = 0.0


func _ready() -> void:
	_visual_root = get_node_or_null("VisualRoot")
	if _visual_root != null:
		_penguin_model = _visual_root.get_node_or_null("PenguinModel")
		if _penguin_model != null:
			TexCache.enhance_model_with_texture(_penguin_model, TexCache.TEX_PENGUIN_GEAR, Vector3(0.9, 0.9, 0.9))
		_skin_accessories = Node3D.new()
		_skin_accessories.name = "SkinAccessories"
		_visual_root.add_child(_skin_accessories)
		_held_fish = HELD_FISH_SCENE.instantiate() as Node3D
		if _held_fish != null:
			_held_fish.name = "HeldFish"
			_held_fish.position = _held_fish_base_pos
			_held_fish.scale = Vector3(0.85, 0.85, 0.85)
			TexCache.disable_shadows_recursive(_held_fish)
			_visual_root.add_child(_held_fish)
	_hand_marker = get_node_or_null("HandMarker")
	GameState.ledge_damaged_visual.connect(play_flinch)
	GameState.combo_celebrate_requested.connect(_on_combo_celebrate)
	GameState.skin_changed.connect(apply_skin)
	GameState.reload_started.connect(_on_reload_started)
	GameState.reload_completed.connect(_on_reload_completed)
	apply_skin(GameState.selected_skin)


func _on_reload_started() -> void:
	_held_fish_pop_t = 0.0


func _on_reload_completed(perfect: bool) -> void:
	_reload_done_t = 1.0
	_reload_perfect = perfect
	_held_fish_pop_t = 1.0
	if perfect:
		GameState.popup_requested.emit(global_position + Vector3(0.0, 3.0, 0.0), "PERFECT RELOAD! +2 FISH", Color(1.0, 0.92, 0.24), true)
		play_celebration()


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


func _update_held_fish_material(key: String) -> void:
	if _held_fish == null or _held_fish_mat_key == key:
		return
	_held_fish_mat_key = key
	match key:
		"mega":
			_set_model_material_recursive(_held_fish, TexCache.get_textured_material(
				"grenade_mega", TexCache.TEX_METAL_HAZARD,
				Color(1.0, 0.25, 0.08), 0.32, 0.28, Vector3(0.9, 0.9, 0.9),
				Color(1.0, 0.42, 0.08), 1.4
			))
		"freeze":
			_set_model_material_recursive(_held_fish, TexCache.get_textured_material(
				"grenade_freeze", TexCache.TEX_ICE_SNOW,
				Color(0.55, 0.96, 1.0), 0.16, 0.15, Vector3(1.2, 1.2, 1.2),
				Color(0.20, 0.88, 1.0), 1.35
			))
		"cluster":
			_set_model_material_recursive(_held_fish, TexCache.get_textured_material(
				"grenade_cluster", TexCache.TEX_METAL_HAZARD,
				Color(0.88, 0.20, 1.0), 0.32, 0.22, Vector3(1.1, 1.1, 1.1),
				Color(0.95, 0.30, 1.0), 1.2
			))
		"sweet":
			_set_model_material_recursive(_held_fish, TexCache.get_textured_material(
				"grenade_sweet", TexCache.TEX_METAL_HAZARD,
				Color(1.0, 0.92, 0.28), 0.20, 0.45, Vector3(1.0, 1.0, 1.0),
				Color(1.0, 0.88, 0.20), 1.55
			))
		_:
			_set_model_material_recursive(_held_fish, null)


static func _set_mat_rec_static(node: Node, mat: Material) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion():
		return
	if mat != null and (not is_instance_valid(mat) or not mat.get_rid().is_valid()):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override != mat:
			mi.material_override = mat
	for c in node.get_children():
		_set_mat_rec_static(c, mat)


static func _make_acc_mat_static(cache_key: String, tex: Texture2D, albedo: Color, emission: Color = Color.BLACK, emission_str: float = 0.0, metallic: float = 0.1, roughness: float = 0.35) -> StandardMaterial3D:
	return TexCache.get_textured_material(
		cache_key, tex, albedo, roughness, metallic,
		Vector3(1.1, 1.1, 1.1), emission, emission_str
	)


func apply_skin(skin_id: String) -> void:
	apply_skin_to(_penguin_model, _skin_accessories, skin_id)


static func apply_skin_to(penguin_model: Node3D, skin_accessories: Node3D, skin_id: String) -> void:
	if penguin_model == null or skin_accessories == null:
		return
	for c in skin_accessories.get_children():
		skin_accessories.remove_child(c)
		c.queue_free()

	match skin_id:
		"aviator":
			_set_mat_rec_static(penguin_model, null)

		"commando":
			var body_mat := _make_acc_mat_static("skin_commando_body", TexCache.TEX_PENGUIN_GEAR, Color(0.82, 0.94, 0.98), Color(0.24, 0.78, 1.0), 0.16, 0.15, 0.38)
			_set_mat_rec_static(penguin_model, body_mat)

			var beret := MeshInstance3D.new()
			var b_cyl := CylinderMesh.new()
			b_cyl.top_radius = 0.72
			b_cyl.bottom_radius = 0.66
			b_cyl.height = 0.28
			b_cyl.radial_segments = 10
			b_cyl.material = _make_acc_mat_static("skin_commando_beret", TexCache.TEX_PENGUIN_GEAR, Color(0.12, 0.42, 0.68), Color(0.24, 0.85, 1.0), 0.22)
			beret.mesh = b_cyl
			beret.position = Vector3(0.08, 2.38, 0.0)
			beret.rotation.z = -0.18
			skin_accessories.add_child(beret)

			for side in [-1.0, 1.0]:
				var tank := MeshInstance3D.new()
				var tc := CylinderMesh.new()
				tc.top_radius = 0.20
				tc.bottom_radius = 0.20
				tc.height = 0.92
				tc.radial_segments = 8
				tc.material = _make_acc_mat_static("skin_commando_tank", TexCache.TEX_METAL_HAZARD, Color(0.22, 0.88, 1.0), Color(0.22, 0.92, 1.0), 0.75, 0.35, 0.2)
				tank.mesh = tc
				tank.position = Vector3(side * 0.28, 1.25, 0.68)
				skin_accessories.add_child(tank)

		"viking":
			var body_mat := _make_acc_mat_static("skin_viking_body", TexCache.TEX_ICE_SNOW, Color(0.56, 0.70, 0.86), Color(0.22, 0.44, 0.72), 0.14, 0.38, 0.42)
			_set_mat_rec_static(penguin_model, body_mat)

			var helm := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.68
			hm.height = 0.78
			hm.is_hemisphere = true
			hm.radial_segments = 10
			hm.rings = 5
			hm.material = _make_acc_mat_static("skin_viking_helm", TexCache.TEX_METAL_HAZARD, Color(0.68, 0.76, 0.84), Color(0.25, 0.45, 0.65), 0.18, 0.65, 0.28)
			helm.mesh = hm
			helm.position = Vector3(0.0, 2.26, 0.0)
			skin_accessories.add_child(helm)

			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.05
				hc.bottom_radius = 0.18
				hc.height = 0.82
				hc.radial_segments = 6
				hc.material = _make_acc_mat_static("skin_viking_horn", TexCache.TEX_ICE_SNOW, Color(0.96, 0.92, 0.80), Color(0.8, 0.75, 0.55), 0.15, 0.1, 0.4)
				horn.mesh = hc
				horn.position = Vector3(side * 0.66, 2.48, 0.04)
				horn.rotation.z = -side * 0.92
				skin_accessories.add_child(horn)

				var pld := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(0.46, 0.38, 0.58)
				pm.material = _make_acc_mat_static("skin_viking_pld", TexCache.TEX_ICE_SNOW, Color(0.88, 0.94, 1.0), Color(0.32, 0.72, 1.0), 0.22, 0.2, 0.45)
				pld.mesh = pm
				pld.position = Vector3(side * 0.84, 1.48, 0.0)
				skin_accessories.add_child(pld)

		"ninja":
			var body_mat := _make_acc_mat_static("skin_ninja_body", TexCache.TEX_PENGUIN_GEAR, Color(0.14, 0.15, 0.22), Color(0.12, 0.04, 0.08), 0.15, 0.35, 0.35)
			_set_mat_rec_static(penguin_model, body_mat)

			var band := MeshInstance3D.new()
			var bm := TorusMesh.new()
			bm.inner_radius = 0.52
			bm.outer_radius = 0.66
			bm.rings = 14
			bm.ring_segments = 6
			bm.material = _make_acc_mat_static("skin_ninja_band", TexCache.TEX_METAL_HAZARD, Color(0.98, 0.16, 0.24), Color(1.0, 0.18, 0.28), 1.1)
			band.mesh = bm
			band.position = Vector3(0.0, 2.24, 0.0)
			skin_accessories.add_child(band)

			for side in [-1.0, 1.0]:
				var blade := MeshInstance3D.new()
				var bl := BoxMesh.new()
				bl.size = Vector3(0.10, 1.55, 0.18)
				bl.material = _make_acc_mat_static("skin_ninja_blade", TexCache.TEX_METAL_HAZARD, Color(0.84, 0.92, 1.0), Color(1.0, 0.26, 0.34), 0.55, 0.85, 0.18)
				blade.mesh = bl
				blade.position = Vector3(side * 0.24, 1.42, 0.68)
				blade.rotation.z = side * 0.42
				skin_accessories.add_child(blade)

		"magma":
			var body_mat := _make_acc_mat_static("skin_magma_body", TexCache.TEX_VOLCANIC_ROCK, Color(0.24, 0.16, 0.16), Color(1.0, 0.30, 0.04), 0.42, 0.32, 0.45)
			_set_mat_rec_static(penguin_model, body_mat)

			var crest := MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cbox.size = Vector3(0.20, 0.62, 0.92)
			cbox.material = _make_acc_mat_static("skin_magma_crest", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.42, 0.08), Color(1.0, 0.38, 0.04), 1.35)
			crest.mesh = cbox
			crest.position = Vector3(0.0, 2.52, 0.0)
			skin_accessories.add_child(crest)

			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.04
				hc.bottom_radius = 0.16
				hc.height = 0.65
				hc.radial_segments = 6
				hc.material = _make_acc_mat_static("skin_magma_horn", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.56, 0.12), Color(1.0, 0.42, 0.06), 0.95)
				horn.mesh = hc
				horn.position = Vector3(side * 0.58, 2.38, 0.05)
				horn.rotation.z = -side * 0.65
				skin_accessories.add_child(horn)

				var pauldron := MeshInstance3D.new()
				var pm := SphereMesh.new()
				pm.radius = 0.34
				pm.height = 0.52
				pm.radial_segments = 8
				pm.rings = 5
				pm.material = _make_acc_mat_static("skin_magma_pauldron", TexCache.TEX_VOLCANIC_ROCK, Color(0.28, 0.15, 0.15), Color(1.0, 0.32, 0.04), 0.65, 0.4, 0.3)
				pauldron.mesh = pm
				pauldron.position = Vector3(side * 0.82, 1.48, 0.0)
				skin_accessories.add_child(pauldron)

		"cyber":
			var body_mat := _make_acc_mat_static("skin_cyber_body", TexCache.TEX_NEON_CIRCUIT, Color(0.18, 0.24, 0.40), Color(0.14, 0.92, 1.0), 0.52, 0.55, 0.22)
			_set_mat_rec_static(penguin_model, body_mat)

			var halo := MeshInstance3D.new()
			var hm := TorusMesh.new()
			hm.inner_radius = 0.68
			hm.outer_radius = 0.80
			hm.rings = 14
			hm.ring_segments = 6
			hm.material = _make_acc_mat_static("skin_cyber_halo", TexCache.TEX_NEON_CIRCUIT, Color(1.0, 0.22, 0.92), Color(1.0, 0.20, 0.90), 1.6)
			halo.mesh = hm
			halo.position = Vector3(0.0, 1.55, 0.72)
			halo.rotation.x = PI * 0.5
			skin_accessories.add_child(halo)

			for side in [-1.0, 1.0]:
				var ant := MeshInstance3D.new()
				var ac := CylinderMesh.new()
				ac.top_radius = 0.04
				ac.bottom_radius = 0.07
				ac.height = 0.72
				ac.radial_segments = 6
				ac.material = _make_acc_mat_static("skin_cyber_ant", TexCache.TEX_METAL_HAZARD, Color(0.18, 0.98, 1.0), Color(0.18, 0.98, 1.0), 1.5)
				ant.mesh = ac
				ant.position = Vector3(side * 0.42, 2.55, 0.0)
				ant.rotation.z = -side * 0.30
				skin_accessories.add_child(ant)

		"starlight":
			var body_mat := _make_acc_mat_static("skin_starlight_body", TexCache.TEX_NEON_CIRCUIT, Color(0.24, 0.32, 0.78), Color(0.46, 0.58, 1.0), 0.55, 0.45, 0.22)
			_set_mat_rec_static(penguin_model, body_mat)

			var ring := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 0.95
			rm.outer_radius = 1.12
			rm.rings = 16
			rm.ring_segments = 5
			rm.material = _make_acc_mat_static("skin_starlight_ring", TexCache.TEX_ICE_SNOW, Color(0.76, 0.88, 1.0), Color(0.55, 0.78, 1.0), 1.45)
			ring.mesh = rm
			ring.position = Vector3(0.0, 1.45, 0.0)
			ring.rotation.x = 0.35
			skin_accessories.add_child(ring)

			var pack := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.78, 0.92, 0.44)
			pm.material = _make_acc_mat_static("skin_starlight_pack", TexCache.TEX_METAL_HAZARD, Color(0.92, 0.96, 1.0), Color(0.68, 0.46, 1.0), 0.85, 0.4, 0.25)
			pack.mesh = pm
			pack.position = Vector3(0.0, 1.32, 0.66)
			skin_accessories.add_child(pack)

		"golden":
			var body_mat := _make_acc_mat_static("skin_golden_body", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.84, 0.20), Color(1.0, 0.76, 0.12), 0.48, 0.78, 0.18)
			_set_mat_rec_static(penguin_model, body_mat)

			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.52
			cm.bottom_radius = 0.42
			cm.height = 0.42
			cm.radial_segments = 6
			cm.material = _make_acc_mat_static("skin_golden_crown", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.92, 0.28), Color(1.0, 0.84, 0.14), 1.1, 0.85, 0.15)
			crown.mesh = cm
			crown.position = Vector3(0.0, 2.48, 0.0)
			skin_accessories.add_child(crown)

			var star := MeshInstance3D.new()
			var sm := PrismMesh.new()
			sm.size = Vector3(0.72, 0.72, 0.22)
			sm.material = _make_acc_mat_static("skin_golden_star", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.96, 0.45), Color(1.0, 0.88, 0.22), 1.25, 0.7, 0.18)
			star.mesh = sm
			star.position = Vector3(0.0, 1.38, 0.72)
			skin_accessories.add_child(star)

		"emperor":
			var body_mat := _make_acc_mat_static("skin_emperor_body", TexCache.TEX_ICE_SNOW, Color(0.10, 0.42, 0.78), Color(0.24, 0.94, 0.86), 0.48, 0.72, 0.18)
			_set_mat_rec_static(penguin_model, body_mat)

			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.62
			cm.bottom_radius = 0.44
			cm.height = 0.56
			cm.radial_segments = 8
			cm.material = _make_acc_mat_static("skin_emperor_crown", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.88, 0.24), Color(1.0, 0.82, 0.16), 1.35, 0.9, 0.12)
			crown.mesh = cm
			crown.position = Vector3(0.0, 2.52, 0.0)
			skin_accessories.add_child(crown)

			var gem := MeshInstance3D.new()
			var gm := SphereMesh.new()
			gm.radius = 0.22
			gm.height = 0.44
			gm.radial_segments = 8
			gm.rings = 5
			gm.material = _make_acc_mat_static("skin_emperor_gem", TexCache.TEX_ICE_SNOW, Color(0.32, 1.0, 0.92), Color(0.28, 1.0, 0.90), 2.0)
			gem.mesh = gm
			gem.position = Vector3(0.0, 2.95, 0.0)
			skin_accessories.add_child(gem)

			var halo := MeshInstance3D.new()
			var hm := TorusMesh.new()
			hm.inner_radius = 0.78
			hm.outer_radius = 0.92
			hm.rings = 16
			hm.ring_segments = 5
			hm.material = _make_acc_mat_static("skin_emperor_halo", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.92, 0.30), Color(0.32, 1.0, 0.92), 1.55)
			halo.mesh = hm
			halo.position = Vector3(0.0, 2.55, 0.0)
			skin_accessories.add_child(halo)
			TexCache.disable_shadows_recursive(skin_accessories)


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

	var target_aim_pitch := clampf((-aim_target.z - 16.0) / 48.0, -0.06, 0.14)
	_aim_pitch_smooth = lerpf(_aim_pitch_smooth, target_aim_pitch, clampf(delta * 8.0, 0.0, 1.0))

	var pitch := -_aim_pitch_smooth if GameState.phase == GameState.Phase.PLAYING else 0.0
	var extra_yaw := 0.0
	var extra_roll := 0.0
	var extra_y := 0.0
	var extra_x := 0.0
	var extra_z := 0.0
	var sy := 1.0 + sin(_idle_t * 3.0) * 0.025
	var sxz := 1.0 - sin(_idle_t * 3.0) * 0.012

	var want_windup := is_holding_aim and GameState.phase == GameState.Phase.PLAYING and (not GameState.fish_reloading) and GameState.fish_in_mag > 0 and _throw_anim_t <= 0.0
	_aim_hold_blend = lerpf(_aim_hold_blend, 1.0 if want_windup else 0.0, clampf(delta * 10.0, 0.0, 1.0))
	if _aim_hold_blend > 0.005:
		pitch += _aim_hold_blend * 0.26
		extra_yaw -= _aim_hold_blend * 0.24
		extra_z += _aim_hold_blend * 0.14
		sy *= 1.0 - _aim_hold_blend * 0.10
		sxz *= 1.0 + _aim_hold_blend * 0.08

	if _throw_anim_t > 0.0:
		_throw_anim_t = maxf(0.0, _throw_anim_t - delta * 5.8)
		var p := 1.0 - _throw_anim_t
		if p < 0.20:
			var w := p / 0.20
			pitch += w * 0.42 * _throw_power_mult
			extra_yaw -= w * 0.32 * _throw_power_mult
			extra_z += w * 0.16
			sy = 1.0 - w * 0.20
			sxz = 1.0 + w * 0.14
		else:
			var f := (p - 0.20) / 0.80
			var swing := sin(f * PI)
			pitch -= swing * 0.62 * _throw_power_mult
			sy = 1.0 + swing * 0.26
			sxz = 1.0 - swing * 0.13
			extra_yaw += swing * 0.34
			extra_z -= swing * 0.34 * _throw_power_mult

	if GameState.fish_reloading:
		var rp := 1.0 - clampf(GameState._fish_reload_timer / GameState.FISH_RELOAD_TIME, 0.0, 1.0)
		var dip := sin(rp * PI)
		extra_y -= dip * 0.28
		pitch += dip * 0.36
		var rummage := sin(rp * TAU * 3.0) * 0.22 * (1.0 - rp * 0.35)
		extra_yaw += rummage
		extra_roll += rummage * 0.85
		sy *= 1.0 - dip * 0.12
		sxz *= 1.0 + dip * 0.08
		if _held_fish != null:
			_held_fish.visible = true
			var can_sweet := (not GameState.reload_active_attempted) and rp >= GameState.RELOAD_SWEET_MIN and rp <= GameState.RELOAD_SWEET_MAX
			_update_held_fish_material("sweet" if can_sweet else "normal")
			var arc_y := _held_fish_base_pos.y + sin(rp * PI) * 1.45
			var arc_x := _held_fish_base_pos.x * (1.0 - rp * 0.55) + sin(rp * TAU * 2.0) * 0.14
			_held_fish.position = Vector3(arc_x, arc_y, _held_fish_base_pos.z)
			_held_fish.rotation.x += delta * 18.0
			_held_fish.rotation.z = sin(rp * PI) * 0.45
			var fs := (0.96 if can_sweet else 0.82) + sin(rp * PI) * 0.22
			_held_fish.scale = Vector3(fs, fs, fs)
	elif _held_fish != null:
		var has_fish := GameState.fish_in_mag > 0 or GameState.phase != GameState.Phase.PLAYING
		_held_fish.visible = has_fish
		if has_fish:
			if _held_fish_pop_t > 0.0:
				_held_fish_pop_t = maxf(0.0, _held_fish_pop_t - delta * 4.5)
			var is_mega_ready := GameState.mega_bomb_charges > 0
			var is_freeze_ready := (not is_mega_ready) and GameState.freeze_grenade_charges > 0
			var is_cluster_ready := (not is_mega_ready) and (not is_freeze_ready) and GameState.is_cluster_fish_active()
			var mat_key := "mega" if is_mega_ready else ("freeze" if is_freeze_ready else ("cluster" if is_cluster_ready else "normal"))
			_update_held_fish_material(mat_key)
			var base_fs := 1.18 if is_mega_ready else (0.98 if is_freeze_ready else (0.95 if is_cluster_ready else 0.85))
			var pop_s := sin(_held_fish_pop_t * PI) * 0.36
			var aim_s := _aim_hold_blend * 0.14
			var fs := base_fs + pop_s + aim_s + (sin(_idle_t * 9.0) * 0.06 if (is_mega_ready or is_freeze_ready or is_cluster_ready) else 0.0)
			var hold_off := Vector3(0.08 * _aim_hold_blend, 0.18 * _aim_hold_blend, 0.24 * _aim_hold_blend)
			_held_fish.position = _held_fish_base_pos + hold_off + Vector3(0.0, sin(_idle_t * 3.8) * 0.05, 0.0)
			_held_fish.rotation.x = lerpf(_held_fish.rotation.x, 0.18 + _aim_hold_blend * 0.35 + sin(_idle_t * 3.0) * 0.08, clampf(delta * 12.0, 0.0, 1.0))
			_held_fish.rotation.z = lerpf(_held_fish.rotation.z, -0.20, clampf(delta * 12.0, 0.0, 1.0))
			_held_fish.scale = Vector3(fs, fs, fs)

	if _reload_done_t > 0.0:
		_reload_done_t = maxf(0.0, _reload_done_t - delta * 4.2)
		var dp := 1.0 - _reload_done_t
		var hop := sin(dp * PI)
		var boost := 1.55 if _reload_perfect else 1.0
		extra_y += hop * 0.38 * boost
		sy *= 1.0 + hop * 0.16 * boost
		sxz *= 1.0 - hop * 0.09 * boost

	if _empty_t > 0.0:
		_empty_t = maxf(0.0, _empty_t - delta * 3.6)
		extra_yaw += sin(_empty_t * 50.0) * 0.28 * _empty_t
		sy *= 1.0 - 0.10 * _empty_t
		sxz *= 1.0 + 0.08 * _empty_t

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
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, waddle_roll - move_axis * 0.10, clampf(delta * 16.0, 0.0, 1.0)) + extra_roll
	_visual_root.rotation.x = pitch
	_visual_root.position = Vector3(extra_x, waddle_hop + extra_y, extra_z)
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
	var flight_time := clampf((0.62 + horiz_dist * 0.026) * grav_time_mult, 0.62, 2.05)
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
		if not GameState.fish_reloading:
			_empty_t = 1.0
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
	_held_fish_pop_t = 0.85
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
	_throw_power_mult = 1.28 if is_mega else (1.12 if (is_freeze or is_multi) else 1.0)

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
