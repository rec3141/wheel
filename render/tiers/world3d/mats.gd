class_name W3DMats
extends RefCounted
## Material registry for a free-3D scene. Every ShaderMaterial made here is
## remembered so the view can push the shared uniforms (time_s, motion,
## light_level and the decay states) to all of them once per frame.
## Standard PBR materials come from Assets3D (CC0, with fallbacks).

const DIR := "res://render/tiers/world3d/shaders/"

var all: Array[ShaderMaterial] = []
var by_name: Dictionary = {}
static var _shaders: Dictionary = {}

static func shader(name: String) -> Shader:
	if not _shaders.has(name):
		_shaders[name] = load(DIR + name + ".gdshader")
	return _shaders[name]

## A ShaderMaterial of shaders/<shader_name>.gdshader with params; `key`
## names it for later lookup (get_mat).
func make(shader_name: String, params := {}, key := "") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(shader_name)
	for k in params:
		m.set_shader_parameter(k, _v(params[k]))
	all.append(m)
	if key != "":
		by_name[key] = m
	return m

func get_mat(key: String) -> Material:
	return by_name.get(key)

## Set one uniform on every registered material.
func set_all(param: String, value) -> void:
	for m in all:
		m.set_shader_parameter(param, value)

## A CC0 PBR material by Assets3D id, copied and tinted (shared by key).
func pbr(id: String, key: String, opts := {}, tint = null, emission = null) -> BaseMaterial3D:
	if by_name.has(key):
		return by_name[key]
	var m: BaseMaterial3D = Assets3D.material(id, opts).duplicate()
	if tint != null:
		m.albedo_color = _v(tint)
	if emission != null:
		m.emission_enabled = true
		m.emission = _v(emission)
		m.emission_energy_multiplier = 1.0
	by_name[key] = m
	return m

static func _v(x):
	if x is String and x.begins_with("#") and Color.html_is_valid(x):
		return Color.html(x)
	return x
