extends Node3D

signal crate_toss_started(thrower_id: String, powerup_type: int, target_pos: Vector3)
signal crate_toss_landed(thrower_id: String, powerup_type: int, target_pos: Vector3)

enum CompanionRole { BARNABY, PIPPIN }
enum AnimState { IDLE, SPEAK, POINT, CHEER, BRACE, TOSS }

@export var role: CompanionRole = CompanionRole.BARNABY

var _visual_root: Node3D
var _penguin_model: Node3D
var _accessories: Node3D
var _staff_tip: MeshInstance3D
var _beacon_mesh: MeshInstance3D
var _scarf_tail: MeshInstance3D
var _name_label: Label3D
var _hand_marker: Marker3D

var _anim_state: AnimState = AnimState.IDLE
var _anim_timer: float = 0.0
var _idle_t: float = 0.0
var _base_yaw: float = 0.0
var _look_yaw_override: float = 0.0
var _has_look_override: bool = false

# Periodic crate-tossing during Story Mode gameplay
var _support_cooldown: float = 14.0
var _active_flying_crates: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("story_companions")
	_visual_root = get_node_or_null("VisualRoot")
	if _visual_root != null:
		_penguin_model = _visual_root.get_node_or_null("PenguinModel")
		if _penguin_model != null:
			TexCache.enhance_model_with_texture(_penguin_model, TexCache.TEX_PENGUIN_GEAR, Vector3(0.9, 0.9, 0.9))
		_accessories = Node3D.new()
		_accessories.name = "CompanionAccessories"
		_visual_root.add_child(_accessories)
	_hand_marker = get_node_or_null("HandMarker")


func configure(companion_role: CompanionRole, spawn_pos: Vector3) -> void:
	role = companion_role
	position = spawn_pos
	_idle_t = randf() * TAU
	_anim_state = AnimState.IDLE
	_anim_timer = 0.0
	_has_look_override = false
	_clear_flying_crates()

	if role == CompanionRole.BARNABY:
		_base_yaw = -0.22
		_support_cooldown = 12.5
	else:
		_base_yaw = 0.22
		_support_cooldown = 10.5

	_build_appearance()
	_build_nameplate()


func get_companion_id() -> String:
	return "barnaby" if role == CompanionRole.BARNABY else "pippin"


func get_display_name() -> String:
	return "ELDER BARNABY" if role == CompanionRole.BARNABY else "SCOUT PIPPIN"


func _make_mat(cache_key: String, col: Color, emission: Color = Color.BLACK, emission_str: float = 0.0, roughness: float = 0.42, metallic: float = 0.08, transparent: bool = false) -> StandardMaterial3D:
	return TexCache.get_textured_material(
		cache_key,
		TexCache.TEX_PENGUIN_GEAR,
		col,
		roughness,
		metallic,
		Vector3(1.0, 1.0, 1.0),
		emission,
		emission_str,
		transparent
	)


