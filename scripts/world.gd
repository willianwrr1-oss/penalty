extends Node3D
## Estádio, gramado, gol, rede, refletores, torcida e chuva.
const Net := preload("res://scripts/net.gd")
var net := Net.new()
var sun := DirectionalLight3D.new()
var blades := MultiMeshInstance3D.new()
var rain := CPUParticles3D.new()
var turf := CPUParticles3D.new()
var crowd: Array = []
var env: Environment
var pitch: MeshInstance3D
var simple_pitch := false
var crowd_mat := ShaderMaterial.new()
var fill := DirectionalLight3D.new()
var rim := DirectionalLight3D.new()
var snow := CPUParticles3D.new()
var night_sky: ProceduralSkyMaterial
var day_sky := ShaderMaterial.new()
var lamps: Array = []       # luminosos dos refletores
var solids: Array = []      # concreto e cobertura, que clareiam de dia
var grass_mat: ShaderMaterial
var blade_mat: ShaderMaterial
const BOARD_X := 27.2       # meia largura da fila de placas
const BOARD_Z := -5.12      # face das placas
const BOARD_H := 0.96

func _ready() -> void:
	_environment(); _pitch(); _goal(); _stands(); _boards(); _towers(); _blades(); _rain(); _snow(); _turf()

func mat(color: Color, rough := 0.7, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color; m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true; m.emission = color; m.emission_energy_multiplier = emit
	return m

func put(mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = m; mi.position = pos; mi.rotation = rot
	add_child(mi); return mi

func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = size; return b

func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.008,0.014,0.04)
	sky_mat.sky_horizon_color = Color(0.07,0.1,0.2)
	sky_mat.ground_horizon_color = Color(0.05,0.07,0.12)
	sky_mat.ground_bottom_color = Color(0.01,0.02,0.02)
	var sky := Sky.new(); sky.sky_material = sky_mat; night_sky = sky_mat
	var e := Environment.new(); env = e
	e.background_mode = Environment.BG_SKY; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45,0.52,0.7); e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.95
	e.adjustment_enabled = true; e.adjustment_contrast = 1.07; e.adjustment_saturation = 0.96
	e.glow_enabled = true; e.glow_intensity = 0.5; e.glow_bloom = 0.04; e.glow_hdr_threshold = 1.1
	e.fog_enabled = true; e.fog_light_color = Color(0.11,0.15,0.27); e.fog_density = 0.004; e.fog_sky_affect = 0.2
	var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	sun.rotation_degrees = Vector3(-52, 32, 0); sun.light_energy = 1.35
	sun.light_color = Color(1.0,0.97,0.92); sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0; add_child(sun)
	fill.rotation_degrees = Vector3(-35,-130,0); fill.light_energy = 0.55; fill.light_color = Color(0.7,0.8,1.0)
	add_child(fill)
	# contraluz dos refletores atrás do gol: recorta os atletas do fundo
	rim.rotation_degrees = Vector3(-28, 168, 0); rim.light_energy = 0.9; rim.light_color = Color(0.85,0.92,1.0)
	add_child(rim)
	for l in [sun, fill, rim]: l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY

func _pitch() -> void:
	var p := PlaneMesh.new(); p.size = Vector2(140,100)
	var s := ShaderMaterial.new(); s.shader = load("res://shaders/grass.gdshader"); grass_mat = s
	pitch = put(p, mat(Color(0.05,0.14,0.03), 0.95) if simple_pitch else s, Vector3(0,0,20))

