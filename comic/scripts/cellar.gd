extends "res://scripts/indoors.gd"
## Under The Lantern, where the lift stops (make/cellar/cellar.py): a low vault on four pillars, black bays to both sides, five
## groups of candles, and at its far end an iron gate with a passage behind it. It stands far from the street and is a place like
## it (place.gd); what happens in it is vesper_fight.gd, and after that the last chapter's business.
## He walks in along +Z out of the lift, his left is +X; z = 0 is the cellar's side of the wall between them.
## No light here is a real one: each group of candles, the lift's lamp and the light behind the gate are numbers for the shaders.

const Plan = preload("res://scripts/cellar_plan.gd")

const AT := Vector3(350, 0, 0)
const FIELD := Rect2(-7, -2.5, 14, 24)
const SPEEDS := [7.0, 9.0] # how fast a candle catches and goes out, a second
const REACH := 0.18 # how a candle's light falls off (cellar.gdshaderinc by_candles())

var mat := ShaderMaterial.new()
var candles: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0] # how each group burns: at his left and right by the lift, two farther on, one on the block
var asked: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0] # and is to burn (light())
var flare := 0.0 # 0..1: all that burn flare up (he rages)
var cage := 0.0 # the lift's lamp
var pale := 0.0 # the light behind the gate
var lean := 0.0 # the flames bend toward it
var amber := 0.0 # and a small warm light far back on the steps
var gate_open := 0.0
var lift_open := 0.0
var flash := 0.0 # the sparks of a blow
var flash_at := Vector3.ZERO
var win := 0.0 # the pool of light where she lies open to him
var win_at := Vector3.ZERO
var eyes := Vector4.ZERO # hers in the dark, for the water
var glare: MeshInstance3D # and in the picture
var gate: MeshInstance3D
var bolt: MeshInstance3D
var leaves: Array[MeshInstance3D] = []
var passage: MeshInstance3D
var stair: MeshInstance3D
var vault: MeshInstance3D # over the middle, in pieces
var lift: MeshInstance3D
var away := Vector4.ZERO # how far each pillar is not drawn
var who: Array = [] # [his materials, where he is (Callable), red, blue, what he has of his own dark (Callable)]
var _lit: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0] # what the shaders were told
var _shut_gate: CollisionShape3D
var _shut_lift: CollisionShape3D
var _t := 0.0
var _rings: Array = [Vector4(0, 0, 9, 0), Vector4(0, 0, 9, 0), Vector4(0, 0, 9, 0)]


## `p` as it lies in here, in the world, and the other way round.
static func out(p: Vector3) -> Vector3:
	return AT + p


static func within(p: Vector3) -> Vector3:
	return p - AT


func build() -> void:
	name = "Cellar"
	position = AT
	spot = AT
	bounds = FIELD
	ground_of_it = Plan.AREA
	mat.shader = load("res://shaders/cellar.gdshader")
	ground = ShaderMaterial.new()
	ground.shader = load("res://shaders/cellar_floor.gdshader")
	for m: ShaderMaterial in [mat, ground]:
		m.set_shader_parameter("at", AT)
		m.set_shader_parameter("paint", load("res://assets/street/paint.png"))
	var all: Node3D = load("res://assets/cellar/cellar.glb").instantiate()
	add_child(all)
	for mi: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(all.find_child("Floor", true, false) as MeshInstance3D).material_override = ground
	glare = MeshInstance3D.new()
	glare.mesh = QuadMesh.new()
	(glare.mesh as QuadMesh).size = Vector2(1.0, 0.5)
	var g := ShaderMaterial.new()
	g.shader = load("res://shaders/cellar_eyes.gdshader")
	glare.material_override = g
	glare.extra_cull_margin = 2.0
	glare.visible = false
	add_child(glare)
	gate = all.find_child("Gate", true, false)
	bolt = all.find_child("Bolt", true, false)
	passage = all.find_child("Passage", true, false)
	stair = all.find_child("Stair", true, false)
	vault = all.find_child("VaultMiddle", true, false)
	lift = all.find_child("Lift", true, false)
	gate.position = Plan.HINGE
	var l: MeshInstance3D = all.find_child("Leaf", true, false)
	var other := l.duplicate() as MeshInstance3D
	l.get_parent().add_child(other)
	leaves = [l, other]
	l.position = Plan.LIFT_GATE - Vector3(Plan.LIFT_WIDE * 0.5, 0, 0)
	other.position = Plan.LIFT_GATE + Vector3(Plan.LIFT_WIDE * 0.5, 0, 0)
	other.rotation.y = PI
	var c: MeshInstance3D = all.find_child("Candle", true, false)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = c.mesh
	mm.instance_count = Plan.CANDLES.size()
	for i in Plan.CANDLES.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, [PI * 0.5, -PI * 0.5, PI * 0.5, -PI * 0.5, 0.3][i]).scaled(Vector3.ONE * 1.25), Plan.CANDLES[i]))
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	c.free()
	_solids(Plan.SOLID)
	_shut_gate = _box(walls, Plan.GATE + Vector3(0, 1.5, 0.15), Vector3(Plan.GATE_WIDE, 3.0, 0.3))
	_shut_lift = _box(rails, Plan.LIFT_GATE + Vector3(0, 2.0, 0), Vector3(Plan.LIFT_WIDE, 4.0, 0.16))
	dark_again()
	visible = false


