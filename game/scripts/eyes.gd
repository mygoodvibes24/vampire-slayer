extends MultiMeshInstance3D
## The glow of every vampire's eyes, in one draw call (shaders/eyes.gdshader).

const MOST := 24

var list := [] # the vampires (main.gd)
var him: Node3D # and Dominic, when his do (rage.gd)


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/eyes.gdshader")
	m.render_priority = 2
	q.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 2
	process_priority = 10


func _process(_delta: float) -> void:
	var n := 0
	for v in list + [him]:
		if n + 2 > MOST:
			break
		if not is_instance_valid(v) or not v.is_visible_in_tree() or not v.model.is_visible_in_tree():
			continue
		var s: float = v.eyes_burn()
		if s <= 0.01:
			continue
		for e in v.eyes_at():
			multimesh.set_instance_transform(n, Transform3D(Basis(), e[0]))
			multimesh.set_instance_custom_data(n, Color(e[1].x, e[1].y, e[1].z, s))
			n += 1
	multimesh.visible_instance_count = n
