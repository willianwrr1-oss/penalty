extends Node3D
## Rede do gol: modelo, formato, cor e jeito de balançar.
const PATTERNS := [["Quadrada", 0, 0.12, 0.0105], ["Hexagonal", 1, 0.15, 0.0105], ["Losango", 2, 0.13, 0.0105], ["Corda grossa", 0, 0.17, 0.019]]
# profundidade em cima e embaixo, em metros
const SHAPES := [["Clássica", 1.2, 2.0], ["Caixa", 1.9, 2.0], ["Inclinada", 0.35, 2.1]]
const COLORS := ["Branca", "Cor do time", "Listrada", "Amarela"]
# amplitude, frequência, amortecimento, abertura, onda, velocidade da onda, folga, devolução da bola
const SWAYS := [["Natural", 0.50, 1.7, 2.2, 0.65, 0.25, 7.0, 0.03, 1.0], ["Esticada", 0.20, 4.2, 4.5, 0.50, 0.12, 14.0, 0.0, 1.5],
	["Véu", 0.85, 0.85, 1.15, 0.95, 0.22, 4.0, 0.12, 0.3], ["Onda", 0.55, 1.3, 1.1, 0.70, 0.75, 5.5, 0.05, 0.6]]
# intensidade: empurrão, amortecimento, alcance, painéis vizinhos, sobe e desce, pano inteiro, fios juntos, folga embaixo
const POWERS := [["Suave", 1.0, 1.0, 1.0, 0.4, 0.0, 0.0, 0.30, 0.0], ["Média", 1.65, 0.70, 1.2, 0.75, 0.25, 0.22, 0.39, 0.07],
	["Forte", 2.3, 0.42, 1.4, 1.1, 0.50, 0.45, 0.48, 0.15], ["Máxima", 3.0, 0.32, 1.6, 1.4, 0.82, 0.70, 0.52, 0.30]]
const LIMIT := 1.6       # maior empurrão, em metros
const HALF := 3.72
const TOP := 2.35
const RISE := 0.09
var mats: Array[ShaderMaterial] = []
var shape: Array = SHAPES[0]
var sway: Array = SWAYS[0]
var power: Array = POWERS[1]
var amp := 0.5
var damp := 2.2
var since := 100.0
var hit := Vector3.ZERO
var force := 0.0
var side := 0            # painel atingido: 0 fundo, 2 esquerda, 3 direita
var built := ""

func setup(d: Dictionary, team: Color) -> void:
	shape = SHAPES[d.net_shape]; sway = SWAYS[d.net_sway]; power = POWERS[d.net_force]
	amp = minf(sway[1] * power[1], LIMIT / 1.2); damp = sway[3] * power[2]
	if built != shape[0]: _build()
	var white := Color(0.86, 0.87, 0.9); var a := white; var b := white
	match int(d.net_color):
		1: a = team; b = team
		2: b = team
		3: a = Color("ffd21f"); b = a
	var p: Array = PATTERNS[d.net_pattern]
	for m in mats:
		for kv in [["pattern", p[1]], ["cell", p[2]], ["thread", p[3]], ["color_a", a], ["color_b", b], ["amp", amp], ["freq", sway[2]],
			["damping", damp], ["spread", sway[4] * power[3]], ["ripple", sway[5]], ["ripple_speed", sway[6]], ["sag", sway[7]],
			["heave", power[5] * sway[1] / 0.5], ["billow", power[6]], ["gather", power[7]], ["loose", power[8]],
			["breeze", 0.045 if d.wind else 0.012]]: m.set_shader_parameter(kv[0], kv[1])

func _build() -> void:
	built = shape[0]; mats.clear(); since = 100.0
	for c in get_children(): remove_child(c); c.queue_free()
	var zt: float = -shape[1]; var zb: float = -shape[2]
	var tl := Vector3(-HALF,2.5,0); var tr := Vector3(HALF,2.5,0)
	var ul := Vector3(-HALF,TOP,zt); var ur := Vector3(HALF,TOP,zt)
	var bl := Vector3(-HALF,0,zb); var br := Vector3(HALF,0,zb)
	_panel(ul, ur, br, bl, Vector3(0,0,-1), 56, 24)
	_panel(tl, tr, ur, ul, Vector3(0,1,0), 40, 10)
	_panel(tl, ul, bl, Vector3(-HALF,0,0), Vector3(-1,0,0), 14, 18)
	_panel(tr, ur, br, Vector3(HALF,0,0), Vector3(1,0,0), 14, 18)
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.8,0.82,0.86); steel.roughness = 0.35
	for x in [-HALF, HALF]:
		_bar(Vector3(x,0,zb), Vector3(x,TOP,zt), steel); _bar(Vector3(x,2.5,0), Vector3(x,TOP,zt), steel); _bar(Vector3(x,0.02,0), Vector3(x,0.02,zb), steel)
	_bar(ul, ur, steel); _bar(bl + Vector3(0,0.02,0), br + Vector3(0,0.02,0), steel)

