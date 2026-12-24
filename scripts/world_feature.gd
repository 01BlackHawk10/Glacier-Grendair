extends Node3D

signal vent_erupted(pos: Vector3, radius: float)
signal pylon_discharged(pos: Vector3, radius: float)

enum FeatureType { ICE_FLOE, MAGMA_VENT, NEON_PYLON }

var feature_type: FeatureType = FeatureType.ICE_FLOE
var _age: float = 0.0
var _phase: float = 0.0
var _drift_dir: float = 1.0
var _drift_speed: float = 2.2
var _action_timer: float = 5.0
var _cooldown: float = 0.0
var _erupt_anim: float = 0.0

var _main_mesh: MeshInstance3D
var _accent_mesh: MeshInstance3D
var _ring_mesh: MeshInstance3D
var _geyser_mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("world_features")
	_phase = randf() * TAU
	_drift_dir = 1.0 if randf() < 0.5 else -1.0


func configure(ftype: FeatureType, spawn_pos: Vector3) -> void:
	feature_type = ftype
	global_position = spawn_pos
	_action_timer = randf_range(4.5, 8.5)
	_build_visual()


func _build_visual() -> void:
	match feature_type:
		FeatureType.ICE_FLOE:
			_main_mesh = MeshInstance3D.new()
			_main_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var cyl := CylinderMesh.new()
			cyl.top_radius = 2.35
			cyl.bottom_radius = 2.65
			cyl.height = 0.65
			cyl.radial_segments = 7
			cyl.material = TexCache.get_textured_material(
				"feat_ice_floe", TexCache.TEX_ICE_SNOW,
				Color(0.88, 0.97, 1.0), 0.25, 0.0, Vector3(0.35, 0.35, 0.35),
				Color(0.45, 0.85, 1.0), 0.16
			)
			_main_mesh.mesh = cyl
			_main_mesh.position.y = 0.28
			add_child(_main_mesh)

			_accent_mesh = MeshInstance3D.new()
			_accent_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ridge := PrismMesh.new()
			ridge.size = Vector3(1.5, 1.25, 1.3)
			ridge.material = TexCache.get_textured_material(
				"feat_ice_ridge", TexCache.TEX_ICE_SNOW,
				Color(0.76, 0.94, 1.0), 0.20, 0.0, Vector3(0.55, 0.55, 0.55)
			)
			_accent_mesh.mesh = ridge
			_accent_mesh.position = Vector3(0.35, 1.0, -0.2)
			add_child(_accent_mesh)

		FeatureType.MAGMA_VENT:
			_main_mesh = MeshInstance3D.new()
			_main_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var cone := CylinderMesh.new()
			cone.top_radius = 1.15
			cone.bottom_radius = 2.15
			cone.height = 1.2
			cone.radial_segments = 8
			cone.material = TexCache.get_textured_material(
				"feat_magma_cone", TexCache.TEX_VOLCANIC_ROCK,
				Color(0.35, 0.28, 0.28), 0.82, 0.0, Vector3(0.45, 0.45, 0.45),
				Color(1.0, 0.30, 0.04), 0.18
			)
			_main_mesh.mesh = cone
			_main_mesh.position.y = 0.4
			add_child(_main_mesh)

			_accent_mesh = MeshInstance3D.new()
			_accent_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var pool := CylinderMesh.new()
			pool.top_radius = 0.92
			pool.bottom_radius = 0.92
			pool.height = 0.24
			pool.radial_segments = 8
			var lmat := StandardMaterial3D.new()
			lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			lmat.albedo_color = Color(1.0, 0.45, 0.08)
			pool.material = lmat
			_accent_mesh.mesh = pool
			_accent_mesh.position.y = 0.98
			add_child(_accent_mesh)

			_geyser_mesh = MeshInstance3D.new()
			_geyser_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var g_cyl := CylinderMesh.new()
			g_cyl.top_radius = 0.6
			g_cyl.bottom_radius = 1.05
			g_cyl.height = 5.2
			g_cyl.radial_segments = 8
			var gmat := StandardMaterial3D.new()
			gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gmat.albedo_color = Color(1.0, 0.48, 0.10, 0.92)
			g_cyl.material = gmat
			_geyser_mesh.mesh = g_cyl
			_geyser_mesh.position.y = 3.2
			_geyser_mesh.visible = false
			add_child(_geyser_mesh)

		FeatureType.NEON_PYLON:
			_main_mesh = MeshInstance3D.new()
			_main_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var pillar := CylinderMesh.new()
			pillar.top_radius = 0.42
			pillar.bottom_radius = 0.78
			pillar.height = 3.2
			pillar.radial_segments = 6
			pillar.material = TexCache.get_textured_material(
				"feat_neon_pillar", TexCache.TEX_NEON_CIRCUIT,
				Color(0.24, 0.34, 0.56), 0.25, 0.4, Vector3(0.65, 0.65, 0.65),
				Color(0.14, 0.95, 1.0), 0.85
			)
			_main_mesh.mesh = pillar
			_main_mesh.position.y = 1.4
			add_child(_main_mesh)

			_accent_mesh = MeshInstance3D.new()
			_accent_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var orb := SphereMesh.new()
			orb.radius = 0.62
			orb.height = 1.24
			orb.radial_segments = 10
			orb.rings = 6
			var omat := StandardMaterial3D.new()
			omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			omat.albedo_color = Color(1.0, 0.22, 0.92)
			orb.material = omat
			_accent_mesh.mesh = orb
			_accent_mesh.position.y = 3.25
			add_child(_accent_mesh)

			_ring_mesh = MeshInstance3D.new()
			_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var torus := TorusMesh.new()
			torus.inner_radius = 1.35
			torus.outer_radius = 1.62
			torus.rings = 16
			torus.ring_segments = 6
			var tmat := StandardMaterial3D.new()
			tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tmat.albedo_color = Color(0.18, 0.96, 1.0, 0.85)
			torus.material = tmat
			_ring_mesh.mesh = torus
			_ring_mesh.position.y = 0.3
			add_child(_ring_mesh)