func _build_appearance() -> void:
	if _accessories == null or _penguin_model == null:
		return
	for c in _accessories.get_children():
		_accessories.remove_child(c)
		c.queue_free()
	_staff_tip = null
	_beacon_mesh = null
	_scarf_tail = null

	if role == CompanionRole.BARNABY:
		_penguin_model.scale = Vector3(1.18, 1.12, 1.18)

		# Wise frosted grey/white eyebrow tufts
		var tuft_mat := _make_mat("barnaby_tuft", Color(0.92, 0.94, 0.98), Color(0.85, 0.90, 1.0), 0.08, 0.72)
		for side: float in [-1.0, 1.0]:
			var brow := MeshInstance3D.new()
			var bmesh := BoxMesh.new()
			bmesh.size = Vector3(0.42, 0.14, 0.18)
			bmesh.material = tuft_mat
			brow.mesh = bmesh
			brow.position = Vector3(side * 0.26, 2.02, -0.56)
			brow.rotation.z = side * 0.16
			_accessories.add_child(brow)

			var cheek_tuft := MeshInstance3D.new()
			var cm := SphereMesh.new()
			cm.radius = 0.20
			cm.height = 0.30
			cm.radial_segments = 8
			cm.rings = 6
			cm.material = tuft_mat
			cheek_tuft.mesh = cm
			cheek_tuft.position = Vector3(side * 0.56, 1.82, -0.22)
			_accessories.add_child(cheek_tuft)

		# Fluffy white elder beard / chin tuft
		var beard := MeshInstance3D.new()
		var beard_cone := CylinderMesh.new()
		beard_cone.top_radius = 0.28
		beard_cone.bottom_radius = 0.06
		beard_cone.height = 0.44
		beard_cone.radial_segments = 8
		beard_cone.material = tuft_mat
		beard.mesh = beard_cone
		beard.position = Vector3(0.0, 1.48, -0.62)
		beard.rotation.x = 0.24
		_accessories.add_child(beard)

		# Silver-grey elder cap / head tuft
		var cap := MeshInstance3D.new()
		var cap_mesh := SphereMesh.new()
		cap_mesh.radius = 0.56
		cap_mesh.height = 0.44
		cap_mesh.radial_segments = 10
		cap_mesh.rings = 6
		cap_mesh.material = _make_mat("barnaby_hair", Color(0.76, 0.80, 0.86), Color.BLACK, 0.0, 0.75)
		cap.mesh = cap_mesh
		cap.position = Vector3(0.0, 2.26, 0.04)
		_accessories.add_child(cap)

		# Warm crimson & gold knitted scarf around neck
		var scarf_mat := _make_mat("barnaby_scarf", Color(0.84, 0.18, 0.22), Color(0.95, 0.28, 0.20), 0.12, 0.68)
		var scarf_ring := MeshInstance3D.new()
		var storus := TorusMesh.new()
		storus.inner_radius = 0.48
		storus.outer_radius = 0.72
		storus.rings = 14
		storus.ring_segments = 8
		storus.material = scarf_mat
		scarf_ring.mesh = storus
		scarf_ring.position = Vector3(0.0, 1.44, 0.0)
		_accessories.add_child(scarf_ring)

		_scarf_tail = MeshInstance3D.new()
		var tail_box := BoxMesh.new()
		tail_box.size = Vector3(0.32, 0.72, 0.12)
		tail_box.material = _make_mat("barnaby_scarf_gold", Color(0.96, 0.72, 0.18), Color(1.0, 0.78, 0.20), 0.15, 0.55)
		_scarf_tail.mesh = tail_box
		_scarf_tail.position = Vector3(-0.42, 1.12, -0.46)
		_scarf_tail.rotation = Vector3(-0.22, 0.25, 0.18)
		_accessories.add_child(_scarf_tail)

		# Golden Monocle over right eye
		var gold_mat := _make_mat("barnaby_gold", Color(1.0, 0.84, 0.24), Color(1.0, 0.82, 0.20), 0.45, 0.20, 0.78)
		var monocle_rim := MeshInstance3D.new()
		var mtorus := TorusMesh.new()
		mtorus.inner_radius = 0.13
		mtorus.outer_radius = 0.17
		mtorus.rings = 12
		mtorus.ring_segments = 6
		mtorus.material = gold_mat
		monocle_rim.mesh = mtorus
		monocle_rim.position = Vector3(0.24, 1.88, -0.62)
		monocle_rim.rotation.x = PI * 0.5
		_accessories.add_child(monocle_rim)

		var monocle_lens := MeshInstance3D.new()
		var lcyl := CylinderMesh.new()
		lcyl.top_radius = 0.13
		lcyl.bottom_radius = 0.13
		lcyl.height = 0.03
		lcyl.radial_segments = 10
		lcyl.material = _make_mat("barnaby_lens", Color(0.55, 0.94, 1.0, 0.52), Color(0.35, 0.90, 1.0), 0.35, 0.10, 0.10, true)
		monocle_lens.mesh = lcyl
		monocle_lens.position = Vector3(0.24, 1.88, -0.62)
		monocle_lens.rotation.x = PI * 0.5
		_accessories.add_child(monocle_lens)

		# Glacial Elder Staff held at his side
		var staff := MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = 0.06
		scyl.bottom_radius = 0.08
		scyl.height = 2.45
		scyl.radial_segments = 8
		scyl.material = _make_mat("barnaby_staff_wood", Color(0.46, 0.30, 0.16), Color.BLACK, 0.0, 0.72)
		staff.mesh = scyl
		staff.position = Vector3(0.86, 1.24, -0.25)
		staff.rotation.z = -0.08
		_accessories.add_child(staff)

		_staff_tip = MeshInstance3D.new()
		_staff_tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var crystal := PrismMesh.new()
		crystal.size = Vector3(0.38, 0.52, 0.38)
		crystal.material = _make_mat("barnaby_staff_crystal", Color(0.36, 1.0, 0.72), Color(0.28, 1.0, 0.64), 1.35, 0.18, 0.12)
		_staff_tip.mesh = crystal
		_staff_tip.position = Vector3(0.95, 2.58, -0.25)
		_accessories.add_child(_staff_tip)

	else:
		# Scout Pippin: energetic young lookout penguin (slightly smaller, agile)
		_penguin_model.scale = Vector3(0.98, 0.96, 0.98)

		# Bright orange-gold lookout cap
		var cap_mat := _make_mat("pippin_cap", Color(1.0, 0.54, 0.12), Color(1.0, 0.48, 0.08), 0.18, 0.42)
		var cap := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.44
		cm.bottom_radius = 0.54
		cm.height = 0.32
		cm.radial_segments = 10
		cm.material = cap_mat
		cap.mesh = cm
		cap.position = Vector3(0.0, 2.08, 0.04)
		cap.rotation.x = 0.14
		_accessories.add_child(cap)

		# Cap brim
		var brim := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.68, 0.08, 0.42)
		bm.material = cap_mat
		brim.mesh = bm
		brim.position = Vector3(0.0, 1.96, -0.44)
		brim.rotation.x = 0.12
		_accessories.add_child(brim)

		# Glowing cyan Scout Visor / Oversized Goggles
		var visor_mat := _make_mat("pippin_visor", Color(0.20, 0.96, 1.0), Color(0.18, 0.94, 1.0), 1.45, 0.14, 0.32)
		var frame_mat := _make_mat("pippin_frame", Color(0.14, 0.20, 0.30), Color.BLACK, 0.0, 0.35, 0.55)

		var visor_bar := MeshInstance3D.new()
		var vbox := BoxMesh.new()
		vbox.size = Vector3(0.86, 0.28, 0.26)
		vbox.material = frame_mat
		visor_bar.mesh = vbox
		visor_bar.position = Vector3(0.0, 1.72, -0.50)
		_accessories.add_child(visor_bar)

		var visor_glass := MeshInstance3D.new()
		visor_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var vg := BoxMesh.new()
		vg.size = Vector3(0.76, 0.20, 0.10)
		vg.material = visor_mat
		visor_glass.mesh = vg
		visor_glass.position = Vector3(0.0, 1.72, -0.60)
		_accessories.add_child(visor_glass)

		# Teal Scout Bandana
		var band := MeshInstance3D.new()
		var btorus := TorusMesh.new()
		btorus.inner_radius = 0.42
		btorus.outer_radius = 0.62
		btorus.rings = 14
		btorus.ring_segments = 6
		btorus.material = _make_mat("pippin_bandana", Color(0.12, 0.82, 0.92), Color(0.14, 0.88, 1.0), 0.28, 0.45)
		band.mesh = btorus
		band.position = Vector3(0.0, 1.32, 0.0)
		_accessories.add_child(band)

		# Back Radio Comms Pack + Tall Antenna with Blinking Beacon
		var pack := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(0.56, 0.68, 0.28)
		pbox.material = _make_mat("pippin_pack", Color(0.16, 0.26, 0.42), Color(0.14, 0.72, 1.0), 0.20, 0.38, 0.35)
		pack.mesh = pbox
		pack.position = Vector3(0.0, 1.10, 0.56)
		_accessories.add_child(pack)

		var ant := MeshInstance3D.new()
		var ac := CylinderMesh.new()
		ac.top_radius = 0.03
		ac.bottom_radius = 0.05
		ac.height = 1.05
		ac.radial_segments = 6
		ac.material = frame_mat
		ant.mesh = ac
		ant.position = Vector3(0.20, 1.88, 0.56)
		ant.rotation.z = -0.14
		_accessories.add_child(ant)

		_beacon_mesh = MeshInstance3D.new()
		_beacon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bs := SphereMesh.new()
		bs.radius = 0.13
		bs.height = 0.26
		bs.radial_segments = 8
		bs.rings = 5
		bs.material = _make_mat("pippin_beacon", Color(1.0, 0.88, 0.20), Color(1.0, 0.84, 0.14), 1.65, 0.18)
		_beacon_mesh.mesh = bs
		_beacon_mesh.position = Vector3(0.28, 2.42, 0.56)
		_accessories.add_child(_beacon_mesh)


