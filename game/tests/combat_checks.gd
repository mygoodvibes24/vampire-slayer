extends SceneTree
## Fights without a screen and checks what happened, at 60 and at 30 frames a second.
##   godot --headless --fixed-fps 2000 --path game -s res://tests/combat_checks.gd
## Exits 1 if anything is off.

const Vampire = preload("res://scripts/vampire.gd")
const Hero = preload("res://scripts/hero.gd")
const Sheath = preload("res://scripts/sheath.gd")
const Pistol = preload("res://scripts/pistol.gd")
const Swings = preload("res://scripts/swings.gd")

var bad := 0
var m: Node
var h: Hero
var dt := 1.0 / 60.0
var a: Vampire # two fledglings and the Doorman
var b: Vampire
var d: Vampire
var more: Array = [] # the group on the road, out of the way unless a check wants them
var closest := 9.0 # hero to any living vampire, since the last stage()
var jump := 0.0 # the most the sword's guard moved in one frame, against his chest
var reach_off := 0.0 # the farthest his hand was from the hilt it should hold
var skate := 0.0 # metres slid with no boot standing firm
var _last := {}
var cuts: Array = [] # [who, time, damage]
var clock := 0.0
var shots: Array = [] # [who, zone, time, radians the barrel was off, the move]
var grip_off := 0.0 # the farthest his left hand was from the gun it should hold


func _initialize() -> void:
	_run()


func check(what: String, got: float, lo: float, hi: float, unit := "") -> void:
	var ok := got >= lo - 0.0005 and got <= hi + 0.0005
	if not ok:
		bad += 1
	print("%s  %-58s %8.3f %s   (wanted %.3f to %.3f)" % ["ok  " if ok else "FAIL", what, got, unit, lo, hi])


## Puts him at a spot facing up the street with vampires at places relative to him (x right, y ahead).
## Every kind of body, struck in every place by a blade across it and by a straight shot: the right zone answers.
func _zones() -> void:
	var seen := {}
	for v in m.vampires:
		if seen.has(v.who):
			continue
		seen[v.who] = true
		v.reset()
		v._pose(0.0)
		var x: Transform3D = v.model.global_transform
		var front: Vector3 = x.basis.z.normalized() * 1.2
		var side: Vector3 = x.basis.x.normalized() * 0.02
		var wrong := []
		for z in [["head", "Head", "Head", 0.4], ["body", "Spine01", "Spine01", 0.0], ["left leg", "LeftLeg", "LeftFoot", 0.4], ["right leg", "RightLeg", "RightFoot", 0.4]]:
			var at: Vector3 = x * (v.anim.bone_at(z[1]).origin as Vector3).lerp(v.anim.bone_at(z[2]).origin, z[3])
			var cut: Array = v.touched_by(at - side, at + side)
			var shot: Array = v.shot_by(at + front, at - front)
			if cut.is_empty() or cut[1] != z[0]:
				wrong.append("cut " + z[0])
			if shot.is_empty() or (shot[1] != z[0] and not (z[0] == "body" and String(shot[1]).ends_with("arm"))): # (an arm held before him takes it)
				wrong.append("shot " + z[0])
		if not wrong.is_empty():
			print("      ", v.who, ": ", wrong)
		check("%s: head, body and each leg answer to blade and shot, wrong ones" % v.who, wrong.size(), 0, 0)
		var over: Vector3 = v.global_position + Vector3.UP * (v.height + 0.25)
		check("  a shot over the head, hits", v.shot_by(over + front, over - front).size(), 0, 0)


