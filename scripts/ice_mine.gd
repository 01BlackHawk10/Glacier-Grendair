extends Node3D

signal mine_exploded(pos: Vector3, blast_radius: float)

@export var blast_radius: float = 9.2

var _triggered: bool = false
var _bob_phase: float = 0.0
var _age: float = 0.0
var _visual: Node3D


func _ready() -> void:
	add_to_group("ice_mines")
	_bob_phase = randf() * TAU
	_visual = get_node_or_null("Visual")
	if _visual != null:
		TexCache.enhance_model_with_texture(_visual, TexCache.TEX_METAL_HAZARD, Vector3(0.9, 0.9, 0.9))
		TexCache.disable_shadows_recursive(_visual)


func _process(delta: float) -> void:
	_age += delta
	global_position.y = 0.08 + sin(_age * 2.8 + _bob_phase) * 0.22
	if _visual != null:
		if _triggered:
			_visual.rotation.y += delta * 14.0
			_visual.position.x = sin(_age * 68.0) * 0.14
			var swell := 1.25 + sin(_age * 45.0) * 0.22
			_visual.scale = Vector3(swell, swell * 0.85, swell)
		else:
			_visual.rotation.y += delta * 0.9
			_visual.rotation.z = sin(_age * 2.1 + _bob_phase) * 0.14
			var warn := 1.0 + sin(_age * 4.8 + _bob_phase) * 0.05
			_visual.scale = Vector3(warn, warn, warn)


func trigger_chain_detonation() -> void:
	if _triggered:
		return
	_triggered = true
	remove_from_group("ice_mines")
	if _visual != null:
		_visual.scale = Vector3(1.52, 1.18, 1.52)
	await get_tree().create_timer(0.09).timeout
	if not is_inside_tree():
		return
	mine_exploded.emit(global_position, blast_radius)
	queue_free()