func _post(a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = a.distance_to(b)
	var mi := put(c, m, (a+b)/2.0)
	if absf(a.x-b.x) > 0.01: mi.rotation.z = PI/2
	elif absf(a.z-b.z) > 0.01: mi.rotation.x = atan2(b.z-a.z, b.y-a.y)

func _goal() -> void:
	var w := mat(Color(0.92,0.93,0.95), 0.25)
	_post(Vector3(-3.72,0,0), Vector3(-3.72,2.5,0), 0.06, w)
	_post(Vector3(3.72,0,0), Vector3(3.72,2.5,0), 0.06, w)
	_post(Vector3(-3.78,2.5,0), Vector3(3.78,2.5,0), 0.06, w)
	add_child(net)

func _multi(mesh: Mesh, xforms: Array, colors: Array, m: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = colors.size() > 0
	mm.mesh = mesh; mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors: mm.set_instance_color(i, colors[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); return mi

## torcedor de poucos polígonos. UV.y: 0 camisa, 1 pele, 2 cabelo, 3 braço
func _person() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tube := func(rows: Array, part: float, seg: int):
		for i in rows.size() - 1:
			for j in seg:
				var pts: Array = []
				for q in [[i,j],[i+1,j],[i+1,j+1],[i,j],[i+1,j+1],[i,j+1]]:
					var r: Array = rows[q[0]]; var a: float = TAU * q[1] / seg
					pts.append([r[0] + Vector3(cos(a)*r[1], 0, sin(a)*r[2]), Vector3(cos(a), 0.25, sin(a)).normalized()])
				for q in pts:
					st.set_uv(Vector2(0, part)); st.set_normal(q[1]); st.add_vertex(q[0])
	tube.call([[Vector3(0,-0.42,0),0.19,0.13],[Vector3(0,0.05,0),0.20,0.13],[Vector3(0,0.26,0),0.23,0.12],[Vector3(0,0.36,0),0.07,0.06]], 0.0, 6)
	tube.call([[Vector3(0,0.34,0),0.05,0.05],[Vector3(0,0.42,0.01),0.085,0.09],[Vector3(0,0.52,0.01),0.095,0.10],[Vector3(0,0.56,0),0.09,0.10]], 1.0, 6)
	tube.call([[Vector3(0,0.53,-0.01),0.10,0.11],[Vector3(0,0.61,-0.01),0.07,0.08],[Vector3(0,0.63,-0.01),0.0,0.0]], 2.0, 6)
	for sx in [-1.0, 1.0]:
		tube.call([[Vector3(sx*0.22,0.27,0),0.05,0.05],[Vector3(sx*0.27,0.0,0.03),0.045,0.045],[Vector3(sx*0.20,-0.16,0.16),0.035,0.035]], 3.0, 4)
	st.index()
	return st.commit()

func _stands() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var seats: Array = [[[],[]],[[],[]],[[],[]]]
	var shirts := [Color("c9a227"),Color("1d4f91"),Color("a8322a"),Color("d8dbe2"),Color("20242c"),Color("2c6e49")]
	var concrete := mat(Color(0.09,0.1,0.13), 0.95); solids.append(concrete)
	for side in [0,1,2]:
		for row in 22:
			var y := 1.1 + row*0.52
			var depth := 8.0 + row*0.8
			if side == 0:
				put(box(Vector3(70,0.5,0.8)), concrete, Vector3(0,y-0.55,-depth))
			else:
				var sx := -1.0 if side == 1 else 1.0
				put(box(Vector3(0.8,0.5,60)), concrete, Vector3(sx*(depth+20.0),y-0.55,18))
			var x := -34.0 if side == 0 else -11.0
			while x < (34.0 if side == 0 else 47.0):
				x += 0.56
				if fmod(absf(x), 11.0) < 1.0 or rng.randf() < 0.05: continue
				var p := Vector3(x,y,-depth)
				if side > 0: p = Vector3((-1.0 if side == 1 else 1.0)*(depth+20.0), y, x)
				p += Vector3(rng.randf_range(-0.07,0.07), rng.randf_range(-0.05,0.12), 0)
				seats[side][0].append(Transform3D(Basis(Vector3.UP, [0.0, PI/2, -PI/2][side] + rng.randf_range(-0.3,0.3)), p)); seats[side][1].append(shirts[rng.randi()%shirts.size()]*rng.randf_range(0.08,0.40))
	crowd_mat.shader = load("res://shaders/crowd.gdshader")
	# uma malha por arquibancada: a que está fora da câmera não é desenhada
	var person := _person()
	for q in seats: crowd.append(_multi(person, q[0], q[1], crowd_mat))
	put(box(Vector3(70,1.4,0.3)), concrete, Vector3(0,0.3,-7.6))
	put(box(Vector3(74,0.5,8)), mat(Color(0.05,0.06,0.09),0.6), Vector3(0,15.2,-27))
	var edge := mat(Color(0.7,0.8,1.0),0.5,1.2); lamps.append([edge, 1.2]); put(box(Vector3(74,0.10,0.10)), edge, Vector3(0,14.9,-23))
	# treliça e bancos de refletores na borda da cobertura
	var steel := mat(Color(0.16,0.18,0.23), 0.5)
	for i in 25:
		_strut(Vector3((i-12)*3.0,14.9,-23), Vector3((i-12)*3.0+1.5,16.6,-24.5), steel)
		_strut(Vector3((i-12)*3.0+1.5,16.6,-24.5), Vector3((i-12)*3.0+3.0,14.9,-23), steel)
	put(box(Vector3(74,0.12,0.12)), steel, Vector3(0,16.6,-24.5))
	var led := mat(Color(1.0,0.97,0.9), 0.3, 5.0); lamps.append([led, 5.0])
	for i in 9:
		for j in 6:
			put(box(Vector3(0.42,0.34,0.1)), led, Vector3((i-4)*7.0+(j-2.5)*0.55, 15.5, -22.9))

func _boards() -> void:
	var cols := [Color(0.015,0.05,0.17), Color(0.55,0.34,0.01), Color(0.015,0.05,0.17)]
	var texts := ["NO ÂNGULO","DEFESAÇA","PÊNALTI PRO","NO ÂNGULO","PÊNALTI PRO","DEFESAÇA","PÊNALTI PRO","NO ÂNGULO","PÊNALTI PRO"]
	for i in 9:
		var x := (i-4)*6.05
		put(box(Vector3(6,0.95,0.15)), mat(cols[1] if texts[i] == "NO ÂNGULO" else cols[0],0.4,0.7), Vector3(x,0.48,-5.2))
		var l := Label3D.new(); l.text = texts[i]; l.font_size = 96; l.pixel_size = 0.0062
		l.position = Vector3(x,0.48,-5.1); l.outline_size = 0; add_child(l)

func _strut(a: Vector3, b: Vector3, m: Material) -> void:
	var c := CylinderMesh.new(); c.top_radius = 0.05; c.bottom_radius = 0.05; c.height = a.distance_to(b); c.radial_segments = 5
	var mi := put(c, m, (a+b)/2.0)
	mi.basis = Basis(Quaternion(Vector3.UP, (b-a).normalized()))

## tufos de grama que voam na batida
func _turf() -> void:
	var q := QuadMesh.new(); q.size = Vector2(0.012,0.035)
	var m := mat(Color(0.10,0.20,0.04), 0.9); m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m; turf.mesh = q; turf.amount = 46; turf.lifetime = 0.9; turf.one_shot = true; turf.explosiveness = 0.95
	turf.direction = Vector3(0,0.8,-1); turf.spread = 32.0
	turf.initial_velocity_min = 1.0; turf.initial_velocity_max = 3.6
	turf.angular_velocity_min = -400.0; turf.angular_velocity_max = 400.0; turf.angle_max = 180.0
	turf.position = Vector3(0,0.03,11.05); turf.emitting = false; add_child(turf)

func divot() -> void: turf.restart()

## leva a grama detalhada e os tufos para onde a bola está; yaw = direção do chute
func set_spot(spot: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	blades.transform = Transform3D(b, Vector3(spot.x, 0, spot.z) - b * Vector3(0, 0, 11))
	turf.transform = Transform3D(b, Vector3(spot.x, 0.03, spot.z) + b * Vector3(0, 0, 0.05))
	rain.transform = Transform3D(b, Vector3(spot.x, 0, spot.z) + b * Vector3(0, 12, -4))
	snow.transform = Transform3D(b, Vector3(spot.x, 0, spot.z) + b * Vector3(0, 9, -5))

## neve: flocos lentos que balançam na queda
func _snow() -> void:
	var g := GradientTexture2D.new(); g.width = 32; g.height = 32; g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new(); g.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0]); g.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.85), Color(1,1,1,0)])
	var m := StandardMaterial3D.new(); m.albedo_texture = g; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true
	var q := QuadMesh.new(); q.size = Vector2(0.085, 0.085); q.material = m
	snow.mesh = q; snow.amount = 2400; snow.lifetime = 7.0; snow.preprocess = 7.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; snow.emission_box_extents = Vector3(13, 1.0, 19)
	snow.direction = Vector3(0.18, -1, 0.05); snow.spread = 14.0; snow.gravity = Vector3.ZERO
	snow.initial_velocity_min = 1.1; snow.initial_velocity_max = 1.9
	snow.tangential_accel_min = -0.25; snow.tangential_accel_max = 0.25
	snow.scale_amount_min = 0.5; snow.scale_amount_max = 1.25
	snow.position = Vector3(0, 9, 6); snow.emitting = false; add_child(snow)

