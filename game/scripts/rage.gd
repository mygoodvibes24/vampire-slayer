extends RefCounted
## His temper. Vampire blood shed near him fills it (`spill()`, from vampire.gd hurt()): the bigger the wound the more,
## and it ebbs when nothing happens. When it is full and there is still somebody worth it, it breaks out by itself: a
## warning (heartbeat, breath), one short slow moment in which he roars and the nearest reel a step back, then some nine
## seconds in which he is faster, hits harder, reaches farther, does not stop for a scratch and gets a little health
## back with every cut; then it drops off him and has to build up again.
##
## Nothing here knows of the picture: hero.gd asks how fast and how hard, main.gd shows `look`, `pulse()` and `eyes()`,
## and slows the world by `slow()`. In the story he is `human`: the same fury, a little weaker, and nothing burns.

signal coming # it is about to break out
signal broke
signal over

enum { CALM, COMING, BREAK, RAGE, AFTER }

const PER_DAMAGE := 0.0095
const PER_KILL := 0.20
const PER_HEAD := 0.12 # more, for a head
const OWN_BLOOD := 0.004 # and for his own, for each point of health
const NEAR := 4.0 # metres: blood this near counts in full
const FAR := 13.0 # and beyond this not at all
const EBB := 0.018 # a second, once nothing has bled for EBB_AFTER
const EBB_AFTER := 5.0
const TIRED := 26.0 # seconds after a rage in which blood does only half as much
const WARN := 1.25 # seconds of warning
const CLIP := 1.15 # ref_rage: how long the outbreak is
const FREE := 0.86 # and when he may move again
const ROAR := 0.42 # seconds into it
const LASTS := [9.0, 8.0] # seconds (burning, human), and so on below
const PER_FOE := 1.2 # seconds more for each one he kills
const MORE := 3.6 # at the most
const FAST := [0.24, 0.13]
const HARD := [0.35, 0.20]
const SHOVE := [0.35, 0.20]
const HEADS := [0.60, 0.35] # how often a killing cut takes the head
const BACK := [0.10, 0.07] # health back, of the damage he does
const BACK_MOST := [26.0, 16.0] # in one rage
const CLOSE := 9.0 # metres: somebody this near is worth it
const WORTH := 24.0 # health they must have left between them: not for the last one's last breath

var h: CharacterBody3D # hero.gd
var anger := 0.0
var state := CALM
var t := 0.0 # seconds in this state
var left := 0.0
var human := false
var always := false # Practice, when the option says so: every fight begins full
var hush := Callable() # true while there is a scene, or nobody plays
var look := 0.0 # 0..1 how much of it is to be seen
var gore := 0.0 # 0..1 how much blood is on him
var count := 0 # times it has broken out since he was last made whole
var gave := 0.0 # health it has given back this time
var _more := 0.0
var _quiet := 0.0 # seconds since anything bled
var _tired := 0.0
var _alone := 0.0


func reset() -> void:
	anger = 0.0
	state = CALM
	t = 0.0
	left = 0.0
	look = 0.0
	gore = 0.0
	count = 0
	gave = 0.0
	_more = 0.0
	_quiet = 0.0
	_tired = 0.0


func on() -> bool:
	return state == RAGE


## In the outbreak itself: nothing touches him.
func breaking() -> bool:
	return state == BREAK


func _is(a: Array) -> float:
	return a[1 if human else 0]


func fast() -> float:
	return 1.0 + (_is(FAST) if on() else 0.0)


## How much harder he hits; a Doorman or worse feels only half of it.
func hard(tough := false) -> float:
	return 1.0 + (_is(HARD) * (0.5 if tough else 1.0) if on() else 0.0)


func shove() -> float:
	return 1.0 + (_is(SHOVE) if on() else 0.0)


func takes_heads() -> bool:
	return on() and randf() < _is(HEADS)


## A scratch does not stop him, and hurts him less.
func shrugs(how: String) -> bool:
	return on() and how == "claw"


## How fast time goes: slow round the roar.
func slow() -> float:
	if state != BREAK:
		return 1.0
	return lerpf(1.0, 0.36, smoothstep(0.02, 0.14, t) * (1.0 - smoothstep(0.52, 0.80, t)))


## The beat of it at the edge of the picture, 0..1.
func pulse() -> float:
	var beat := 0.5 + 0.5 * sin(t * (9.0 if state == COMING else 7.0))
	if state == COMING:
		return 0.35 + 0.65 * beat
	if state == RAGE:
		return 0.75 + 0.25 * beat
	return look


## How his eyes burn. A man's do not.
func eyes() -> float:
	if human:
		return 0.0
	if state == COMING:
		return 0.5 * pulse()
	return look * 1.5