func stage(at_a: Vector2, at_b := Vector2(0, -30), at_d := Vector2(0, -40)) -> void:
	h.place(Vector3(0, 0, 30), PI)
	h.stick = Vector2.ZERO
	h.sprint = false
	h.aim_at = null
	h.gun_up()
	h._lower()
	h._queue.clear()
	h.pistol.rounds = Pistol.ROUNDS
	h.cam_yaw = 0.0
	h._since = 9.0
	h._row = 0
	for p in [[a, at_a], [b, at_b], [d, at_d]]:
		p[0].home = Vector3(p[1].x, 0, 30 - p[1].y)
		p[0].home_yaw = 0.0
		p[0].reset()
	for i in 3:
		await physics_frame
	for i in 20: # (settled on his feet, whatever he was at before)
		h._process(dt)
	h._since = 9.0
	cuts.clear()
	shots.clear()
	grip_off = 0.0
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
		for v in m.vampires:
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
	if h.pistol.mode == Pistol.HAND:
		grip_off = maxf(grip_off, h.pistol.off)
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
	more = m.vampires.slice(3)
	for i in more.size():
		more[i].home = Vector3(3 * i, 0, -60)
		more[i].reset()
	h.struck.connect(func(who, _p, _al, sw): cuts.append([who, clock, sw.damage]))
	h.shot.connect(func(_f, _t, who, zone, _n): shots.append([who, zone, clock, h.pistol.strain, h.swing, a._t]))
	var len: AABB = h.anim.sheath.sword.mesh.get_aabb()
	check("the sword, pommel to tip", len.size.z * h.model.scale.x, 0.95, 1.05, "m")
	_zones()
	for rate in [60, 30]:
		dt = 1.0 / rate
		print("\n-- at %d frames a second" % rate)
		await _quick()
		await _heavy()
		await _misses()
		await _bodies()
		await _sheathe()
		await _kicks()
		await _behind()
		await _spin()
		await _flow()
		await _gun()
		await _aim()
		await _mixes()
		await _finishers()
		await _wounds()
		await _cover()
		await _mash()
		await _walls()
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
	check("  slid with no boot standing firm", skate, 0.0, 0.30, "m")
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
	await stage(Vector2(0, 1.5), Vector2(0, -1.55)) # (nearer than the front one, he would stab back at once)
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
	await stage(Vector2(0, 3.6), Vector2(0, -3.0))
	tap()
	await step(1.0)
	check("out of reach, ahead and behind: cuts", cuts.size(), 0, 0)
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


func _hits(v: Vampire) -> int:
	return cuts.filter(func(c): return c[0] == v).size()


func _kicks() -> void:
	for far in [0.8, 1.2, 1.8, 2.3]:
		await stage(Vector2(0.1, far))
		h.kick_down()
		await step(0.5)
		check("a kick at one %.1f m away: hits" % far, cuts.size(), 1, 1)
		check("  it lands this soon", cuts[0][1] if cuts.size() > 0 else 9.0, 0.1, 0.3, "s")
		check("  the fledgling is off his feet", a.state, Vampire.KNOCKED, Vampire.KNOCKED)
		check("  slid with no boot standing firm", skate, 0.0, 0.10, "m")
	await step(3.0)
	check("  thrown back", a.global_position.distance_to(a.home), 1.2, 4.5, "m")
	check("  and on his feet again", a.state, Vampire.STAND, Vampire.STAND)
	check("  the kick alone does not draw the sword", h.anim.sheath.mode, Sheath.BACK, Sheath.BACK)
	await stage(Vector2(0, 1.5), Vector2(-1.5, -0.3))
	h.kick_down()
	await step(0.25)
	h.kick_down()
	await step(0.6)
	check("a second kick goes to one beside him: hits there", _hits(b), 1, 1)
	check("  this long after the first", cuts[-1][1] - cuts[0][1], 0.2, 0.6, "s")
	await stage(Vector2(0, -30), Vector2(0, -40), Vector2(0, 1.6))
	h.kick_down()
	await step(0.35)
	check("the Doorman, kicked, rocks back", maxf(d._lean.length(), d._lean_v.length()), 0.02, 9.0)
	await step(1.2)
	check("  but stays where he stands", d.global_position.distance_to(d.home) + (0.0 if d.state == Vampire.STAND else 9.0), 0.0, 0.05, "m")
	await stage(Vector2(0, 6.2))
	h.stick = Vector2(0, 1)
	h.sprint = true
	await step(0.75)
	h.kick_down()
	await step(0.1)
	check("sprinting, a kick leaves the ground", 1.0 if h.swing == "ref_kick_fly" else 0.0, 1, 1)
	h.stick = Vector2.ZERO
	h.sprint = false
	await step(0.7)
	check("  and lands on one some way off: hits", _hits(a), 1, 1)
	check("  nearest the two came", closest, 0.5, 1.6, "m")
	await stage(Vector2(0, -30))
	h.kick_down()
	await step(1.4)
	check("a kick at nobody ends, standing", h.state + cuts.size(), Hero.MOVE, Hero.MOVE)


