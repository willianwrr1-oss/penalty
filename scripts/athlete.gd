extends Node3D
## Atleta com esqueleto. Malha, ossos e animações vêm de assets/player.bin (tools/make_players.py).
static var data := {}
var pivot := Node3D.new()
var skel := Skeleton3D.new()
var mats: Array[ShaderMaterial] = []
var clip := {}
var time := 0.0
var rate := 1.0
var loop := false
var fade := 0.0
var fade_t := 0.0
var from_q: Array[Quaternion] = []
var from_root := Vector3.ZERO
var offset := Vector3.ZERO
var queue_name := ""
var queue_fade := 0.0
var last_q: Array[Quaternion] = []
var last_root := Vector3.ZERO

static func _text(f: FileAccess) -> String:
	return f.get_buffer(f.get_32()).get_string_from_utf8()

static func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var a := f.get_buffer(n * 12).to_float32_array()
	var out := PackedVector3Array(); out.resize(n)
	for i in n: out[i] = Vector3(a[i*3], a[i*3+1], a[i*3+2])
	return out

static func _v2(f: FileAccess, n: int) -> PackedVector2Array:
	var a := f.get_buffer(n * 8).to_float32_array()
	var out := PackedVector2Array(); out.resize(n)
	for i in n: out[i] = Vector2(a[i*2], a[i*2+1])
	return out

static func _v4(f: FileAccess, n: int) -> PackedVector4Array:
	var a := f.get_buffer(n * 16).to_float32_array()
	var out := PackedVector4Array(); out.resize(n)
	for i in n: out[i] = Vector4(a[i*4], a[i*4+1], a[i*4+2], a[i*4+3])
	return out

static func _load() -> void:
	var f := FileAccess.open("res://assets/player.bin", FileAccess.READ)
	assert(f.get_32() == 3)
	var nb := f.get_32(); var ns := f.get_32()
	var names: Array = []; var parents: Array = []; var joints: Array = []
	for i in nb:
		names.append(_text(f)); var p := f.get_32()
		parents.append(-1 if p == 0xFFFFFFFF else p)
		joints.append(Vector3(f.get_float(), f.get_float(), f.get_float()))
	var am := ArrayMesh.new(); var parts: Array = []
	for s in ns:
		parts.append(f.get_32()); var nv := f.get_32(); var ni := f.get_32()
		var a: Array = []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_INDEX] = f.get_buffer(ni*4).to_int32_array()
		a[Mesh.ARRAY_VERTEX] = _v3(f, nv)
		a[Mesh.ARRAY_NORMAL] = _v3(f, nv)
		a[Mesh.ARRAY_TEX_UV] = _v2(f, nv)
		a[Mesh.ARRAY_TEX_UV2] = _v2(f, nv)
		a[Mesh.ARRAY_BONES] = f.get_buffer(nv*16).to_int32_array()
		a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(nv*16).to_float32_array()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var clips := {}
	for c in f.get_32():
		var n := _text(f); var frames := f.get_32(); var fps := f.get_float(); var ev := f.get_float()
		var pt := Vector3(f.get_float(), f.get_float(), f.get_float())
		clips[n] = {"name": n, "frames": frames, "fps": fps, "event": ev, "point": pt,
			"root": _v3(f, frames), "quat": _v4(f, frames*nb)}
	data = {"names": names, "parents": parents, "joints": joints, "mesh": am, "parts": parts, "clips": clips}

func _ready() -> void:
	if data.is_empty(): _load()
	add_child(pivot); pivot.position.y = 1.0
	pivot.add_child(skel); skel.position.y = -1.0
	var skin := Skin.new()
	for i in data.names.size():
		skel.add_bone(data.names[i])
		var p: int = data.parents[i]; var j: Vector3 = data.joints[i]
		if p >= 0: skel.set_bone_parent(i, p)
		skel.set_bone_rest(i, Transform3D(Basis(), j - (data.joints[p] if p >= 0 else Vector3.ZERO)))
		skin.add_bind(i, Transform3D(Basis(), -j))
	skel.reset_bone_poses()
	var mi := MeshInstance3D.new(); mi.mesh = data.mesh; skel.add_child(mi)
	mi.skin = skin; mi.skeleton = NodePath("..")
	mi.custom_aabb = AABB(Vector3(-3,-1.5,-4), Vector3(6,5,8))
	for s in data.parts.size():
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/hair.gdshader" if data.parts[s] == 5 else "res://shaders/athlete.gdshader")
		m.set_shader_parameter("part", data.parts[s])
		mi.set_surface_override_material(s, m); mats.append(m)
	last_q.resize(data.names.size()); last_q.fill(Quaternion.IDENTITY)

func dress(shirt: Color, shorts: Color, socks: Color, keeper := false, skin := Color(0.55,0.33,0.22), number := 10) -> void:
	var trim := Color(0.93,0.93,0.95) if shirt.v < 0.8 or shirt.s > 0.5 else Color(0.06,0.08,0.18)
	var values := {"skin": skin, "shirt": shirt, "shorts": shorts, "socks": socks, "trim": trim,
		"number": number, "keeper": keeper, "hair_length": 0.006 if keeper else 0.013,
		"boot": Color(0.75,0.95,0.12) if keeper else Color(0.95,0.95,0.97)}
	for m in mats:
		for key in values: m.set_shader_parameter(key, values[key])

func length(n: String) -> float:
	var c: Dictionary = data.clips[n]
	return (c.frames - 1) / c.fps

func event_time(n: String) -> float: return data.clips[n].event
func event_point(n: String) -> Vector3: return data.clips[n].point

## toca um movimento com transição suave a partir da pose atual; keep = continua de onde o corpo está
func play(n: String, blend := 0.2, speed := 1.0, looping := false, keep := false) -> void:
	from_q = last_q.duplicate(); from_root = last_root
	clip = data.clips[n]; time = 0.0; rate = speed; loop = looping
	fade = blend; fade_t = 0.0; queue_name = ""
	offset = Vector3(last_root.x, 0, last_root.z) - Vector3(clip.root[0].x, 0, clip.root[0].z) if keep else Vector3.ZERO
	_apply()

## encadeia outro movimento quando o atual terminar
func then(n: String, blend := 0.35) -> void:
	queue_name = n; queue_fade = blend

func advance(dt: float) -> void:
	if clip.is_empty(): return
	time += dt * rate; fade_t += dt
	var full: float = (clip.frames - 1) / clip.fps
	if loop: time = fmod(time, full)
	elif time >= full:
		time = full
		if queue_name != "": play(queue_name, queue_fade, 1.0, false, true)
	_apply()

func _apply() -> void:
	var x: float = time * clip.fps
	var i := clampi(int(x), 0, clip.frames - 1); var j := mini(i + 1, clip.frames - 1); var u := x - i
	var nb := last_q.size()
	var k := 1.0 if fade <= 0.0 else smoothstep(0.0, 1.0, minf(fade_t / fade, 1.0))
	var root: Vector3 = clip.root[i].lerp(clip.root[j], u) + offset
	last_root = from_root.lerp(root, k) if k < 1.0 else root
	skel.set_bone_pose_position(0, last_root)
	var quats: PackedVector4Array = clip.quat
	for b in nb:
		var v := quats[i*nb+b].lerp(quats[j*nb+b], u)
		var q := Quaternion(v.x, v.y, v.z, v.w).normalized()
		if k < 1.0: q = from_q[b].slerp(q, k)
		last_q[b] = q
		skel.set_bone_pose_rotation(b, q)

func hips() -> Vector3:
	return skel.global_transform * last_root
