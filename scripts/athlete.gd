extends Node3D
## Atleta montado a partir de assets/player.bin; cada pose é um blend shape.
const POSES := ["idle","ready","dive","run_a","run_b","back","kick"]
var pivot := Node3D.new()
var mesh := MeshInstance3D.new()
var mats: Array[ShaderMaterial] = []
var weights := PackedFloat32Array([0,0,0,0,0,0])
var target := PackedFloat32Array([0,0,0,0,0,0])
var speed := 10.0

func _ready() -> void:
	add_child(pivot); pivot.position.y = 1.0
	pivot.add_child(mesh); mesh.position.y = -1.0
	var f := FileAccess.open("res://assets/player.bin", FileAccess.READ)
	var np := f.get_32(); var nm := f.get_32()
	var am := ArrayMesh.new()
	am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for p in range(1, np): am.add_blend_shape(POSES[p])
	for k in nm:
		var m := f.get_32()
		var nv := f.get_32(); var ni := f.get_32()
		var idx := f.get_buffer(ni * 4).to_int32_array()
		var uv := _vec2(f.get_buffer(nv * 8).to_float32_array())
		var uv2 := _vec2(f.get_buffer(nv * 8).to_float32_array())
		var shapes: Array = []
		var base: Array = []
		for p in np:
			var v := _vec3(f.get_buffer(nv * 12).to_float32_array())
			var n := _vec3(f.get_buffer(nv * 12).to_float32_array())
			if p == 0:
				base.resize(Mesh.ARRAY_MAX)
				base[Mesh.ARRAY_TEX_UV] = uv; base[Mesh.ARRAY_TEX_UV2] = uv2
				base[Mesh.ARRAY_VERTEX] = v; base[Mesh.ARRAY_NORMAL] = n; base[Mesh.ARRAY_INDEX] = idx
			else:
				var s: Array = []; s.resize(Mesh.ARRAY_MAX)
				s[Mesh.ARRAY_VERTEX] = v; s[Mesh.ARRAY_NORMAL] = n
				shapes.append(s)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, shapes)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/athlete.gdshader")
		mat.set_shader_parameter("part", m)
		am.surface_set_material(k, mat); mats.append(mat)
	am.custom_aabb = AABB(Vector3(-2,-0.5,-2), Vector3(4,3.5,4))
	mesh.mesh = am

func _vec2(a: PackedFloat32Array) -> PackedVector2Array:
	var out := PackedVector2Array(); out.resize(a.size() / 2)
	for i in out.size(): out[i] = Vector2(a[i*2], a[i*2+1])
	return out

func _vec3(a: PackedFloat32Array) -> PackedVector3Array:
	var out := PackedVector3Array(); out.resize(a.size() / 3)
	for i in out.size(): out[i] = Vector3(a[i*3], a[i*3+1], a[i*3+2])
	return out

func dress(shirt: Color, shorts: Color, socks: Color, keeper := false, skin := Color(0.55,0.33,0.22), number := 10) -> void:
	var trim := Color(0.93,0.93,0.95) if shirt.v < 0.8 or shirt.s > 0.5 else Color(0.06,0.08,0.18)
	var values := {"skin": skin, "shirt": shirt, "shorts": shorts, "socks": socks, "trim": trim,
		"number": number, "keeper": keeper}
	for m in mats:
		for key in values: m.set_shader_parameter(key, values[key])

func pose(name: String, rate := 10.0) -> void:
	target.fill(0.0); speed = rate
	var i := POSES.find(name) - 1
	if i >= 0: target[i] = 1.0

func snap() -> void:
	weights = target.duplicate(); _apply()

func _apply() -> void:
	for i in weights.size(): mesh.set_blend_shape_value(i, weights[i])

func _process(dt: float) -> void:
	var k := 1.0 - exp(-speed * dt)
	for i in weights.size(): weights[i] = lerpf(weights[i], target[i], k)
	_apply()
