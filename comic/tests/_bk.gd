extends SceneTree
# looks at the lair. cams=x,y,z,tx,ty,tz,fov;..  him=x,z,yaw
func _initialize(): _run.call_deferred()
func _run():
	var a := {"out":"/tmp/bk", "cams":"-0.2,1.5,-3.0,-0.6,1.1,2.0,46","him":"-0.75,1.55,-0.3","size":"1280x720","open":"0","ride":"0","on":"1"}
	for s in OS.get_cmdline_user_args():
		var k := s.split("=", true, 1); a[k[0]]=k[1]
	var z = a.size.split("x")
	root.size = Vector2i(int(z[0]),int(z[1]))
	DisplayServer.window_set_size(root.size)
	var main = load("res://scenes/street.tscn").instantiate()
	root.add_child(main)
	for i in 3: await process_frame
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X
	main.hud.visible = false
	main.traffic.clear()
	main.story.stop()
	main.street.visible = false
	var b = main.bike
	var l = load("res://scripts/lair.gd").new()
	main.add_child(l); l.build(main.hero, b)
	b.park(l.AT + l.BIKE, l.BIKE_YAW)
	var h = a.him.split(",")
	main.hero.place(l.AT + Vector3(float(h[0]),0,float(h[1])), float(h[2]))
	l.open = float(a.open); l.on = float(a.on)
	var eye := Camera3D.new(); eye.near=0.06; root.add_child(eye); eye.current=true
	if a.ride == "1": b.mount(main.hero)
	DirAccess.make_dir_recursive_absolute(a.out)
	var n := 0
	for i in 20:
		l.tick(1.0/60); await process_frame
	for v in a.cams.split(";"):
		var c = v.split(",")
		eye.fov=float(c[6])
		eye.global_position = l.AT + Vector3(float(c[0]),float(c[1]),float(c[2]))
		eye.look_at(l.AT + Vector3(float(c[3]),float(c[4]),float(c[5])))
		eye.current = true
		await process_frame
		await RenderingServer.frame_post_draw
		print("calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		root.get_texture().get_image().save_jpg("%s/%02d.jpg"%[a.out,n],0.93); n+=1
	quit()
