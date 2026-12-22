extends Node
## Phone Mode and the other options, remembered between visits. Phone Mode on = touch controls and
## light graphics; off = keyboard, mouse or gamepad and fuller graphics. First visit: on for a touch
## device, off otherwise. Storage may be missing (a private tab, a sandboxed page): then the choice
## simply lasts for the visit.

signal changed

const PATH := "user://settings.cfg"

var phone_mode := false
var look_speed := 1.0
var invert_y := false
var show_fps := false
var passive := false # practise in peace: the vampires only stand there
var shake := true # the camera is knocked when the sword lands
var sound_volume := 0.8
var street_volume := 0.7
var touch_device := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch_device = _is_touch_device()
	phone_mode = touch_device
	_load()
	get_viewport().size_changed.connect(apply_graphics)
	apply_graphics()


func _is_touch_device() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("!!(window.matchMedia && window.matchMedia('(pointer: coarse)').matches)", true))
	return OS.has_feature("mobile")


func _load() -> void:
	var c := ConfigFile.new()
	var ok := false
	if OS.has_feature("web"):
		var s = JavaScriptBridge.eval("window.vsStore ? window.vsStore.get() : ''", true)
		ok = s is String and s != "" and c.parse(s) == OK
	else:
		ok = c.load(PATH) == OK
	if not ok:
		return
	phone_mode = bool(c.get_value("play", "phone_mode", phone_mode))
	look_speed = clampf(float(c.get_value("play", "look_speed", 1.0)), 0.3, 2.5)
	invert_y = bool(c.get_value("play", "invert_y", false))
	show_fps = bool(c.get_value("play", "show_fps", false))
	passive = bool(c.get_value("play", "passive", false))
	shake = bool(c.get_value("play", "shake", true))
	sound_volume = clampf(float(c.get_value("play", "sound_volume", sound_volume)), 0.0, 1.0)
	street_volume = clampf(float(c.get_value("play", "street_volume", street_volume)), 0.0, 1.0)


func save() -> void:
	var c := ConfigFile.new()
	c.set_value("play", "phone_mode", phone_mode)
	c.set_value("play", "look_speed", look_speed)
	c.set_value("play", "invert_y", invert_y)
	c.set_value("play", "show_fps", show_fps)
	c.set_value("play", "passive", passive)
	c.set_value("play", "shake", shake)
	c.set_value("play", "sound_volume", sound_volume)
	c.set_value("play", "street_volume", street_volume)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.vsStore && window.vsStore.set(%s)" % JSON.stringify(c.encode_to_text()), true)
	else:
		c.save(PATH)


func set_option(key: String, value) -> void:
	set(key, value)
	save()
	apply_graphics()
	changed.emit()


## The 3D picture's size: a phone draws the street at about 720 lines however dense its screen is.
func apply_graphics() -> void:
	var vp := get_viewport()
	var lines := float(DisplayServer.window_get_size().y)
	var want := 720.0 if phone_mode else 1440.0
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = clampf(want / maxf(lines, 1.0), 0.35, 1.0)
	vp.msaa_3d = Viewport.MSAA_2X if phone_mode else Viewport.MSAA_4X
	vp.mesh_lod_threshold = 4.0 if phone_mode else 1.0
	Engine.max_fps = 0


## The unsafe edges (notch, home bar) in canvas units: left, top, right, bottom.
func safe_margins() -> Vector4:
	var m := Vector4.ZERO
	if OS.has_feature("web"):
		var s = JavaScriptBridge.eval("window.vsSafe ? window.vsSafe() : ''", true)
		if s is String and s.count(",") == 3:
			var p := (s as String).split_floats(",")
			var size := get_viewport().get_visible_rect().size
			m = Vector4(p[0] * size.x, p[1] * size.y, p[2] * size.x, p[3] * size.y)
	return m
