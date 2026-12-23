extends RefCounted
## How a real arm holds a sword that must point somewhere. The clips and poses say where the hand is and
## where the blade points; that leaves two things free: how far the elbow swings about the line from shoulder
## to hand, and how the hand is turned round the grip (the sword has two edges). This picks both for a whole
## move at once, so that the forearm never rolls and the wrist never bends further than a man's can, the
## elbow stays near where it was asked to be, an edge leads in a fast cut, and nothing jumps.

const STEP := 15 # degrees between tries
const SWING := 6 # tries to either side for the elbow
const ROUND := 24 # tries round the grip

var body # body_anim.gd
var rest: Callable # joint -> its place at rest in skeleton space
var grip: Transform3D
var side := "Right"
var _r := []
var _l1 := 0.0
var _l2 := 0.0
var _fore: Basis # the forearm bone in the frame of its direction and hinge
var _hand: Basis # the straight hand in the forearm bone


func setup(b, rest_of: Callable, g: Transform3D) -> void:
	body = b
	rest = rest_of
	grip = Transform3D(g.basis.orthonormalized(), g.origin)
	_r = [rest.call("RightArm"), rest.call("RightForeArm"), rest.call("RightHand")]
	_l1 = _r[0].origin.distance_to(_r[1].origin)
	_l2 = _r[1].origin.distance_to(_r[2].origin)
	var u0: Vector3 = (_r[1].origin - _r[0].origin).normalized()
	var f0: Vector3 = (_r[2].origin - _r[1].origin).normalized()
	_fore = frame(f0, -u0.cross(f0)).inverse() * _r[1].basis
	_hand = _r[1].basis.inverse() * _r[2].basis


static func frame(main: Vector3, side_: Vector3) -> Basis:
	var y := main.normalized()
	var x := (side_ - y * side_.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## The forearm with the elbow toward `pole`: [its direction, the bone unrolled].
func arm(s: Vector3, h: Vector3, pole: Vector3) -> Array:
	var d := h - s
	var ln := clampf(d.length(), absf(_l1 - _l2) + 0.03, (_l1 + _l2) * 0.997)
	var dir := d.normalized()
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var c := clampf((_l1 * _l1 + ln * ln - _l2 * _l2) / (2.0 * _l1 * ln), -1.0, 1.0)
	var mid := s + (dir * c + bend * sqrt(1.0 - c * c)) * _l1
	var f := (s + dir * ln - mid).normalized()
	return [f, frame(f, dir.cross(bend)) * _fore]


## Roll of the forearm and bend of the wrist for a hand, degrees.
func strain(f: Vector3, fore: Basis, hand: Basis) -> Vector2:
	var rel := (hand * (fore * _hand).inverse()).orthonormalized().get_rotation_quaternion()
	if rel.w < 0.0:
		rel = -rel
	var d := Vector3(rel.x, rel.y, rel.z).dot(f)
	var tw := Quaternion(f.x * d, f.y * d, f.z * d, rel.w).normalized()
	return Vector2(rad_to_deg(2.0 * atan2(d, rel.w)), rad_to_deg((tw.inverse() * rel).normalized().get_angle()))


## The hand on the sword: blade along `b`, its edge toward `e`.
func held(b: Vector3, e: Vector3) -> Basis:
	var y := (e - b * e.dot(b)).normalized()
	return Basis(y.cross(b), y, b) * grip.basis.inverse()


static func _over(x: float, most: float, soft: float) -> float:
	var o := maxf(absf(x) - most, 0.0) / soft
	return o * o


## `rows`: per frame {s shoulder, h hand, pole, b blade}; returns per frame [pole, edge]. `fast`: metres a frame the
## blade's tip must move for its edge to count.
func path(rows: Array, loop := false, fast := 0.12) -> Array:
	if loop:
		var three := path(rows + rows + rows, false, fast)
		return three.slice(rows.size(), rows.size() * 2)
	var n := rows.size()
	var refs: Array[Vector3] = []
	var poles := SWING * 2 + 1
	var states := poles * ROUND
	var cost := PackedFloat32Array()
	var from := []
	for i in n:
		var r: Dictionary = rows[i]
		var b: Vector3 = r.b
		var e: Vector3 = Vector3.UP if absf(b.y) < 0.9 else Vector3.BACK
		if i > 0:
			e = Quaternion(rows[i - 1].b, b) * refs[i - 1]
		refs.append((e - b * e.dot(b)).normalized())
		var tip := Vector3.ZERO
		if i > 0 and i < n - 1:
			tip = ((rows[i + 1].h + rows[i + 1].b * 0.7) - (rows[i - 1].h + rows[i - 1].b * 0.7)) * 0.5
			tip -= b * tip.dot(b)
		var cut := clampf(tip.length() / fast - 0.5, 0.0, 1.0)
		var dir: Vector3 = (r.h - r.s).normalized()
		var here := PackedFloat32Array()
		here.resize(states)
		for p in poles:
			var th := (p - SWING) * STEP
			var a := arm(r.s, r.h, Basis(dir, deg_to_rad(th)) * (r.pole as Vector3))
			for k in ROUND:
				var y := Basis(b, deg_to_rad(k * STEP)) * refs[i]
				var st := strain(a[0], a[1], held(b, y))
				var c := pow(st.x / 80.0, 2) + _over(st.x, 85.0, 18.0) + _over(st.x, 120.0, 4.0) + pow(st.y / 50.0, 2) + _over(st.y, 50.0, 10.0) + pow(th / 70.0, 2)
				if cut > 0.0:
					c += cut * 0.8 * (1.0 - pow(y.dot(tip.normalized()), 2))
				here[p * ROUND + k] = c
		if i == 0:
			cost = here
			from.append(PackedInt32Array())
			continue
		var best := PackedInt32Array()
		best.resize(states)
		var now := PackedFloat32Array()
		now.resize(states)
		for p in poles:
			for k in ROUND:
				var least := 1e9
				var who := 0
				for dp in range(-1, 2):
					if p + dp < 0 or p + dp >= poles:
						continue
					for dk in range(-2, 3):
						var o := (p + dp) * ROUND + posmod(k + dk, ROUND)
						var c := cost[o] + 0.05 * dk * dk + 0.05 * dp * dp
						if c < least:
							least = c
							who = o
				best[p * ROUND + k] = who
				now[p * ROUND + k] = least + here[p * ROUND + k]
		cost = now
		from.append(best)
	var at := 0
	for s in states:
		if cost[s] < cost[at]:
			at = s
	var ths := PackedFloat32Array()
	var ks := PackedFloat32Array()
	ths.resize(n)
	ks.resize(n)
	for i in range(n - 1, -1, -1):
		ths[i] = (at / ROUND - SWING) * STEP
		ks[i] = at % ROUND * STEP
		if i < n - 1: # counted on, never wrapped
			ks[i] = ks[i + 1] + wrapf(ks[i] - ks[i + 1], -180.0, 180.0)
		if i > 0:
			at = from[i][at]
	var out := []
	for i in n:
		var th := 0.0
		var k := 0.0
		var w := 0.0
		for j in range(-4, 5):
			var g := exp(-j * j / 7.0)
			th += ths[clampi(i + j, 0, n - 1)] * g
			k += ks[clampi(i + j, 0, n - 1)] * g
			w += g
		var r: Dictionary = rows[i]
		out.append([Basis((r.h - r.s).normalized(), deg_to_rad(th / w)) * (r.pole as Vector3), Basis(r.b, deg_to_rad(k / w)) * refs[i]])
	return out
