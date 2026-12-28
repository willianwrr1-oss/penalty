extends Node3D
## Estádio, gramado, gol, rede, refletores, torcida e chuva.
var net_mats: Array[ShaderMaterial] = []
var sun := DirectionalLight3D.new()
var blades := MultiMeshInstance3D.new()
var rain := CPUParticles3D.new()

func _ready() -> void:
	_environment(); _pitch(); _goal(); _stands(); _boards(); _towers(); _blades(); _rain()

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
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45,0.52,0.7); e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.88
	e.glow_enabled = true; e.glow_intensity = 0.7; e.glow_bloom = 0.04; e.glow_hdr_threshold = 1.1
	e.fog_enabled = true; e.fog_light_color = Color(0.11,0.15,0.27); e.fog_density = 0.004; e.fog_sky_affect = 0.2
	var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	sun.rotation_degrees = Vector3(-52, 32, 0); sun.light_energy = 1.35
	sun.light_color = Color(1.0,0.97,0.92); sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0; add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-35,-130,0); fill.light_energy = 0.55; fill.light_color = Color(0.7,0.8,1.0)
	add_child(fill)

func _pitch() -> void:
	var p := PlaneMesh.new(); p.size = Vector2(140,100)
	var s := ShaderMaterial.new(); s.shader = load("res://shaders/grass.gdshader")
	put(p, s, Vector3(0,0,20))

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

func _stands() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var body := CapsuleMesh.new(); body.radius = 0.23; body.height = 0.85
	body.radial_segments = 8; body.rings = 2
	var head := SphereMesh.new(); head.radius = 0.14; head.height = 0.3
	head.radial_segments = 8; head.rings = 4
	var cm := mat(Color.WHITE, 0.9); cm.vertex_color_use_as_albedo = true
	cm.emission_enabled = true; cm.emission = Color(0.012,0.014,0.022)
	var bt: Array = []; var bc: Array = []; var ht: Array = []; var hc: Array = []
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
				bt.append(Transform3D(Basis(), p)); bc.append(shirts[rng.randi()%shirts.size()]*rng.randf_range(0.12,0.6))
				ht.append(Transform3D(Basis(), p+Vector3(0,0.55,0))); hc.append(Color(0.5,0.32,0.22)*rng.randf_range(0.2,0.7))
	_multi(body,bt,bc,cm); _multi(head,ht,hc,cm)
	put(box(Vector3(70,1.4,0.3)), concrete, Vector3(0,0.3,-7.6))
	put(box(Vector3(74,0.5,8)), mat(Color(0.05,0.06,0.09),0.6), Vector3(0,15.2,-27))
	put(box(Vector3(74,0.12,0.12)), mat(Color(0.7,0.8,1.0),0.5,2.0), Vector3(0,14.9,-23))

func _boards() -> void:
	var cols := [Color(0.015,0.05,0.17), Color(0.55,0.34,0.01), Color(0.015,0.05,0.17)]
	var texts := ["PÊNALTI PRO","NO ÂNGULO","PÊNALTI PRO","DEFESAÇA","PÊNALTI PRO"]
	for i in 5:
		var x := (i-2)*6.05
		put(box(Vector3(6,0.95,0.15)), mat(cols[i%3],0.4,0.7), Vector3(x,0.48,-5.2))
		var l := Label3D.new(); l.text = texts[i]; l.font_size = 96; l.pixel_size = 0.0062
		l.position = Vector3(x,0.48,-5.1); l.outline_size = 0; add_child(l)

func _towers() -> void:
	var pole := mat(Color(0.12,0.13,0.16), 0.5)
	var lamp := mat(Color(1.0,0.97,0.9), 0.3, 6.0)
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
