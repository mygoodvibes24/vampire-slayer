extends RefCounted
## His feet off the ground and back on it: the jump, falling off things, landing, and what carries him (the street,
## a bonnet, a roof, a wall: place.gd top_y()). hero.gd asks it where he stands every time he moves.
##
## Height is worked out here and not by the physics engine: nothing in the street but these shapes carries him.
## `off` is how far his body is behind his feet when they come up or down a step, so that his knees take it.

const UP := 14.5 # m/s/s on the way up
const DOWN := 20.0 # and down: he has weight
const HIGH := 1.05 # metres, standing
const HIGH_RUN := 1.12
const CROUCH := 0.066 # seconds from the button to the push off, standing
const CROUCH_RUN := 0.033
const STEP := 0.45 # he walks up or down this much
const CATCH := 0.38 # and in the air his feet, drawn up, still get onto something this much higher
const DROP := 0.32 # more than that down: he falls
const LATE := 0.10 # he may still jump this long after he has run off an edge
const EARLY := 0.20 # and a press this long before he lands counts
const LATER := 0.36 # during a move it waits this long for its moment
const STEEP := 1.3 # metres up in one along: steeper than this he slides off
const STEER := 8.0 # m/s/s he can turn his flight by

var h: CharacterBody3D # hero.gd
var place: Node3D # where he is (place.gd)
var air := false
var vy := 0.0
var flat := Vector3.ZERO # his flight along the ground, m/s
var t := 0.0 # seconds in the air
var wind := -1.0 # seconds left of the crouch, -1: not
var want := 0.0 # seconds a press of JUMP still counts
var since := 9.0 # seconds since he stood on something
var used := false # one attack a jump
var jumped := false # (or only fell)
var off := 0.0
var ground := 0.0 # height of what is under him
var top := 0.0 # the highest he was
var hard := 0.0 # the last landing, 0 light .. 1 heavy
var landed_t := 9.0 # seconds since it
var left_first := false # which leg leads in a running jump
var _slip := 0.0
var down_on := false # he jumps down on someone, off a car: well clear of it


func reset() -> void:
	air = false
	vy = 0.0
	flat = Vector3.ZERO
	wind = -1.0
	want = 0.0
	since = 9.0
	off = 0.0
	landed_t = 9.0
	hard = 0.0
	used = false
	_slip = 0.0


func top_y(x: float, z: float, below := 99.0) -> float:
	return place.top_y(x, z, below) if place != null else h.Street.ground_y(x, z)


## On something other than the street.
func on_top() -> bool:
	var p := h.global_position
	return not air and p.y > h.Street.ground_y(p.x, p.z) + 0.25


## Seconds until his feet are down, if nothing changes.
func to_land() -> float:
	if not air:
		return 0.0
	var d := maxf(h.global_position.y - ground, 0.0)
	if vy > 0.0:
		return vy / UP + sqrt(2.0 * (d + vy * vy / (2.0 * UP)) / DOWN)
	return (vy + sqrt(vy * vy + 2.0 * DOWN * d)) / DOWN


## The button. True once he may leave the ground.
func ready() -> bool:
	return want > 0.0 and wind < 0.0 and (not air or (since < LATE and not jumped))


func crouch(pace: float) -> void:
	want = 0.0
	wind = CROUCH_RUN if pace > 1.5 or air else CROUCH


## Off the ground now, `high` metres up, going `way` (m/s).
func launch(way: Vector3, high: float) -> void:
	air = true
	jumped = true
	down_on = false
	used = false
	wind = -1.0
	want = 0.0
	t = 0.0
	since = 9.0
	flat = (way + h.carried) * Vector3(1, 0, 1)
	vy = sqrt(2.0 * UP * high)
	top = h.global_position.y
	_slip = 0.0


func fall(way: Vector3) -> void:
	air = true
	jumped = false
	used = false
	t = 0.0
	since = 0.0
	flat = (way + h.carried) * Vector3(1, 0, 1)
	vy = 0.0
	top = h.global_position.y
	_slip = 0.0


## How far up what he is over goes on both sides: a real slope, not the edge of something flat. Its way down, or
## nothing where he can stand.
func slope(p: Vector3) -> Vector3:
	const D := 0.07
	var b := p.y + STEP + 0.3
	var g := Vector3(top_y(p.x + D, p.z, b) - top_y(p.x - D, p.z, b), 0, top_y(p.x, p.z + D, b) - top_y(p.x, p.z - D, b))
	if g.length() < D * STEEP:
		return Vector3.ZERO
	g = g.normalized()
	var here := top_y(p.x, p.z, b)
	if minf(top_y(p.x + g.x * D, p.z + g.z * D, b) - here, here - top_y(p.x - g.x * D, p.z - g.z * D, b)) < D * STEEP:
		return Vector3.ZERO
	return -g