func _build_nameplate() -> void:
	if _name_label != null and is_instance_valid(_name_label):
		_name_label.queue_free()
	_name_label = Label3D.new()
	_name_label.text = "ELDER BARNABY" if role == CompanionRole.BARNABY else "SCOUT PIPPIN"
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 34
	_name_label.outline_size = 8
	_name_label.modulate = Color(1.0, 0.88, 0.42) if role == CompanionRole.BARNABY else Color(0.42, 0.96, 1.0)
	_name_label.outline_modulate = Color(0.04, 0.08, 0.16, 0.95)
	_name_label.pixel_size = 0.0085
	_name_label.position = Vector3(0.0, 3.05 if role == CompanionRole.BARNABY else 2.85, 0.0)
	add_child(_name_label)


func set_anim(state_name: String, duration: float = 1.6) -> void:
	match state_name:
		"speak":
			_anim_state = AnimState.SPEAK
		"point":
			_anim_state = AnimState.POINT
		"cheer":
			_anim_state = AnimState.CHEER
		"brace":
			_anim_state = AnimState.BRACE
		"toss":
			_anim_state = AnimState.TOSS
		_:
			_anim_state = AnimState.IDLE
	_anim_timer = duration


func play_cheer() -> void:
	set_anim("cheer", 1.35)


