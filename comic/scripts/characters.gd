extends RefCounted
## Everything that belongs to one body and not to the game: its scene, its clips, how a sword sits in its hand and on
## its back, and the ink it is drawn with. He is built by comic/build (docs/COMIC.md); his bones have the names of
## body_anim.gd JOINTS.
##   scene   a Skeleton3D with a skinned "Mesh";  gear: "Sword", "Scabbard", "Pistol", "Slide", "Magazine", "Case"
##   clips   carried over by tools/retarget.gd;  moves: the hand-posed ones of tools/ref_moves.gd, baked for this body
##   grip    the sword in the right hand bone's space: blade along +Z, +Y the edge facing away from the arm
##   mount   the sheathed sword at rest, in skeleton space, carried by `mount_bone`
##   gun     the pistol in the left hand bone's space;  holster: in its holster at rest, in skeleton space

const ALL := {
	"hero": {
		"scene": "res://assets/hero/dominic.glb",
		"gear": "res://assets/hero/gear.glb",
		"clips": "res://assets/hero/clips.res",
		"moves": "res://assets/hero/moves.res",
		"rig": "hero",
		"stride": 1.0,
		"grip": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.9063, -0.4226), Vector3(0, 0.4226, 0.9063), Vector3(-0.0260, 0.0755, 0.0020)),
		"gun": Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0.027, 0.0690, -0.004)),
		"mount_bone": "Spine01",
		"mount": Transform3D(Vector3(0.04677, -0.08787, -0.99503), Vector3(0.88273, 0.46988, -0.00000), Vector3(0.46754, -0.87835, 0.09954), Vector3(-0.16500, 1.64000, -0.21600)),
		"holster": Transform3D(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0), Vector3(0.209, 0.862, -0.042)),
	},
	"man": {
		"scene": "res://assets/vampire/man.glb",
		"clips": "res://assets/vampire/clips.res",
		"moves": "res://assets/vampire/moves.res",
		"rig": "vampire",
		"height": 1.78,
		"bulk": 1.1,
		"idle": "ref_idle_man",
		"claws": 0.34,
		"hit": [["body", "Hips", "Spine01", 0.20], ["body", "Spine01", "Spine", 0.18], ["head", "neck", "Head", 0.10, 0.10], ["left arm", "LeftArm", "LeftForeArm", 0.06], ["right arm", "RightArm", "RightForeArm", 0.06],
			["left arm", "LeftForeArm", "LeftHand", 0.05], ["right arm", "RightForeArm", "RightHand", 0.05], ["left leg", "LeftUpLeg", "LeftLeg", 0.09], ["right leg", "RightUpLeg", "RightLeg", 0.09], ["left leg", "LeftLeg", "LeftFoot", 0.065], ["right leg", "RightLeg", "RightFoot", 0.065]],
		# one body, many men: `short` is the jacket in place of the long coat, `tall` his size, the colours are the
		# shader's (vamp.gdshaderinc), each with how much of it covers his own
		"wear": [{},
			{"short": true, "tall": 1.03, "coat": Color(0.36, 0.075, 0.09, 1.0), "lining": Color(0.13, 0.12, 0.13, 1.0), "hair": Color(0.70, 0.72, 0.78, 1.0), "skin": Color(0.93, 0.92, 0.96)},
			{"tall": 0.97, "coat": Color(0.13, 0.19, 0.29, 1.0), "lining": Color(0.20, 0.24, 0.31, 1.0), "vest": Color(0.23, 0.21, 0.20, 1.0), "hair": Color(0.36, 0.17, 0.10, 1.0), "skin": Color(0.98, 0.93, 0.88)},
			{"tall": 1.05, "coat": Color(0.46, 0.44, 0.45, 1.0), "lining": Color(0.27, 0.11, 0.12, 1.0), "skin": Color(0.88, 0.92, 0.93)},
			{"short": true, "tall": 0.96, "coat": Color(0.22, 0.24, 0.17, 1.0), "lining": Color(0.19, 0.16, 0.13, 1.0), "vest": Color(0.34, 0.31, 0.29, 1.0), "hair": Color(0.52, 0.41, 0.24, 1.0)}],
	},
}


## The body with its gear and all its clips: Skeleton3D, Skeleton3D/Mesh, Skeleton3D/Gear, AnimationPlayer.
static func make(who: String) -> Node3D:
	var c: Dictionary = ALL[who]
	var from: Node3D = load(c.scene).instantiate()
	var sk: Skeleton3D = from.find_children("*", "Skeleton3D", true, false)[0]
	var body := Node3D.new()
	body.name = who.capitalize()
	_take(sk, body)
	sk.name = "Skeleton3D"
	sk.transform = Transform3D()
	from.free()
	if c.has("gear"):
		_gear(c, sk)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	body.add_child(ap)
	if ResourceLoader.exists(c.clips):
		ap.add_animation_library("", load(c.clips))
	if ResourceLoader.exists(c.moves):
		ap.add_animation_library("ref", load(c.moves))
	body.set_meta("bones", {})
	return body


static func _gear(c: Dictionary, sk: Skeleton3D) -> void:
	var g := Node3D.new()
	g.name = "Gear"
	sk.add_child(g)
	var all: Node3D = load(c.gear).instantiate()
	for n in ["Sword", "Scabbard"]:
		_take(all.find_child(n, true, false), g)
	all.free()


static func _take(n: Node, to: Node) -> void:
	n.owner = null
	n.get_parent().remove_child(n)
	to.add_child(n)
	if n is Node3D and n is MeshInstance3D and not (n as MeshInstance3D).skin:
		(n as Node3D).transform = Transform3D()


static var _inks := {}


## The drawn picture lit in hard steps, and the ink line round it, for "body" or "gear" (one of each for everything).
static func ink(what: String) -> ShaderMaterial:
	if not _inks.has(what):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ink.gdshader")
		m.set_shader_parameter("tex", load("res://assets/hero/dominic.jpg" if what == "body" else "res://assets/hero/gear.png"))
		m.set_shader_parameter("body", 1.0 if what == "body" else 0.0)
		var l := ShaderMaterial.new()
		l.shader = load("res://shaders/line.gdshader")
		l.set_shader_parameter("body", 1.0 if what == "body" else 0.0)
		m.next_pass = l
		_inks[what] = m
	return _inks[what]


static func dress(model: Node3D) -> Array[ShaderMaterial]:
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0
		mi.material_override = ink("body" if mi.name == "Mesh" else "gear")
	return [ink("body"), ink("gear")]


## A vampire's ink, one pair for each of them: as he is, and burning (or seen through).
static func vamp(wear: Dictionary) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for burns in [false, true]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/vamp_burn.gdshader" if burns else "res://shaders/vamp.gdshader")
		m.set_shader_parameter("tex", load("res://assets/vampire/man.jpg"))
		m.set_shader_parameter("face_tex", load("res://assets/vampire/man_face.jpg"))
		m.set_shader_parameter("wear", load("res://assets/vampire/man_wear.png"))
		for k in ["coat", "lining", "vest", "hair", "skin"]:
			if wear.has(k):
				m.set_shader_parameter(k, (wear[k] as Color).srgb_to_linear())
		var l := ShaderMaterial.new()
		l.shader = load("res://shaders/line_burn.gdshader" if burns else "res://shaders/line.gdshader")
		m.next_pass = l
		out.append(m)
	return out