func _process(delta: float) -> void:
	if GameState.phase != GameState.Phase.PLAYING:
		return
	_age += delta
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)

	match feature_type:
		FeatureType.ICE_FLOE:
			global_position.x += _drift_dir * _drift_speed * delta
			if global_position.x > 20.0:
				global_position.x = 20.0
				_drift_dir = -1.0
			elif global_position.x < -20.0:
				global_position.x = -20.0
				_drift_dir = 1.0
			global_position.y = 0.04 + sin(_age * 2.2 + _phase) * 0.14
			if _main_mesh != null:
				_main_mesh.rotation.y += delta * 0.18

		FeatureType.MAGMA_VENT:
			global_position.y = 0.05 + sin(_age * 2.0 + _phase) * 0.08
			if _accent_mesh != null:
				var p := 1.0 + sin(_age * 6.0 + _phase) * 0.12
				_accent_mesh.scale = Vector3(p, 1.0, p)
			_action_timer -= delta
			if _action_timer <= 0.0:
				_action_timer = randf_range(6.5, 10.5)
				trigger_magma_eruption()
			if _erupt_anim > 0.0 and _geyser_mesh != null:
				_erupt_anim = maxf(0.0, _erupt_anim - delta * 1.45)
				_geyser_mesh.visible = _erupt_anim > 0.0
				var s := sin(_erupt_anim * PI)
				_geyser_mesh.scale = Vector3(0.75 + s * 0.65, maxf(0.1, s * 1.45), 0.75 + s * 0.65)
				_geyser_mesh.position.y = 1.0 + s * 2.6

		FeatureType.NEON_PYLON:
			global_position.y = 0.06 + sin(_age * 2.6 + _phase) * 0.14
			if _accent_mesh != null:
				_accent_mesh.position.y = 3.25 + sin(_age * 4.2 + _phase) * 0.25
				var sc := 0.65 if _cooldown > 0.0 else (1.0 + sin(_age * 5.0) * 0.12)
				_accent_mesh.scale = Vector3(sc, sc, sc)
			if _ring_mesh != null:
				_ring_mesh.rotation.y += delta * 2.2
				var rsc := 1.0 + sin(_age * 4.0) * 0.10
				_ring_mesh.scale = Vector3(rsc, 0.5, rsc)


func trigger_magma_eruption() -> void:
	if feature_type != FeatureType.MAGMA_VENT or _cooldown > 0.0:
		return
	_cooldown = 2.5
	_erupt_anim = 1.0
	vent_erupted.emit(global_position, 5.2)


func trigger_pylon_emp() -> void:
	if feature_type != FeatureType.NEON_PYLON or _cooldown > 0.0:
		return
	_cooldown = 4.5
	pylon_discharged.emit(global_position, 7.6)
