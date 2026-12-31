extends Node3D
## Taça do campeonato, montada em código a partir das peças de trophies.gd, com papel picado.
const Trophies := preload("res://scripts/trophies.gd")
const MATS := {"gold": ["ffc42e", 0.55, 0.22, "7a4a00"], "silver": ["dfe5ee", 0.60, 0.20, "2c333e"], "bronze": ["d98a4a", 0.55, 0.30, "4a2208"], "rose": ["ffab94", 0.55, 0.22, "5e2418"],
	"navy": ["10245c", 0.0, 0.3, ""], "black": ["15171c", 0.0, 0.25, ""], "wood": ["6b3a1c", 0.0, 0.45, ""], "green": ["0c5c38", 0.0, 0.3, ""], "wine": ["6a1230", 0.0, 0.3, ""],
	"blue": ["1b56c8", 0.15, 0.25, ""], "red": ["b3142a", 0.05, 0.28, ""], "stone": ["5c626c", 0.0, 0.6, ""], "ice": ["a9dcff", 0.25, 0.08, "1f4a66"]}
static var made := {}
var rain := CPUParticles3D.new()
var body := Node3D.new()
var model := -1
var grip := [0.12, 0.3, 0.3]

func _ready() -> void:
	add_child(body)
	rain.top_level = true; rain.emitting = false; rain.amount = 260; rain.lifetime = 4.5; rain.preprocess = 0.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; rain.emission_box_extents = Vector3(3.2, 0.3, 2.2)
	rain.direction = Vector3.DOWN; rain.spread = 40.0; rain.initial_velocity_min = 0.2; rain.initial_velocity_max = 0.9; rain.gravity = Vector3(0, -0.75, 0)
	rain.particle_flag_rotate_y = true; rain.angular_velocity_min = -260; rain.angular_velocity_max = 260
	var q := QuadMesh.new(); q.size = Vector2(0.045, 0.028); q.orientation = PlaneMesh.FACE_Y
	var pm := StandardMaterial3D.new(); pm.vertex_color_use_as_albedo = true; pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; q.material = pm; q.orientation = PlaneMesh.FACE_Z; rain.mesh = q
	var g := Gradient.new(); g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.6, 0.8]); g.colors = PackedColorArray([Color("ffd21f"), Color("ffffff"), Color("2f6bff"), Color("2ecc8f")])
	rain.color_initial_ramp = g; add_child(rain); hide_cup()

static func _mat(n: String) -> StandardMaterial3D:
	if made.has(n): return made[n]
	var v: Array = MATS[n]; var m := StandardMaterial3D.new(); m.albedo_color = Color(v[0]); m.metallic = v[1]; m.roughness = v[2]; m.metallic_specular = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if v[3] != "": m.emission_enabled = true; m.emission = Color(v[3]); m.emission_energy_multiplier = 0.55; m.rim_enabled = true; m.rim = 0.7; m.rim_tint = 0.6
	made[n] = m; return m