## horário (dia ou noite) e tempo (0 limpo, 1 chuva, 2 neve). De dia, com chuva ou neve, fica claro e sem sol.
func climate(day: bool, weather: int) -> void:
	var sunny := day and weather == 0; var gray := day and weather != 0
	rain.emitting = weather == 1; snow.emitting = weather == 2; rain.visible = weather == 1; snow.visible = weather == 2
	var sky := env.sky
	if day:
		if day_sky.shader == null:
			day_sky.shader = load("res://shaders/sky.gdshader")
			var fn := FastNoiseLite.new(); fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; fn.frequency = 0.012; fn.fractal_octaves = 5; fn.seed = 11
			var img := fn.get_seamless_image(256, 256); img.generate_mipmaps(); day_sky.set_shader_parameter("noise", ImageTexture.create_from_image(img))
		day_sky.set_shader_parameter("cover", 0.42 if sunny else 1.05)
		day_sky.set_shader_parameter("top_color", Color(0.10,0.30,0.72) if sunny else Color(0.52,0.57,0.64))
		day_sky.set_shader_parameter("low_color", Color(0.58,0.77,0.95) if sunny else Color(0.74,0.78,0.83))
		day_sky.set_shader_parameter("cloud_color", Color.WHITE if sunny else (Color(0.80,0.83,0.87) if weather == 2 else Color(0.56,0.60,0.66)))
		day_sky.set_shader_parameter("sun_size", 1.0 if sunny else 0.0); day_sky.set_shader_parameter("sun_dir", Vector3(-0.55, 0.42, -0.72))
	sky.sky_material = day_sky if day else night_sky
	sky.process_mode = Sky.PROCESS_MODE_QUALITY; sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_color = (Color(0.62,0.76,1.0) if sunny else Color(0.86,0.91,1.0)) if day else Color(0.45,0.52,0.7)
	env.ambient_light_energy = (0.55 if sunny else (0.62 if weather == 2 else 0.58)) if day else 0.45
	env.tonemap_exposure = 0.92 if day else 0.95
	env.glow_hdr_threshold = 1.6 if day else 1.1
	env.fog_light_color = (Color(0.62,0.76,0.92) if sunny else Color(0.72,0.77,0.83)) if day else Color(0.11,0.15,0.27)
	env.fog_density = 0.0008 if sunny else ((0.0042 if weather == 2 else 0.003) if day else 0.004)
	env.fog_sky_affect = 0.0 if day else 0.2
	sun.light_energy = 1.9 if sunny else ((0.30 if gray else 1.35))
	sun.light_color = Color(1.0,0.94,0.83) if sunny else (Color(0.9,0.95,1.0) if gray else Color(1.0,0.97,0.92))
	sun.rotation_degrees = Vector3(-48, 38, 0) if day else Vector3(-52, 32, 0)
	fill.light_energy = (0.25 if sunny else 0.35) if day else 0.55
	rim.light_energy = (0.45 if sunny else 0.25) if day else 0.9
	for l in lamps: l[0].emission_energy_multiplier = l[1] * (0.10 if sunny else (0.45 if day else 1.0))
	for m in solids: m.albedo_color = Color(0.26,0.28,0.32) if day else Color(0.09,0.1,0.13)
	crowd_mat.set_shader_parameter("light", 1.7 if day else 1.0)
	for m in [grass_mat, blade_mat]:
		if m: m.set_shader_parameter("snow", 1.0 if weather == 2 else 0.0); m.set_shader_parameter("wet", 1.0 if weather == 1 else 0.0); m.set_shader_parameter("light", 1.08 if day else 1.0)

