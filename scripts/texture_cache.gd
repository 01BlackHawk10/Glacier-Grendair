class_name TexCache
extends RefCounted

const TEX_ICE_SNOW: Texture2D = preload("res://assets/textures/tex_ice_snow.png")
const TEX_VOLCANIC_ROCK: Texture2D = preload("res://assets/textures/tex_volcanic_rock.png")
const TEX_NEON_CIRCUIT: Texture2D = preload("res://assets/textures/tex_neon_circuit.png")
const TEX_WOOD_CRATE: Texture2D = preload("res://assets/textures/tex_wood_crate.png")
const TEX_METAL_HAZARD: Texture2D = preload("res://assets/textures/tex_metal_hazard.png")
const TEX_ORCA_SKIN: Texture2D = preload("res://assets/textures/tex_orca_skin.png")
const TEX_PENGUIN_GEAR: Texture2D = preload("res://assets/textures/tex_penguin_gear.png")
const TEX_WATER_CAUSTICS: Texture2D = preload("res://assets/textures/tex_water_caustics.png")

static var _mat_cache: Dictionary = {}


static func clear_cache() -> void:
	_mat_cache.clear()


static func get_textured_material(
	cache_key: String,
	tex: Texture2D,
	albedo: Color = Color.WHITE,
	roughness: float = 0.5,
	metallic: float = 0.0,
	uv_scale: Vector3 = Vector3(0.45, 0.45, 0.45),
	emission: Color = Color.BLACK,
	emission_str: float = 0.0,
	transparent: bool = false
) -> StandardMaterial3D:
	if _mat_cache.has(cache_key):
		var cached: Variant = _mat_cache[cache_key]
		if cached is StandardMaterial3D and is_instance_valid(cached):
			return cached as StandardMaterial3D

	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	if tex != null:
		m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = uv_scale
	m.roughness = roughness
	m.metallic = metallic
	if emission_str > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_str
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[cache_key] = m
	return m


static func enhance_model_with_texture(
	node: Node,
	tex: Texture2D,
	uv_scale: Vector3 = Vector3(0.55, 0.55, 0.55),
	roughness_mul: float = 1.0
) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or tex == null:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var surf_count := mi.mesh.get_surface_count()
			for s in range(surf_count):
				var existing: Material = mi.get_active_material(s)
				if existing is StandardMaterial3D and is_instance_valid(existing):
					var sm := existing as StandardMaterial3D
					if sm.albedo_texture == tex:
						continue
					var cache_key := "enh_%d_%d_%s_%.2f_%.2f" % [
						mi.mesh.get_instance_id(), s, tex.resource_path, uv_scale.x, roughness_mul
					]
					var dup: StandardMaterial3D = null
					if _mat_cache.has(cache_key):
						var cached: Variant = _mat_cache[cache_key]
						if cached is StandardMaterial3D and is_instance_valid(cached):
							dup = cached as StandardMaterial3D
					if dup == null:
						dup = sm.duplicate() as StandardMaterial3D
						if dup != null:
							dup.albedo_texture = tex
							dup.uv1_triplanar = true
							dup.uv1_scale = uv_scale
							if roughness_mul != 1.0:
								dup.roughness = clampf(dup.roughness * roughness_mul, 0.08, 1.0)
							_mat_cache[cache_key] = dup
					if dup != null and is_instance_valid(dup) and dup.get_rid().is_valid():
						if mi.get_surface_override_material(s) != dup:
							mi.set_surface_override_material(s, dup)
	for c in node.get_children():
		enhance_model_with_texture(c, tex, uv_scale, roughness_mul)


static func disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		disable_shadows_recursive(c)
