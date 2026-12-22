extends RefCounted
## Everything that belongs to one body and not to the game: its scene, its hand-posed clips, what its bones
## are called, how a sword sits in its hand and on its back. A new character is a new entry here and a run
## of tools/bake_moves.gd ("Putting a new body in" in docs/CHARACTERS.md).
##   scene   Skeleton3D with a skinned "Mesh", an AnimationPlayer with the clips named in `clips`
##   moves   the hand-posed clips of tools/ref_moves.gd, baked for this body
##   rig     which of those moves it gets: "hero" or "vampire"
##   bones   joint (body_anim.gd JOINTS) -> its bone in this skeleton, for those named differently
##   rest_fix  joint -> Basis: turns the bone from the way it lies at rest to the neutral way (body upright,
##           facing +Z, soles flat, palms to the thighs), in skeleton space; only where they differ
##   grip    the sword in the right hand bone's space: blade along +Z, +Y the edge facing away from the arm
##   mount   the sheathed sword at rest, in skeleton space, carried by `mount_bone`

const ALL := {
	"hero": {
		"scene": "res://assets/characters/hero.scn",
		"moves": "res://assets/characters/hero_moves.res",
		"rig": "hero",
		"textures": "res://assets/characters/hero_%s_%s.jpg",
		"grip": Transform3D(Vector3(0.25909, -0.16894, 0.95096), Vector3(0.16468, 0.97789, 0.12886), Vector3(-0.95171, 0.12322, 0.28118), Vector3(0.01777, 0.08297, -0.00193)),
		"mount_bone": "Spine01",
		"mount": Transform3D(Vector3(0.00000, 0.00000, -1.00000), Vector3(0.88208, 0.47111, 0.00000), Vector3(0.47111, -0.88208, 0.00000), Vector3(-0.17500, 1.65500, -0.22585)),
	},
	"vampire": {
		"scene": "res://assets/characters/vampire.scn",
		"moves": "res://assets/characters/vampire_moves.res",
		"rig": "vampire",
		"textures": "res://assets/characters/vampire_%s.jpg",
	},
}


## The body with its hand-posed clips among its own.
static func make(who: String) -> Node3D:
	var c: Dictionary = ALL[who]
	var model: Node3D = load(c.scene).instantiate()
	model.set_meta("bones", c.get("bones", {}))
	var ap: AnimationPlayer = model.get_node("AnimationPlayer")
	if ResourceLoader.exists(c.moves):
		ap.add_animation_library("ref", load(c.moves))
	return model
