extends SceneTree
## Fights without a screen and checks what happened, at 60 and at 30 frames a second.
##   godot --headless --fixed-fps 2000 --path game -s res://tests/combat_checks.gd
## Exits 1 if anything is off.

const Vampire = preload("res://scripts/vampire.gd")
const Hero = preload("res://scripts/hero.gd")
const Sheath = preload("res://scripts/sheath.gd")

var bad := 0
var m: Node
var h: Hero
var dt := 1.0 / 60.0
var a: Vampire # two fledglings and the Doorman
var b: Vampire
var d: Vampire
var closest := 9.0 # hero to any living vampire, since the last stage()
var jump := 0.0 # the most the sword's guard moved in one frame, against his chest
var reach_off := 0.0 # the farthest his hand was from the hilt it should hold
var skate := 0.0 # metres slid with no boot standing firm
var _last := {}
var cuts: Array = [] # [who, time, damage]
var clock := 0.0


func _initialize() -> void:
	_run()


func check(what: String, got: float, lo: float, hi: float, unit := "") -> void:
	var ok := got >= lo - 0.0005 and got <= hi + 0.0005
	if not ok:
		bad += 1
	print("%s  %-58s %8.3f %s   (wanted %.3f to %.3f)" % ["ok  " if ok else "FAIL", what, got, unit, lo, hi])


## Puts him at a spot facing up the street with vampires at places relative to him (x right, y ahead).
func stage(at_a: Vector2, at_b := Vector2(0, -30), at_d := Vector2(0, -40)) -> void:
	h.place(Vector3(0, 0, 30), PI)
	h.stick = Vector2.ZERO
	h.sprint = false
	h.cam_yaw = 0.0
	h._since = 9.0
	h._row = 0
	for p in [[a, at_a], [b, at_b], [d, at_d]]:
		p[0].home = Vector3(p[1].x, 0, 30 - p[1].y)
		p[0].home_yaw = 0.0
		p[0].reset()
	for i in 3:
		await physics_frame
	cuts.clear()
	_last.clear()
	closest = 9.0
	jump = 0.0
	reach_off = 0.0
	skate = 0.0
	clock = 0.0


func step(secs: float) -> void:
	var n := int(round(secs / dt))
	for i in n:
		await physics_frame
		h._process(dt)
		for v in [a, b, d]:
			v._process(dt)
			if v.alive():
				closest = minf(closest, Vector2(v.global_position.x - h.global_position.x, v.global_position.z - h.global_position.z).length())
		clock += dt
		_watch()


func _watch() -> void:
	var sk: Skeleton3D = h.anim.skel
	var chest: Transform3D = h.model.global_transform * h.anim.bone_at("Spine01")
	var guard: Vector3 = chest.affine_inverse() * (h.anim.sheath.sword.global_transform * Vector3(0, 0, 0.08))
	if _last.has("guard"):
		jump = maxf(jump, guard.distance_to(_last.guard))
	_last.guard = guard
	reach_off = maxf(reach_off, h.anim.sheath.off)
	var least := 9.0
	for s in ["LeftToeBase", "RightToeBase"]: # the ball of a boot that bears weight
		var p: Vector3 = sk.global_transform * h.anim.bone_at(s).origin
		var low: float = sk.get_bone_global_rest(sk.find_bone(s)).origin.y * h.model.scale.x + 0.035
		if _last.has(s) and p.y < low and _last[s].y < low:
			least = minf(least, Vector2(p.x - _last[s].x, p.z - _last[s].z).length())
		_last[s] = p
	if least < 9.0:
		skate += least


func tap() -> void:
	h.attack_down()
	h.attack_up()


func dealt(v: Vampire) -> float:
	var s := 0.0
	for c in cuts:
		if c[0] == v:
			s += c[2]
	return s


func _run() -> void:
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 8:
		await process_frame
	m._title()
	h = m.hero
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	m._unhandled_input(click)
	check("a click on the menu swings nothing", 1.0 if h.attacking() else 0.0, 0, 0)
	m._play()
	m._pause()
	m._unhandled_input(click)
	check("nor on the pause screen", 1.0 if h.attacking() else 0.0, 0, 0)
	m._resume()
	m.set_process(false)
	h.set_process(false)
	for v in m.vampires:
		v.set_process(false)
	a = m.vampires[0]
	b = m.vampires[1]
	d = m.vampires[2]
	h.struck.connect(func(who, _p, _al, sw): cuts.append([who, clock, sw.damage]))
	var len: AABB = h.anim.sheath.sword.mesh.get_aabb()
	check("the sword, pommel to tip", len.size.z * h.model.scale.x, 0.95, 1.05, "m")
	for rate in [60, 30]:
		dt = 1.0 / rate
		print("\n-- at %d frames a second" % rate)
		await _quick()
		await _heavy()
		await _misses()
		await _bodies()
		await _sheathe()
	print("\n%s" % ("ALL GOOD" if bad == 0 else "%d CHECKS FAILED" % bad))
	quit(1 if bad > 0 else 0)


