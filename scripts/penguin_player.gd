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
var _skin_anim_t: float = 0.0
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
			_set_model_material_recursive(_held_fish, get_skin_grenade_material(GameState.selected_skin))


static func _tex_from_key(key: String) -> Texture2D:
	match key:
		"ice":
			return TexCache.TEX_ICE_SNOW
		"rock":
			return TexCache.TEX_VOLCANIC_ROCK
		"neon":
			return TexCache.TEX_NEON_CIRCUIT
		"gear":
			return TexCache.TEX_PENGUIN_GEAR
		_:
			return TexCache.TEX_METAL_HAZARD


static func get_skin_grenade_material(skin_id: String) -> StandardMaterial3D:
	var def := GameState.get_skin_def(skin_id)
	var tex_key := str(def.get("grenade_tex", "metal"))
	var albedo: Color = def.get("grenade_albedo", Color(1.0, 0.72, 0.28)) as Color
	var emiss: Color = def.get("grenade_emission", Color.BLACK) as Color
	var emiss_str := float(def.get("grenade_emission_str", 0.4))
	return TexCache.get_textured_material(
		"grenade_skin_" + skin_id,
		_tex_from_key(tex_key),
		albedo, 0.26, 0.36, Vector3(1.05, 1.05, 1.05),
		emiss, emiss_str
	)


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
	_held_fish_mat_key = ""


