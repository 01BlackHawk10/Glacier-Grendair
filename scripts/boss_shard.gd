extends Node3D

signal shard_hit_ledge(damage: int, pos: Vector3)
signal shard_countered(pos: Vector3)

var velocity: Vector3 = Vector3.ZERO
var damage: int = 12
var _alive: bool = true
var _age: float = 0.0
var _crystal: MeshInstance3D
var _ring: MeshInstance3D


func _ready() -> void:
	add_to_group("boss_shards")
	_build_visual()


func launch(start_pos: Vector3, target_pos: Vector3, speed: float = 11.5) -> void:
	global_position = start_pos
	var dir := target_pos - start_pos
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = Vector3(0.0, 0.0, 1.0)
	velocity = dir.normalized() * speed


func _build_visual() -> void:
	_crystal = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = 0.72
	cone.height = 2.6
	cone.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 1.0, 0.72)
	mat.emission_enabled = true
	mat.emission = Color(0.24, 1.0, 0.56)
	mat.emission_energy_multiplier = 1.65
	mat.roughness = 0.2
	cone.material = mat
	_crystal.mesh = cone
	_crystal.rotation.x = PI * 0.5
	_crystal.position.y = 1.05
	add_child(_crystal)

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.05
	torus.outer_radius = 1.35
	torus.rings = 16
	torus.ring_segments = 8
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(1.0, 0.26, 0.34, 0.92)
	torus.material = rmat
	_ring.mesh = torus
	_ring.position.y = 0.22
	add_child(_ring)


func _physics_process(delta: float) -> void:
	if not _alive or GameState.phase != GameState.Phase.PLAYING:
		return
	_age += delta
	var slow := 0.35 if GameState.is_cryo_active() else 1.0
	global_position += velocity * delta * slow
	global_position.y = 0.3 + sin(_age * 8.0) * 0.28
	if _crystal != null:
		_crystal.rotation.z += delta * 7.5
	if _ring != null:
		var pulse := 1.0 + sin(_age * 10.0) * 0.14
		_ring.scale = Vector3(pulse, 0.5, pulse)

	if global_position.z >= -2.5:
		_alive = false
		remove_from_group("boss_shards")
		shard_hit_ledge.emit(damage, global_position)
		queue_free()


func take_blast_counter() -> bool:
	if not _alive:
		return false
	_alive = false
	remove_from_group("boss_shards")
	shard_countered.emit(global_position)
	queue_free()
	return true