func _behind() -> void:
	for at_b in [Vector2(0, -1.0), Vector2(0.4, -1.4), Vector2(-0.4, -1.9)]:
		await stage(Vector2(0, -30), at_b)
		tap()
		await step(0.35)
		var off := absf(wrapf(h.model.rotation.y - PI, -PI, PI))
		await step(0.7)
		check("one %.1f m behind him, a tap: cuts" % at_b.length(), _hits(b), 1, 1)
		check("  and he does not turn round", rad_to_deg(off), 0.0, 50.0, "deg")


func _spin() -> void:
	await stage(Vector2(0, 1.4), Vector2(-1.4, -0.2))
	more[0].home = Vector3(1.35, 0, 30.4)
	more[1].home = Vector3(0.1, 0, 31.4)
	more[0].reset()
	more[1].reset()
	for i in 2:
		await physics_frame
	h.attack_down()
	await step(1.6)
	h.attack_up()
	for v in [a, b, more[0], more[1]]:
		check("ringed by four, a heavy swing: cuts each", _hits(v), 1, 1)
	check("  slid with no boot standing firm", skate, 0.0, 0.20, "m")
	for i in 2:
		more[i].home = Vector3(3 * i, 0, -60)
		more[i].reset()


## Cut and kick in any order, pressed early: each comes out, and he never drops back to standing between.
func _flow() -> void:
	for row in ["ak", "ka", "aka", "kak", "aakk", "hk", "kka"]:
		await stage(Vector2(0, -30), Vector2(0, -40), Vector2(0, 1.5))
		d.health = 900.0
		var idle := [0.0]
		var seen := []
		for c in row:
			match c:
				"a": tap()
				"k": h.kick_down()
				"h": h._ask("heavy")
			var left := 0.42 if c != "h" else 0.6
			while left > 0.0:
				await step(dt)
				left -= dt
				if not seen.is_empty() and h.state == Hero.MOVE:
					idle[0] += dt
				if h.state == Hero.SWING and (seen.is_empty() or seen[-1] != h.swing + str(h._row) + str(h._kicks)):
					seen.append(h.swing + str(h._row) + str(h._kicks))
		await step(0.4)
		check("%s: hits on the Doorman" % row, _hits(d), row.length(), row.length())
		check("  standing idle in between", idle[0], 0, 0, "s")
		check("  hand on hilt within", reach_off, 0.0, 0.03, "m")
	d.health = d.health_max


func press() -> void:
	h.gun_down()
	h.gun_up()


func _worst_aim() -> float:
	var w := 0.0
	for s in shots:
		w = maxf(w, s[3])
	return w


