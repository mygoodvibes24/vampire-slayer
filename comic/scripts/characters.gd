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
		"stances": ["ref_asleep_man", "ref_rise_man"], # in their coffins, and out of them (cold_fight.gd)
		"pics": "res://assets/vampire/man", # .jpg, _face.jpg and _wear.png
		"middles": Vector4(0.0095, 0.026, 0.0060, 0.020), # how light coat, lining, waistcoat and hair are in it (make/vampire/paint.py)
		"other": ["short", "MeshShort"], # the second mesh, and what one who wears it has in `wear`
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
		"guests": [
			{"short": true, "tall": 1.02, "coat": Color(0.24, 0.18, 0.32, 1.0), "lining": Color(0.50, 0.10, 0.13, 1.0), "vest": Color(0.20, 0.18, 0.20, 1.0), "skin": Color(0.95, 0.94, 0.98)}],
	},
	# lighter and quicker than he is, and she can take less
	"woman": {
		"scene": "res://assets/woman/woman.glb",
		"clips": "res://assets/woman/clips.res",
		"moves": "res://assets/woman/moves.res",
		"rig": "vampire",
		"height": 1.68,
		"bulk": 0.92,
		"health": 26.0,
		"idle": "ref_idle_woman",
		"stances": ["ref_asleep_woman", "ref_rise_woman"],
		"lids": [Vector4(0.289, 0.713, 0.447, 0.16), Vector2(0.108, 0.052)],
		"pics": "res://assets/woman/woman",
		"middles": Vector4(0.038, 0.026, 0.0030, 0.020),
		"other": ["up", "MeshUp"],
		"claws": 0.40,
		"hit": [["body", "Hips", "Spine01", 0.18], ["body", "Spine01", "Spine", 0.16], ["head", "neck", "Head", 0.10, 0.10], ["left arm", "LeftArm", "LeftForeArm", 0.055], ["right arm", "RightArm", "RightForeArm", 0.055],
			["left arm", "LeftForeArm", "LeftHand", 0.045], ["right arm", "RightForeArm", "RightHand", 0.045], ["left leg", "LeftUpLeg", "LeftLeg", 0.085], ["right leg", "RightUpLeg", "RightLeg", 0.085], ["left leg", "LeftLeg", "LeftFoot", 0.06], ["right leg", "RightLeg", "RightFoot", 0.06]],
		# the first is she herself, the woman in red: nobody else has that coat with that hair. `up` is the hair in a knot;
		# `lining` is the belt, `vest` all that is black on her. She has a name to make for herself:
		# `health`, `twice` (what is left in her when she tears herself loose from her first death) and how `wary` she is (pack.gd)
		"wear": [{"health": 145.0, "twice": 115.0, "wary": 0.5},
			{"up": true, "tall": 1.02, "coat": Color(0.20, 0.21, 0.24, 1.0), "lining": Color(0.42, 0.10, 0.11, 1.0), "vest": Color(0.30, 0.12, 0.14, 0.8), "hair": Color(0.72, 0.64, 0.50, 1.0), "skin": Color(0.96, 0.94, 0.95)},
			{"tall": 0.98, "coat": Color(0.15, 0.32, 0.33, 1.0), "lining": Color(0.13, 0.14, 0.16, 1.0), "hair": Color(0.50, 0.17, 0.09, 1.0), "skin": Color(1.0, 0.95, 0.91)},
			{"up": true, "tall": 1.0, "coat": Color(0.60, 0.55, 0.47, 1.0), "lining": Color(0.24, 0.17, 0.14, 1.0), "skin": Color(0.90, 0.93, 0.95)},
			{"tall": 1.03, "coat": Color(0.31, 0.20, 0.36, 1.0), "lining": Color(0.15, 0.13, 0.17, 1.0), "hair": Color(0.72, 0.73, 0.79, 1.0)}],
		# only in the club (club_fight.gd): counted on from the last of `wear`
		"guests": [{"up": true, "tall": 1.01, "coat": Color(0.42, 0.06, 0.10, 1.0), "lining": Color(0.12, 0.10, 0.12, 1.0), "hair": Color(0.16, 0.14, 0.17, 1.0), "skin": Color(0.92, 0.93, 0.98)},
			{"tall": 1.0, "coat": Color(0.62, 0.60, 0.64, 1.0), "lining": Color(0.34, 0.08, 0.10, 1.0), "hair": Color(0.13, 0.12, 0.16, 1.0)}],
	},
	# who keeps The Lantern (make/vesper/): the woman's bones and moves, a body and a face of her own
	"vesper": {
		"scene": "res://assets/vesper/vesper.glb",
		"clips": "res://assets/woman/clips.res",
		"moves": "res://assets/woman/moves.res",
		"rig": "vampire",
		"kin": "woman",
		"height": 1.68,
		"bulk": 0.92,
		"health": 200.0,
		"stances": ["ref_idle_vesper", "ref_hush_vesper", "ref_rush_vesper", "ref_sit_vesper", "ref_getup_vesper", "ref_yield_vesper", "ref_taken_vesper"],
		"idle": "ref_idle_woman",
		"pics": "res://assets/woman/woman",
		"face": "res://assets/vesper/vesper_face.jpg",
		"middles": Vector4(0.038, 0.026, 0.0030, 0.020),
		"claws": 0.30,
		"hit": [["body", "Hips", "Spine01", 0.18], ["body", "Spine01", "Spine", 0.16], ["head", "neck", "Head", 0.10, 0.10], ["left arm", "LeftArm", "LeftForeArm", 0.055], ["right arm", "RightArm", "RightForeArm", 0.055],
			["left arm", "LeftForeArm", "LeftHand", 0.045], ["right arm", "RightForeArm", "RightHand", 0.045], ["left leg", "LeftUpLeg", "LeftLeg", 0.085], ["right leg", "RightUpLeg", "RightLeg", 0.085], ["left leg", "LeftLeg", "LeftFoot", 0.06], ["right leg", "RightLeg", "RightFoot", 0.06]],
		"wear": [{"tall": 1.045, "coat": Color(0.52, 0.045, 0.085, 1.0), "lining": Color(0.10, 0.09, 0.11, 1.0), "skin": Color(0.95, 0.95, 1.0)}],
	},
	# the doorman of The Lantern (make/doorman/). scripts/doorman.gd is his body, scripts/door_keeper.gd his fight; he knows only
	# his own moves ("keeper"). "rig": "vampire" would bake him what all the others share as well, "kin": "doorman" the
	# swing, the shove and the walk an earlier doorman had
	"doorman": {
		"scene": "res://assets/doorman/doorman.glb",
		"clips": "res://assets/doorman/clips.res",
		"moves": "res://assets/doorman/moves.res",
		"rig": "keeper",
		"kin": "keeper",
		"height": 2.30,
		"bulk": 1.75,
		"idle": "ref_doorman_guard",
		"pics": "res://assets/doorman/doorman",
		"middles": Vector4(0.0036, 0.0005, 0.0013, 0.020),
		"wear": [{}],
	},
}