func _quick() -> void:
	await stage(Vector2(0, 1.8))
	check("he starts with the sword on his back", h.anim.sheath.mode, Sheath.BACK, Sheath.BACK)
	tap()
	await step(1.0)
	check("one tap, sword still on his back: cuts", cuts.size(), 1, 1)
	check("  it lands this soon after the tap", cuts[0][1] if cuts.size() > 0 else 9.0, 0.1, 0.36, "s")
	check("  and takes", dealt(a), 10, 10)
	await stage(Vector2(0, 1.8))
	for i in 3:
		tap()
		await step(0.3)
	await step(1.4)
	check("three taps: cuts", cuts.size(), 3, 3)
	check("  the third lands at", cuts[-1][1] if cuts.size() > 0 else 9.0, 0.7, 1.35, "s")
	check("  the fledgling is dead", 1.0 if a.alive() else 0.0, 0, 0)
	check("  slid with no boot standing firm", skate, 0.0, 0.60, "m")
	check("  nearest the two came", closest, 0.55, 1.6, "m")
	await step(0.8)
	check("  ash within two seconds and a half", a.state, Vampire.GONE, Vampire.GONE)
	await step(5.5)
	check("  still gone after eight", a.state, Vampire.GONE, Vampire.GONE)
	h.place(Vector3(0, 0, 25), PI)
	await step(4.8)
	check("  back at his post, whole, after ten", a.health if a.state == Vampire.STAND else -1.0, a.health_max, a.health_max)
	await stage(Vector2(0, 1.6))
	var n := 0
	while a.alive() and n < 9:
		tap()
		await step(1.2)
		n += 1
	check("single taps to kill a fledgling", n, 3, 4)
	await stage(Vector2(0, 1.6), Vector2(0, -1.3))
	tap()
	await step(0.3)
	a.health = 1.0 # (the one in front goes down with the first cut)
	tap()
	await step(0.3)
	tap()
	await step(1.0)
	check("in a row he goes on to one behind him: cuts there", cuts.filter(func(c): return c[0] == b).size(), 1, 2)


func _heavy() -> void:
	await stage(Vector2(0, 1.8))
	h.attack_down()
	await step(0.25)
	check("held a quarter second: not yet a swing", h.state, Hero.MOVE, Hero.MOVE)
	await step(1.1)
	check("held on: heavy cuts", cuts.size(), 1, 1)
	check("  it lands at", cuts[0][1] if cuts.size() > 0 else 9.0, 0.42, 0.85, "s")
	check("  and takes", dealt(a), 27, 27)
	check("  he staggers or has staggered back", a.global_position.distance_to(a.home), 0.15, 1.6, "m")
	h.attack_up()
	await step(0.8)
	check("letting go afterwards adds no swing", cuts.size(), 1, 1)
	await stage(Vector2(0, -30), Vector2(0, -40), Vector2(0, 1.8))
	tap()
	await step(0.5)
	check("the Doorman takes a quick cut without a flinch", d._lean.length(), 0.0, 0.01)
	await step(1.0)
	h.attack_down()
	await step(0.9)
	h.attack_up()
	check("  a heavy one moves him", maxf(d._lean.length(), d._lean_v.length()), 0.02, 9.0)
	var n := 2
	while d.alive() and n < 20:
		await step(0.6)
		h.attack_down()
		await step(0.9)
		h.attack_up()
		n += 1
	check("  cuts it took to kill him", n, 6, 10)


func _misses() -> void:
	for far in [1.0, 1.5, 2.0, 2.2]:
		await stage(Vector2(0.2, far))
		tap()
		await step(1.0)
		check("a tap at one %.1f m away: cuts" % far, cuts.size(), 1, 1)
	await stage(Vector2(0, 3.6), Vector2(0, -1.4))
	tap()
	await step(1.0)
	check("out of reach, or behind him: cuts", cuts.size(), 0, 0)
	await stage(Vector2(0, 1.5), Vector2(0.75, 1.5))
	tap()
	await step(1.0)
	check("two side by side: neither is cut twice", maxf(cuts.filter(func(c): return c[0] == a).size(), cuts.filter(func(c): return c[0] == b).size()), 1, 1)


func _bodies() -> void:
	await stage(Vector2(0, 2.5))
	h.stick = Vector2(0, 1)
	h.sprint = true
	await step(2.0)
	check("sprinting straight at one: nearest", closest, 0.5, 0.8, "m")
	await stage(Vector2(0.1, 1.2))
	for i in 9:
		h.stick = Vector2(0, 1)
		tap()
		await step(0.4)
	check("swinging and pushing on: nearest", closest, 0.5, 1.5, "m")
	h.stick = Vector2.ZERO


func _sheathe() -> void:
	await stage(Vector2(0, -30))
	tap()
	await step(1.0)
	check("drawn after a swing", h.anim.sheath.mode, Sheath.HAND, Sheath.HAND)
	await step(3.0)
	check("  still in his hand at four seconds", h.anim.sheath.mode, Sheath.HAND, Sheath.HAND)
	jump = 0.0
	h.stick = Vector2(0, 1.0)
	await step(2.6)
	check("  away on his back by itself, while he runs", h.anim.sheath.mode, Sheath.BACK, Sheath.BACK)
	check("  the sword never jumped: most in a frame", jump, 0.0, 0.16 * dt * 60.0, "m")
	check("  his hand met the hilt within", reach_off, 0.0, 0.03, "m")
	await stage(Vector2(0, 3.0))
	h.anim.sheath.mode = Sheath.HAND
	await step(6.0)
	check("with a vampire close by he keeps it out", h.anim.sheath.mode, Sheath.HAND, Sheath.HAND)
	for wait in [0.3, 0.9, 1.35]:
		await stage(Vector2(0, 1.8))
		h.anim.sheath.mode = Sheath.HAND
		h.anim.sheath.stow()
		await step(wait)
		jump = 0.0
		clock = 0.0
		tap()
		await step(0.8)
		check("a tap %.1f s into putting it away still cuts, at" % wait, cuts[0][1] if cuts.size() == 1 else 9.0, 0.08, 0.36, "s")
		check("  hand on hilt within", reach_off, 0.0, 0.03, "m")