static func apply_skin_to(penguin_model: Node3D, skin_accessories: Node3D, skin_id: String) -> void:
	if penguin_model == null or skin_accessories == null:
		return
	for c in skin_accessories.get_children():
		skin_accessories.remove_child(c)
		c.queue_free()

	match skin_id:
		"aviator":
			_set_mat_rec_static(penguin_model, null)

			# Brass wing-pack & spinning tail propeller
			var pack := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.56, 0.50, 0.26)
			pm.material = _make_acc_mat_static("skin_aviator_pack", TexCache.TEX_METAL_HAZARD, Color(0.54, 0.34, 0.16), Color(0.92, 0.56, 0.16), 0.22, 0.65, 0.30)
			pack.mesh = pm
			pack.position = Vector3(0.0, 1.38, 0.64)
			skin_accessories.add_child(pack)

			var prop_hub := Node3D.new()
			prop_hub.name = "PropHub"
			prop_hub.position = Vector3(0.0, 1.38, 0.82)
			var b_mat := _make_acc_mat_static("skin_aviator_prop", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.82, 0.26), Color(1.0, 0.72, 0.18), 0.45, 0.85, 0.18)
			for rot_z in [0.0, PI * 0.5]:
				var blade := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(1.18, 0.13, 0.06)
				bm.material = b_mat
				blade.mesh = bm
				blade.rotation.z = rot_z
				prop_hub.add_child(blade)
			var cap := MeshInstance3D.new()
			var cm := SphereMesh.new()
			cm.radius = 0.12
			cm.height = 0.24
			cm.radial_segments = 8
			cm.rings = 4
			cm.material = b_mat
			cap.mesh = cm
			prop_hub.add_child(cap)
			skin_accessories.add_child(prop_hub)

			# Fluttering red aviator scarf tail
			var scarf_pivot := Node3D.new()
			scarf_pivot.name = "ScarfTail"
			scarf_pivot.position = Vector3(0.24, 1.66, 0.48)
			var sc_mat := _make_acc_mat_static("skin_aviator_scarf", TexCache.TEX_PENGUIN_GEAR, Color(0.94, 0.20, 0.20), Color(0.96, 0.26, 0.20), 0.35, 0.05, 0.45)
			var sc := MeshInstance3D.new()
			var scm := BoxMesh.new()
			scm.size = Vector3(0.26, 0.12, 0.96)
			scm.material = sc_mat
			sc.mesh = scm
			sc.position = Vector3(0.0, -0.06, 0.46)
			scarf_pivot.add_child(sc)
			var sc_tip := MeshInstance3D.new()
			var sctm := BoxMesh.new()
			sctm.size = Vector3(0.22, 0.10, 0.48)
			sctm.material = sc_mat
			sc_tip.mesh = sctm
			sc_tip.position = Vector3(0.04, -0.14, 1.02)
			scarf_pivot.add_child(sc_tip)
			skin_accessories.add_child(scarf_pivot)

		"commando":
			var body_mat := _make_acc_mat_static("skin_commando_body", TexCache.TEX_PENGUIN_GEAR, Color(0.82, 0.94, 0.98), Color(0.24, 0.78, 1.0), 0.18, 0.18, 0.36)
			_set_mat_rec_static(penguin_model, body_mat)

			var beret := MeshInstance3D.new()
			var b_cyl := CylinderMesh.new()
			b_cyl.top_radius = 0.72
			b_cyl.bottom_radius = 0.66
			b_cyl.height = 0.28
			b_cyl.radial_segments = 10
			b_cyl.material = _make_acc_mat_static("skin_commando_beret", TexCache.TEX_PENGUIN_GEAR, Color(0.12, 0.42, 0.68), Color(0.24, 0.85, 1.0), 0.26)
			beret.mesh = b_cyl
			beret.position = Vector3(0.08, 2.38, 0.0)
			beret.rotation.z = -0.18
			skin_accessories.add_child(beret)

			# Glowing cyan tactical visor strip
			var visor := MeshInstance3D.new()
			var vm := BoxMesh.new()
			vm.size = Vector3(0.88, 0.18, 0.16)
			vm.material = _make_acc_mat_static("skin_commando_visor", TexCache.TEX_NEON_CIRCUIT, Color(0.24, 0.96, 1.0), Color(0.22, 0.94, 1.0), 1.45, 0.5, 0.12)
			visor.mesh = vm
			visor.position = Vector3(0.0, 2.02, -0.56)
			skin_accessories.add_child(visor)

			# Twin cryo-tanks with pulsing coolant orbs
			var tank_mat := _make_acc_mat_static("skin_commando_tank", TexCache.TEX_METAL_HAZARD, Color(0.22, 0.88, 1.0), Color(0.22, 0.92, 1.0), 0.82, 0.38, 0.2)
			for i in range(2):
				var side := -1.0 if i == 0 else 1.0
				var tank := MeshInstance3D.new()
				var tc := CylinderMesh.new()
				tc.top_radius = 0.20
				tc.bottom_radius = 0.20
				tc.height = 0.96
				tc.radial_segments = 8
				tc.material = tank_mat
				tank.mesh = tc
				tank.position = Vector3(side * 0.28, 1.25, 0.68)
				skin_accessories.add_child(tank)

				var cell := MeshInstance3D.new()
				cell.name = "CryoCell%d" % i
				var cm := SphereMesh.new()
				cm.radius = 0.16
				cm.height = 0.32
				cm.radial_segments = 8
				cm.rings = 4
				cm.material = _make_acc_mat_static("skin_commando_cell", TexCache.TEX_ICE_SNOW, Color(0.75, 1.0, 1.0), Color(0.30, 0.98, 1.0), 1.55)
				cell.mesh = cm
				cell.position = Vector3(side * 0.28, 1.84, 0.68)
				skin_accessories.add_child(cell)

			# Sweeping shoulder radar dish
			var radar_pivot := Node3D.new()
			radar_pivot.name = "RadarPivot"
			radar_pivot.position = Vector3(-0.74, 1.78, 0.24)
			var mast := MeshInstance3D.new()
			var mm := CylinderMesh.new()
			mm.top_radius = 0.04
			mm.bottom_radius = 0.05
			mm.height = 0.56
			mm.radial_segments = 6
			mm.material = _make_acc_mat_static("skin_commando_mast", TexCache.TEX_METAL_HAZARD, Color(0.68, 0.80, 0.90), Color.BLACK, 0.0, 0.7, 0.25)
			mast.mesh = mm
			mast.position = Vector3(0.0, 0.22, 0.0)
			radar_pivot.add_child(mast)
			var dish := MeshInstance3D.new()
			var dm := BoxMesh.new()
			dm.size = Vector3(0.46, 0.28, 0.08)
			dm.material = _make_acc_mat_static("skin_commando_dish", TexCache.TEX_NEON_CIRCUIT, Color(0.30, 0.92, 1.0), Color(0.24, 0.92, 1.0), 1.1)
			dish.mesh = dm
			dish.position = Vector3(0.0, 0.52, -0.06)
			radar_pivot.add_child(dish)
			skin_accessories.add_child(radar_pivot)

		"viking":
			var body_mat := _make_acc_mat_static("skin_viking_body", TexCache.TEX_ICE_SNOW, Color(0.56, 0.70, 0.86), Color(0.22, 0.44, 0.72), 0.16, 0.40, 0.40)
			_set_mat_rec_static(penguin_model, body_mat)

			var helm := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.68
			hm.height = 0.78
			hm.is_hemisphere = true
			hm.radial_segments = 10
			hm.rings = 5
			hm.material = _make_acc_mat_static("skin_viking_helm", TexCache.TEX_METAL_HAZARD, Color(0.68, 0.76, 0.84), Color(0.25, 0.45, 0.65), 0.22, 0.68, 0.26)
			helm.mesh = hm
			helm.position = Vector3(0.0, 2.26, 0.0)
			skin_accessories.add_child(helm)

			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.05
				hc.bottom_radius = 0.18
				hc.height = 0.86
				hc.radial_segments = 6
				hc.material = _make_acc_mat_static("skin_viking_horn", TexCache.TEX_ICE_SNOW, Color(0.96, 0.92, 0.80), Color(0.8, 0.75, 0.55), 0.18, 0.1, 0.38)
				horn.mesh = hc
				horn.position = Vector3(side * 0.66, 2.48, 0.04)
				horn.rotation.z = -side * 0.92
				skin_accessories.add_child(horn)

				var pld := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(0.46, 0.38, 0.58)
				pm.material = _make_acc_mat_static("skin_viking_pld", TexCache.TEX_ICE_SNOW, Color(0.88, 0.94, 1.0), Color(0.32, 0.72, 1.0), 0.26, 0.22, 0.42)
				pld.mesh = pm
				pld.position = Vector3(side * 0.84, 1.48, 0.0)
				skin_accessories.add_child(pld)

			# Round Viking frost shield on back
			var shield := Node3D.new()
			shield.name = "BackShield"
			shield.position = Vector3(0.0, 1.38, 0.74)
			var sh_disk := MeshInstance3D.new()
			var sdm := CylinderMesh.new()
			sdm.top_radius = 0.62
			sdm.bottom_radius = 0.62
			sdm.height = 0.12
			sdm.radial_segments = 10
			sdm.material = _make_acc_mat_static("skin_viking_shield", TexCache.TEX_METAL_HAZARD, Color(0.36, 0.54, 0.78), Color(0.28, 0.66, 1.0), 0.35, 0.55, 0.30)
			sh_disk.mesh = sdm
			sh_disk.rotation.x = PI * 0.5
			shield.add_child(sh_disk)
			var boss := MeshInstance3D.new()
			var bm := SphereMesh.new()
			bm.radius = 0.20
			bm.height = 0.30
			bm.radial_segments = 8
			bm.rings = 4
			bm.material = _make_acc_mat_static("skin_viking_boss", TexCache.TEX_ICE_SNOW, Color(0.76, 0.96, 1.0), Color(0.42, 0.88, 1.0), 1.45)
			boss.mesh = bm
			boss.position = Vector3(0.0, 0.0, 0.10)
			shield.add_child(boss)
			skin_accessories.add_child(shield)

			# Fluttering frost cape strip
			var cape := MeshInstance3D.new()
			cape.name = "FrostCape"
			var cpm := BoxMesh.new()
			cpm.size = Vector3(0.92, 0.98, 0.08)
			cpm.material = _make_acc_mat_static("skin_viking_cape", TexCache.TEX_PENGUIN_GEAR, Color(0.18, 0.36, 0.62), Color(0.28, 0.66, 1.0), 0.28, 0.08, 0.52)
			cape.mesh = cpm
			cape.position = Vector3(0.0, 0.92, 0.58)
			skin_accessories.add_child(cape)

			# Swirling frost-rune ring around waist
			var rune_ring := MeshInstance3D.new()
			rune_ring.name = "RuneRing"
			var rm := TorusMesh.new()
			rm.inner_radius = 1.06
			rm.outer_radius = 1.18
			rm.rings = 14
			rm.ring_segments = 4
			rm.material = _make_acc_mat_static("skin_viking_rune", TexCache.TEX_ICE_SNOW, Color(0.62, 0.92, 1.0), Color(0.42, 0.86, 1.0), 1.25)
			rune_ring.mesh = rm
			rune_ring.position = Vector3(0.0, 0.62, 0.0)
			skin_accessories.add_child(rune_ring)

		"ninja":
			var body_mat := _make_acc_mat_static("skin_ninja_body", TexCache.TEX_PENGUIN_GEAR, Color(0.12, 0.13, 0.20), Color(0.18, 0.04, 0.08), 0.18, 0.38, 0.32)
			_set_mat_rec_static(penguin_model, body_mat)

			var band_mat := _make_acc_mat_static("skin_ninja_band", TexCache.TEX_METAL_HAZARD, Color(0.98, 0.16, 0.24), Color(1.0, 0.18, 0.28), 1.25)
			var band := MeshInstance3D.new()
			var bm := TorusMesh.new()
			bm.inner_radius = 0.52
			bm.outer_radius = 0.66
			bm.rings = 14
			bm.ring_segments = 6
			bm.material = band_mat
			band.mesh = bm
			band.position = Vector3(0.0, 2.24, 0.0)
			skin_accessories.add_child(band)

			# Twin fluttering crimson headband tails
			for i in range(2):
				var side := -1.0 if i == 0 else 1.0
				var tail := Node3D.new()
				tail.name = "BandTail%d" % i
				tail.position = Vector3(side * 0.18, 2.22, 0.56)
				var tm := MeshInstance3D.new()
				var tbox := BoxMesh.new()
				tbox.size = Vector3(0.16, 0.10, 0.96)
				tbox.material = band_mat
				tm.mesh = tbox
				tm.position = Vector3(side * 0.06, -0.08, 0.44)
				tail.add_child(tm)
				skin_accessories.add_child(tail)

			for side in [-1.0, 1.0]:
				var blade := MeshInstance3D.new()
				var bl := BoxMesh.new()
				bl.size = Vector3(0.10, 1.62, 0.18)
				bl.material = _make_acc_mat_static("skin_ninja_blade", TexCache.TEX_METAL_HAZARD, Color(0.84, 0.92, 1.0), Color(1.0, 0.26, 0.34), 0.72, 0.88, 0.16)
				blade.mesh = bl
				blade.position = Vector3(side * 0.24, 1.44, 0.68)
				blade.rotation.z = side * 0.46
				skin_accessories.add_child(blade)

			# Orbiting spinning shurikens!
			var shuriken_ring := Node3D.new()
			shuriken_ring.name = "ShurikenRing"
			shuriken_ring.position = Vector3(0.0, 1.30, 0.0)
			var sh_mat := _make_acc_mat_static("skin_ninja_shuriken", TexCache.TEX_METAL_HAZARD, Color(0.95, 0.96, 1.0), Color(1.0, 0.22, 0.34), 1.45, 0.8, 0.14)
			for i in range(3):
				var ang := float(i) * (TAU / 3.0)
				var star := Node3D.new()
				star.name = "Star%d" % i
				star.position = Vector3(cos(ang) * 1.18, 0.0, sin(ang) * 1.18)
				for r in [0.0, PI * 0.5]:
					var sbar := MeshInstance3D.new()
					var sbm := BoxMesh.new()
					sbm.size = Vector3(0.36, 0.06, 0.10)
					sbm.material = sh_mat
					sbar.mesh = sbm
					sbar.rotation.y = r
					star.add_child(sbar)
				shuriken_ring.add_child(star)
			skin_accessories.add_child(shuriken_ring)

		"magma":
			var body_mat := _make_acc_mat_static("skin_magma_body", TexCache.TEX_VOLCANIC_ROCK, Color(0.24, 0.15, 0.14), Color(1.0, 0.30, 0.04), 0.48, 0.34, 0.42)
			_set_mat_rec_static(penguin_model, body_mat)

			var crest := MeshInstance3D.new()
			crest.name = "MagmaCrest"
			var cbox := BoxMesh.new()
			cbox.size = Vector3(0.22, 0.72, 0.96)
			cbox.material = _make_acc_mat_static("skin_magma_crest", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.46, 0.08), Color(1.0, 0.40, 0.04), 1.55)
			crest.mesh = cbox
			crest.position = Vector3(0.0, 2.54, 0.0)
			skin_accessories.add_child(crest)

			for side in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				var hc := CylinderMesh.new()
				hc.top_radius = 0.04
				hc.bottom_radius = 0.16
				hc.height = 0.68
				hc.radial_segments = 6
				hc.material = _make_acc_mat_static("skin_magma_horn", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.56, 0.12), Color(1.0, 0.42, 0.06), 1.05)
				horn.mesh = hc
				horn.position = Vector3(side * 0.58, 2.38, 0.05)
				horn.rotation.z = -side * 0.65
				skin_accessories.add_child(horn)

				var pauldron := MeshInstance3D.new()
				var pm := SphereMesh.new()
				pm.radius = 0.36
				pm.height = 0.54
				pm.radial_segments = 8
				pm.rings = 5
				pm.material = _make_acc_mat_static("skin_magma_pauldron", TexCache.TEX_VOLCANIC_ROCK, Color(0.28, 0.15, 0.15), Color(1.0, 0.34, 0.04), 0.78, 0.4, 0.28)
				pauldron.mesh = pm
				pauldron.position = Vector3(side * 0.84, 1.48, 0.0)
				skin_accessories.add_child(pauldron)

			# Pulsing lava core reactor on back
			var core := MeshInstance3D.new()
			core.name = "LavaCore"
			var crm := SphereMesh.new()
			crm.radius = 0.32
			crm.height = 0.58
			crm.radial_segments = 8
			crm.rings = 5
			crm.material = _make_acc_mat_static("skin_magma_core", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.78, 0.16), Color(1.0, 0.42, 0.04), 1.95)
			core.mesh = crm
			core.position = Vector3(0.0, 1.38, 0.66)
			skin_accessories.add_child(core)

			# 4 rising floating ember orbs
			var orb_mat := _make_acc_mat_static("skin_magma_orb", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.86, 0.22), Color(1.0, 0.48, 0.06), 1.85)
			for i in range(4):
				var orb := MeshInstance3D.new()
				orb.name = "Ember%d" % i
				var om := BoxMesh.new()
				om.size = Vector3(0.18, 0.18, 0.18)
				om.material = orb_mat
				orb.mesh = om
				skin_accessories.add_child(orb)

		"cyber":
			var body_mat := _make_acc_mat_static("skin_cyber_body", TexCache.TEX_NEON_CIRCUIT, Color(0.18, 0.24, 0.40), Color(0.14, 0.92, 1.0), 0.58, 0.58, 0.20)
			_set_mat_rec_static(penguin_model, body_mat)

			var halo := MeshInstance3D.new()
			halo.name = "CyberHalo"
			var hm := TorusMesh.new()
			hm.inner_radius = 0.68
			hm.outer_radius = 0.82
			hm.rings = 14
			hm.ring_segments = 6
			hm.material = _make_acc_mat_static("skin_cyber_halo", TexCache.TEX_NEON_CIRCUIT, Color(1.0, 0.22, 0.92), Color(1.0, 0.20, 0.90), 1.75)
			halo.mesh = hm
			halo.position = Vector3(0.0, 1.55, 0.72)
			halo.rotation.x = PI * 0.5
			skin_accessories.add_child(halo)

			var ant_mat := _make_acc_mat_static("skin_cyber_ant", TexCache.TEX_METAL_HAZARD, Color(0.18, 0.98, 1.0), Color(0.18, 0.98, 1.0), 1.55)
			for i in range(2):
				var side := -1.0 if i == 0 else 1.0
				var ant := MeshInstance3D.new()
				var ac := CylinderMesh.new()
				ac.top_radius = 0.04
				ac.bottom_radius = 0.07
				ac.height = 0.76
				ac.radial_segments = 6
				ac.material = ant_mat
				ant.mesh = ac
				ant.position = Vector3(side * 0.42, 2.56, 0.0)
				ant.rotation.z = -side * 0.30
				skin_accessories.add_child(ant)

				var tip := MeshInstance3D.new()
				tip.name = "AntTip%d" % i
				var tm := SphereMesh.new()
				tm.radius = 0.11
				tm.height = 0.22
				tm.radial_segments = 8
				tm.rings = 4
				tm.material = _make_acc_mat_static("skin_cyber_tip", TexCache.TEX_NEON_CIRCUIT, Color(1.0, 0.32, 0.96), Color(1.0, 0.28, 0.96), 2.0)
				tip.mesh = tm
				tip.position = Vector3(side * 0.55, 2.94, 0.0)
				skin_accessories.add_child(tip)

			# Orbiting holo-drone companion!
			var drone := Node3D.new()
			drone.name = "HoloDrone"
			var d_body := MeshInstance3D.new()
			var dm := PrismMesh.new()
			dm.size = Vector3(0.36, 0.36, 0.36)
			dm.material = _make_acc_mat_static("skin_cyber_drone", TexCache.TEX_NEON_CIRCUIT, Color(0.24, 1.0, 1.0), Color(0.18, 0.96, 1.0), 1.85)
			d_body.mesh = dm
			drone.add_child(d_body)
			var d_ring := MeshInstance3D.new()
			var drm := TorusMesh.new()
			drm.inner_radius = 0.24
			drm.outer_radius = 0.30
			drm.rings = 10
			drm.ring_segments = 4
			drm.material = _make_acc_mat_static("skin_cyber_drone_ring", TexCache.TEX_NEON_CIRCUIT, Color(1.0, 0.24, 0.94), Color(1.0, 0.22, 0.94), 1.75)
			d_ring.mesh = drm
			drone.add_child(d_ring)
			skin_accessories.add_child(drone)

		"starlight":
			var body_mat := _make_acc_mat_static("skin_starlight_body", TexCache.TEX_NEON_CIRCUIT, Color(0.24, 0.32, 0.78), Color(0.46, 0.58, 1.0), 0.58, 0.48, 0.20)
			_set_mat_rec_static(penguin_model, body_mat)

			# Glass visor rim around head
			var visor := MeshInstance3D.new()
			var vm := TorusMesh.new()
			vm.inner_radius = 0.62
			vm.outer_radius = 0.70
			vm.rings = 14
			vm.ring_segments = 5
			vm.material = _make_acc_mat_static("skin_starlight_visor", TexCache.TEX_ICE_SNOW, Color(0.82, 0.94, 1.0), Color(0.58, 0.78, 1.0), 1.15, 0.3, 0.1)
			visor.mesh = vm
			visor.position = Vector3(0.0, 2.02, -0.10)
			visor.rotation.x = PI * 0.5
			skin_accessories.add_child(visor)

			# Tilted Saturn orbit ring with 3 orbiting mini-moons!
			var orbit := Node3D.new()
			orbit.name = "StarOrbit"
			orbit.position = Vector3(0.0, 1.48, 0.0)
			orbit.rotation = Vector3(0.38, 0.0, -0.22)
			var ring := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 1.00
			rm.outer_radius = 1.15
			rm.rings = 16
			rm.ring_segments = 5
			rm.material = _make_acc_mat_static("skin_starlight_ring", TexCache.TEX_ICE_SNOW, Color(0.76, 0.88, 1.0), Color(0.55, 0.78, 1.0), 1.45)
			ring.mesh = rm
			orbit.add_child(ring)

			var moon_colors: Array[Color] = [
				Color(1.0, 0.92, 0.42),
				Color(0.52, 0.96, 1.0),
				Color(0.88, 0.54, 1.0),
			]
			for i in range(3):
				var ang := float(i) * (TAU / 3.0)
				var moon := MeshInstance3D.new()
				var mm := SphereMesh.new()
				mm.radius = 0.16 if i == 0 else 0.12
				mm.height = mm.radius * 2.0
				mm.radial_segments = 8
				mm.rings = 4
				var mc: Color = moon_colors[i]
				mm.material = _make_acc_mat_static("skin_starlight_moon_%d" % i, TexCache.TEX_ICE_SNOW, mc, mc, 1.85)
				moon.mesh = mm
				moon.position = Vector3(cos(ang) * 1.08, 0.0, sin(ang) * 1.08)
				orbit.add_child(moon)
			skin_accessories.add_child(orbit)

			# Nebula jetpack with flickering thruster cones
			var pack := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.82, 0.94, 0.46)
			pm.material = _make_acc_mat_static("skin_starlight_pack", TexCache.TEX_METAL_HAZARD, Color(0.92, 0.96, 1.0), Color(0.68, 0.46, 1.0), 0.92, 0.42, 0.24)
			pack.mesh = pm
			pack.position = Vector3(0.0, 1.32, 0.66)
			skin_accessories.add_child(pack)

			var plume_mat := _make_acc_mat_static("skin_starlight_plume", TexCache.TEX_ICE_SNOW, Color(0.62, 0.92, 1.0), Color(0.48, 0.78, 1.0), 2.0)
			for i in range(2):
				var side := -1.0 if i == 0 else 1.0
				var plume := MeshInstance3D.new()
				plume.name = "Plume%d" % i
				var plm := CylinderMesh.new()
				plm.top_radius = 0.14
				plm.bottom_radius = 0.02
				plm.height = 0.56
				plm.radial_segments = 6
				plm.material = plume_mat
				plume.mesh = plm
				plume.position = Vector3(side * 0.22, 0.64, 0.66)
				skin_accessories.add_child(plume)

		"golden":
			var body_mat := _make_acc_mat_static("skin_golden_body", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.84, 0.20), Color(1.0, 0.76, 0.12), 0.52, 0.82, 0.16)
			_set_mat_rec_static(penguin_model, body_mat)

			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.54
			cm.bottom_radius = 0.42
			cm.height = 0.46
			cm.radial_segments = 6
			cm.material = _make_acc_mat_static("skin_golden_crown", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.92, 0.28), Color(1.0, 0.84, 0.14), 1.25, 0.88, 0.14)
			crown.mesh = cm
			crown.position = Vector3(0.0, 2.48, 0.0)
			skin_accessories.add_child(crown)

			var star := MeshInstance3D.new()
			star.name = "BackStar"
			var sm := PrismMesh.new()
			sm.size = Vector3(0.76, 0.76, 0.22)
			sm.material = _make_acc_mat_static("skin_golden_star", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.96, 0.45), Color(1.0, 0.88, 0.22), 1.45, 0.74, 0.16)
			star.mesh = sm
			star.position = Vector3(0.0, 1.38, 0.72)
			skin_accessories.add_child(star)

			# Counter-rotating golden sun rings + 4 orbiting gold stars
			var sun_a := MeshInstance3D.new()
			sun_a.name = "SunRingA"
			var sam := TorusMesh.new()
			sam.inner_radius = 0.96
			sam.outer_radius = 1.06
			sam.rings = 16
			sam.ring_segments = 4
			sam.material = _make_acc_mat_static("skin_golden_ring", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.92, 0.30), Color(1.0, 0.82, 0.14), 1.55)
			sun_a.mesh = sam
			sun_a.position = Vector3(0.0, 1.32, 0.0)
			skin_accessories.add_child(sun_a)

			var gold_stars := Node3D.new()
			gold_stars.name = "GoldStars"
			gold_stars.position = Vector3(0.0, 1.40, 0.0)
			var gs_mat := _make_acc_mat_static("skin_golden_spark", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.98, 0.56), Color(1.0, 0.86, 0.18), 1.9)
			for i in range(4):
				var ang := float(i) * (TAU / 4.0)
				var sp := MeshInstance3D.new()
				var spm := PrismMesh.new()
				spm.size = Vector3(0.24, 0.24, 0.12)
				spm.material = gs_mat
				sp.mesh = spm
				sp.position = Vector3(cos(ang) * 1.14, 0.0, sin(ang) * 1.14)
				gold_stars.add_child(sp)
			skin_accessories.add_child(gold_stars)

		"emperor":
			var body_mat := _make_acc_mat_static("skin_emperor_body", TexCache.TEX_ICE_SNOW, Color(0.10, 0.42, 0.78), Color(0.24, 0.94, 0.86), 0.52, 0.76, 0.16)
			_set_mat_rec_static(penguin_model, body_mat)

			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.64
			cm.bottom_radius = 0.44
			cm.height = 0.58
			cm.radial_segments = 8
			cm.material = _make_acc_mat_static("skin_emperor_crown", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.88, 0.24), Color(1.0, 0.82, 0.16), 1.45, 0.92, 0.12)
			crown.mesh = cm
			crown.position = Vector3(0.0, 2.52, 0.0)
			skin_accessories.add_child(crown)

			var gem := MeshInstance3D.new()
			gem.name = "CrownDiamond"
			var gm := PrismMesh.new()
			gm.size = Vector3(0.42, 0.52, 0.42)
			gm.material = _make_acc_mat_static("skin_emperor_gem", TexCache.TEX_ICE_SNOW, Color(0.38, 1.0, 0.94), Color(0.28, 1.0, 0.90), 2.0)
			gem.mesh = gm
			gem.position = Vector3(0.0, 3.04, 0.0)
			skin_accessories.add_child(gem)

			# Double counter-rotating sacred royal halos
			var halo_a := MeshInstance3D.new()
			halo_a.name = "RoyalHaloA"
			var hm := TorusMesh.new()
			hm.inner_radius = 0.80
			hm.outer_radius = 0.94
			hm.rings = 16
			hm.ring_segments = 5
			hm.material = _make_acc_mat_static("skin_emperor_halo", TexCache.TEX_METAL_HAZARD, Color(1.0, 0.92, 0.30), Color(0.32, 1.0, 0.92), 1.65)
			halo_a.mesh = hm
			halo_a.position = Vector3(0.0, 2.60, 0.0)
			skin_accessories.add_child(halo_a)

			var halo_b := MeshInstance3D.new()
			halo_b.name = "RoyalHaloB"
			var hmb := TorusMesh.new()
			hmb.inner_radius = 1.08
			hmb.outer_radius = 1.18
			hmb.rings = 16
			hmb.ring_segments = 4
			hmb.material = _make_acc_mat_static("skin_emperor_halo_b", TexCache.TEX_ICE_SNOW, Color(0.38, 1.0, 0.92), Color(0.28, 0.98, 0.92), 1.55)
			halo_b.mesh = hmb
			halo_b.position = Vector3(0.0, 1.38, 0.0)
			skin_accessories.add_child(halo_b)

			# 4 orbiting aurora pearls
			var pearls := Node3D.new()
			pearls.name = "AuroraPearls"
			pearls.position = Vector3(0.0, 1.50, 0.0)
			var p_mat := _make_acc_mat_static("skin_emperor_pearl", TexCache.TEX_ICE_SNOW, Color(0.75, 1.0, 0.98), Color(0.38, 1.0, 0.92), 1.95)
			for i in range(4):
				var ang := float(i) * (TAU / 4.0)
				var orb := MeshInstance3D.new()
				orb.name = "Pearl%d" % i
				var om := SphereMesh.new()
				om.radius = 0.16
				om.height = 0.32
				om.radial_segments = 8
				om.rings = 5
				om.material = p_mat
				orb.mesh = om
				orb.position = Vector3(cos(ang) * 1.18, 0.0, sin(ang) * 1.18)
				pearls.add_child(orb)
			skin_accessories.add_child(pearls)

	TexCache.disable_shadows_recursive(skin_accessories)


