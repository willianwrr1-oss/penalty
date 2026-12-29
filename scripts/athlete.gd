extends Node3D
## Atleta animado por ossos. Malha, ossos e animações vêm de assets/player.bin (tools/make_players.py).
## Os ossos são calculados aqui e aplicados no vertex shader (shaders/bones.gdshaderinc), sem Skeleton3D:
## há relatos de falha do esqueleto do motor em alguns celulares Android.
static var data := {}
var pivot := Node3D.new()
var skel := Node3D.new()
var bones := PackedVector4Array()
var pose: Array[Transform3D] = []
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
var body: MeshInstance3D
var twins: Array[MeshInstance3D] = []   # cópias na mesma pose (barreira)
var dressed: Array = []
static var lite := false       # uniforme sem relevo, para aparelhos que não aceitam o completo
static var hair := true
static var noise: ImageTexture

static func _noise() -> ImageTexture:
	if noise == null:
		var n := FastNoiseLite.new(); n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.022; n.fractal_octaves = 2; n.seed = 5
		var img := n.get_seamless_image(256, 256); img.generate_mipmaps()
		noise = ImageTexture.create_from_image(img)
	return noise

static func _shader() -> Shader:
	var s: Shader = load("res://shaders/athlete.gdshader")
	if not lite: return s
	var simple := Shader.new(); simple.code = s.code.replace("//LITE", "#define LITE"); return simple

static func _text(f: FileAccess) -> String:
	return f.get_buffer(f.get_32()).get_string_from_utf8()

## lê vetores em bloco, sem laço: abre bem mais rápido no celular
static func _packed(f: FileAccess, type: int, n: int, stride: int) -> Variant:
	var head := PackedByteArray(); head.resize(8); head.encode_u32(0, type); head.encode_u32(4, n)
	head.append_array(f.get_buffer(n * stride))
	return bytes_to_var(head)

static func _v3(f: FileAccess, n: int) -> PackedVector3Array: return _packed(f, TYPE_PACKED_VECTOR3_ARRAY, n, 12)
static func _v2(f: FileAccess, n: int) -> PackedVector2Array: return _packed(f, TYPE_PACKED_VECTOR2_ARRAY, n, 8)
static func _v4(f: FileAccess, n: int) -> PackedVector4Array: return _packed(f, TYPE_PACKED_VECTOR4_ARRAY, n, 16)

static func _load() -> void:
	var f := FileAccess.open("res://assets/player.bin", FileAccess.READ)
	# leitura fora de assert(): no APK (modo release) o Godot remove o assert com tudo que há dentro
	var format := f.get_32()
	if format != 3: push_error("player.bin em formato inesperado: %d" % format); return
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
		# índices e pesos dos ossos seguem como dados comuns do vértice
		a[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array(Array(f.get_buffer(nv*16).to_int32_array()))
		a[Mesh.ARRAY_CUSTOM1] = f.get_buffer(nv*16).to_float32_array()
		var fmt := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fmt)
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
	var nb: int = data.names.size()
	pose.resize(nb); bones.resize(nb * 3); last_q.resize(nb); last_q.fill(Quaternion.IDENTITY)
	var mi := MeshInstance3D.new(); mi.mesh = data.mesh; skel.add_child(mi); body = mi
	mi.custom_aabb = AABB(Vector3(-3,-1.5,-4), Vector3(6,5,8))
	use_materials(); _send_bones()

func _paint(surface: int, m: Material) -> void:
	body.set_surface_override_material(surface, m)
	for t in twins: t.set_surface_override_material(surface, m)

## repete o corpo nas posições dadas; o primeiro usa o próprio corpo
func copies(places: Array) -> void:
	visible = places.size() > 0
	while twins.size() < places.size() - 1:
		var t := MeshInstance3D.new(); t.mesh = body.mesh; t.custom_aabb = body.custom_aabb; skel.add_child(t); twins.append(t)
		for s in data.parts.size(): t.set_surface_override_material(s, body.get_surface_override_material(s))
	for i in places.size():
		(body if i == 0 else twins[i - 1]).transform = places[i]
	for i in twins.size(): twins[i].visible = i < places.size() - 1

## quanto o corpo saiu do chão em relação ao começo do movimento
func lift() -> float: return last_root.y - clip.root[0].y

func use_materials() -> void:
	mats.clear()
	var shader := _shader()
	for s in data.parts.size():
		var m := ShaderMaterial.new(); m.shader = shader
		if data.parts[s] == 5:
			if hair: m.shader = load("res://shaders/hair.gdshader")
			else: # sem camadas: usa um material totalmente invisível
				var off := StandardMaterial3D.new(); off.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				off.albedo_color = Color(0,0,0,0); _paint(s, off); continue
		m.set_shader_parameter("part", data.parts[s]); m.set_shader_parameter("noise", _noise())
		m.set_shader_parameter("digits", load("res://assets/ui/digits.svg"))
		m.set_shader_parameter("bones", bones)
		_paint(s, m); mats.append(m)

func show_hair(on: bool) -> void:
	var i: int = data.parts.find(5)
	if on:
		use_materials()
		if not dressed.is_empty(): callv("dress", dressed)
	else:
		var off := StandardMaterial3D.new(); off.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		off.albedo_color = Color(0,0,0,0); _paint(i, off)

func dress(shirt: Color, shorts: Color, socks: Color, keeper := false, skin := Color(0.55,0.33,0.22), number := 10, boot := Color(0.95,0.95,0.97), pattern := 0) -> void:
	dressed = [shirt, shorts, socks, keeper, skin, number, boot, pattern]
	var trim := Color(0.93,0.93,0.95) if shirt.v < 0.8 or shirt.s > 0.5 else Color(0.06,0.08,0.18)
	var values := {"skin": skin, "shirt": shirt, "shorts": shorts, "socks": socks, "trim": trim,
		"number": number, "keeper": keeper, "hair_length": 0.006 if keeper else 0.013,
		"boot": Color(0.75,0.95,0.12) if keeper else boot, "pattern": pattern}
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
	var quats: PackedVector4Array = clip.quat
	for b in nb:
		var v := quats[i*nb+b].lerp(quats[j*nb+b], u)
		var q := Quaternion(v.x, v.y, v.z, v.w).normalized()
		if k < 1.0: q = from_q[b].slerp(q, k)
		last_q[b] = q
	_send_bones()

## monta a matriz de cada osso (hierarquia x repouso inverso) e envia aos materiais
func _send_bones() -> void:
	for b in last_q.size():
		var p: int = data.parents[b]; var j: Vector3 = data.joints[b]
		var local := Transform3D(Basis(last_q[b]), last_root if p < 0 else j - data.joints[p])
		pose[b] = local if p < 0 else pose[p] * local
		var m: Transform3D = pose[b] * Transform3D(Basis.IDENTITY, -j)
		bones[b*3] = Vector4(m.basis.x.x, m.basis.y.x, m.basis.z.x, m.origin.x)
		bones[b*3+1] = Vector4(m.basis.x.y, m.basis.y.y, m.basis.z.y, m.origin.y)
		bones[b*3+2] = Vector4(m.basis.x.z, m.basis.y.z, m.basis.z.z, m.origin.z)
	for m in mats: m.set_shader_parameter("bones", bones)

## meio entre os dois punhos, para o que o jogador segura
func hands() -> Vector3:
	var p := Vector3.ZERO
	for sd in ["L", "R"]:
		var b: int = data.names.find("wrist." + sd); p += pose[b].origin * 0.5
	return skel.global_transform * p

func hips() -> Vector3:
	return skel.global_transform * last_root
