extends SceneTree
## Gera as imagens das taças: godot --resolution 768x768 --script tools/cups.gd
func _init():
	var w=Node3D.new(); root.add_child(w); root.transparent_bg=true
	var e=WorldEnvironment.new(); e.environment=Environment.new(); e.environment.background_mode=Environment.BG_COLOR; e.environment.background_color=Color(0,0,0,0); e.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color=Color("9fb2d8"); e.environment.ambient_light_energy=0.25
	var sky=Sky.new(); var pm=ProceduralSkyMaterial.new(); pm.sky_top_color=Color("1a2748"); pm.sky_horizon_color=Color("e8dcc4"); pm.ground_bottom_color=Color("141a28"); pm.ground_horizon_color=Color("8d93a5"); sky.sky_material=pm; e.environment.sky=sky; e.environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY; e.environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	w.add_child(e)
	for l in [[Vector3(-35,-35,0),1.05],[Vector3(-10,130,0),0.5],[Vector3(-20,60,0),0.35]]:
		var d=DirectionalLight3D.new(); d.rotation_degrees=l[0]; d.light_energy=l[1]; w.add_child(d)
	var t=load("res://scripts/trophy.gd").new(); w.add_child(t); await process_frame; t.visible=true
	var c=Camera3D.new(); w.add_child(c); c.projection=Camera3D.PROJECTION_ORTHOGONAL; c.size=0.60; c.position=Vector3(0,0.42,1.2); c.look_at(Vector3(0,0.272,0)); c.current=true
	DirAccess.make_dir_recursive_absolute("res://assets/ui/cups")
	for i in t.Trophies.LIST.size():
		t.build(i); t.body.rotation.y=0.18
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image(); im.resize(256,256,Image.INTERPOLATE_LANCZOS); im.save_png("res://assets/ui/cups/%02d.png"%i)
	quit()