## bola que passou do gol: placas, muro, arquibancada e o lado de fora da rede.
## Devolve {"vel": velocidade nova, "hit": "", "board" ou "crowd"}
func outside(from: Vector3, b: Node3D, v: Vector3) -> Dictionary:
	var p := b.position; var hit := ""; const R := 0.11
	# rede por fora: a bola volta da placa e para na malha
	if from.z < 0.0 and absf(p.x) < 3.9 and p.y < 2.5:
		var back: float = net.back_z(clampf(p.y, 0.0, 2.44))
		if from.z <= back - R + 0.02 and p.z > back - R: p.z = back - R; v.z = -absf(v.z) * 0.15; v.x *= 0.6
		elif absf(from.x) >= 3.9 and p.z > back: p.x = signf(from.x) * 3.92; v.x = -v.x * 0.15
	if absf(p.x) < BOARD_X:
		if from.z > BOARD_Z + R - 0.001 and p.z <= BOARD_Z + R:
			var at := from.lerp(p, clampf((from.z - BOARD_Z - R) / maxf(from.z - p.z, 0.001), 0.0, 1.0))
			if at.y < BOARD_H: p = Vector3(at.x, at.y, BOARD_Z + R); hit = "board"; v = Vector3(v.x * 0.72, v.y * 0.65 + 0.4, absf(v.z) * 0.36)
			elif at.y < BOARD_H + R * 1.6: p = at; hit = "board"; v = Vector3(v.x * 0.8, absf(v.y) * 0.4 + 2.2, v.z * 0.45)   # raspa em cima da placa
		elif from.z < BOARD_Z - 0.15 and p.z > BOARD_Z - 0.17 - R and p.y < BOARD_H: p.z = BOARD_Z - 0.17 - R; v.z = -absf(v.z) * 0.3
	# muro e degraus com torcida
	if p.z < -7.45 + R:
		var top := maxf(1.0, 1.1 + floorf(maxf(-p.z - 7.6, 0.0) / 0.8) * 0.52 + 0.45)
		if p.y < top:
			if from.z >= -7.45 + R and p.y < 1.0: hit = "board"
			else: hit = "crowd"
			p.z = maxf(p.z, from.z) ; v = Vector3(v.x * 0.25, minf(absf(v.y) * 0.2 + 0.8, 2.2), absf(v.z) * 0.14 + 1.4)
	b.position = p
	return {"vel": v, "hit": hit}

