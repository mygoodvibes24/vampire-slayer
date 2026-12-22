extends SceneTree
## Pictures of the empty rooms of The Lantern, without the rest of the game.
##   xvfb-run ... godot --path game --rendering-driver opengl3 --fixed-fps 60 -s res://tests/club_look.gd -- OUTDIR [name ...]

const VIEWS := {
	"hall1": [[0, 1.9, 300.6], [-0.6, 1.4, 309], 0], "hall2": [[1.2, 1.7, 308.8], [-1.6, 1.3, 301], 0],
	"floor1": [[0.6, 2.0, 311.2], [-0.4, 1.7, 324], 0], "floor2": [[5.5, 2.1, 326], [-7, 1.4, 316], 0], "floor3": [[-5.5, 1.8, 315], [7, 1.5, 324], 0], "floor4": [[0.6, 2.0, 311.2], [-0.4, 1.7, 324], 1], "floor5": [[-1.5, 1.7, 324.4], [1.5, 2.2, 312], 1],
	"corr1": [[-12.6, 1.9, 328.8], [-12.9, 1.3, 318], 0], "corr2": [[-12.6, 1.9, 328.8], [-12.9, 1.3, 318], 2],
	"dress1": [[-15.4, 1.8, 325.2], [-19.5, 1.2, 329], 0], "dress2": [[-15.4, 1.8, 325.2], [-19.5, 1.2, 329], 2],
	"kitch1": [[-15.6, 1.9, 318], [-20.5, 1.2, 314.6], 0], "kitch2": [[-15.6, 1.9, 318.6], [-22, 1.2, 316], 2], "kitch3": [[-19.0, 1.8, 317.5], [-15, 1.4, 314.6], 2],
	"office1": [[23.6, 1.9, 306.9], [17, 1.4, 304.6], 0], "office2": [[17.6, 1.8, 303.4], [20, 1.3, 311], 0],
	"cellar1": [[21.5, 2.0, 318.8], [20.8, 1.3, 330], 0], "cellar2": [[20.2, 1.8, 332.4], [22.6, 1.4, 340], 0], "cellar3": [[24.0, 1.8, 331.5], [28, 1.2, 326], 0]}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	DisplayServer.window_set_size(Vector2i(960, 540))
	var w := WorldEnvironment.new()
	w.environment = Environment.new()
	w.environment.background_mode = Environment.BG_COLOR
	w.environment.background_color = Color.BLACK
	root.add_child(w)
	var c = load("res://scripts/club.gd").new()
	root.add_child(c)
	c.build(null)
	c.visible = true
	var cam := Camera3D.new()
	cam.fov = 50
	root.add_child(cam)
	c.door("cold", 1.0, 0.0)
	c.door("gate", 1.0, 0.0)
	for i in 30:
		await process_frame
	for n in VIEWS:
		if a.size() > 1 and not n in a.slice(1):
			continue
		var v: Array = VIEWS[n]
		var e := Vector3(v[0][0], v[0][1], v[0][2])
		cam.look_at_from_position(e, Vector3(v[1][0], v[1][1], v[1][2]))
		c.main_light = Vector2(0, 1) if v[2] == 1 else Vector2(1, 0)
		c.energy = 0.0 if v[2] == 1 else 1.0
		c.bright = 0.15 if v[2] == 1 else 1.0
		c.back_light = Vector2(0, 1) if v[2] == 2 else Vector2(1, 0)
		for i in 40:
			c.update(1.0 / 60.0, e, e, [])
			await process_frame
		root.get_texture().get_image().save_jpg(a[0] + "/" + n + ".jpg", 0.9)
	print("draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