func _bar(a: Vector3, b: Vector3, m: Material) -> void:
	var c := CylinderMesh.new(); c.top_radius = 0.02; c.bottom_radius = 0.02; c.height = a.distance_to(b); c.radial_segments = 8; c.rings = 1
	var mi := MeshInstance3D.new(); mi.mesh = c; mi.material_override = m; mi.position = (a + b) / 2.0
	mi.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())); add_child(mi)

func _panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, nx: int, ny: int) -> void:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
	for j in ny + 1:
		for i in nx + 1:
			var s := float(i) / nx; var t := float(j) / ny
			v.append(a.lerp(b, s).lerp(d.lerp(c, s), t)); uv.append(Vector2(s, t))
			if i < nx and j < ny:
				var q := j * (nx + 1) + i
				idx.append_array([q, q + 1, q + nx + 2, q, q + nx + 2, q + nx + 1])
	var arr: Array = []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/net.gdshader")
	m.set_shader_parameter("size", Vector2(a.distance_to(b), maxf(a.distance_to(d), b.distance_to(c))))
	m.set_shader_parameter("outward", outward); mats.append(m)
	var mi := MeshInstance3D.new(); mi.mesh = am; mi.material_override = m; mi.extra_cull_margin = 1.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

## profundidade da rede parada na altura y
func back_z(y: float) -> float:
	return -lerpf(shape[2], shape[1], clampf(y / TOP, 0.0, 1.0))

func strike(at: Vector3, speed: float, panel := 0) -> void:
	hit = at; since = 0.0; side = panel; force = clampf(speed / 15.0, 0.35 if power[1] == 1.0 else 0.6, 1.2)
	for i in mats.size():
		mats[i].set_shader_parameter("hit", at); mats[i].set_shader_parameter("force", force)
		mats[i].set_shader_parameter("gain", 1.0 if i == panel else power[4])
	_process(0.0)

func still() -> void:
	since = 100.0
	for m in mats: m.set_shader_parameter("since", since)

func _process(dt: float) -> void:
	if since >= 100.0 and dt > 0.0: return
	since += dt
	if since > 12.0: since = 100.0
	for m in mats: m.set_shader_parameter("since", since)

## quanto a rede está empurrada no ponto da batida (mesma conta do shader)
func push() -> float:
	var u := (hit.x + HALF) / (2.0 * HALF) if side == 0 else 0.5
	var v := 1.0 - hit.y / TOP
	var m := pow(maxf(sin(PI * clampf(u, 0, 1)) * maxf(sin(PI * clampf(v, 0, 1)), power[8] * smoothstep(0.5, 1.0, v)), 0.0), 0.45)
	var s := sin(PI / 2.0 * since / RISE)
	if since >= RISE: s = cos(TAU * sway[2] * (since - RISE)) * exp(-damp * (since - RISE))
	var k := maxf(since - RISE, 0.0)
	var whole: float = power[6] * sin(TAU * sway[2] * 0.8 * k) * exp(-damp * 0.7 * k) * cos(PI * (u - 0.5))
	return (amp * force * (s + whole) + sway[7]) * m

## a rede recebe, segura e devolve a bola; altera c (dados da batida) e devolve a velocidade
func catch_ball(ball: Node3D, vel: Vector3, c: Dictionary) -> Vector3:
	var p := ball.position; var r := 0.11
	if not c.has("caught"):
		var wall := HALF - r
		if p.z < back_z(p.y) + r:
			p.z = back_z(p.y) + r; c.caught = 0; strike(p - Vector3(0,0,r), vel.length())
		elif absf(p.x) > wall:
			p.x = signf(p.x) * wall; c.caught = 2 if p.x < 0 else 3
			strike(p + Vector3(signf(p.x) * r,0,0), absf(vel.x) + 3.0, c.caught)
		if c.has("caught"): ball.position = p; c.free = false
		return vel
	if not c.free:
		# presa no fundo da rede: acompanha o empurrão e escorrega devagar
		var hold := RISE + 0.20 / float(sway[2])
		if side == 0: p.z = back_z(p.y) + r - maxf(push(), 0.0)
		else: p.x = signf(p.x) * (HALF - r + maxf(push(), 0.0))
		vel = Vector3(0, maxf(vel.y * 0.80, -1.6), 0)
		if since > hold:
			c.free = true
			var back: float = sway[8]
			if side == 0: vel.z = back
			else: vel.x = -signf(p.x) * back
	else:
		# a rede ainda pode estar cheia: a bola volta junto com ela, sem salto
		var room := maxf(push(), 0.0)
		var deep := back_z(p.y) + r - (room if side == 0 else 0.0); var wide := HALF - r + (room if side != 0 else 0.0)
		if p.z < deep: p.z = deep; vel.z = maxf(vel.z, 0.0)
		if absf(p.x) > wide: p.x = signf(p.x) * wide; vel.x = 0.0
	ball.position = p
	return vel