func cheer() -> void:
	var tw := create_tween()
	tw.tween_method(func(v): crowd_mat.set_shader_parameter("joy", v), 0.0, 1.0, 0.35)
	tw.tween_interval(2.0)
	tw.tween_method(func(v): crowd_mat.set_shader_parameter("joy", v), 1.0, 0.0, 1.2)

func _towers() -> void:
	var pole := mat(Color(0.12,0.13,0.16), 0.5)
	var lamp := mat(Color(1.0,0.97,0.9), 0.3, 3.0); lamps.append([lamp, 3.0])
	for x in [-23.0, 23.0]:
		_post(Vector3(x,0,-26), Vector3(x,19,-26), 0.3, pole)
		for i in 5:
			for j in 3:
				put(box(Vector3(0.55,0.42,0.1)), lamp, Vector3(x+(i-2)*0.75, 19.0+j*0.62, -25.8))

func _blades() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [[-0.006,0.0,1.0],[0.006,0.0,1.0],[0.0,0.05,0.0]]:
		st.set_uv(Vector2(0,v[2])); st.set_normal(Vector3.UP); st.add_vertex(Vector3(v[0],v[1],0))
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	var t: Array = []
	for i in 30000:
		var p := Vector3(rng.randf_range(-4.5,4.5), 0, rng.randf_range(8.0,16.5))
		if p.distance_to(Vector3(0,0,11)) < 0.16: continue
		t.append(Transform3D(Basis(Vector3.UP, rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(0.5,0.95)), p))
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/blade.gdshader")
	blade_mat = m; blades = _multi(st.commit(), t, [], m)

func _rain() -> void:
	var q := QuadMesh.new(); q.size = Vector2(0.008,0.35)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.7,0.8,1.0,0.35); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; q.material = m
	rain.mesh = q; rain.amount = 1400; rain.lifetime = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; rain.emission_box_extents = Vector3(12,0.2,14)
	rain.direction = Vector3.DOWN; rain.spread = 2.0
	rain.initial_velocity_min = 14.0; rain.initial_velocity_max = 17.0
	rain.position = Vector3(0,12,7); rain.emitting = false; add_child(rain)
