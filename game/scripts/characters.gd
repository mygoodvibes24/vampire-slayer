extends RefCounted
## Everything that belongs to one body and not to the game: its scene, its clips, what its bones are called,
## how it is lit, how a sword sits in its hand and on its back. A new character is a new entry here and a run
## of tools/retarget.gd and tools/bake_moves.gd ("Putting a new body in" in docs/CHARACTERS.md).
##   scene   a Skeleton3D with a skinned "Mesh" (and "Sword" and "Scabbard" beside it)
##   clips   clips made for it from another body's by tools/retarget.gd; without this, those in the scene's
##           own AnimationPlayer
##   moves   the hand-posed clips of tools/ref_moves.gd, baked for this body
##   rig     which of those moves it gets: "hero" or "vampire"
##   bones   joint (body_anim.gd JOINTS) -> its bone in this skeleton, for those named differently
##   rest_fix  joint -> Basis: turns the bone from the way it lies at rest to the neutral way (body upright,
##           facing +Z, soles flat, palms to the thighs), in skeleton space; only where they differ
##   stride  what the ground distances of the hand-posed moves are multiplied by; without it, by how long his legs
##           are. Long legs need not mean wide stands, and the reach of the blows stays as it was tuned
##   looks   the model's own material names -> settings of the people's shader
##   grip    the sword in the right hand bone's space: blade along +Z, +Y the edge facing away from the arm
##   height, bulk  a vampire's: metres; how wide he is to walk into, beside a slim man
##   idle    his own stance, one of the hand-posed moves
##   claws   how far his fingers are bent, 0 to 1
##   hang    radians his head hangs in that stance: he lifts it that much to look at the hero
##   stoop   metres his stance takes off his height
##   twitch  seconds: he goes through his stance in snatches this long
##   hit     where a blade or boot finds him: [joint, joint, radius (, metres on along the second)]
##   wear    the colours he comes in, over his pictures: skin, cloth1, cloth2, hair
##   mount   the sheathed sword at rest, in skeleton space, carried by `mount_bone`

const WS = preload("res://scripts/world_scale.gd")

const ALL := {
	"hero": {
		"scene": "res://assets/characters/dominic/dominic.glb",
		"clips": "res://assets/characters/dominic/clips.res",
		"moves": "res://assets/characters/dominic/moves.res",
		"rig": "hero",
		"textures": "res://assets/characters/dominic/dominic_%s_%s",
		"looks": {
			"Body": {"metal": -1.0, "gloss": 0.20, "rim": 0.40, "lift": 1.0},
			"Head": {"gloss": 0.40, "rim": 0.45, "lift": 1.0},
			"Hair": {"has_orm": 0.0, "gloss": 0.08, "rim": 0.35, "lift": 1.0},
			"SwordBlade": {"metal": 1.0, "gloss": 0.75},
		},
		"grip": Transform3D(Vector3(1, 0, 0), Vector3(0, 0.9063, -0.4226), Vector3(0, 0.4226, 0.9063), Vector3(-0.0250, 0.0930, 0.0020)),
		"stride": 1.0,
		"mount_bone": "Spine01",
		"mount": Transform3D(Vector3(0.01226, -0.02303, -0.99966), Vector3(0.88274, 0.46986, 0.00000), Vector3(0.46970, -0.88244, 0.02609), Vector3(-0.16500, 1.64000, -0.12717)),
	},
	"driver": {
		"scene": "res://assets/characters/driver/driver.glb",
		"clips": "res://assets/characters/driver/clips.res",
		"moves": "res://assets/characters/driver/moves.res",
		"rig": "vampire",
		"textures": "res://assets/characters/driver/driver_%s_%s",
		"height": WS.DRIVER_H,
		"bulk": 1.1,
		"idle": "ref_idle_driver",
		"claws": 0.16,
		"hang": 0.32,
		"hit": [["Hips", "Spine01", 0.20], ["Spine01", "Spine", 0.18], ["neck", "Head", 0.10, 0.10], ["LeftArm", "LeftForeArm", 0.06], ["RightArm", "RightForeArm", 0.06],
			["LeftForeArm", "LeftHand", 0.05], ["RightForeArm", "RightHand", 0.05], ["LeftUpLeg", "LeftLeg", 0.09], ["RightUpLeg", "RightLeg", 0.09], ["LeftLeg", "LeftFoot", 0.065], ["RightLeg", "RightFoot", 0.065]],
		"wear": [{},
			{"skin": Color(0.80, 0.74, 0.70), "cloth1": Color(0.92, 0.80, 0.62), "cloth2": Color(1.9, 1.5, 1.1), "hair": Color(2.6, 2.4, 2.2)},
			{"skin": Color(0.55, 0.47, 0.43), "cloth1": Color(0.62, 0.72, 0.70), "cloth2": Color(1.0, 1.5, 1.3), "hair": Color(0.45, 0.45, 0.45)}],
	},
	"waitress": {
		"scene": "res://assets/characters/waitress/waitress.glb",
		"clips": "res://assets/characters/waitress/clips.res",
		"moves": "res://assets/characters/waitress/moves.res",
		"rig": "vampire",
		"textures": "res://assets/characters/waitress/waitress_%s_%s",
		"height": WS.WAITRESS_H,
		"bulk": 0.9,
		"idle": "ref_idle_waitress",
		"claws": 0.24,
		"hang": 0.05,
		"twitch": 0.55,
		"stoop": 0.21,
		"hit": [["Hips", "Spine01", 0.145], ["Spine01", "Spine", 0.13], ["neck", "Head", 0.09, 0.10], ["LeftArm", "LeftForeArm", 0.045], ["RightArm", "RightForeArm", 0.045],
			["LeftForeArm", "LeftHand", 0.04], ["RightForeArm", "RightHand", 0.04], ["LeftUpLeg", "LeftLeg", 0.10], ["RightUpLeg", "RightLeg", 0.10], ["LeftLeg", "LeftFoot", 0.05], ["RightLeg", "RightFoot", 0.05]],
		"wear": [{},
			{"skin": Color(0.84, 0.78, 0.70), "cloth1": Color(1.5, 2.3, 2.5), "cloth2": Color(0.92, 0.90, 0.80), "hair": Color(0.35, 0.40, 0.50)},
			{"skin": Color(0.52, 0.44, 0.40), "cloth1": Color(3.4, 1.0, 1.1), "cloth2": Color(0.82, 0.86, 0.90), "hair": Color(0.22, 0.24, 0.28)}],
	},
	"old": {
		"scene": "res://assets/characters/vampire.scn",
		"moves": "res://assets/characters/vampire_moves.res",
		"rig": "vampire",
		"textures": "res://assets/characters/%s_%s",
		"body": "vampire",
		"height": 1.82,
		"bulk": 1.0,
		"idle": "idle",
		"hit": [["Hips", "Head", 0.25, 0.1], ["LeftUpLeg", "LeftFoot", 0.12], ["RightUpLeg", "RightFoot", 0.12]],
		"wear": [{"tint": Color(0.72, 0.66, 0.6)}],
	},
	"olddoor": {
		"scene": "res://assets/characters/vampire.scn",
		"moves": "res://assets/characters/vampire_moves.res",
		"rig": "vampire",
		"textures": "res://assets/characters/%s_%s",
		"body": "vampire",
		"height": 2.30,
		"bulk": 1.2,
		"idle": "idle",
		"hit": [["Hips", "Head", 0.30, 0.1], ["LeftUpLeg", "LeftFoot", 0.12], ["RightUpLeg", "RightFoot", 0.12]],
		"wear": [{"tint": Color(0.5, 0.46, 0.46)}],
	},
}