# ---------------------------------------------------------------- its lights
## That group of candles catches, or goes out.
func light(i: int, yes: bool, at_once := false) -> void:
	asked[i] = 1.0 if yes else 0.0
	if at_once:
		candles[i] = asked[i]


## All of them burn low, or as ever.
func dims(k: float) -> void:
	for i in candles.size():
		asked[i] = k


func light_all(yes: bool, at_once := false) -> void:
	for i in candles.size():
		light(i, yes, at_once)


## The group nearest to `p` (in the world).
func nearest(p: Vector3) -> int:
	var best := 0
	for i in Plan.CANDLES.size():
		if _off(p, i) < _off(p, best):
			best = i
	return best


func _off(p: Vector3, i: int) -> float:
	var q: Vector3 = within(p) - Plan.CANDLES[i]
	return Vector2(q.x, q.z).length()


## How light it is where somebody stands at `p`: 0 black, 1 near a candle.
func light_at(p: Vector3) -> float:
	var q := within(p)
	var o := 0.0
	for i in candles.size():
		var d := _off(p, i)
		o += _lit[i] / (1.0 + d * d * REACH)
	if q.z < 3.0 and absf(q.x) < 2.6:
		o += cage * 0.9 * (1.0 - smoothstep(0.0, 3.0, q.z))
	var g := Vector2(q.x - Plan.GATE.x, q.z - Plan.GATE.z)
	o += pale * (1.0 if q.z > 13.0 else 1.1 / (1.0 + g.length_squared() * 0.035) * smoothstep(4.0, 1.2, absf(g.x) + g.y * 0.35))
	var w := Vector2(p.x - win_at.x, p.z - win_at.z).length()
	return o + win * 1.2 * (1.0 - smoothstep(1.7, 2.3, w))


## How dark it is round the `i`th of those who wear ink: 0 lit, 1 black.
func night_of(i: int) -> float:
	return clampf(who[i].night, 0.0, 1.0) if i < who.size() else 0.0


## Who wears ink in here: `mats` his materials, `is_` where he stands, `own` how much of his edge shows (Callable, 0..1), and the
## colours of his two edges in the dark.
func dress(mats: Array, is_: Callable, own: Callable, red: Color, blue: Color) -> void:
	who.append({"mats": mats, "at": is_, "own": own, "red": red, "blue": blue, "night": -1.0, "edge": -1.0})


func undress() -> void:
	for w in who:
		for m: ShaderMaterial in w.mats:
			for k in ["red_dir", "blue_dir", "red", "blue", "night", "woke"]:
				m.set_shader_parameter(k, null)
	who.clear()


const CANDLE_RED := Color(0.86, 0.16, 0.07)
const COLD := Color(0.30, 0.34, 0.40)
const PALE := Color(0.66, 0.74, 0.78)


## Everybody is as dark as it is where he stands; his edge is red on the side of the nearest candle, grey where the gate shines.
func _shade() -> void:
	for w in who:
		var p: Vector3 = w.at.call()
		var l := light_at(p)
		var night := 1.0 - smoothstep(0.16, 0.42, l)
		night *= 1.0 - 0.8 * smoothstep(0.0, 0.5, flash)
		var own: float = w.own.call()
		if absf(night - w.night) > 0.004 or absf(own - w.edge) > 0.004:
			w.night = night
			w.edge = own
			var grey := clampf(pale * 1.4 - 0.4, 0.0, 1.0)
			for m: ShaderMaterial in w.mats:
				m.set_shader_parameter("night", night)
				m.set_shader_parameter("red", CANDLE_RED.lerp(PALE, grey * 0.6).lerp(w.red, night) * own)
				m.set_shader_parameter("blue", COLD.lerp(PALE, grey).lerp(w.blue, night) * own)
		var to := Vector3.ZERO # (toward what burns, the nearest most)
		for i in candles.size():
			var d := out(Plan.CANDLES[i]) - p
			to += d.normalized() * _lit[i] / (1.0 + d.length_squared() * 0.3)
		to = to.normalized() if to.length() > 0.05 else Vector3(-0.8, 0.2, 0.4)
		for m: ShaderMaterial in w.mats:
			m.set_shader_parameter("red_dir", to + Vector3.UP * 0.35)
			m.set_shader_parameter("blue_dir", Vector3(-to.x, 0.5, -to.z))


