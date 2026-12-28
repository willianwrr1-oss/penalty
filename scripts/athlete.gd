extends Node3D
## Atleta montado a partir de assets/player.bin; cada pose é um blend shape.
const POSES := ["idle","ready","dive","run_a","run_b","back","kick"]
var pivot := Node3D.new()
var mesh := MeshInstance3D.new()
var mats: Array[StandardMaterial3D] = []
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
	for m in nm:
		var nv := f.get_32(); var ni := f.get_32()
		var idx := f.get_buffer(ni * 4).to_int32_array()
		var shapes: Array = []
		var base: Array = []
		for p in np:
			var v := _vec3(f.get_buffer(nv * 12).to_float32_array())
			var n := _vec3(f.get_buffer(nv * 12).to_float32_array())
			if p == 0:
				base.resize(Mesh.ARRAY_MAX)
				base[Mesh.ARRAY_VERTEX] = v; base[Mesh.ARRAY_NORMAL] = n; base[Mesh.ARRAY_INDEX] = idx
			else:
				var s: Array = []; s.resize(Mesh.ARRAY_MAX)
				s[Mesh.ARRAY_VERTEX] = v; s[Mesh.ARRAY_NORMAL] = n
				shapes.append(s)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, shapes)
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.75
		am.surface_set_material(m, mat); mats.append(mat)
	am.custom_aabb = AABB(Vector3(-2,-0.5,-2), Vector3(4,3.5,4))
	mesh.mesh = am

func _vec3(a: PackedFloat32Array) -> PackedVector3Array:
	var out := PackedVector3Array(); out.resize(a.size() / 3)
	for i in out.size(): out[i] = Vector3(a[i*3], a[i*3+1], a[i*3+2])
	return out

## ordem: pele, camisa, calção, meião, chuteira, cabelo, mãos, antebraço
func dress(shirt: Color, shorts: Color, socks: Color, keeper := false, skin := Color(0.55,0.33,0.22)) -> void:
	var c := [skin, shirt, shorts, socks, Color(0.03,0.03,0.035), Color(0.035,0.022,0.016),
		Color(0.85,0.88,0.9) if keeper else skin, shirt if keeper else skin]
	for i in mats.size(): mats[i].albedo_color = c[i]
	mats[4].roughness = 0.35
	mats[0].roughness = 0.6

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
