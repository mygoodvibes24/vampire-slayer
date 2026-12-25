extends Node
## The vampires that hunt, together: who may strike now and who circles meanwhile, what they hear, and the way round
## the cars. Each one's own mind is hunter.gd. Off (`on` false) they only stand and watch, as in peaceful practice.

signal warned(who: Node) # one out of his sight is about to strike
signal woke(who: Node)
signal learnt(what: String) # they have seen through him: "cut", "heavy", "kick" or "gun" once too often

const Place = preload("res://scripts/place.gd")

const SHOT_HEARD := 20.0 # metres
const FIGHT_HEARD := 8.0
const TELLS := 7.0 # one who wakes wakes those this near
const APART := 0.95 # radians between two who circle
const LENS := 0.75 # radians to either side of the camera that they keep clear while they wait
const THUMBS := [-0.60, -2.45] # and, on a phone, this sector of the picture, right of ahead: the buttons are there
const ROOM := 3.2 # seconds from RAGE on in which that sector is kept clear in earnest, and
const WIDER := [-0.28, -2.6] # so wide: he is to be seen flaring up, and whom he goes for
const NARROW := 1.5 # and so much nearer the middle than otherwise the camera brings the nearest one then
const SLIP := 0.30 # how often the one a blow is meant for dodges it
const SLIP_EVERY := [5.0, 2.6] # seconds, the same one and any of them

## The later fights (`wise`): whoever does only one thing is seen through. After SAME of them on end the one it is meant
## for slips out from under it and strikes back, and that blow a quick cut no longer stops; a man who only shoots they
## come at faster, one more at a time, and step out of the shot as he pulls the trigger. Anything else he does in
## between, and it is forgotten.
const SAME := 3
const WILD := 3 # as many while he rages, and only those count then that are meant for somebody: he may hew about him
const FORGET := 6.0 # seconds
const SEEN := {"cut": 0.85, "kick": 0.85, "heavy": 1.0, "gun": 1.0} # how often they then slip it
const SEEN_EVERY := 1.0 # seconds, the same one
const CAUGHT := {"cut": 0.28, "kick": 0.4, "heavy": 0.15, "gun": 0.2} # what is left of a blow or a shot that finds him all the same
const BLIND := 0.4 # and of a blade in his rage, which is faster and harder, still less
const ANSWER := [1.75, 2.6] # and how much harder he strikes back; and at one who rages and has nothing else

var wise := 0.0 # 0..1
var mild := 1.0 # how hard they strike, a share of it
var habit := "" # what he did last
var habits := 0 # and how often on end
var _habit_t := 0.0
var hero: Node3D
var cam: Camera3D
var folk: Array = []
var place: Place # where they hunt, and the ways in it
var way: Place.Way
var on := false
var most := 1 # how many strike at the same time
var gap := 1.0 # seconds from one blow to the next one's turn
var quick := 1.0 # how fast their blows come (the later groups)
var bites := true
var queue := false # those whose turn it is strike one after the other, never together
var firm := 1.0 # how early in a blow a quick cut no longer stops it, times their own (vampire.gd COMMITTED)
var close := 1.0 # how near they wait, a share of their own way (hunter.gd WAYS "ring")
var crowd := 0 # how many there are at all
var turns: Array = [] # those whose turn it is
var since := 9.0 # seconds since the last of them struck out
var room := 0.0 # seconds left of ROOM
var in_dark := false # the lamps are out (cold_fight.gd): whoever is not in the picture is heard before every blow, and nobody strikes out of his turn
var stares := false # they stop and look at him: the lamps are about to go
var still := 0.0 # seconds in which nobody strikes at all
var _wait := 0.0
var _bite_wait := 0.0
var _slip_wait := 0.0


func _init() -> void:
	name = "Pack"


func setup(p: Place, h: Node3D, f: Array) -> void:
	go(p)
	hero = h
	folk = f
	hero.began.connect(_blow)
	hero.steps_out = sees_shot
	hero.rage.broke.connect(_flares)
	hero.shot.connect(func(_a, _b, _c, _d, _e): _did("gun"))


func go(p: Place) -> void:
	place = p
	way = p.ways()


## RAGE: what they had learnt of him is worth nothing now.
func _flares() -> void:
	habits = 0
	hero.read = false
	room = ROOM


func reset() -> void:
	room = 0.0
	turns.clear()
	hero.read = false
	habits = 0
	habit = ""
	_wait = 0.6
	_bite_wait = 2.0


func hunting() -> Array:
	return folk.filter(func(v): return v.alive() and v.mind.awake)


