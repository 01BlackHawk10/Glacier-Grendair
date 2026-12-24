extends Node3D

signal seal_scared(seal: Node3D, pos: Vector3)
signal seal_in_danger(seal: Node3D, seal_name: String)

@export var patrol_speed: float = 1.65
@export var patrol_range_x: float = 14.5

var seal_name: String = ""
var is_safe: bool = true
var _scared: bool = false
var _dive_t: float = 0.0
var _age: float = 0.0
var _phase: float = 0.0
var _dir: float = 1.0
var _home_z: float = -6.0
var _danger_timer: float = 0.0
var _danger_emit_cooldown: float = 0.0

var _visual: Node3D
var _halo: MeshInstance3D
var _name_tag: Label3D


func _ready() -> void:
	add_to_group("baby_seals")
	_visual = get_node_or_null("Visual")
	_phase = randf() * TAU
	_dir = 1.0 if randf() < 0.5 else -1.0
	_build_halo()


func configure(spawn_pos: Vector3, display_name: String = "") -> void:
	global_position = spawn_pos
	_home_z = spawn_pos.z
	seal_name = display_name
	if _visual != null:
		_visual.rotation.y = PI * 0.5 if _dir > 0.0 else -PI * 0.5
	if not seal_name.is_empty():
		_build_name_tag()


func _build_name_tag() -> void:
	if _name_tag != null and is_instance_valid(_name_tag):
		_name_tag.queue_free()
	_name_tag = Label3D.new()
	_name_tag.text = seal_name
	_name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_tag.font_size = 32
	_name_tag.outline_size = 8
	_name_tag.modulate = Color(0.56, 1.0, 0.88)
	_name_tag.outline_modulate = Color(0.04, 0.10, 0.18, 0.95)
	_name_tag.pixel_size = 0.0085
	_name_tag.position = Vector3(0.0, 1.75, 0.0)
	add_child(_name_tag)


func notify_danger() -> void:
	if _scared or not is_safe:
		return
	_danger_timer = 1.6
	if _danger_emit_cooldown <= 0.0:
		_danger_emit_cooldown = 7.5
		seal_in_danger.emit(self, seal_name if not seal_name.is_empty() else "Baby Seal")


func _build_halo() -> void:
	_halo = MeshInstance3D.new()
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var torus := TorusMesh.new()
	torus.inner_radius = 1.05
	torus.outer_radius = 1.24
	torus.rings = 18
	torus.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.42, 0.96, 1.0, 0.72)
	torus.material = mat
	_halo.mesh = torus
	_halo.position.y = 0.14
	add_child(_halo)


func _process(delta: float) -> void:
	if _danger_emit_cooldown > 0.0:
		_danger_emit_cooldown = maxf(0.0, _danger_emit_cooldown - delta)
	if _danger_timer > 0.0:
		_danger_timer = maxf(0.0, _danger_timer - delta)

	if _scared:
		_dive_t += delta
		var hop_y := (12.0 * (0.14 - _dive_t)) if _dive_t < 0.14 else -4.8
		global_position.y += hop_y * delta
		global_position.z += 2.6 * delta
		if _visual != null:
			_visual.rotation.x = lerpf(_visual.rotation.x, 1.15 if _dive_t > 0.12 else -0.45, clampf(delta * 10.0, 0.0, 1.0))
			_visual.rotation.z = sin(_dive_t * 42.0) * 0.28 * maxf(0.0, 1.0 - _dive_t * 1.4)
			var s := maxf(0.05, 1.0 - _dive_t * 1.35)
			if _dive_t < 0.12:
				s *= 1.0 + sin((_dive_t / 0.12) * PI) * 0.24
			_visual.scale = Vector3(s, s, s)
		if _dive_t >= 0.72:
			queue_free()
		return

	if _name_tag != null:
		if _danger_timer > 0.0:
			_name_tag.text = "! %s !" % seal_name
			var flash := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.018)
			_name_tag.modulate = Color(1.0, 0.34, 0.42).lerp(Color(1.0, 0.90, 0.32), flash)
		else:
			_name_tag.text = seal_name
			_name_tag.modulate = Color(0.56, 1.0, 0.88)

	if GameState.phase != GameState.Phase.PLAYING:
		# Gentle bobbing even during cutscenes so seals feel alive!
		_age += delta
		global_position.y = 0.14 + sin(_age * 3.2 + _phase) * 0.14
		return

	_age += delta
	global_position.x += _dir * patrol_speed * delta
	if global_position.x > patrol_range_x:
		global_position.x = patrol_range_x
		_dir = -1.0
	elif global_position.x < -patrol_range_x:
		global_position.x = -patrol_range_x
		_dir = 1.0

	global_position.z = _home_z + sin(_age * 1.3 + _phase) * 0.55
	global_position.y = 0.14 + sin(_age * 4.2 + _phase) * 0.18

	if _visual != null:
		# Model faces -Z in local glTF space; rotate so it swims along +X/-X
		var target_yaw := -PI * 0.5 if _dir > 0.0 else PI * 0.5
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, clampf(delta * 6.0, 0.0, 1.0))
		_visual.rotation.z = sin(_age * 6.5 + _phase) * 0.14
		_visual.rotation.x = cos(_age * 4.2 + _phase) * 0.12

	if _halo != null:
		var pulse := 1.0 + sin(_age * 4.5 + _phase) * 0.08
		_halo.scale = Vector3(pulse, 0.5, pulse)


func scare_seal() -> void:
	if _scared or not is_safe:
		return
	is_safe = false
	_scared = true
	remove_from_group("baby_seals")
	if _halo != null:
		_halo.visible = false
	if _name_tag != null:
		_name_tag.visible = false
	seal_scared.emit(self, global_position)