## Sparks fly at `p` (in the world): for a moment one sees by them.
func sparks(p: Vector3) -> void:
	flash = 0.55
	flash_at = p


## A foot goes down in the water at `p`.
func ripple(p: Vector3, hard := 1.0) -> void:
	var q := within(p)
	_rings.pop_front()
	_rings.append(Vector4(q.x, q.z, 0.0, hard))


# ---------------------------------------------------------------- what moves
## The iron gate swings away from him into the passage, on its hinge at his left.
func open_gate(k: float) -> void:
	gate_open = k
	gate.rotation.y = smoothstep(0.0, 1.0, k) * 1.75
	bolt.position = Plan.GATE + Vector3(-Plan.GATE_WIDE * 0.5 + 0.10 - 0.34 * smoothstep(0.0, 0.25, k), 1.01, 0.02)
	_block(_shut_gate, k < 0.7)


func open_lift(k: float) -> void:
	lift_open = k
	for g in leaves:
		g.scale = Vector3(lerpf(1.0, 0.14, smoothstep(0.0, 1.0, k)), 1, 1)
	_block(_shut_lift, k < 0.7)


func _block(c: CollisionShape3D, yes: bool) -> void:
	if c == null or c.disabled != yes:
		return
	c.disabled = not yes
	if way != null:
		way.shut(c, yes)


## A pillar that stands between the lens and him, or before it, is not drawn, softly.
func _pillars(delta: float, hero: Node3D) -> void:
	var eye := get_viewport().get_camera_3d()
	var mine: bool = eye != null and eye.name == "Camera"
	mat.set_shader_parameter("him", within(hero.global_position) if mine else Vector3(0, -99, 0))
	var a := within(eye.global_position) if eye != null else Vector3.ZERO
	var b := within(hero.global_position)
	for i in Plan.PILLARS.size():
		var yes := 0.0
		if mine:
			var c := Vector2(Plan.PILLARS[i].x, Plan.PILLARS[i].z)
			var on := Geometry2D.get_closest_point_to_segment(c, Vector2(a.x, a.z), Vector2(b.x, b.z))
			yes = 1.0 if on.distance_to(c) < Plan.PILLAR * 0.5 + 0.42 else 0.0
		away[i] = move_toward(away[i], yes, delta * 6.0) if mine else 0.0
	mat.set_shader_parameter("away", away)


func tick(delta: float, hero: Node3D) -> void:
	_t += delta
	flash = move_toward(flash, 0.0, delta * 3.5)
	for i in candles.size():
		candles[i] = move_toward(candles[i], asked[i], delta * SPEEDS[0 if asked[i] > candles[i] else 1])
		var q := _t * 9.0 + i * 1.7
		_lit[i] = candles[i] * (0.95 + 0.05 * sin(q) * sin(q * 0.37 + 1.0) + 0.55 * flare + 0.10 * flare * sin(q * 2.1))
	for i in _rings.size():
		_rings[i].z += delta
	if not visible:
		return
	for m: ShaderMaterial in [mat, ground]:
		for k in [["candles", _lit], ["cage", cage], ["pale", pale], ["swung", gate_open], ["lean", lean], ["amber", amber], ["flash", flash], ["flash_at", flash_at], ["win", Vector4(win_at.x - AT.x, 0.0, win_at.z - AT.z, win)]]:
			m.set_shader_parameter(k[0], k[1])
	ground.set_shader_parameter("eyes", eyes)
	var eye := get_viewport().get_camera_3d()
	glare.visible = eyes.w > 0.02 and eye != null
	if glare.visible: # (never narrower in the picture than a finger's nail)
		var e := Vector3(eyes.x, eyes.y, eyes.z)
		var far := eye.global_position.distance_to(e)
		glare.global_position = e.move_toward(eye.global_position, 0.16)
		glare.scale = Vector3.ONE * maxf(0.24, far * 0.072)
		glare.material_override.set_shader_parameter("open", eyes.w)
	ground.set_shader_parameter("steps_", _rings)
	passage.visible = pale > 0.0 or gate_open > 0.0
	stair.visible = passage.visible
	_pillars(delta, hero)
	_shade()


func leave() -> void:
	super()
	close_ring(false)
	dark_again()


## As he finds it: black, but for one group of candles far off; the lift lit and shut, the iron gate shut.
func dark_again() -> void:
	light_all(false, true)
	light(4, true, true)
	flare = 0.0
	pale = 0.0
	lean = 0.0
	amber = 0.0
	flash = 0.0
	win = 0.0
	eyes = Vector4.ZERO
	cage = 0.8
	away = Vector4.ZERO
	open_gate(0.0)
	open_lift(0.0)
