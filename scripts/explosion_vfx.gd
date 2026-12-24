extends Node3D

# Shared low-poly meshes so explosions do ZERO mesh allocations at runtime
static var _shared_core_mesh: SphereMesh
static var _shared_fire_mesh: SphereMesh
static var _shared_ring_mesh: TorusMesh
static var _shared_geyser_mesh: CylinderMesh
static var _shared_debris_mesh: BoxMesh
static var _shared_dome_mesh: SphereMesh
static var _shared_debris_mat: StandardMaterial3D
static var _active_lights: int = 0
const MAX_ACTIVE_LIGHTS := 1

var _elapsed: float = 0.0
var _duration: float = 0.84
var _scale_mult: float = 1.0
var _is_mega: bool = false
var _is_freeze: bool = false
var _near_ledge: bool = false
var _has_light: bool = false

var _core_sphere: MeshInstance3D
var _fire_sphere: MeshInstance3D
var _shock_ring: MeshInstance3D
var _shock_ring_2: MeshInstance3D
var _shock_dome: MeshInstance3D
var _geyser: MeshInstance3D
var _flash_light: OmniLight3D

var _debris_mm: MultiMeshInstance3D
var _debris_count: int = 0
var _debris_pos: PackedVector3Array = PackedVector3Array()
var _debris_vel: PackedVector3Array = PackedVector3Array()
var _debris_rot: PackedVector3Array = PackedVector3Array()
var _debris_rot_vel: PackedVector3Array = PackedVector3Array()
var _debris_scale: PackedFloat32Array = PackedFloat32Array()

var _core_mat: StandardMaterial3D
var _fire_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _ring2_mat: StandardMaterial3D
var _dome_mat: StandardMaterial3D
var _geyser_mat: StandardMaterial3D


static func _ensure_shared_meshes() -> void:
	if _shared_core_mesh != null:
		return
	var fallback_mat := StandardMaterial3D.new()
	fallback_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fallback_mat.albedo_color = Color.WHITE

	_shared_core_mesh = SphereMesh.new()
	_shared_core_mesh.radial_segments = 10
	_shared_core_mesh.rings = 6
	_shared_core_mesh.material = fallback_mat

	_shared_fire_mesh = SphereMesh.new()
	_shared_fire_mesh.radial_segments = 12
	_shared_fire_mesh.rings = 8
	_shared_fire_mesh.material = fallback_mat

	_shared_ring_mesh = TorusMesh.new()
	_shared_ring_mesh.inner_radius = 0.72
	_shared_ring_mesh.outer_radius = 1.0
	_shared_ring_mesh.rings = 18
	_shared_ring_mesh.ring_segments = 6
	_shared_ring_mesh.material = fallback_mat

	_shared_geyser_mesh = CylinderMesh.new()
	_shared_geyser_mesh.top_radius = 0.90
	_shared_geyser_mesh.bottom_radius = 1.55
	_shared_geyser_mesh.height = 4.4
	_shared_geyser_mesh.radial_segments = 8
	_shared_geyser_mesh.material = fallback_mat

	_shared_debris_mesh = BoxMesh.new()
	_shared_debris_mesh.size = Vector3(0.50, 0.50, 0.50)
	_shared_debris_mesh.material = fallback_mat

	_shared_dome_mesh = SphereMesh.new()
	_shared_dome_mesh.radial_segments = 12
	_shared_dome_mesh.rings = 6
	_shared_dome_mesh.is_hemisphere = true
	_shared_dome_mesh.material = fallback_mat

	_shared_debris_mat = StandardMaterial3D.new()
	_shared_debris_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_debris_mat.disable_fog = true
	_shared_debris_mat.vertex_color_use_as_albedo = true


static func clear_shared() -> void:
	_shared_core_mesh = null
	_shared_fire_mesh = null
	_shared_ring_mesh = null
	_shared_geyser_mesh = null
	_shared_debris_mesh = null
	_shared_dome_mesh = null
	_shared_debris_mat = null
	_active_lights = 0


func _exit_tree() -> void:
	if _has_light:
		_has_light = false
		_active_lights = maxi(0, _active_lights - 1)


func setup(blast_radius: float, is_mega: bool = false, is_freeze: bool = false, near_ledge: bool = false) -> void:
	_ensure_shared_meshes()
	_is_mega = is_mega
	_is_freeze = is_freeze
	_near_ledge = near_ledge
	_scale_mult = clampf(blast_radius / 4.6, 0.85, 2.35)
	_duration = 1.08 if is_mega else (0.90 if is_freeze else 0.78)
	_build_vfx()


