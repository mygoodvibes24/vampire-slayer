extends SubViewport
## The wet street's mirror: a second, small picture taken from under the ground. The camera is the main
## one mirrored in y = 0; its up axis is flipped so it stays a proper rotation, which leaves the picture
## upside down, and ground.gdshader reads it with y flipped.

var cam := Camera3D.new()
var source: Camera3D
var lines := 240


func _init() -> void:
	name = "Reflection"
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	msaa_3d = Viewport.MSAA_DISABLED
	mesh_lod_threshold = 8.0
	positional_shadow_atlas_size = 0
	handle_input_locally = false
	gui_disable_input = true
	cam.cull_mask = 1
	add_child(cam)


func sync() -> void:
	var s := get_tree().root.get_visible_rect().size
	var want := Vector2i(int(lines * s.x / maxf(s.y, 1.0)), lines)
	if size != want:
		size = want
	var t := source.global_transform
	var b := t.basis
	var m := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	cam.global_transform = Transform3D(Basis(b.x, -m.call(b.y), m.call(b.z)), m.call(t.origin))
	cam.fov = source.fov
	cam.keep_aspect = source.keep_aspect
	cam.near = source.near
	cam.far = source.far
