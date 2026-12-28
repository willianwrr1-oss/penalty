extends Node3D
## Estádio, gramado, gol, rede, refletores, torcida e chuva.
var net_mats: Array[ShaderMaterial] = []
var sun := DirectionalLight3D.new()
var blades := MultiMeshInstance3D.new()
var rain := CPUParticles3D.new()
var turf := CPUParticles3D.new()
var crowd: Array = []
var env: Environment
var pitch: MeshInstance3D
var simple_pitch := false
var crowd_mat := ShaderMaterial.new()

func _ready() -> void:
	_environment(); _pitch(); _goal(); _stands(); _boards(); _towers(); _blades(); _rain(); _turf()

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
	var sky := Sky.new(); sky.sky_material = sky_mat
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
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35,-130,0); fill.light_energy = 0.55; fill.light_color = Color(0.7,0.8,1.0)
	add_child(fill)
	# contraluz dos refletores atrás do gol: recorta os atletas do fundo
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-28, 168, 0); rim.light_energy = 0.9; rim.light_color = Color(0.85,0.92,1.0)
	add_child(rim)
	for l in [sun, fill, rim]: l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY

func _pitch() -> void:
	var p := PlaneMesh.new(); p.size = Vector2(140,100)
	var s := ShaderMaterial.new(); s.shader = load("res://shaders/grass.gdshader")
	pitch = put(p, mat(Color(0.05,0.14,0.03), 0.95) if simple_pitch else s, Vector3(0,0,20))

func _post(a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = a.distance_to(b)
	var mi := put(c, m, (a+b)/2.0)
	if absf(a.x-b.x) > 0.01: mi.rotation.z = PI/2
	elif absf(a.z-b.z) > 0.01: mi.rotation.x = atan2(b.z-a.z, b.y-a.y)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, size: Vector2) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 40; var ny := 16
	for i in nx:
		for j in ny:
			for o in [[0,0],[1,0],[1,1],[0,0],[1,1],[0,1]]:
				var u := float(i+o[0])/nx; var v := float(j+o[1])/ny
				st.set_uv(Vector2(u,v))
				st.add_vertex(a.lerp(b,u).lerp(d.lerp(c,u),v))
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/net.gdshader")
	m.set_shader_parameter("size", size); net_mats.append(m)
	put(st.commit(), m, Vector3.ZERO)

func _goal() -> void:
	var w := mat(Color(0.92,0.93,0.95), 0.25)
	_post(Vector3(-3.72,0,0), Vector3(-3.72,2.5,0), 0.06, w)
	_post(Vector3(3.72,0,0), Vector3(3.72,2.5,0), 0.06, w)
	_post(Vector3(-3.78,2.5,0), Vector3(3.78,2.5,0), 0.06, w)
	var tl := Vector3(-3.72,2.5,0); var tr := Vector3(3.72,2.5,0)
	var bl := Vector3(-3.72,0,-2); var br := Vector3(3.72,0,-2)
	var ul := Vector3(-3.72,2.35,-1.2); var ur := Vector3(3.72,2.35,-1.2)
	_quad(ul,ur,br,bl,Vector2(7.44,2.6)); _quad(tl,tr,ur,ul,Vector2(7.44,1.2))
	_quad(tl,ul,bl,Vector3(-3.72,0,0),Vector2(2,2.5)); _quad(tr,ur,br,Vector3(3.72,0,0),Vector2(2,2.5))
	for x in [-3.72,3.72]:
		_post(Vector3(x,0,-2), Vector3(x,2.35,-1.2), 0.025, w)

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
	var concrete := mat(Color(0.09,0.1,0.13), 0.95)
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
	put(box(Vector3(74,0.10,0.10)), mat(Color(0.7,0.8,1.0),0.5,1.2), Vector3(0,14.9,-23))
	# treliça e bancos de refletores na borda da cobertura
	var steel := mat(Color(0.16,0.18,0.23), 0.5)
	for i in 25:
		_strut(Vector3((i-12)*3.0,14.9,-23), Vector3((i-12)*3.0+1.5,16.6,-24.5), steel)
		_strut(Vector3((i-12)*3.0+1.5,16.6,-24.5), Vector3((i-12)*3.0+3.0,14.9,-23), steel)
	put(box(Vector3(74,0.12,0.12)), steel, Vector3(0,16.6,-24.5))
	var led := mat(Color(1.0,0.97,0.9), 0.3, 5.0)
	for i in 9:
		for j in 6:
			put(box(Vector3(0.42,0.34,0.1)), led, Vector3((i-4)*7.0+(j-2.5)*0.55, 15.5, -22.9))

func _boards() -> void:
	var cols := [Color(0.015,0.05,0.17), Color(0.55,0.34,0.01), Color(0.015,0.05,0.17)]
	var texts := ["PÊNALTI PRO","NO ÂNGULO","PÊNALTI PRO","DEFESAÇA","PÊNALTI PRO"]
	for i in 5:
		var x := (i-2)*6.05
		put(box(Vector3(6,0.95,0.15)), mat(cols[i%3],0.4,0.7), Vector3(x,0.48,-5.2))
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

func cheer() -> void:
	var tw := create_tween()
	tw.tween_method(func(v): crowd_mat.set_shader_parameter("joy", v), 0.0, 1.0, 0.35)
	tw.tween_interval(2.0)
	tw.tween_method(func(v): crowd_mat.set_shader_parameter("joy", v), 1.0, 0.0, 1.2)

func _towers() -> void:
	var pole := mat(Color(0.12,0.13,0.16), 0.5)
	var lamp := mat(Color(1.0,0.97,0.9), 0.3, 3.0)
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
	blades = _multi(st.commit(), t, [], m)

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

func shake(at: Vector3) -> void:
	for m in net_mats:
		m.set_shader_parameter("hit", at)
		var tw := create_tween()
		tw.tween_method(func(v): m.set_shader_parameter("amount", v), 0.0, 0.55, 0.09)
		tw.tween_method(func(v): m.set_shader_parameter("amount", v), 0.55, 0.0, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
