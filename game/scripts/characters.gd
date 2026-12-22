extends RefCounted
## Everything that belongs to one body and not to the game: its scene, its clips, what its bones are called,
## how it is lit, how a sword sits in its hand and on its back. A new character is a new entry here and a run
## of tools/retarget.gd and tools/bake_moves.gd ("Putting a new body in" in docs/CHARACTERS.md).
##   scene   a Skeleton3D with a skinned "Mesh" (and "Sword" and "Scabbard" beside it)
##   clips   clips made for it from another body's by tools/retarget.gd; without this, those in the scene's
##           own AnimationPlayer
##   moves   the hand-posed clips of tools/ref_moves.gd, baked for this body
##   rig     which of those moves it gets: "hero" or "vampire"
##   kin     another body whose own moves (stance, walk, waking) it shares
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
##   hit     what a blade, boot or bullet finds: [zone, joint, joint, radius (, metres on along the second)]; the zones
##           are "head", "body", "left arm", "right arm", "left leg", "right leg" (his own left and right)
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
		"claws": 0.34,
		"hit": [["body", "Hips", "Spine01", 0.20], ["body", "Spine01", "Spine", 0.18], ["head", "neck", "Head", 0.10, 0.10], ["left arm", "LeftArm", "LeftForeArm", 0.06], ["right arm", "RightArm", "RightForeArm", 0.06],
			["left arm", "LeftForeArm", "LeftHand", 0.05], ["right arm", "RightForeArm", "RightHand", 0.05], ["left leg", "LeftUpLeg", "LeftLeg", 0.09], ["right leg", "RightUpLeg", "RightLeg", 0.09], ["left leg", "LeftLeg", "LeftFoot", 0.065], ["right leg", "RightLeg", "RightFoot", 0.065]],
		"wear": [{"skin": Color(0.88, 0.89, 0.93)},
			{"skin": Color(0.89, 0.90, 0.95), "cloth1": Color(5.0, 1.1, 1.3), "cloth2": Color(0.14, 1.2, 1.2), "hair": Color(42, 40, 33)},
			{"skin": Color(0.82, 0.79, 0.82), "cloth1": Color(1.7, 1.9, 2.5), "cloth2": Color(4.5, 60, 42), "hair": Color(5.0, 3.2, 2.2)}],
	},
	"busman": {
		"scene": "res://assets/characters/busman/busman.glb",
		"clips": "res://assets/characters/busman/clips.res",
		"moves": "res://assets/characters/busman/moves.res",
		"rig": "vampire",
		"kin": "driver",
		"textures": "res://assets/characters/busman/busman_%s_%s",
		"height": WS.DRIVER_H,
		"bulk": 1.1,
		"idle": "ref_idle_driver",
		"claws": 0.34,
		"hit": [["body", "Hips", "Spine01", 0.20], ["body", "Spine01", "Spine", 0.18], ["head", "neck", "Head", 0.10, 0.10], ["left arm", "LeftArm", "LeftForeArm", 0.06], ["right arm", "RightArm", "RightForeArm", 0.06],
			["left arm", "LeftForeArm", "LeftHand", 0.05], ["right arm", "RightForeArm", "RightHand", 0.05], ["left leg", "LeftUpLeg", "LeftLeg", 0.09], ["right leg", "RightUpLeg", "RightLeg", 0.09], ["left leg", "LeftLeg", "LeftFoot", 0.065], ["right leg", "RightLeg", "RightFoot", 0.065]],
		"wear": [{"skin": Color(0.88, 0.89, 0.93)}],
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
		"claws": 0.36,
		"hit": [["body", "Hips", "Spine01", 0.145], ["body", "Spine01", "Spine", 0.13], ["head", "neck", "Head", 0.09, 0.10], ["left arm", "LeftArm", "LeftForeArm", 0.045], ["right arm", "RightArm", "RightForeArm", 0.045],
			["left arm", "LeftForeArm", "LeftHand", 0.04], ["right arm", "RightForeArm", "RightHand", 0.04], ["left leg", "LeftUpLeg", "LeftLeg", 0.10], ["right leg", "RightUpLeg", "RightLeg", 0.10], ["left leg", "LeftLeg", "LeftFoot", 0.05], ["right leg", "RightLeg", "RightFoot", 0.05]],
		"wear": [{"skin": Color(0.88, 0.89, 0.93)},
			{"skin": Color(0.88, 0.89, 0.95), "cloth1": Color(1.0, 1.0, 1.0), "cloth2": Color(0.10, 1.0, 1.0), "hair": Color(46, 44, 37)},
			{"skin": Color(0.79, 0.78, 0.79), "cloth1": Color(5.6, 1.0, 1.2), "cloth2": Color(0.16, 1.6, 1.4), "hair": Color(9.0, 2.2, 1.5)},
			{"skin": Color(0.95, 0.94, 0.97), "cloth1": Color(6.5, 0.35, 0.45), "cloth2": Color(2.6, 0.20, 0.24), "hair": Color(0.45, 0.42, 0.50)}, # Vesper
			{"skin": Color(1.45, 1.12, 0.95), "cloth1": Color(1.3, 1.5, 1.9), "cloth2": Color(1.2, 1.2, 1.3), "hair": Color(6.0, 4.6, 3.6)}],
	},
	"doorman": {
		"scene": "res://assets/characters/doorman/doorman.glb",
		"clips": "res://assets/characters/doorman/clips.res",
		"moves": "res://assets/characters/doorman/moves.res",
		"rig": "vampire",
		"textures": "res://assets/characters/doorman/doorman_%s_%s",
		"height": WS.DOORMAN_H,
		"bulk": 1.55,
		"idle": "ref_idle_doorman",
		"claws": 0.32,
		"hit": [["body", "Hips", "Spine01", 0.27], ["body", "Spine01", "Spine", 0.29], ["head", "neck", "Head", 0.15, 0.10], ["left arm", "LeftArm", "LeftForeArm", 0.11], ["right arm", "RightArm", "RightForeArm", 0.11],
			["left arm", "LeftForeArm", "LeftHand", 0.09], ["right arm", "RightForeArm", "RightHand", 0.09], ["left leg", "LeftUpLeg", "LeftLeg", 0.13], ["right leg", "RightUpLeg", "RightLeg", 0.13], ["left leg", "LeftLeg", "LeftFoot", 0.09], ["right leg", "RightLeg", "RightFoot", 0.09]],
		"wear": [{"skin": Color(0.88, 0.89, 0.93)}, {"skin": Color(0.80, 0.80, 0.86), "cloth1": Color(4.0, 0.6, 0.7), "cloth2": Color(0.5, 0.5, 0.6)}],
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
		if mi.get_surface_override_material(0) != null: # (the pistol came with its own)
			continue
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