## Quick shots: how soon, ten of them, the click, the reload, and the gun back in its holster.
func _gun() -> void:
	for far in [1.5, 5.0, 12.0]:
		await stage(Vector2(0.4, far))
		press()
		await step(0.6)
		check("GUN tapped, one at %.1f m: hits him" % far, 1.0 if shots.size() == 1 and shots[0][0] == a else 0.0, 1, 1)
		check("  this soon out of the holster", shots[0][2] if shots.size() > 0 else 9.0, 0.1, 0.42, "s")
		check("  the barrel off the line", _worst_aim(), 0.0, 0.12, "rad")
		check("  rounds left", h.pistol.rounds, 9, 9)
		check("  he staggers", a.state, Vampire.STAGGER, Vampire.STAGGER)
	await stage(Vector2(0, 5))
	a.health = 900.0
	var t := 0.0
	while t < 5.0 and shots.size() < 10:
		if fmod(t, 0.2) < dt:
			press()
		await step(dt)
		t += dt
	check("tapped five times a second: ten shots take", t, 1.8, 3.6, "s")
	check("  all hit", shots.filter(func(s): return s[0] == a).size(), 10, 10)
	press()
	await step(0.3)
	check("  then none", shots.size(), 10, 10)
	await step(2.0)
	check("  and it has loaded itself", h.pistol.rounds, 10, 10)
	check("  his hand stayed on it within", grip_off, 0.0, 0.03, "m")
	await stage(Vector2(0, 9))
	press()
	await step(0.5)
	h.stick = Vector2(0, -1)
	h.reload_down()
	var from := h.global_position
	await step(1.3)
	check("R while walking: loaded", h.pistol.rounds, 10, 10)
	check("  and he walked on", h.global_position.distance_to(from), 1.2, 6.0, "m")
	h.stick = Vector2.ZERO
	a.home = Vector3(0, 0, -30)
	a.reset()
	await step(7.0)
	check("nobody near: the gun goes home", h.pistol.mode, Pistol.HOLSTER, Pistol.HOLSTER)
	# on the run, straight past one
	await stage(Vector2(2.5, 9))
	h.stick = Vector2(0, 1)
	h.sprint = true
	await step(0.7)
	press()
	await step(0.4)
	check("a shot on the run hits", shots.filter(func(s): return s[0] == a).size(), 1, 1)
	check("  and does not slow him", h.ground_speed, 3.6, 6.0, "m/s")


## Held: over the shoulder, sideways and back with his eyes on them, let go or pull the trigger to fire.
func _aim() -> void:
	await stage(Vector2(0, 7))
	h.gun_down()
	await step(0.6)
	check("GUN held: he aims", 1.0 if h.aiming else 0.0, 1, 1)
	h.aim_at = a.chest_at()
	await step(0.3)
	check("  the barrel is on the spot", h.pistol.strain, 0.0, 0.02, "rad")
	for way in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(-0.7, -0.7)]:
		h.stick = way
		skate = 0.0
		var from := h.global_position
		var worst := 0.0
		var turning := 0.0
		for i in int(0.9 / dt):
			h.aim_at = a.chest_at()
			await step(dt)
			if i == int(0.4 / dt):
				turning = skate
				skate = 0.0
			if i > int(0.45 / dt):
				worst = maxf(worst, h.pistol.strain)
		var went := h.global_position - from
		check("  walks %s with it: metres" % way, went.dot(Vector3(way.x, 0, -way.y).normalized()), 0.6, 1.9, "m")
		check("    still on the spot", worst, 0.0, 0.05, "rad")
		check("    slid while his feet came round", turning, 0.0, 0.40, "m")
		check("    and in the half second after", skate, 0.0, 0.15, "m")
	h.stick = Vector2.ZERO
	h.gun_up()
	await step(0.3)
	check("  let go: one shot, and it hits", shots.filter(func(s): return s[0] == a).size(), 1, 1)
	await step(1.2)
	check("  then he lowers it", 1.0 if h.aiming else 0.0, 0, 0)
	await stage(Vector2(0, 7))
	h.gun_down()
	await step(0.6)
	h.aim_at = a.model.global_transform * a.anim.bone_at("Head").origin + Vector3.UP * 0.09
	await step(0.3)
	h.attack_down()
	h.attack_up()
	await step(0.45)
	check("  ATTACK while aiming fires, no swing", shots.size() + cuts.size() * 10, 1, 1)
	check("    a shot in the head brings him to his knees", a.state, Vampire.KNEEL, Vampire.KNEEL)
	h.gun_up()
	await step(0.3)
	check("    letting go after it does not fire again", shots.size(), 1, 1)