static func animate_skin_accessories(skin_accessories: Node3D, skin_id: String, t: float, is_moving: bool = false) -> void:
	if skin_accessories == null:
		return
	var speed_mult := 1.85 if is_moving else 1.0
	match skin_id:
		"aviator":
			var prop := skin_accessories.get_node_or_null("PropHub") as Node3D
			if prop != null:
				prop.rotation.z = t * 8.5 * speed_mult
			var scarf := skin_accessories.get_node_or_null("ScarfTail") as Node3D
			if scarf != null:
				scarf.rotation.y = sin(t * 7.2 * speed_mult) * (0.28 if is_moving else 0.14)
				scarf.rotation.x = sin(t * 4.8 * speed_mult) * 0.10 + (0.22 if is_moving else 0.04)

		"commando":
			var radar := skin_accessories.get_node_or_null("RadarPivot") as Node3D
			if radar != null:
				radar.rotation.y = sin(t * 2.2) * 0.95
			for i in range(2):
				var cell := skin_accessories.get_node_or_null("CryoCell%d" % i) as Node3D
				if cell != null:
					var s := 0.90 + sin(t * 6.0 + float(i) * PI) * 0.16
					cell.scale = Vector3(s, s, s)
					cell.position.y = 1.84 + sin(t * 4.5 + float(i) * PI) * 0.06

		"viking":
			var rune := skin_accessories.get_node_or_null("RuneRing") as Node3D
			if rune != null:
				rune.rotation.y = t * 1.65
				rune.position.y = 0.62 + sin(t * 3.0) * 0.10
			var cape := skin_accessories.get_node_or_null("FrostCape") as Node3D
			if cape != null:
				cape.rotation.x = 0.14 + sin(t * 4.5 * speed_mult) * 0.12 + (0.20 if is_moving else 0.0)
			var shield := skin_accessories.get_node_or_null("BackShield") as Node3D
			if shield != null:
				shield.rotation.z = sin(t * 2.4) * 0.08

		"ninja":
			for i in range(2):
				var tail := skin_accessories.get_node_or_null("BandTail%d" % i) as Node3D
				if tail != null:
					var phase := float(i) * 1.4
					tail.rotation.y = sin(t * 9.5 * speed_mult + phase) * 0.34
					tail.rotation.x = sin(t * 7.2 * speed_mult + phase) * 0.14 + (0.28 if is_moving else 0.06)
			var ring := skin_accessories.get_node_or_null("ShurikenRing") as Node3D
			if ring != null:
				ring.rotation.y = t * 4.2 * speed_mult
				ring.rotation.z = sin(t * 2.2) * 0.18
				for i in range(3):
					var st := ring.get_node_or_null("Star%d" % i) as Node3D
					if st != null:
						st.rotation.y = -t * 14.0

		"magma":
			var core := skin_accessories.get_node_or_null("LavaCore") as Node3D
			if core != null:
				var cs := 0.92 + sin(t * 5.8) * 0.14
				core.scale = Vector3(cs, cs, cs)
			var crest := skin_accessories.get_node_or_null("MagmaCrest") as Node3D
			if crest != null:
				crest.scale = Vector3(1.0, 0.94 + sin(t * 6.5) * 0.10, 1.0)
			for i in range(4):
				var orb := skin_accessories.get_node_or_null("Ember%d" % i) as Node3D
				if orb != null:
					var p := fposmod(t * 0.65 + float(i) * 0.25, 1.0)
					var ang := t * 2.1 + float(i) * (TAU / 4.0)
					var r := 0.88 + sin(p * PI) * 0.26
					orb.position = Vector3(cos(ang) * r, 0.55 + p * 2.45, sin(ang) * r)
					var os := sin(p * PI) * 1.15
					orb.scale = Vector3(os, os, os)
					orb.rotation = Vector3(t * 3.0, t * 2.4, t * 1.8)

		"cyber":
			var halo := skin_accessories.get_node_or_null("CyberHalo") as Node3D
			if halo != null:
				halo.rotation.z = t * 2.6
			for i in range(2):
				var tip := skin_accessories.get_node_or_null("AntTip%d" % i) as Node3D
				if tip != null:
					var s := 0.80 + absf(sin(t * 6.8 + float(i) * PI * 0.5)) * 0.45
					tip.scale = Vector3(s, s, s)
			var drone := skin_accessories.get_node_or_null("HoloDrone") as Node3D
			if drone != null:
				var da := t * 1.9
				drone.position = Vector3(cos(da) * 1.24, 2.24 + sin(t * 3.8) * 0.20, sin(da) * 1.24)
				drone.rotation.y = t * 3.4
				drone.rotation.z = sin(t * 2.6) * 0.28

		"starlight":
			var orbit := skin_accessories.get_node_or_null("StarOrbit") as Node3D
			if orbit != null:
				orbit.rotation.y = t * 1.45
				orbit.rotation.x = 0.38 + sin(t * 1.5) * 0.10
			for i in range(2):
				var plume := skin_accessories.get_node_or_null("Plume%d" % i) as Node3D
				if plume != null:
					var f := (0.85 + sin(t * 24.0 + float(i) * 2.0) * 0.26) * (1.35 if is_moving else 1.0)
					plume.scale = Vector3(1.0, f, 1.0)

		"golden":
			var star := skin_accessories.get_node_or_null("BackStar") as Node3D
			if star != null:
				star.rotation.z = t * 1.9
			var sun_a := skin_accessories.get_node_or_null("SunRingA") as Node3D
			if sun_a != null:
				sun_a.rotation.x = sin(t * 1.6) * 0.55 + 0.40
				sun_a.rotation.y = t * 1.8
			var gstars := skin_accessories.get_node_or_null("GoldStars") as Node3D
			if gstars != null:
				gstars.rotation.y = -t * 2.3
				gstars.position.y = 1.40 + sin(t * 3.2) * 0.16

		"emperor":
			var gem := skin_accessories.get_node_or_null("CrownDiamond") as Node3D
			if gem != null:
				gem.position.y = 3.06 + sin(t * 3.4) * 0.14
				gem.rotation.y = t * 2.6
			var ha := skin_accessories.get_node_or_null("RoyalHaloA") as Node3D
			if ha != null:
				ha.rotation.y = t * 1.7
				ha.rotation.x = sin(t * 1.4) * 0.18
			var hb := skin_accessories.get_node_or_null("RoyalHaloB") as Node3D
			if hb != null:
				hb.rotation.y = -t * 1.35
				hb.rotation.z = cos(t * 1.2) * 0.24
			var pearls := skin_accessories.get_node_or_null("AuroraPearls") as Node3D
			if pearls != null:
				pearls.rotation.y = t * 1.85
				for i in range(4):
					var p := pearls.get_node_or_null("Pearl%d" % i) as Node3D
					if p != null:
						p.position.y = sin(t * 4.0 + float(i) * (TAU / 4.0)) * 0.34


func _process(delta: float) -> void:
	_idle_t += delta
	_skin_anim_t += delta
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

	# Per-skin living idle/stance personality
	var sid := GameState.selected_skin
	match sid:
		"emperor":
			extra_y += 0.22 + sin(_idle_t * 2.1) * 0.14
		"starlight":
			extra_y += 0.16 + sin(_idle_t * 1.9) * 0.12
			extra_roll += sin(_idle_t * 1.5) * 0.05
		"cyber":
			extra_y += 0.08 + sin(_idle_t * 4.8) * 0.06
		"ninja":
			sy *= 0.95
			sxz *= 1.04
			pitch += 0.06
		"magma":
			sy *= 1.0 + sin(_idle_t * 4.0) * 0.035
			sxz *= 1.03
		"golden":
			extra_y += absf(sin(_idle_t * 2.6)) * 0.08
		"viking":
			extra_roll += sin(_idle_t * 2.0) * 0.045
		"commando":
			pitch += 0.04

	animate_skin_accessories(_skin_accessories, sid, _skin_anim_t, is_moving)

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