func tick(delta: float) -> void:
	if not on:
		return
	_wait -= delta
	room -= delta
	since += delta
	_bite_wait -= delta
	_slip_wait -= delta
	_habit_t += delta
	if _habit_t > FORGET:
		habits = 0
		hero.read = false
	turns = turns.filter(func(v): return v.alive() and v.mind.turn > 0.0)
	crowd = folk.reduce(func(n, v): return n + (1 if v.model.visible else 0), 0)
	var all := hunting()
	_ring(all, delta)
	if hero.dead() or hero.held_by != null or hero.reeling():
		_wait = maxf(_wait, 0.45)
		return
	if still > 0.0 or _wait > 0.0 or turns.size() >= most + (1 if (rushing() or _beaten()) and crowd > most else 0):
		return
	var best: Node3D = null
	var least := 99.0
	for v in all:
		if v in turns or not v.mind.ready():
			continue
		var d: float = v.mind.away()
		if d > 6.5:
			continue
		var score: float = d + (0.0 if seen(v) else 2.0) - v.mind.waited * 0.6
		if Settings.phone_mode and under_thumb(v): # (one of the others, rather)
			score += 1.5 if room <= 0.0 else 3.0
		if v == hero.target and hero.attacking() and all.size() > 1: # (not the one who is just being cut down: his friends)
			score += 2.5
		if score < least:
			least = score
			best = v
	if best != null:
		best.mind.turn = 3.2
		turns.append(best)
		if turns.size() < most:
			_wait = 0.55 # (never two at the same instant)


## His blow is over, or was `stopped`: then the next one is there the sooner.
func done(v: Node3D, stopped := false) -> void:
	v.mind.turn = 0.0
	turns.erase(v)
	_wait = maxf(_wait, gap * (0.35 if stopped else 1.0))


func _did(what: String) -> void:
	habits = habits + 1 if what == habit else 1
	habit = what
	_habit_t = 0.0
	hero.read = seen_through()


## He has done it so often on end that they know what comes.
func seen_through() -> bool:
	return wise > 0.0 and habits > (WILD if hero.rage.on() else SAME)


## Does he take the worst out of this one? Never once he reels, lies or kneels; and never a shot in the head.
func caught(v: Node3D, how: String, heavy: bool) -> bool:
	if not seen_through() or v.tough or not v.state in [v.STAND, v.ATTACK, v.DODGE] or not how in ["blade", "kick", "shot"]:
		return false
	return habit == {"blade": "heavy" if heavy and not _wild() else "cut", "kick": "kick", "shot": "gun"}[how]


## A cut that comes of tapping ATTACK, however hard it falls: a row of his rage has a heavy one in it, and a long lunge
## where nobody is near. Neither is a change.
func _wild() -> bool:
	return hero.swing in hero.Swings.FURY or (hero.rage.on() and hero.swing == "ref_lunge")


## He only shoots: no use in keeping away from him.
func rushing() -> bool:
	return wise > 0.0 and habit == "gun" and habits >= SAME


## He rages, and still they know what comes: then they are not afraid of him, and come one more at a time.
func _beaten() -> bool:
	return hero.rage.on() and seen_through()


func answers() -> float:
	return ANSWER[1 if hero.rage.on() else 0]


## The one it is meant for knows it, and is out from under it.
func _slips_it(v: Node3D) -> bool:
	if v == null or not v in folk or v.tough or v.up or not v.mind.awake or v.mind.slips > SLIP_EVERY[0] - SEEN_EVERY or not (v.state in [v.STAND, v.STAGGER] or v.breaks_off()) or randf() > SEEN[habit] * wise:
		return false
	if not _step_out(v):
		return false
	v.mind.answer()
	learnt.emit(habit)
	return true


func _step_out(v: Node3D) -> bool:
	var left := randf() < 0.5
	for side in [left, not left]:
		var to: Vector3 = v.global_position + Vector3(0.86 if side else -0.86, 0, -1.22).rotated(Vector3.UP, v.model.rotation.y)
		if way.clear(v.global_position, to) and not folk.any(func(o): return o != v and o.alive() and o.global_position.distance_to(to) < 0.8):
			_slip_wait = SLIP_EVERY[1]
			v.mind.slips = SLIP_EVERY[0]
			v.slip(side)
			return true
	return false


## GUN is pressed at `v`: does he step out of the shot?
func sees_shot(v: Node3D) -> bool:
	if v == null:
		return false
	if on and v.wary > 0.0 and v.state == v.STAND and v.mind.awake and v.mind.slips <= 0.0 and randf() < v.wary and _step_out(v):
		v.mind.slips = 1.4
		v.mind.sly = true
		return true
	return on and habit == "gun" and seen_through() and _slips_it(v)


## The hero strikes with blade or boot. The one it is meant for may slip out from under it, if his hands are free: never
## out of a row of blows that has him already, never twice running.
func _blow(move: Dictionary) -> void:
	var v: Node3D = hero.target
	if on and hero.rage.on() and v == null: # (he hews at the air: that tells them nothing)
		return
	if on and not (move.has("dash") or move.has("grab") or move.has("down") or move.has("fire") or hero.swing == "ref_behead"):
		_did("kick" if move.has("limb") else "heavy" if move.heavy and not _wild() else "cut") # (in his rage ATTACK has a heavy cut in its row)
		if seen_through() and _slips_it(v):
			return
	if on and move.has("fire") and sees_shot(v):
		return
	if not on or _slip_wait > 0.0 or move.has("fire") or move.has("dash") or move.has("grab") or move.has("down") or hero.rage.on() or v == null or not v in folk:
		return
	if v.state != v.STAND or v.tough or v.up or (v.since_hit < 0.9 and v.wary <= 0.0) or not v.mind.awake or v.mind.slips > 0.0 or v.mind.stun > 0.0 or randf() > SLIP + v.wary:
		return
	if _step_out(v) and v.wary > 0.0:
		_slip_wait = 1.4
		v.mind.slips = 1.4


