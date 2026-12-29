extends Node3D
## Taça do campeonato, torneada em código, com papel picado.
var rain := CPUParticles3D.new()

func _ready() -> void:
	var gold := StandardMaterial3D.new(); gold.albedo_color = Color("ffc42e"); gold.metallic = 0.55; gold.roughness = 0.22
	gold.metallic_specular = 0.9; gold.emission_enabled = true; gold.emission = Color("7a4a00"); gold.emission_energy_multiplier = 0.55
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED; gold.rim_enabled = true; gold.rim = 0.7; gold.rim_tint = 0.6
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color("10245c"); dark.roughness = 0.3
	# perfil (raio, altura): pé, haste, nó, bojo e boca virada
	_turn([[0.0,0.07],[0.075,0.07],[0.07,0.085],[0.03,0.10],[0.018,0.14],[0.030,0.158],[0.018,0.176],[0.03,0.20],[0.075,0.235],[0.105,0.29],[0.118,0.36],[0.128,0.42],[0.136,0.425],[0.126,0.415],[0.112,0.35],[0.09,0.28],[0.0,0.235]], gold)
	_turn([[0.0,0.0],[0.095,0.0],[0.095,0.02],[0.082,0.025],[0.082,0.068],[0.0,0.07]], dark)
	for sd in [-1.0, 1.0]:
		var t := TorusMesh.new(); t.inner_radius = 0.045; t.outer_radius = 0.063; t.rings = 32; t.ring_segments = 12
		var m := MeshInstance3D.new(); m.mesh = t; m.material_override = gold; add_child(m)
		m.rotation.x = PI / 2; m.position = Vector3(sd * 0.135, 0.325, 0); m.scale = Vector3(0.9, 1, 1.35)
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

func _turn(profile: Array, m: Material) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var n := 48
	for i in profile.size() - 1:
		var p: Array = profile[i]; var q: Array = profile[i + 1]
		for k in n:
			var a := TAU * k / n; var b := TAU * (k + 1) / n
			var v := [Vector3(p[0]*cos(a),p[1],p[0]*sin(a)), Vector3(p[0]*cos(b),p[1],p[0]*sin(b)), Vector3(q[0]*cos(a),q[1],q[0]*sin(a)), Vector3(q[0]*cos(b),q[1],q[0]*sin(b))]
			for j in [0, 1, 2, 1, 3, 2]: st.add_vertex(v[j])
	st.index(); st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = m; add_child(mi)

func show_cup() -> void:
	visible = true; rain.global_position = Vector3(0, 4.2, 11.6); rain.restart(); rain.emitting = true

func hide_cup() -> void: visible = false; rain.emitting = false