## The clothes of the n-th of them.
static func wear_of(who: String, n: int) -> Dictionary:
	var all: Array = ALL[who].wear + ALL[who].get("guests", [])
	return all[n % all.size()] if n >= ALL[who].wear.size() else ALL[who].wear[n]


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


static func _pictures(m: ShaderMaterial, who: String, yes: bool) -> void:
	for k in [["tex", ".jpg"], ["face_tex", "_face.jpg"], ["wear", "_wear.png"]]:
		m.set_shader_parameter(k[0], load(ALL[who].face if k[0] == "face_tex" and ALL[who].has("face") else ALL[who].pics + k[1]) if yes else null)


## The drawn pictures of these vampires go (27 MB for one kind, however many there are of it), or are there again: for a
## part of the story none of them is in.
static func rest(lot: Array, yes: bool) -> void:
	for v in lot:
		for m in [v.mat, v.burn_mat]:
			_pictures(m, v.who, not yes)


## A vampire's ink, one pair for each of them: as he is, and burning (or seen through).
static func vamp(who: String, wear: Dictionary) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for burns in [false, true]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/vamp_burn.gdshader" if burns else "res://shaders/vamp.gdshader")
		_pictures(m, who, true)
		m.set_shader_parameter("middles", ALL[who].middles)
		if ALL[who].has("lids"):
			m.set_shader_parameter("lid_at", ALL[who].lids[0])
			m.set_shader_parameter("lid_size", ALL[who].lids[1])
		for k in ["coat", "lining", "vest", "hair", "skin"]:
			if wear.has(k):
				m.set_shader_parameter(k, (wear[k] as Color).srgb_to_linear())
		var l := ShaderMaterial.new()
		l.shader = load("res://shaders/line_burn.gdshader" if burns else "res://shaders/line.gdshader")
		m.next_pass = l
		out.append(m)
	return out
