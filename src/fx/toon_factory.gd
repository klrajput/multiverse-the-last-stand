class_name ToonFactory
extends RefCounted
## Shared toon material + inverted-hull outline construction (T08 crazy-visuals).

const TOON_SHADER: Shader = preload("res://assets/shaders/toon.gdshader")
const OUTLINE_SHADER: Shader = preload("res://assets/shaders/outline.gdshader")
const BUILDING_SHADER: Shader = preload("res://assets/shaders/building.gdshader")
const DEFAULT_OUTLINE_COLOR: Color = Color(0.055, 0.035, 0.13, 1.0)

static var _toon_cache: Dictionary = {}
static var _outline_cache: Dictionary = {}


static func toon_material(color: Color, emission_color: Color = Color.BLACK, emission_energy: float = 0.0, rim_strength: float = 0.7, rim_color: Color = Color.WHITE, band_low: float = 0.1, band_high: float = 0.56) -> ShaderMaterial:
	var key: String = "%s|%s|%.2f|%.2f|%s|%.2f|%.2f" % [color.to_html(), emission_color.to_html(), emission_energy, rim_strength, rim_color.to_html(), band_low, band_high]
	if _toon_cache.has(key):
		return _toon_cache[key]
	var material := ShaderMaterial.new()
	material.shader = TOON_SHADER
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("emission_color", emission_color)
	material.set_shader_parameter("emission_energy", emission_energy)
	material.set_shader_parameter("rim_color", rim_color)
	material.set_shader_parameter("rim_strength", rim_strength)
	material.set_shader_parameter("band_low", band_low)
	material.set_shader_parameter("band_high", band_high)
	_toon_cache[key] = material
	return material


static func outline_material(width: float = 0.02, color: Color = DEFAULT_OUTLINE_COLOR) -> ShaderMaterial:
	var key: String = "%.4f|%s" % [width, color.to_html()]
	if _outline_cache.has(key):
		return _outline_cache[key]
	var material := ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	material.set_shader_parameter("outline_color", color)
	material.set_shader_parameter("outline_width", width)
	_outline_cache[key] = material
	return material


static func building_material(wall_color: Color, window_colors: Array, emission_energy: float, grid: Vector2, seed_value: float, lit_ratio: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = BUILDING_SHADER
	material.set_shader_parameter("wall_color", wall_color)
	if window_colors.size() > 0:
		material.set_shader_parameter("window_a", window_colors[0])
	if window_colors.size() > 1:
		material.set_shader_parameter("window_b", window_colors[1])
	if window_colors.size() > 2:
		material.set_shader_parameter("window_c", window_colors[2])
	material.set_shader_parameter("emission_energy", emission_energy)
	material.set_shader_parameter("grid", grid)
	material.set_shader_parameter("seed", seed_value)
	material.set_shader_parameter("lit_ratio", lit_ratio)
	return material


static func add_mesh(parent: Node3D, mesh: Mesh, color: Color, emission_color: Color = Color.BLACK, emission_energy: float = 0.0, outline_width: float = 0.02, position: Vector3 = Vector3.ZERO, rotation: Vector3 = Vector3.ZERO, outline_color: Color = DEFAULT_OUTLINE_COLOR, node_name: String = "") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	if node_name != "":
		instance.name = node_name
	instance.mesh = mesh
	instance.material_override = toon_material(color, emission_color, emission_energy)
	instance.position = position
	instance.rotation = rotation
	if outline_width > 0.0:
		var outline := MeshInstance3D.new()
		outline.name = "Outline"
		outline.mesh = mesh
		outline.material_override = outline_material(outline_width, outline_color)
		outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.add_child(outline)
	parent.add_child(instance)
	return instance


static func add_outline_child(instance: MeshInstance3D, width: float = 0.02, color: Color = DEFAULT_OUTLINE_COLOR) -> MeshInstance3D:
	var outline := MeshInstance3D.new()
	outline.name = "Outline"
	outline.mesh = instance.mesh
	outline.material_override = outline_material(width, color)
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.add_child(outline)
	return outline