func play_brace() -> void:
	set_anim("brace", 1.5)


func play_point() -> void:
	set_anim("point", 1.8)


func play_speak(duration: float = 2.6) -> void:
	set_anim("speak", duration)


func set_cutscene_look_yaw(yaw: float, enabled: bool = true) -> void:
	_look_yaw_override = yaw
	_has_look_override = enabled


func trigger_support_toss(powerup_type: int, target_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	set_anim("toss", 0.95)
	var start_pos := _hand_marker.global_position if _hand_marker != null else (global_position + Vector3(0.0, 1.6, -0.4))
	var col := _get_crate_color(powerup_type)

	var crate_node := Node3D.new()
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3(1.1, 0.95, 1.1)
	box.material = TexCache.get_textured_material(
		"companion_toss_crate_%d" % powerup_type,
		TexCache.TEX_WOOD_CRATE,
		col.lerp(Color.WHITE, 0.25),
		0.35,
		0.15,
		Vector3(0.75, 0.75, 0.75),
		col,
		0.85
	)
	mesh_inst.mesh = box
	crate_node.add_child(mesh_inst)

	var parent_node := get_parent()
	if parent_node != null:
		parent_node.add_child(crate_node)
		crate_node.global_position = start_pos
		_active_flying_crates.append({
			"node": crate_node,
			"start": start_pos,
			"target": target_pos,
			"t": 0.0,
			"dur": 0.88,
			"ptype": powerup_type,
		})
		crate_toss_started.emit(get_companion_id(), powerup_type, target_pos)


func _get_crate_color(ptype: int) -> Color:
	match ptype:
		GameState.PowerUpType.ICE_REPAIR:
			return Color(0.24, 1.0, 0.56)
		GameState.PowerUpType.FREEZE_GRENADE:
			return Color(0.20, 0.92, 1.0)
		GameState.PowerUpType.MULTI_THROW:
			return Color(0.68, 1.0, 0.18)
		GameState.PowerUpType.MEGA_BOMB:
			return Color(1.0, 0.28, 0.20)
		GameState.PowerUpType.TRIPLE_FISH:
			return Color(1.0, 0.70, 0.14)
	return Color(0.45, 0.95, 1.0)


func _clear_flying_crates() -> void:
	for entry: Dictionary in _active_flying_crates:
		var n: Node3D = entry.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_active_flying_crates.clear()


func _exit_tree() -> void:
	_clear_flying_crates()


func _process(delta: float) -> void:
	_idle_t += delta
	_update_flying_crates(delta)

	if _anim_timer > 0.0:
		_anim_timer = maxf(0.0, _anim_timer - delta)
		if _anim_timer <= 0.0:
			_anim_state = AnimState.IDLE

	# Periodic support crate toss during active Story Mode gameplay
	if GameState.phase == GameState.Phase.PLAYING and GameState.selected_mode == GameState.GameMode.STORY:
		var hp_ratio := float(GameState.ledge_hp) / float(maxi(GameState.max_ledge_hp, 1))
		var cd_mult := 1.45 if (role == CompanionRole.BARNABY and hp_ratio < 0.58) else 1.0
		_support_cooldown -= delta * cd_mult
		if _support_cooldown <= 0.0:
			_perform_auto_support(hp_ratio)

	_update_visual_animation(delta)


func _perform_auto_support(hp_ratio: float) -> void:
	var existing_crates := get_tree().get_nodes_in_group("powerup_crates").size()
	if existing_crates >= 3:
		_support_cooldown = 4.5
		return

	if role == CompanionRole.BARNABY:
		_support_cooldown = randf_range(16.0, 21.0)
		var ptype := GameState.PowerUpType.ICE_REPAIR if hp_ratio < 0.72 else (
			GameState.PowerUpType.MEGA_BOMB if randf() < 0.55 else GameState.PowerUpType.TRIPLE_FISH
		)
		var target := Vector3(randf_range(-8.5, -1.5), 0.15, randf_range(-16.5, -11.0))
		trigger_support_toss(ptype, target)
	else:
		_support_cooldown = randf_range(15.0, 20.0)
		var ptype := GameState.PowerUpType.FREEZE_GRENADE if randf() < 0.55 else GameState.PowerUpType.MULTI_THROW
		var target := Vector3(randf_range(1.5, 8.5), 0.15, randf_range(-17.5, -11.5))
		trigger_support_toss(ptype, target)


func _update_flying_crates(delta: float) -> void:
	for i in range(_active_flying_crates.size() - 1, -1, -1):
		var entry: Dictionary = _active_flying_crates[i]
		var n: Node3D = entry["node"]
		if not is_instance_valid(n):
			_active_flying_crates.remove_at(i)
			continue
		var t: float = float(entry["t"]) + delta
		var dur: float = float(entry["dur"])
		entry["t"] = t
		var frac := clampf(t / dur, 0.0, 1.0)
		var start_p: Vector3 = entry["start"]
		var target_p: Vector3 = entry["target"]
		var pos := start_p.lerp(target_p, frac)
		pos.y += sin(frac * PI) * 5.8
		n.global_position = pos
		n.rotation += Vector3(delta * 5.2, delta * 6.8, delta * 3.4)
		if frac >= 1.0:
			var ptype: int = int(entry["ptype"])
			n.queue_free()
			_active_flying_crates.remove_at(i)
			crate_toss_landed.emit(get_companion_id(), ptype, target_p)


func _update_visual_animation(delta: float) -> void:
	if _visual_root == null:
		return

	var target_yaw := _look_yaw_override if _has_look_override else _base_yaw
	var pitch := 0.0
	var roll := 0.0
	var hop_y := 0.0
	var sy := 1.0 + sin(_idle_t * 2.8) * 0.024
	var sxz := 1.0 - sin(_idle_t * 2.8) * 0.012

	if _staff_tip != null:
		_staff_tip.rotation.y += delta * 2.4
	if _beacon_mesh != null:
		var pulse := 0.85 + 0.35 * sin(_idle_t * 7.0)
		_beacon_mesh.scale = Vector3(pulse, pulse, pulse)
	if _scarf_tail != null:
		_scarf_tail.rotation.z = 0.18 + sin(_idle_t * 3.4) * 0.12

	match _anim_state:
		AnimState.IDLE:
			if role == CompanionRole.BARNABY:
				pitch = sin(_idle_t * 1.9) * 0.06
				roll = sin(_idle_t * 1.4) * 0.04
			else:
				target_yaw += sin(_idle_t * 1.6) * 0.38
				hop_y = absf(sin(_idle_t * 3.6)) * 0.08
				roll = sin(_idle_t * 3.6) * 0.06
		AnimState.SPEAK:
			var spd := 8.5 if role == CompanionRole.PIPPIN else 5.5
			pitch = sin(_idle_t * spd) * 0.14
			hop_y = absf(sin(_idle_t * spd * 0.7)) * (0.20 if role == CompanionRole.PIPPIN else 0.09)
			roll = sin(_idle_t * spd * 0.5) * 0.10
			target_yaw = (0.45 if role == CompanionRole.BARNABY else -0.45) if not _has_look_override else _look_yaw_override
		AnimState.POINT:
			pitch = -0.22 + sin(_idle_t * 8.0) * 0.06
			hop_y = absf(sin(_idle_t * 6.5)) * 0.24
			target_yaw = 0.05 if role == CompanionRole.BARNABY else -0.05
			sy = 1.08
		AnimState.CHEER:
			hop_y = absf(sin(_idle_t * 11.0)) * 0.72
			roll = sin(_idle_t * 11.0) * 0.24
			sy = 1.0 + absf(sin(_idle_t * 11.0)) * 0.14
			sxz = 1.0 - absf(sin(_idle_t * 11.0)) * 0.06
		AnimState.BRACE:
			pitch = 0.34
			roll = sin(_idle_t * 28.0) * 0.10
			sy = 0.84
			sxz = 1.14
		AnimState.TOSS:
			var p := clampf(1.0 - (_anim_timer / 0.95), 0.0, 1.0)
			if p < 0.35:
				pitch = (p / 0.35) * 0.38
				sy = 0.88
			else:
				var f := (p - 0.35) / 0.65
				pitch = -sin(f * PI) * 0.55
				hop_y = sin(f * PI) * 0.35
				sy = 1.0 + sin(f * PI) * 0.16

	_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, clampf(delta * 8.0, 0.0, 1.0))
	_visual_root.rotation.x = lerpf(_visual_root.rotation.x, pitch, clampf(delta * 10.0, 0.0, 1.0))
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, roll, clampf(delta * 10.0, 0.0, 1.0))
	_visual_root.position.y = lerpf(_visual_root.position.y, hop_y, clampf(delta * 14.0, 0.0, 1.0))
	_visual_root.scale = _visual_root.scale.lerp(Vector3(sxz, sy, sxz), clampf(delta * 12.0, 0.0, 1.0))