## Another one's blow is on its way, and `v` must let him finish.
func busy(v: Node3D) -> bool:
	return queue and folk.any(func(o): return o != v and o.alive() and o.state in [o.ATTACK, o.BITE])


func may_bite() -> bool:
	return bites and _bite_wait <= 0.0


func bitten() -> void:
	_bite_wait = 7.0


## Those who wait stand round him, each on his own side, and drift.
func _ring(all: Array, delta: float) -> void:
	for v in all:
		var to: Vector3 = v.global_position - hero.global_position
		if v.mind.side == INF or absf(wrapf(atan2(to.x, to.z) - v.mind.side, -PI, PI)) > 1.4:
			v.mind.side = atan2(to.x, to.z)
		v.mind.side = wrapf(v.mind.side + v.mind.drift * delta, -PI, PI)
	for i in all.size():
		for j in range(i + 1, all.size()):
			var off := wrapf(all[j].mind.side - all[i].mind.side, -PI, PI)
			if absf(off) < APART:
				var push := (APART - absf(off)) * (1.0 if off >= 0.0 else -1.0) * minf(delta * 3.0, 0.5)
				all[i].mind.side -= push
				all[j].mind.side += push
	if cam == null or not cam.is_inside_tree():
		return
	if "narrow" in cam:
		cam.narrow = 1.0
	if room > 0.0 and Settings.phone_mode:
		_make_room(all)
	var back := cam.global_position - hero.global_position # (and nobody waits where the camera stands)
	for v in all:
		var off := wrapf(v.mind.side - atan2(back.x, back.z), -PI, PI)
		if absf(off) < LENS:
			var way := 1.0 if off >= 0.0 else -1.0
			v.mind.side += way * (LENS - absf(off)) * minf(delta * 5.0, 0.6)
			v.mind.drift = absf(v.mind.drift) * way
		elif Settings.phone_mode:
			off = wrapf(off - PI, -PI, PI) # (from straight ahead, to the left)
			var of := _thumbs()
			if off < of[0] and off > of[1]:
				v.mind.side += minf(of[0] - off, 0.8) * minf(delta * (6.0 if room <= 0.0 else 14.0), 0.6)
				v.mind.drift = absf(v.mind.drift)


## He flares up: the nearest one is to be seen then. Where he is under the buttons the camera comes round to him, unless
## the thumb is at it.
func _make_room(all: Array) -> void:
	var best: Node3D = null
	var least := 6.0
	for v in all:
		if v.mind.away() < least:
			least = v.mind.away()
			best = v
	if best != null and "narrow" in cam:
		cam.narrow = NARROW
		cam.heed(best, ROOM - room < 0.9)


func _thumbs() -> Array:
	return THUMBS if room <= 0.0 else WIDER


## Which way he reels from the roar at `from`: on a phone not in under the buttons.
func reels(v: Node3D, away: Vector3) -> Vector3:
	if not Settings.phone_mode or not under_thumb(v):
		return away
	return (away + away.rotated(Vector3.UP, PI * 0.5) * 1.3).normalized()


## On a phone: is he where the buttons are?
func under_thumb(v: Node3D) -> bool:
	if cam == null or not cam.is_inside_tree():
		return false
	var a := cam.global_position - hero.global_position
	var b := v.global_position - hero.global_position
	var off := wrapf(atan2(b.x, b.z) - atan2(a.x, a.z) - PI, -PI, PI)
	var of := _thumbs()
	return off < of[0] and off > of[1]


## In his picture now: he can see it coming.
func seen(v: Node3D) -> bool:
	if cam == null or not cam.is_inside_tree():
		return true
	var p: Vector3 = v.chest_at()
	if cam.is_position_behind(p):
		return false
	var size := cam.get_viewport().get_visible_rect().size
	var at := cam.unproject_position(p)
	return at.x > size.x * -0.01 and at.x < size.x * 1.01


## Something loud at `at`.
func noise(at: Vector3, far: float) -> void:
	if not on:
		return
	for v in folk:
		if v.alive() and not v.mind.awake and v.global_position.distance_to(at) < far:
			v.mind.rouse(0.15 + v.global_position.distance_to(at) * 0.03)


func told(v: Node3D) -> void:
	woke.emit(v)
	for o in folk:
		if o != v and o.alive() and not o.mind.awake and o.global_position.distance_to(v.global_position) < TELLS:
			o.mind.rouse(randf_range(0.2, 0.7))