func _make_vibrant_mat(col: Color, alpha: bool = true, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = col
	return m


func _build_vfx() -> void:
	# Dynamic flash light only on mega blasts for WebGL2 smoothness
	if _is_mega and _active_lights < MAX_ACTIVE_LIGHTS:
		_has_light = true
		_active_lights += 1
		_flash_light = OmniLight3D.new()
		_flash_light.light_color = Color(0.28, 0.92, 1.0) if _is_freeze else Color(1.0, 0.68, 0.18)
		_flash_light.light_energy = 1.45
		_flash_light.omni_range = 14.0
		_flash_light.shadow_enabled = false
		_flash_light.position.y = 1.5
		add_child(_flash_light)

	# 1. White-hot / icy core flash
	_core_sphere = MeshInstance3D.new()
	_core_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core_sphere.mesh = _shared_core_mesh
	_core_mat = _make_vibrant_mat(
		Color(0.75, 0.98, 1.0, 1.0) if _is_freeze else Color(1.0, 0.96, 0.42, 1.0),
		true, true
	)
	_core_sphere.material_override = _core_mat
	add_child(_core_sphere)

	# 2. Outer fireball or frost burst sphere
	_fire_sphere = MeshInstance3D.new()
	_fire_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire_sphere.mesh = _shared_fire_mesh
	var fire_col := Color(0.18, 0.86, 1.0, 0.92) if _is_freeze else (
		Color(1.0, 0.28, 0.02, 0.96) if _is_mega else Color(1.0, 0.46, 0.04, 0.94)
	)
	_fire_mat = _make_vibrant_mat(fire_col, true, true)
	_fire_sphere.material_override = _fire_mat
	add_child(_fire_sphere)

	# 3. Primary expanding shockwave ring
	_shock_ring = MeshInstance3D.new()
	_shock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock_ring.mesh = _shared_ring_mesh
	var ring1_col := Color(0.42, 0.96, 1.0, 0.96) if _is_freeze else (
		Color(1.0, 0.82, 0.24, 0.98) if _is_mega else Color(0.92, 0.99, 1.0, 0.95)
	)
	_ring_mat = _make_vibrant_mat(ring1_col, true, _is_mega or _is_freeze)
	_shock_ring.material_override = _ring_mat
	_shock_ring.position.y = 0.22
	add_child(_shock_ring)

	# 4. Secondary delayed high-velocity pressure shockwave ring + 3D dome on Mega / Freeze blasts only
	if _is_mega or _is_freeze:
		_shock_ring_2 = MeshInstance3D.new()
		_shock_ring_2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shock_ring_2.mesh = _shared_ring_mesh
		var ring2_col := Color(0.84, 0.99, 1.0, 0.92) if _is_freeze else Color(1.0, 0.44, 0.12, 0.92)
		_ring2_mat = _make_vibrant_mat(ring2_col, true, true)
		_shock_ring_2.material_override = _ring2_mat
		_shock_ring_2.position.y = 0.45
		add_child(_shock_ring_2)

		_shock_dome = MeshInstance3D.new()
		_shock_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shock_dome.mesh = _shared_dome_mesh
		var dome_col := Color(0.28, 0.92, 1.0, 0.48) if _is_freeze else Color(1.0, 0.62, 0.16, 0.45)
		_dome_mat = _make_vibrant_mat(dome_col, true, true)
		_shock_dome.material_override = _dome_mat
		_shock_dome.position.y = 0.05
		add_child(_shock_dome)

	# 5. Towering icy water/frost geyser column
	_geyser = MeshInstance3D.new()
	_geyser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_geyser.mesh = _shared_geyser_mesh
	_geyser_mat = _make_vibrant_mat(
		Color(0.45, 0.95, 1.0, 0.88) if _is_freeze else Color(0.68, 0.96, 1.0, 0.86),
		true
	)
	_geyser.material_override = _geyser_mat
	_geyser.position.y = 1.6
	add_child(_geyser)

	# 6. Single-draw-call MultiMeshInstance3D for flying cartoon chunks / frost crystals!
	_debris_count = 12 if _is_mega else (8 if (_is_freeze or _near_ledge) else 5)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _shared_debris_mesh
	mm.instance_count = _debris_count

	_debris_mm = MultiMeshInstance3D.new()
	_debris_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debris_mm.multimesh = mm
	_debris_mm.material_override = _shared_debris_mat
	add_child(_debris_mm)

	_debris_pos.resize(_debris_count)
	_debris_vel.resize(_debris_count)
	_debris_rot.resize(_debris_count)
	_debris_rot_vel.resize(_debris_count)
	_debris_scale.resize(_debris_count)

	for i in range(_debris_count):
		var ang := randf() * TAU
		var spd := randf_range(5.8, 14.8) * _scale_mult
		_debris_pos[i] = Vector3.ZERO
		_debris_vel[i] = Vector3(cos(ang) * spd, randf_range(9.5, 18.2) * _scale_mult, sin(ang) * spd)
		_debris_rot[i] = Vector3.ZERO
		_debris_rot_vel[i] = Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		_debris_scale[i] = randf_range(0.75, 1.45) * _scale_mult

		var col: Color
		if _is_freeze:
			if i % 3 == 0:
				col = Color(0.88, 0.99, 1.0)
			elif i % 3 == 1:
				col = Color(0.24, 0.90, 1.0)
			else:
				col = Color(0.48, 0.78, 1.0)
		else:
			if i % 3 == 0:
				col = Color(1.0, 0.92, 0.14)
			elif i % 3 == 1:
				col = Color(1.0, 0.30, 0.04)
			else:
				col = Color(0.84, 0.98, 1.0)
		mm.set_instance_color(i, col)
		mm.set_instance_transform(i, Transform3D.IDENTITY)


func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	if t >= 1.0:
		queue_free()
		return

	var inv_t := 1.0 - t
	var ease_out := 1.0 - inv_t * inv_t * inv_t

	if _flash_light != null:
		_flash_light.light_energy = maxf(0.0, (1.0 - t * 3.5) * (1.45 if _is_mega else 0.95))

	if _core_sphere != null and _core_mat != null:
		var cs := (1.1 + ease_out * 4.0) * _scale_mult
		_core_sphere.scale = Vector3(cs, cs, cs)
		_core_mat.albedo_color.a = clampf(1.0 - t * 2.2, 0.0, 1.0)

	if _fire_sphere != null and _fire_mat != null:
		var fs := (1.3 + ease_out * 5.6) * _scale_mult
		_fire_sphere.scale = Vector3(fs, fs * 0.92, fs)
		_fire_sphere.position.y = ease_out * 1.9 * _scale_mult
		_fire_mat.albedo_color.a = clampf(1.0 - t * sqrt(t), 0.0, 1.0)

	if _shock_ring != null and _ring_mat != null:
		var rs := (1.1 + ease_out * (10.5 if _is_mega else 8.4)) * _scale_mult
		_shock_ring.scale = Vector3(rs, 0.45, rs)
		_ring_mat.albedo_color.a = clampf(1.0 - t * 1.15, 0.0, 1.0)

	if _shock_ring_2 != null and _ring2_mat != null:
		var t2 := clampf((t - 0.10) / 0.90, 0.0, 1.0)
		var inv_t2 := 1.0 - t2
		var e2 := 1.0 - inv_t2 * inv_t2
		var rs2 := (0.8 + e2 * (13.2 if _is_mega else 9.8)) * _scale_mult
		_shock_ring_2.scale = Vector3(rs2, 0.55, rs2)
		_shock_ring_2.position.y = 0.35 + e2 * 1.2
		_ring2_mat.albedo_color.a = clampf(inv_t2 * 0.92, 0.0, 1.0)

	if _shock_dome != null and _dome_mat != null:
		var ds := (0.9 + ease_out * (6.8 if _is_mega else 4.8)) * _scale_mult
		_shock_dome.scale = Vector3(ds, ds * 0.72, ds)
		_dome_mat.albedo_color.a = clampf((1.0 - t * 1.45) * 0.48, 0.0, 0.48)

	if _geyser != null and _geyser_mat != null:
		var s_t := sin(t * PI)
		var g_height := s_t * 1.85 * _scale_mult
		var g_rad := (0.75 + ease_out * 1.45) * _scale_mult
		_geyser.scale = Vector3(g_rad, maxf(g_height, 0.05), g_rad)
		_geyser.position.y = g_height * 1.65
		_geyser_mat.albedo_color.a = clampf(s_t * 0.86, 0.0, 0.86)

	if _debris_mm != null and _debris_count > 0:
		var mm := _debris_mm.multimesh
		var shrink := maxf(1.0 - t * 0.95, 0.05)
		for i in range(_debris_count):
			var vel := _debris_vel[i]
			vel.y -= 28.0 * delta
			_debris_vel[i] = vel
			var p := _debris_pos[i] + vel * delta
			_debris_pos[i] = p
			var r := _debris_rot[i] + _debris_rot_vel[i] * delta
			_debris_rot[i] = r
			var s := _debris_scale[i] * shrink
			var cs := cos(r.y) * s
			var sn := sin(r.y) * s
			var cx := cos(r.x)
			var sx := sin(r.x)
			var b := Basis(
				Vector3(cs, 0.0, -sn),
				Vector3(sn * sx, cx * s, cs * sx),
				Vector3(sn * cx, -sx * s, cs * cx)
			)
			mm.set_instance_transform(i, Transform3D(b, p))