## monta o modelo i, só quando ele muda
func build(i: int) -> void:
	if i == model: return
	model = i; var d: Dictionary = Trophies.LIST[i]; grip = d.grip
	for c in body.get_children(): body.remove_child(c); c.queue_free()
	for p in d.parts:
		var m := _mat(p[1])
		match p[0]:
			"turn": _turn(p[2], m, p[3] if p.size() > 3 else [0, 0.0, 0.0])
			"ring": _add(_torus(p[2], p[3]), m, Transform3D(Basis(Vector3.RIGHT, p[5]), Vector3(0, p[4], 0)))
			"loops":
				for sd in [-1.0, 1.0]: _add(_torus(1.0, p[6] / p[4]), m, Transform3D(Basis(Vector3.RIGHT, PI / 2).scaled(Vector3(p[4], p[5], p[4])), Vector3(sd * p[2], p[3], 0)))
			"ball":
				var s := SphereMesh.new(); s.radius = p[2]; s.height = p[2] * 2.0; s.radial_segments = 40; s.rings = 20; _add(s, m, Transform3D(Basis.IDENTITY, Vector3(0, p[3], 0)))
			"box": var b := BoxMesh.new(); b.size = Vector3(p[2], p[3], p[4]); _add(b, m, Transform3D(Basis.IDENTITY, Vector3(0, p[5] + p[3] / 2.0, 0)))
			"star": _plate(_star(p[2], p[3]), p[4], m, 0.35)
			"plate": _plate(p[2], p[3], m, 0.12)
			"disc": _plate(range(48).map(func(k): return [cos(TAU * k / 48.0) * p[2], p[3] + sin(TAU * k / 48.0) * p[2]]), p[4], m, 0.06)
			"studs":
				for k in p[2]:
					var a: float = TAU * k / p[2] + PI / 2; _bead(p[5], Vector3(cos(a) * p[3], p[4] + sin(a) * p[3], p[6] * 0.5), m); _bead(p[5], Vector3(cos(a) * p[3], p[4] + sin(a) * p[3], -p[6] * 0.5), m)
			"studs_base":
				for k in p[2]:
					var a: float = TAU * k / p[2]; _bead(p[5], Vector3(cos(a) * p[3], p[4], sin(a) * p[3]), m)
			"posts":
				for k in p[2]: _tube(range(17).map(func(j):
					var u: float = j / 16.0; var a: float = TAU * k / p[2] + p[8] * u + 0.3; var r := lerpf(p[3], p[4], u); return Vector3(cos(a) * r, lerpf(p[5], p[6], u), sin(a) * r)), p[7], m)
			"crystal": _facets(p[3], p[2], m)
			"crown":
				for k in p[2]:
					var a: float = TAU * k / p[2]; var w: float = PI / p[2] * 0.8; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
					for v in [Vector3(cos(a - w) * p[3], p[4], sin(a - w) * p[3]), Vector3(cos(a + w) * p[3], p[4], sin(a + w) * p[3]), Vector3(cos(a) * p[3] * 1.08, p[4] + p[5], sin(a) * p[3] * 1.08)]: st.add_vertex(v)
					st.generate_normals(); _add(st.commit(), m); _bead(0.009, Vector3(cos(a) * p[3] * 1.08, p[4] + p[5], sin(a) * p[3] * 1.08), m)

func _add(mesh: Mesh, m: Material, at := Transform3D.IDENTITY) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.transform = at; body.add_child(mi)
func _bead(r: float, at: Vector3, m: Material) -> void:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 12; s.rings = 6; _add(s, m, Transform3D(Basis.IDENTITY, at))
func _torus(r: float, tube: float) -> TorusMesh:
	var t := TorusMesh.new(); t.inner_radius = r - tube; t.outer_radius = r + tube; t.rings = 48; t.ring_segments = 12; return t
func _star(r: float, y: float) -> Array:
	return range(10).map(func(k): var a: float = PI / 2 + TAU * k / 10.0; var q := r if k % 2 == 0 else r * 0.42; return [cos(a) * q, y + sin(a) * q])

## torno: perfil (raio, altura), com gomos [quantos, fundura, torção por metro]
func _turn(profile: Array, m: Material, lobes: Array = [0, 0.0, 0.0]) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var n := 48 if lobes[0] == 0 else maxi(int(lobes[0]) * 8, 48)
	# suaviza as curvas do perfil e mantém os cantos vivos (dobras acima de 50 graus)
	var pts: Array = profile.map(func(p): return Vector2(p[0], p[1])); var line: Array = []; var last := pts.size() - 1
	var tangent := func(i: int, out: bool) -> Vector2:
		var own: Vector2 = pts[mini(i + 1, last)] - pts[mini(i, last - 1)] if out else pts[maxi(i, 1)] - pts[maxi(i - 1, 0)]
		if i == 0 or i == last: return own
		var p: Vector2 = pts[i] - pts[i - 1]; var q: Vector2 = pts[i + 1] - pts[i]
		return (p.normalized() + q.normalized()).normalized() * own.length() if absf(p.angle_to(q)) < 0.87 else own
	for i in last:
		var steps := maxi(4, int(absf(pts[i + 1].y - pts[i].y) / 0.010)); var t0: Vector2 = tangent.call(i, true); var t1: Vector2 = tangent.call(i + 1, false)
		for k in steps:
			var u := k / float(steps); var u2 := u * u; var u3 := u2 * u
			var c: Vector2 = pts[i] * (2 * u3 - 3 * u2 + 1) + t0 * (u3 - 2 * u2 + u) + pts[i + 1] * (3 * u2 - 2 * u3) + t1 * (u3 - u2); line.append([maxf(c.x, 0.0), c.y])
	line.append(profile[-1])
	var at := func(p: Array, a: float) -> Vector3:
		var r: float = p[0] * (1.0 + lobes[1] * cos(lobes[0] * a + lobes[2] * p[1] * lobes[0])); return Vector3(r * cos(a), p[1], r * sin(a))
	for i in line.size() - 1:
		for k in n:
			var a := TAU * k / n; var b := TAU * (k + 1) / n
			var v := [at.call(line[i], a), at.call(line[i], b), at.call(line[i + 1], a), at.call(line[i + 1], b)]
			for j in [0, 1, 2, 1, 3, 2]: st.add_vertex(v[j])
	st.index(); st.generate_normals(); _add(st.commit(), m)

