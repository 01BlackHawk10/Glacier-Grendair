extends Node3D

signal collected(powerup_type: int, pos: Vector3)

var powerup_type: int = GameState.PowerUpType.TRIPLE_FISH
var _collected: bool = false
var _age: float = 0.0
var _lifetime: float = 16.0
var _bob_phase: float = 0.0
var _spawn_pop_t: float = 1.0

var _crate_mesh: MeshInstance3D
var _orb_mesh: MeshInstance3D
var _ring_mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("powerup_crates")
	_bob_phase = randf() * TAU


func configure(ptype: int, spawn_pos: Vector3) -> void:
	powerup_type = ptype
	global_position = spawn_pos
	_build_visual()


func _get_theme_color() -> Color:
	match powerup_type:
		GameState.PowerUpType.TRIPLE_FISH:
			return Color(1.0, 0.68, 0.12)
		GameState.PowerUpType.CRYO_FREEZE:
			return Color(0.24, 0.92, 1.0)
		GameState.PowerUpType.MEGA_BOMB:
			return Color(1.0, 0.24, 0.22)
		GameState.PowerUpType.ICE_REPAIR:
			return Color(0.22, 1.0, 0.54)
		GameState.PowerUpType.MULTI_THROW:
			return Color(0.68, 1.0, 0.16)
		GameState.PowerUpType.CLUSTER_FISH:
			return Color(0.92, 0.24, 1.0)
		GameState.PowerUpType.FREEZE_GRENADE:
			return Color(0.16, 0.84, 1.0)
	return Color(1.0, 0.9, 0.2)


func _build_visual() -> void:
	var col := _get_theme_color()
	var is_freeze_crate := (powerup_type == GameState.PowerUpType.FREEZE_GRENADE)

	# Stylized textured tactical supply crate
	_crate_mesh = MeshInstance3D.new()
	_crate_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3(1.55, 1.35, 1.55)
	var crate_tex := TexCache.TEX_ICE_SNOW if is_freeze_crate else TexCache.TEX_WOOD_CRATE
	var cmat := TexCache.get_textured_material(
		"crate_%d" % powerup_type,
		crate_tex,
		col.lerp(Color(1, 1, 1), 0.26),
		0.22 if is_freeze_crate else 0.45,
		0.15,
		Vector3(0.75, 0.75, 0.75),
		col,
		0.68
	)
	box.material = cmat
	_crate_mesh.mesh = box
	_crate_mesh.position.y = 0.65
	add_child(_crate_mesh)

	# Floating crystal beacon above crate
	_orb_mesh = MeshInstance3D.new()
	_orb_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = col.lerp(Color(1, 1, 1), 0.48)

	if powerup_type == GameState.PowerUpType.CLUSTER_FISH:
		var sphere := SphereMesh.new()
		sphere.radius = 0.42
		sphere.height = 0.84
		sphere.radial_segments = 10
		sphere.rings = 6
		sphere.material = omat
		_orb_mesh.mesh = sphere
		_orb_mesh.position.y = 2.08
		add_child(_orb_mesh)
		for i in range(3):
			var ang := float(i) * TAU / 3.0
			var sat := MeshInstance3D.new()
			sat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.44
			sm.radial_segments = 8
			sm.rings = 5
			sm.material = omat
			sat.mesh = sm
			sat.position = Vector3(cos(ang) * 0.62, 0.0, sin(ang) * 0.62)
			_orb_mesh.add_child(sat)
	elif powerup_type == GameState.PowerUpType.MULTI_THROW:
		var prism := PrismMesh.new()
		prism.size = Vector3(0.65, 1.0, 0.65)
		prism.material = omat
		_orb_mesh.mesh = prism
		_orb_mesh.position.y = 2.08
		add_child(_orb_mesh)
		for side in [-1.0, 1.0]:
			var wing := MeshInstance3D.new()
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var wp := PrismMesh.new()
			wp.size = Vector3(0.45, 0.75, 0.45)
			wp.material = omat
			wing.mesh = wp
			wing.position = Vector3(side * 0.58, -0.1, 0.0)
			wing.rotation.z = -side * 0.35
			_orb_mesh.add_child(wing)
	elif is_freeze_crate:
		# Crystalline snowflake star beacon!
		var core := BoxMesh.new()
		core.size = Vector3(0.76, 0.76, 0.76)
		core.material = omat
		_orb_mesh.mesh = core
		_orb_mesh.position.y = 2.15
		_orb_mesh.rotation = Vector3(PI * 0.25, 0.0, PI * 0.25)
		add_child(_orb_mesh)
		for axis in range(3):
			var spike := MeshInstance3D.new()
			spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sm := BoxMesh.new()
			sm.size = Vector3(1.38, 0.20, 0.20) if axis == 0 else (Vector3(0.20, 1.38, 0.20) if axis == 1 else Vector3(0.20, 0.20, 1.38))
			sm.material = omat
			spike.mesh = sm
			_orb_mesh.add_child(spike)
	else:
		var prism := PrismMesh.new()
		prism.size = Vector3(0.85, 1.05, 0.85)
		prism.material = omat
		_orb_mesh.mesh = prism
		_orb_mesh.position.y = 2.05
		add_child(_orb_mesh)

	# Water halo ring so players spot crates immediately (no shadow / no extra OmniLight for WebGL2 speed)
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var torus := TorusMesh.new()
	torus.inner_radius = 1.45
	torus.outer_radius = 1.78
	torus.rings = 16
	torus.ring_segments = 6
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(col.r, col.g, col.b, 0.92)
	torus.material = rmat
	_ring_mesh.mesh = torus
	_ring_mesh.position.y = 0.22
	add_child(_ring_mesh)


func _process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	if _age >= _lifetime:
		queue_free()
		return

	global_position.y = 0.12 + sin(_age * 3.1 + _bob_phase) * 0.22
	if _spawn_pop_t > 0.0:
		_spawn_pop_t = maxf(0.0, _spawn_pop_t - delta * 3.4)
		var sp := 1.0 - _spawn_pop_t
		var elastic := 1.0 + sin(sp * PI) * 0.34 - (1.0 - sp) * 0.72
		scale = Vector3(elastic, maxf(0.15, elastic), elastic)
	elif scale != Vector3.ONE:
		scale = Vector3.ONE

	var expiring := _age > _lifetime - 3.0
	if _crate_mesh != null:
		_crate_mesh.rotation.y += delta * (2.6 if expiring else 1.4)
		_crate_mesh.rotation.z = sin(_age * (10.0 if expiring else 2.4) + _bob_phase) * (0.22 if expiring else 0.12)
	if _orb_mesh != null:
		_orb_mesh.rotation.y -= delta * (4.8 if expiring else 2.8)
		_orb_mesh.position.y = 2.08 + sin(_age * 4.5 + _bob_phase) * 0.24
	if _ring_mesh != null:
		var pulse := 1.0 + sin(_age * (10.0 if expiring else 5.0)) * (0.18 if expiring else 0.12)
		_ring_mesh.scale = Vector3(pulse, 0.5, pulse)

	if expiring:
		visible = int(_age * 10.0) % 2 == 0


func trigger_pickup() -> void:
	if _collected:
		return
	_collected = true
	remove_from_group("powerup_crates")
	GameState.activate_powerup(powerup_type as GameState.PowerUpType, global_position)
	collected.emit(powerup_type, global_position)
	queue_free()