func _row_of(row: String) -> Array:
	var seen := []
	for c in row:
		match c:
			"a": tap()
			"k": h.kick_down()
			"g": press()
			"h": h._ask("heavy")
		var left := {"a": 0.40, "k": 0.36, "g": 0.32, "h": 0.6}[c] as float
		while left > 0.0:
			await step(dt)
			left -= dt
			if h.state == Hero.SWING and (seen.is_empty() or seen[-1] != h.swing):
				seen.append(h.swing)
	await step(0.5)
	return seen


## Sword, boot and gun in one breath, in any order.
func _mixes() -> void:
	for row in ["aag", "gaa", "aaga", "kg", "kga", "gkg", "agkg", "hg", "gg", "gak", "aakkgg"]:
		await stage(Vector2(0, -30), Vector2(0, -40), Vector2(0, 1.5))
		d.health = 900.0
		var seen: Array = await _row_of(row)
		check("%s on the Doorman: %s: hits" % [row, " ".join(seen)], _hits(d) + shots.filter(func(s): return s[0] == d).size(), row.length(), row.length())
		check("  the barrel off the line", _worst_aim(), 0.0, 0.14, "rad")
		check("  hands on hilt and grip within", maxf(reach_off, grip_off), 0.0, 0.03, "m")
	d.health = d.health_max
	await stage(Vector2(0, 1.4))
	a.health = 60.0
	h.kick_down()
	await step(0.2)
	press()
	await step(0.45)
	check("kicked, then shot before he lands: he has flown for", shots[0][5] if shots.size() > 0 and shots[0][0] == a else 9.0, 0.0, Vampire.DOWN_AT, "s")
	await stage(Vector2(0, 2.0))
	a._act("ref_kneel", Vampire.KNEEL, 0.0, 1.0)
	await step(0.45)
	tap()
	await step(0.55)
	check("on his knees, ATTACK: his head", 1.0 if a._clip == "ref_die_headless" and not a.alive() else 0.0, 1, 1)
	for what in ["a", "g"]:
		await stage(Vector2(0, 1.5))
		a._knock(Vector3(0, 0, -1), 1.2)
		await step(0.62)
		if what == "a":
			tap()
		else:
			press()
		await step(0.62)
		check("on the ground, %s: finished there" % ("ATTACK" if what == "a" else "GUN"), 0.0 if a.alive() else 1.0, 1, 1)
	await stage(Vector2(0, 1.2))
	a.health = 40.0
	h.kick_down()
	await step(0.75)
	tap()
	await step(1.6)
	check("kicked away, then ATTACK: he runs up and finishes him", 0.0 if a.alive() else 1.0, 1, 1)
	await stage(Vector2(0, 1.4), Vector2(1.6, -0.1))
	tap()
	await step(0.3)
	press()
	await step(0.4)
	check("cuts one, shoots the other beside him", 1.0 if _hits(a) == 1 and shots.size() == 1 and shots[0][0] == b else 0.0, 1, 1)
	check("  the barrel off the line", _worst_aim(), 0.0, 0.14, "rad")


