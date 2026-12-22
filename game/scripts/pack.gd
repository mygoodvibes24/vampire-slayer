extends Node
## The vampires that hunt, together: who may strike now and who circles meanwhile, what they hear, and the way round
## the cars. Each one's own mind is hunter.gd. Off (`on` false) they only stand and watch, as in peaceful practice.

signal warned(who: Node) # one out of his sight is about to strike
signal woke(who: Node)

const Way = preload("res://scripts/way.gd")

const SHOT_HEARD := 20.0 # metres
const FIGHT_HEARD := 8.0
const TELLS := 7.0 # one who wakes wakes those this near
const APART := 0.95 # radians between two who circle

var hero: Node3D
var cam: Camera3D
var folk: Array = []
var way := Way.new()
var street: Node3D
var on := false
var most := 1 # how many strike at the same time
var gap := 1.0 # seconds from one blow to the next one's turn
var quick := 1.0 # how fast their blows come (the later groups)
var bites := true
var crowd := 0 # how many there are at all
var turns: Array = [] # those whose turn it is
var since := 9.0 # seconds since the last of them struck out
var _wait := 0.0
var _bite_wait := 0.0


func _init() -> void:
	name = "Pack"


func setup(s: Node3D, h: Node3D, f: Array) -> void:
	street = s
	hero = h
	folk = f
	way.build(s)


func reset() -> void:
	turns.clear()
	_wait = 0.6
	_bite_wait = 2.0


func hunting() -> Array:
	return folk.filter(func(v): return v.alive() and v.mind.awake)


func tick(delta: float) -> void:
	if not on:
		return
	_wait -= delta
	since += delta
	_bite_wait -= delta
	turns = turns.filter(func(v): return v.alive() and v.mind.turn > 0.0)
	crowd = folk.reduce(func(n, v): return n + (1 if v.model.visible else 0), 0)
	var all := hunting()
	_ring(all, delta)
	if hero.dead() or hero.held_by != null or hero.reeling():
		_wait = maxf(_wait, 0.45)
		return
	if _wait > 0.0 or turns.size() >= most:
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