## The body with all its clips. One that comes as a model file (Dominic) is put together the way the older
## .scn ones are stored: Skeleton3D, Skeleton3D/Gear, AnimationPlayer.
static func make(who: String) -> Node3D:
	var c: Dictionary = ALL[who]
	var model: Node3D = load(c.scene).instantiate()
	if c.has("clips"):
		var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		var body := Node3D.new()
		body.name = who.capitalize()
		sk.owner = null
		sk.get_parent().remove_child(sk)
		body.add_child(sk)
		sk.name = "Skeleton3D"
		for n in ["Sword", "Scabbard"]:
			var part := model.find_child(n, true, false)
			if part != null:
				if not sk.has_node("Gear"):
					var g := Node3D.new()
					g.name = "Gear"
					sk.add_child(g)
				part.owner = null
				part.get_parent().remove_child(part)
				sk.get_node("Gear").add_child(part)
		var ap := AnimationPlayer.new()
		ap.name = "AnimationPlayer"
		body.add_child(ap)
		if ResourceLoader.exists(c.clips):
			ap.add_animation_library("", load(c.clips))
		model.free()
		model = body
	model.set_meta("bones", c.get("bones", {}))
	if ResourceLoader.exists(c.moves):
		(model.get_node("AnimationPlayer") as AnimationPlayer).add_animation_library("ref", load(c.moves))
	return model


## Puts every part of him in the people's shader, by the names of the model's materials (`looks`).
static func dress(model: Node3D, who: String, spill: Texture2D) -> Array[ShaderMaterial]:
	var c: Dictionary = ALL[who]
	var made := {}
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0
		for i in mi.mesh.get_surface_count():
			var n: String = mi.mesh.surface_get_material(i).resource_name
			if not made.has(n):
				made[n] = _material(c, n, spill)
			mi.set_surface_override_material(i, made[n])
	var all: Array[ShaderMaterial] = []
	all.assign(made.values())
	return all


static func _material(c: Dictionary, n: String, spill: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hair.gdshader" if n == "Hair" else "res://shaders/character.gdshader")
	m.set_shader_parameter("spill_map", spill)
	for t in ["albedo", "normal", "orm"]:
		for e in [".jpg", ".png"]:
			var p: String = (c.textures as String) % [n.to_lower(), t] + e
			if ResourceLoader.exists(p):
				m.set_shader_parameter(t + "_tex", load(p))
	if n == "SwordBlade": # clean silver: the flats on the left half of a two-spot picture, the edge on the right
		m.set_shader_parameter("albedo_tex", _spots(Color(0.80, 0.82, 0.86), Color(0.97, 0.98, 1.0)))
		m.set_shader_parameter("orm_tex", _spots(Color(1, 0.2, 1), Color(1, 0.1, 1)))
		m.set_shader_parameter("normal_tex", _spots(Color(0.5, 0.5, 1), Color(0.5, 0.5, 1)))
	for k in c.looks.get(n, {}):
		m.set_shader_parameter(k, c.looks[n][k])
	return m


static func _spots(a: Color, b: Color) -> ImageTexture:
	var im := Image.create(2, 1, false, Image.FORMAT_RGB8)
	im.set_pixel(0, 0, a)
	im.set_pixel(1, 0, b)
	return ImageTexture.create_from_image(im)