## By the throat: held attack on one who kneels, any attack on one who reels against a wall; and after the last of
## them he stands dead still before he puts anything away.
func _finishers() -> void:
	for with_gun in [false, true]:
		await stage(Vector2(0.1, 1.8))
		if with_gun:
			press()
			await step(0.7)
			a.reset()
		a._act("ref_kneel", Vampire.KNEEL, 0.0, 1.0)
		await step(0.4)
		h._ask("heavy")
		await step(1.1 if with_gun else 0.75)
		check("on his knees, ATTACK held%s: down by the throat" % (", gun in hand" if with_gun else ""), 1.0 if h.swing == "ref_grab_road" and not a.alive() and a._clip == "ref_grab_down" else 0.0, 1, 1)
		var hand: Vector3 = h.model.global_transform * h.anim.bone_at("LeftHand").origin
		check("  his hand is this far from the throat", hand.distance_to(a.throat()) if a.in_grip() else 9.0, 0.0, 0.16, "m")
		var blade: Array = h.blade_now()
		var chest: Vector3 = a.chest_at()
		check("  the sword from the middle of its chest", chest.distance_to(Geometry3D.get_closest_point_to_segment(chest, blade[0], blade[1])), 0.0, 0.17, "m")
	await stage(Vector2(0, -30))
	h.place(Vector3(9.6, 0, 24), PI * 0.5)
	h.cam_yaw = -PI * 0.5
	a.home = Vector3(11.0, m.street.ground_y(11.0, 24.0), 24.0)
	a.home_yaw = -PI * 0.5
	a.reset()
	await step(0.1)
	a.hurt(1.0, true, a.chest_at(), Vector3.RIGHT, h.global_position)
	await step(0.2)
	tap()
	await step(0.75)
	check("reeling before a wall, ATTACK: up against it", 1.0 if h.swing == "ref_grab_wall" and not a.alive() else 0.0, 1, 1)
	check("  his back from the wall", 13.0 - a.global_position.x, 0.12, 0.40, "m")
	var hand: Vector3 = h.model.global_transform * h.anim.bone_at("LeftHand").origin
	check("  the hand from the throat", hand.distance_to(a.throat()) if a.in_grip() else 9.0, 0.0, 0.16, "m")
	await step(1.9) # (up from it, and settled)
	var spot: Vector3 = h.global_position
	var tip: Vector3 = h.blade_now()[1]
	var most := 0.0
	for i in int(1.8 / dt):
		await step(dt)
		most = maxf(most, h.blade_now()[1].distance_to(tip))
	check("the last one gone: he stands still, the sword's tip moved", most, 0.0, 0.06, "m")
	check("  and he himself", h.global_position.distance_to(spot), 0.0, 0.01, "m")
	await step(4.0)
	check("  then it goes home", h.anim.sheath.mode, Sheath.BACK, Sheath.BACK)


## What each kind of body does when it is struck in each place.
func _wounds() -> void:
	for v in m.vampires:
		if v.who == "doorman" and v != d or v.who != "doorman" and v != a and v.who == a.who:
			continue
		for z in ["head", "body", "left arm", "right arm", "left leg", "right leg"]:
			await stage(Vector2(0, -30))
			v.home = Vector3(0, 0, 26)
			v.home_yaw = 0.0
			v.reset()
			v.hurt(1.0, false, v.global_position + Vector3.UP, Vector3(0, 0, -1), Vector3(0, 0, 30), 0.0, z, "shot")
			await step(0.4)
			var want: int = Vampire.STAND if v.tough else (Vampire.KNEEL if z == "head" else Vampire.STAGGER)
			if v.state != want:
				print("      ", v.who, " ", z, " ", v.state)
			check("%s shot in the %s: does what he should" % [v.who, z], 1.0 if v.state == want else 0.0, 1, 1)
		v.home = Vector3(0, 0, -50)
		v.reset()


## Walls and cars stop a round.
func _cover() -> void:
	var tried := 0
	var through := 0
	for c in m.street.cars:
		var at: Vector3 = c[1]
		if at.z < -60 or at.z > 60 or tried >= 6:
			continue
		var side := -signf(at.x) if absf(at.x) > 0.5 else 1.0
		await stage(Vector2(0, -30))
		h.place(Vector3(at.x + side * 2.2, 0, at.z), PI * 0.5 * -side)
		a.home = Vector3(at.x - side * 1.9, m.street.ground_y(at.x - side * 1.9, at.z), at.z)
		a.reset()
		await step(0.1)
		h.gun_down()
		await step(0.6)
		h.aim_at = a.global_position + Vector3.UP * 0.35 # his shins, behind it
		await step(0.3)
		h.attack_down()
		await step(0.3)
		tried += 1
		through += shots.filter(func(s): return s[0] != null).size()
		h.gun_up()
	check("shots at one behind a car, tried", tried, 3, 6)
	check("  went through", through, 0, 0)
	await stage(Vector2(0, -30))
	a.home = Vector3(19.0, 0, 30)
	a.reset()
	h.place(Vector3(8, 0, 30), PI * 0.5)
	press()
	await step(0.6)
	check("one inside a house: hits through the wall", shots.filter(func(s): return s[0] != null).size(), 0, 0)