## Blood: `who` lost `damage` there. `kill`: it was the end of him.
func spill(at: Vector3, damage: float, kill := false, head := false) -> void:
	if hush.is_valid() and hush.call():
		return
	var far := Vector2(at.x - h.global_position.x, at.z - h.global_position.z).length()
	var counts := 1.0 - clampf((far - NEAR) / (FAR - NEAR), 0.0, 1.0)
	if counts <= 0.0 or h.dead():
		return
	var much := (damage * PER_DAMAGE + (PER_KILL if kill else 0.0) + (PER_HEAD if head else 0.0)) * counts
	_quiet = 0.0
	if far < 2.6:
		gore = minf(gore + much * 0.55, 1.0)
	if state == RAGE:
		if kill and _more < MORE:
			var a := minf(PER_FOE, MORE - _more)
			_more += a
			left += a
		if kill: # (and the others have seen it)
			for v in foes(6.0):
				if v.pack != null and v.pack.on:
					v.mind.daunted(v.global_position.distance_to(h.global_position))
	elif state == CALM or state == COMING:
		anger = minf(anger + much * (0.5 if _tired > 0.0 else 1.0), 1.0)


## He was hurt himself: that does not make him calmer.
func hurt(damage: float) -> void:
	if state == CALM:
		anger = minf(anger + damage * OWN_BLOOD, 1.0)
		_quiet = 0.0


## His blade or boot did `damage`: a little of it comes back to him.
func fed(damage: float) -> void:
	if not on() or h.dead():
		return
	var most := minf(_is(BACK_MOST) - gave, minf(damage * _is(BACK), 3.0))
	most = minf(most, h.HEALTH - h.health)
	if most > 0.0:
		h.health += most
		gave += most


## Those near enough to be worth it.
func foes(near := CLOSE) -> Array:
	return h.folk.filter(func(v): return v.alive() and v.visible and not v.told.is_valid() and (v.pack == null or not v.pack.on or v.mind.awake) and v.global_position.distance_to(h.global_position) < near)


func worth() -> bool:
	var all := foes()
	return all.reduce(func(n, v): return n + v.health, 0.0) >= WORTH


## May it break out this very moment: his boots on the ground, nobody holding him, no blow half done.
func _may() -> bool:
	if h.leap.air or h.leap.wind >= 0.0 or h.freeze > 0.0 or h.aiming:
		return false
	if h.state == h.SWING:
		var m: Dictionary = h.Swings.ALL[h.swing]
		return not m.has("dash") and h.swing_r >= m.chain
	return h.state == h.MOVE


## He has torn one of them off him with his blood up: that is enough.
func torn_loose() -> void:
	if (state == CALM or state == COMING) and anger > 0.70 and worth():
		anger = 1.0
		_to(COMING)
		t = WARN


func _to(s: int) -> void:
	state = s
	t = 0.0


func tick(delta: float) -> void:
	t += delta
	_quiet += delta
	_tired = maxf(_tired - delta, 0.0)
	gore = maxf(gore - delta * (0.0 if anger > 0.5 or state == RAGE else 0.012), 0.0)
	var quiet: bool = h.dead() or (hush.is_valid() and hush.call())
	if quiet:
		if state != CALM:
			var was := state
			_to(CALM)
			if was != COMING:
				anger = 0.0
				_tired = TIRED
				over.emit()
		look = move_toward(look, 0.0, delta * 2.5)
		return
	match state:
		CALM:
			look = move_toward(look, 0.0, delta * 0.9)
			if always and anger < 1.0 and _tired <= 0.0 and not foes(7.0).is_empty():
				anger = 1.0
			if _quiet > EBB_AFTER:
				anger = maxf(anger - EBB * delta, 0.0)
			if anger >= 1.0 and h.state != h.HELD and worth():
				_to(COMING)
				coming.emit()
		COMING:
			look = move_toward(look, 0.22, delta * 0.5)
			if t >= WARN and _may() and worth():
				_break()
			elif t > WARN + 3.0 and not worth(): # (they are gone: it stays in him a while)
				_to(CALM)
				anger = 0.92
		BREAK:
			look = move_toward(look, 1.0, delta * 2.2)
			if t >= FREE:
				_to(RAGE)
				left = _is(LASTS)
		RAGE:
			_alone = _alone + delta if foes(16.0).is_empty() else 0.0
			left -= delta * (1.0 if _alone < 1.0 else 3.0) # (nobody left to be angry at)
			look = move_toward(look, 1.0 if left > 1.4 else 0.55, delta * 1.5)
			if left <= 0.0:
				_to(AFTER)
				anger = 0.0
				_tired = 0.0 if always else TIRED
				over.emit()
		AFTER:
			look = move_toward(look, 0.0, delta * 0.55)
			if t > 1.8:
				_to(CALM)


func _break() -> void:
	_to(BREAK)
	count += 1
	gave = 0.0
	_more = 0.0
	_alone = 0.0
	broke.emit()
	h.rages()