## After a move along the ground: puts him on what is there. `was`: where he came from; `keep`: he does not go
## over an edge (in the middle of a cut). False when it left him in the air.
func settle(was: Vector3, keep: bool, way: Vector3) -> bool:
	var p := h.global_position
	var y := top_y(p.x, p.z, was.y + STEP)
	var d := y - was.y
	var far := Vector2(p.x - was.x, p.z - was.z).length()
	if (d < -DROP and keep) or (d > 0.004 and slope(Vector3(p.x, y, p.z)) != Vector3.ZERO):
		h.global_position = was
		y = top_y(was.x, was.z, was.y + STEP)
		d = y - was.y
		far = 0.0
	if d < -DROP:
		h.global_position.y = was.y
		ground = y
		fall(way)
		return false
	h.global_position.y = y
	ground = y
	var pop := absf(d) - far * 1.1 - 0.02
	if pop > 0.0 and y > h.Street.ground_y(p.x, p.z) + 0.2 or pop > 0.1:
		off = clampf(off - signf(d) * pop, -STEP, STEP)
	var down := slope(h.global_position)
	if down != Vector3.ZERO:
		fall(down * 1.5)
		return false
	return true


## A moment of flight. `to`: where he steers (m/s), or null to keep going. True when he has come down.
func fly(delta: float, to) -> bool:
	var parts := maxi(1, ceili(delta / 0.018))
	for i in parts:
		if _fly(delta / parts, to):
			return true
	return false


func _fly(delta: float, to) -> bool:
	t += delta
	since += delta
	if to != null:
		flat = flat.move_toward(to, STEER * delta)
	else:
		flat = flat.move_toward(Vector3.ZERO, 1.2 * delta)
	var was := h.global_position
	h.glide(flat * delta)
	_beside()
	var made := (h.global_position - was) * Vector3(1, 0, 1)
	if delta > 0.0 and made.length() < flat.length() * delta * 0.8: # something stopped him
		flat = made / delta if made.dot(flat) > 0.0 else Vector3.ZERO
	var g := UP if vy > 0.0 else DOWN
	var v := vy - g * delta
	var y := was.y + (vy + v) * 0.5 * delta
	vy = maxf(v, -16.0)
	var p := h.global_position
	if place != null and vy > 0.0:
		var under: float = place.under_y(p.x, p.z, was.y) - 1.90
		if y > under:
			y = maxf(minf(y, under), minf(was.y, y))
			vy = 0.0
	top = maxf(top, y)
	ground = top_y(p.x, p.z, maxf(y, was.y) + CATCH)
	if y > ground or vy > 1.0:
		h.global_position.y = y
		return false
	var down := slope(Vector3(p.x, ground, p.z))
	if down != Vector3.ZERO and _slip < 0.7: # too steep to stand on: off it
		_slip += delta
		h.global_position.y = ground
		flat = flat.slide(-down) if flat.dot(down) < 0.0 else flat
		flat += down * minf(18.0 * delta, 1.0)
		flat = flat.limit_length(4.0)
		vy = maxf(vy, -3.0)
		return false
	h.global_position.y = ground
	off = clampf(minf(y - ground, 0.0), -STEP, 0.0)
	hard = smoothstep(6.8, 11.0, -vy)
	air = false
	landed_t = 0.0
	since = 0.0
	_slip = 0.0
	return true


## Nobody is stood on: he comes down beside them.
func _beside() -> void:
	for v in h.folk:
		if not v.alive() or v.lying():
			continue
		var d: Vector3 = (h.global_position - v.global_position) * Vector3(1, 0, 1)
		var room: float = 0.36 + 0.26 * v.bulk
		if d.length() < room and h.global_position.y < v.global_position.y + v.height:
			var way := d.normalized() if d.length() > 0.02 else -Vector3(sin(h.heading), 0, cos(h.heading))
			h.glide(way * minf(room - d.length(), 0.06))


func tick(delta: float) -> void:
	want = maxf(want - delta, 0.0)
	landed_t += delta
	off *= exp(-9.0 * delta)
	if absf(off) < 0.003:
		off = 0.0