## chapa: contorno plano com espessura e borda chanfrada; bevel é quanto a face encolhe
func _plate(outline: Array, depth: float, m: Material, bevel: float) -> void:
	var pts := PackedVector2Array(outline.map(func(p): return Vector2(p[0], p[1]))); var tri := Geometry2D.triangulate_polygon(pts)
	var mid := Vector2.ZERO
	for p in pts: mid += p / pts.size()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1); var n := pts.size(); var z := depth / 2.0
	for sd in [1.0, -1.0]:
		var flat := func(i: int) -> Vector3: var q := pts[i].lerp(mid, bevel * 0.35); return Vector3(q.x, q.y, sd * z)
		if bevel > 0.3: # estrela facetada, com o centro mais alto
			for i in n: var j := (i + 1) % n; for v in ([Vector3(mid.x, mid.y, sd * z), Vector3(pts[j].x, pts[j].y, sd * z * 0.35), Vector3(pts[i].x, pts[i].y, sd * z * 0.35)] if sd > 0 else [Vector3(mid.x, mid.y, sd * z), Vector3(pts[i].x, pts[i].y, sd * z * 0.35), Vector3(pts[j].x, pts[j].y, sd * z * 0.35)]): st.add_vertex(v)
			continue
		for i in tri.size() / 3:
			for k in ([0, 2, 1] if sd > 0 else [0, 1, 2]): st.add_vertex(flat.call(tri[i * 3 + k]))
		for i in n:
			var j := (i + 1) % n; var a := Vector3(pts[i].x, pts[i].y, sd * z * 0.6); var b := Vector3(pts[j].x, pts[j].y, sd * z * 0.6)
			for v in [a, b, flat.call(i), b, flat.call(j), flat.call(i)]: st.add_vertex(v)
	var side := z * (0.35 if bevel > 0.3 else 0.6)
	for i in n:
		var j := (i + 1) % n; var a := Vector3(pts[i].x, pts[i].y, side); var b := Vector3(pts[j].x, pts[j].y, side); var c := Vector3(a.x, a.y, -side); var d := Vector3(b.x, b.y, -side)
		for v in [a, c, b, b, c, d]: st.add_vertex(v)
	st.generate_normals(); _add(st.commit(), m)

func _tube(path: Array, r: float, m: Material) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var rings: Array = []
	for i in path.size():
		var t: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized(); var u := t.cross(Vector3(0.3, 0.1, 1)).normalized(); var w := t.cross(u)
		rings.append(range(11).map(func(k): var a: float = TAU * k / 10.0; return path[i] + (u * cos(a) + w * sin(a)) * r))
	for i in rings.size() - 1:
		for k in 10:
			for v in [rings[i][k], rings[i + 1][k], rings[i][k + 1], rings[i][k + 1], rings[i + 1][k], rings[i + 1][k + 1]]: st.add_vertex(v)
	st.index(); st.generate_normals(); _add(st.commit(), m)

## cristal lapidado, de faces planas
func _facets(profile: Array, n: int, m: Material) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in profile.size() - 1:
		for k in n:
			var a := TAU * k / n + 0.26; var b := TAU * (k + 1) / n + 0.26; var p: Array = profile[i]; var q: Array = profile[i + 1]
			var v := [Vector3(p[0]*cos(a),p[1],p[0]*sin(a)), Vector3(p[0]*cos(b),p[1],p[0]*sin(b)), Vector3(q[0]*cos(a),q[1],q[0]*sin(a)), Vector3(q[0]*cos(b),q[1],q[0]*sin(b))]
			for j in [0, 1, 2, 1, 3, 2]: st.add_vertex(v[j])
	st.generate_normals(); _add(st.commit(), m)

func show_cup(i := 0) -> void:
	build(i); visible = true; rain.global_position = Vector3(0, 4.2, 11.6); rain.restart(); rain.emitting = true

func hide_cup() -> void: visible = false; rain.emitting = false