## Every button at random, sixty times, with everybody round him: he is never stuck and never holds nothing.
func _mash() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	await stage(Vector2(0, 1.5), Vector2(1.4, 0.4), Vector2(-1.8, 0.8))
	var longest := 0.0
	for i in 60:
		match rng.randi() % 9:
			0, 1: tap()
			2: h.kick_down()
			3, 4: press()
			5:
				h.gun_down()
			6:
				h.gun_up()
			7: h._ask("heavy")
			8: h.reload_down()
		h.stick = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) if rng.randf() < 0.4 else Vector2.ZERO
		var left := rng.randf_range(0.03, 0.4)
		while left > 0.0:
			await step(dt)
			left -= dt
			longest = maxf(longest, h.swing_t)
	h.stick = Vector2.ZERO
	h.gun_up()
	await step(3.0)
	check("60 random presses: the longest any move took", longest, 0.0, 1.4, "s")
	check("  after it he stands ready", 1.0 if h.state == Hero.MOVE and not h.aiming and h._hip.is_empty() and h._queue.is_empty() else 0.0, 1, 1)
	check("  hands on hilt and grip within", maxf(reach_off, grip_off), 0.0, 0.03, "m")
	press()
	await step(1.6)
	press()
	await step(0.6)
	check("  and GUN still answers", shots.size() - 0, 1, 99)
	h.sprint = false


## Kicked at walls, cars and corners from all sides he stays in the street, clear of anything solid.
func _walls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var worst := 0
	var fell := 0
	var hit := 0
	var out := 0.0
	var tried := 0
	var space: PhysicsDirectSpaceState3D = h.get_world_3d().direct_space_state
	var body := SphereShape3D.new()
	body.radius = 0.12
	while tried < 60:
		var at := Vector3(rng.randf_range(-9.5, 9.5), 0, rng.randf_range(-70, 60))
		var q := PhysicsShapeQueryParameters3D.new()
		var room := SphereShape3D.new()
		room.radius = 0.5
		q.shape = room
		q.collision_mask = 3
		var ok := true
		for y in [0.8, 1.4]:
			q.transform = Transform3D(Basis(), at + Vector3.UP * y)
			ok = ok and space.intersect_shape(q, 1).is_empty()
		if not ok:
			continue
		tried += 1
		await stage(Vector2(0, -30))
		at.y = m.street.ground_y(at.x, at.z)
		a.home = at
		a.reset()
		await physics_frame
		var way := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		a.hurt(6.0, false, at + Vector3.UP, way, at - way, 7.4 if tried % 2 == 0 else 5.4)
		var was_down := false
		for i in int(2.6 / dt):
			await step(dt)
			if a.state == Vampire.KNOCKED:
				was_down = true
				q.shape = body
				for b2 in ["Head", "Hips", "Spine"]: # nothing solid where he is
					q.transform = Transform3D(Basis(), a.model.global_transform * a.anim.bone_at(b2).origin + Vector3.UP * 0.1)
					if not space.intersect_shape(q, 1).is_empty():
						worst += 1
						break
		hit += 1
		fell += 1 if was_down else 0
		out = maxf(out, absf(a.global_position.x))
	check("kicked back all over the street: went down", fell, 25, 60)
	check("  frames with him inside something solid", worst, 0, 0)
	check("  farthest from the middle of the road", out, 0.0, 12.6, "m")
