extends RefCounted
## The city bus and the box truck, drawn with the mesh kit, and the lit lenses of the parked cars.
## Sizes: world_scale.gd (length, width, height).

const WS = preload("res://scripts/world_scale.gd")
const Kit = preload("res://scripts/mesh_kit.gd")
const Facades = preload("res://scripts/facades.gd")

## The upper surface of everything he can land on, measured from the models: `along` [place from the middle toward
## the front, height] and `across` [from the middle line out, the most it can be there], metres. Steep parts are
## not stood on: he slides off them.
const TOPS := {
	"sedan": {"along": [[-2.45, 0.5], [-2.32, 0.98], [-1.25, 1.05], [-0.86, 1.43], [0.0, 1.45], [0.30, 1.42], [0.80, 1.02], [2.15, 0.93], [2.45, 0.5]],
		"across": [[0.62, 1.46], [0.70, 1.41], [0.80, 1.0], [0.86, 0.90], [0.93, 0.2]]},
	"pickup": {"along": [[-2.70, 0.6], [-2.64, 1.23], [-2.52, 1.23], [-2.44, 0.82], [-0.30, 0.80], [-0.24, 1.0], [0.08, 1.79], [0.72, 1.79], [0.90, 1.68], [1.10, 1.34], [1.28, 1.23], [2.5, 1.14], [2.70, 0.9]],
		"across": [[0.60, 1.80], [0.70, 1.72], [0.82, 1.24], [0.94, 1.08], [0.99, 0.2]], "bed": [-2.6, -0.12, 0.67, 1.23]},
	"bus": {"along": [[-6.0, 2.86], [-5.7, 3.10], [5.7, 3.10], [6.0, 2.86]], "across": [[1.02, 3.10], [1.26, 2.86], [1.275, 2.5]]},
	"box_truck": {"along": [[-3.75, 3.50], [1.70, 3.50], [1.72, 2.46], [2.78, 2.44], [3.13, 1.51], [3.75, 1.42]], "across": [[1.2, 3.5]]},
	"bike": {"along": [[-1.0, 0.55], [-0.80, 0.90], [-0.50, 0.94], [-0.40, 0.82], [-0.05, 0.84], [0.05, 0.94], [0.35, 0.96], [0.70, 0.90], [1.0, 0.55]], "across": [[0.16, 0.96], [0.30, 0.50]]},
	"mailbox": {"along": [[-0.26, 1.02], [-0.12, 1.22], [0.12, 1.22], [0.26, 1.02]], "across": [[0.28, 1.22]]},
	"bin": {"along": [[0.0, 0.89]], "across": [[0.33, 0.89]]},
	"hydrant": {"along": [[-0.18, 0.2], [0.0, 0.75], [0.18, 0.2]], "across": [[0.0, 0.75], [0.18, 0.2]]},
	"shelter": {"along": [[0.0, 2.52]], "across": [[2.0, 2.52]]},
	"barrier": {"along": [[0.08, 0.85], [0.12, 0.30], [0.32, 0.0]], "across": [[14.0, 0.85]]},
}
## And what stops him, bullets and the camera: convex pieces, each a list of [along, up, half its width there].
const SOLID := {
	"sedan": [[[-2.44, 0.0, 0.90], [2.44, 0.0, 0.90], [-2.44, 0.6, 0.88], [2.44, 0.55, 0.88], [-2.32, 0.97, 0.84], [2.15, 0.92, 0.84], [0.80, 1.01, 0.82], [-1.25, 1.04, 0.82]],
		[[-1.25, 1.0, 0.82], [0.80, 1.0, 0.82], [-0.86, 1.43, 0.66], [0.28, 1.43, 0.66]]],
	"pickup": [[[-2.68, 0.0, 0.97], [2.68, 0.0, 0.97], [-2.68, 0.79, 0.97], [2.68, 0.79, 0.97]],
		[[-0.2, 0.7, 0.97], [2.68, 0.7, 0.97], [-0.2, 1.10, 0.92], [2.60, 1.09, 0.90], [-0.15, 1.22, 0.82], [1.28, 1.22, 0.80]],
		[[-0.15, 1.2, 0.82], [1.28, 1.2, 0.82], [0.08, 1.78, 0.62], [0.72, 1.78, 0.62]],
		[[-2.68, 0.7, 0.97], [-2.52, 0.7, 0.97], [-2.68, 1.21, 0.94], [-2.52, 1.21, 0.94]]],
	"bus": [[[-6.0, 0.0, 1.275], [6.0, 0.0, 1.275], [-6.0, 2.85, 1.275], [6.0, 2.85, 1.275], [-5.7, 3.09, 1.03], [5.7, 3.09, 1.03]]],
	"box_truck": [[[-3.75, 0.0, 1.2], [1.64, 0.0, 1.2], [-3.75, 3.49, 1.2], [1.64, 3.49, 1.2]],
		[[1.6, 0.0, 1.14], [2.8, 0.0, 1.14], [1.6, 2.44, 1.06], [2.80, 2.42, 1.06], [3.13, 1.5, 1.1], [3.13, 0.0, 1.14]],
		[[2.8, 0.0, 1.14], [3.75, 0.0, 1.14], [2.8, 1.5, 1.14], [3.75, 1.41, 1.14]]],
}

const TYRE := Color(0.022, 0.022, 0.024)


static func _on(l: Array, t: float) -> float:
	if t <= l[0][0]:
		return l[0][1]
	for i in range(1, l.size()):
		if t < l[i][0]:
			return lerpf(l[i - 1][1], l[i][1], (t - l[i - 1][0]) / (l[i][0] - l[i - 1][0]))
	return l[-1][1]


## Height over its own foot at `u` from the middle line and `v` toward the front.
static func top_of(kind: String, u: float, v: float) -> float:
	var t: Dictionary = TOPS[kind]
	var h := _on(t.along, v)
	if t.has("bed") and v > t.bed[0] and v < t.bed[1] and u > t.bed[2]:
		h = maxf(h, t.bed[3])
	return minf(h, _on(t.across, u))


## The four sides of a box `size` (length, width, height) at `pos`, driving toward `dir`.
## Right side: u runs to the front. Left: to the rear. Front: to the vehicle's left. Rear: to its right.
class Sides:
	var right: Kit.Frame
	var left: Kit.Frame
	var front: Kit.Frame
	var rear: Kit.Frame
	var fwd: Vector3
	var rt: Vector3
	var mid: Vector3

	func _init(pos: Vector3, dir: Vector3, size: Vector3) -> void:
		mid = pos
		fwd = dir.normalized()
		rt = fwd.cross(Vector3.UP).normalized()
		var hl := size.x * 0.5
		var hw := size.y * 0.5
		right = Kit.Frame.new(pos + rt * hw - fwd * hl, rt)
		left = Kit.Frame.new(pos - rt * hw + fwd * hl, -rt)
		front = Kit.Frame.new(pos + fwd * hl + rt * hw, fwd)
		rear = Kit.Frame.new(pos - fwd * hl - rt * hw, -fwd)


static func wheel(k: Kit, s: Sides, along: float, side: float, half_w: float, r: float) -> void:
	var c := s.mid + s.fwd * along + s.rt * side * half_w + Vector3.UP * r
	k.tube(c - s.rt * side * 0.28, c + s.rt * side * 0.01, r, r, 14, TYRE, Kit.PAINT, 0.25, true)
	k.tube(c, c + s.rt * side * 0.03, r * 0.56, r * 0.5, 10, Color(0.34, 0.34, 0.33), Kit.PAINT, 0.7, true)
	k.tube(c + s.rt * side * 0.03, c + s.rt * side * 0.07, r * 0.2, r * 0.17, 8, Color(0.2, 0.2, 0.2), Kit.PAINT, 0.7, true)


static func bus(k: Kit, fac: Facades, pos: Vector3, dir: Vector3) -> void:
	var z := WS.CITY_BUS
	var s := Sides.new(pos, dir, z)
	var cream := Color(0.42, 0.40, 0.34)
	var green := Color(0.03, 0.13, 0.095)
	var dark := Color(0.03, 0.03, 0.032)
	var hw := z.y * 0.5
	var top := z.z
	for f: Kit.Frame in [s.right, s.left]:
		var is_right := f == s.right
		k.rect(f, 0, z.x, 0.34, 0.95, 0, green, Kit.PAINT, 0.75)
		k.rect(f, 0, z.x, 0.95, 1.12, 0, cream, Kit.PAINT, 0.75)
		k.rect(f, 0, z.x, 2.36, 2.82, 0, cream, Kit.PAINT, 0.75)
		k.rect(f, 0, z.x, 2.40, 2.45, 0.012, green, Kit.PAINT, 0.75)
		k.rect(f, 0, z.x, 0.88, 0.92, 0.02, Color(0.5, 0.5, 0.5), Kit.PAINT, 0.9) # rub rail
		# windows, lit from inside, 8 panes
		k.rect(f, 0, 0.35, 1.12, 2.36, 0, cream, Kit.PAINT, 0.75)
		k.rect(f, z.x - 0.35, z.x, 1.12, 2.36, 0, cream, Kit.PAINT, 0.75)
		for i in 8: # (two panes of the picture over and over: the ones with nobody in them)
			k.lit_rect(f, lerpf(0.35, z.x - 0.35, i / 8.0), lerpf(0.35, z.x - 0.35, (i + 1) / 8.0), 1.12, 2.36, -0.03, Rect2(226 + 74 * (i % 2), 1792, 148, 128), Color(0.92, 1.0, 0.86), 0.85)
		for i in 9:
			var u := lerpf(0.35, z.x - 0.35, i / 8.0)
			k.rect(f, u - 0.05, u + 0.05, 1.12, 2.36, 0.005, dark, Kit.PAINT, 0.6)
		k.rect(f, 0.35, z.x - 0.35, 1.90, 1.94, 0.005, dark, Kit.PAINT, 0.6)
		# wheel arches
		for a in [2.6, z.x - 2.7]:
			k.rect(f, a - 0.68, a + 0.68, 0.34, 1.06, 0.006, dark, Kit.PAINT, 0.2)
		# side marker lamps
		for i in 4:
			k.lit_rect(f, 0.4 + i * 3.6, 0.5 + i * 3.6, 0.78, 0.83, 0.02, Facades.flat_px(2), Color.WHITE, 1.4)
		# rounded roof edge
		k.quad(f.at(0, 2.82, 0), f.at(z.x, 2.82, 0), f.at(z.x, top - 0.05, -0.22), f.at(0, top - 0.05, -0.22), cream, Kit.PAINT, 0.75)
		k.quad(f.at(0, top - 0.05, -0.22), f.at(z.x, top - 0.05, -0.22), f.at(z.x, top, -hw), f.at(0, top, -hw), cream * 0.8, Kit.PAINT, 0.75)
		if is_right:
			for a in [z.x - 1.62, 5.6]: # doors
				k.rect(f, a, a + 1.1, 0.36, 2.4, 0.012, dark, Kit.PAINT, 0.5)
				for h in 2:
					k.lit_rect(f, a + 0.07 + h * 0.5, a + 0.5 + h * 0.5, 0.55, 2.28, 0.016, Rect2(40 + h * 60, 1800, 60, 118), Color(0.92, 1.0, 0.86), 0.6)
	# front
	var f := s.front
	k.rect(f, 0, z.y, 0.34, 1.16, 0, green, Kit.PAINT, 0.75)
	k.box(f, 0.0, z.y, 0.32, 0.60, 0.0, 0.14, dark, Kit.PAINT, 0.55) # bumper
	k.box(f, 0.0, z.y, 0.44, 0.49, 0.14, 0.16, Color(0.4, 0.4, 0.4), Kit.PAINT, 0.9)
	k.rect(f, 0.8, z.y - 0.8, 0.70, 0.94, 0.012, dark, Kit.PAINT, 0.5) # grille
	for g in 4:
		k.rect(f, 0.84, z.y - 0.84, 0.73 + g * 0.055, 0.75 + g * 0.055, 0.016, Color(0.4, 0.4, 0.4), Kit.PAINT, 0.9)
	for q in [[-0.16, 0.02], [z.y - 0.02, z.y + 0.16]]: # mirrors on their arms
		k.box(f, q[0], q[1], 1.62, 2.02, 0.12, 0.22, dark, Kit.PAINT, 0.6, true, true)
	for w in [0.55, 1.65]: # wipers
		k.bar(f.at(w, 1.24, 0.03), f.at(w + 0.42, 1.78, 0.03), 0.018, dark)
	k.rect(f, 0, z.y, 1.16, 2.86, 0, cream, Kit.PAINT, 0.75)
	k.quad(f.at(0, 2.86, 0), f.at(z.y, 2.86, 0), f.at(z.y - 0.1, top, -0.3), f.at(0.1, top, -0.3), cream, Kit.PAINT, 0.75)
	k.rect(f, 0.12, z.y - 0.12, 1.20, 2.42, 0.006, dark, Kit.PAINT, 0.6)
	for h in 2:
		k.lit_rect(f, 0.18 + h * 1.12, 1.25 + h * 1.12, 1.26, 2.36, 0.012, Rect2(612 + h * 90, 1794, 90, 122), Color(0.75, 0.85, 0.7), 0.10)
	k.rect(f, 0.3, z.y - 0.3, 2.47, 2.84, 0.006, dark, Kit.PAINT, 0.6)
	k.lit_rect(f, 0.36, z.y - 0.36, 2.5, 2.81, 0.012, Rect2(0, 1920, 384, 64), Color.WHITE, 2.4)
	for x in [0.32, z.y - 0.32]:
		var o := 0.27 if x < 1.0 else -0.27
		k.rect(f, minf(x - 0.13, x + o - 0.13), maxf(x + 0.13, x + o + 0.13), 0.68, 0.96, 0.012, dark, Kit.PAINT, 0.6)
		_lens(k, f, x, 0.82, 0.095, 0.03, 7.0)
		_lens(k, f, x + o, 0.82, 0.095, 0.03, 1.2)
		fac.halos.append([f.at(x, 0.82, 0.15), Color(1.0, 0.86, 0.62) * 0.55, 3.2])
	for x in [0.5, 1.0, 1.55, 2.05]:
		k.lit_rect(f, x - 0.05, x + 0.05, 2.90, 2.95, 0.02, Facades.flat_px(2), Color.WHITE, 2.0)
	fac.lights.append([f.at(z.y * 0.5, 0.0, 3.0), Color(1.0, 0.86, 0.62) * 0.9, 5.5])
	fac.lights.append([f.at(z.y * 0.5, 0.0, 6.5), Color(1.0, 0.86, 0.62) * 0.45, 6.5])
	fac.lights.append([s.left.at(z.x * 0.5, 0, 1.0), Color(0.85, 1.0, 0.75) * 0.22, 6.5])
	fac.lights.append([s.right.at(z.x * 0.5, 0, 1.0), Color(0.85, 1.0, 0.75) * 0.3, 6.5])
	# rear
	f = s.rear
	k.rect(f, 0, z.y, 0.34, 1.3, 0, green, Kit.PAINT, 0.75)
	k.rect(f, 0, z.y, 1.3, 2.86, 0, cream, Kit.PAINT, 0.75)
	k.rect(f, 0.3, z.y - 0.3, 1.45, 2.3, 0.006, Color(0.02, 0.02, 0.024), Kit.GLASS, 0.9)
	k.rect(f, 0.3, z.y - 0.3, 0.6, 1.1, 0.006, dark, Kit.PAINT, 0.3)
	k.quad(f.at(0, 2.86, 0), f.at(z.y, 2.86, 0), f.at(z.y - 0.1, top, -0.3), f.at(0.1, top, -0.3), cream, Kit.PAINT, 0.75)
	_tails(k, fac, f, [0.2, z.y - 0.2], 1.0, 0.09, 0.16, 0.012, 1.0)
	for a in [z.x * 0.5 - 2.7, -z.x * 0.5 + 2.6]:
		for sd in [-1.0, 1.0]:
			wheel(k, s, a, sd, hw, 0.5)
	k.quad(s.front.at(0, 0.36, 0), s.front.at(z.y, 0.36, 0), s.front.at(z.y, 0.36, -z.x), s.front.at(0, 0.36, -z.x), dark, Kit.PAINT, 0.1)


## A round lit lens in a dark ring.
static func _lens(k: Kit, f: Kit.Frame, x: float, y: float, r: float, d: float, power: float) -> void:
	k.tube(f.at(x, y, d - 0.05), f.at(x, y, d), r * 1.25, r * 1.18, 14, Color(0.2, 0.2, 0.2), Kit.PAINT, 0.9, true)
	for i in 6:
		var a := TAU * i / 12.0 - PI * 0.5
		var b := TAU * (i + 1) / 12.0 - PI * 0.5
		k.lit(f.at(x - cos(a) * r, y + sin(a) * r, d + 0.004), f.at(x + cos(a) * r, y + sin(a) * r, d + 0.004), f.at(x + cos(b) * r, y + sin(b) * r, d + 0.004), f.at(x - cos(b) * r, y + sin(b) * r, d + 0.004), Facades.flat_px(4), Color.WHITE, power)


static func _tails(k: Kit, fac: Facades, f: Kit.Frame, xs: Array, y: float, w: float, h: float, d: float, power: float) -> void:
	for x in xs:
		var cells := 3 if w > h else 2 # a ribbed lens in a dark bezel, not one flat patch
		k.rect(f, x - w - 0.012, x + w + 0.012, y - h - 0.012, y + h + 0.012, d - 0.004, Color(0.02, 0.02, 0.02), Kit.PAINT, 0.6)
		for c in cells:
			var t0 := float(c) / cells
			var t1 := float(c + 1) / cells
			var hot := (1.0 if c == cells / 2 else 0.3) * power
			if w > h:
				k.lit_rect(f, lerpf(x - w, x + w, t0) + 0.006, lerpf(x - w, x + w, t1) - 0.006, y - h, y + h, d, Facades.flat_px(1), Color.WHITE, hot)
			else:
				k.lit_rect(f, x - w, x + w, lerpf(y - h, y + h, t0) + 0.006, lerpf(y - h, y + h, t1) - 0.006, d, Facades.flat_px(1), Color.WHITE, hot)
		fac.halos.append([f.at(x, y, d + 0.1), Color(1.0, 0.07, 0.03) * 0.5 * power, 1.9])
	fac.lights.append([f.at((xs[0] + xs[-1]) * 0.5, 0, 1.6), Color(1.0, 0.05, 0.02) * 0.6 * power, 4.2])


static func box_truck(k: Kit, fac: Facades, pos: Vector3, dir: Vector3) -> void:
	var z := WS.BOX_TRUCK
	var s := Sides.new(pos, dir, z)
	var white := Color(0.36, 0.36, 0.34)
	var cab := Color(0.24, 0.035, 0.028)
	var dark := Color(0.028, 0.028, 0.03)
	var hw := z.y * 0.5
	var cl := 2.0 # cab length
	var bl := z.x - cl - 0.12
	for f: Kit.Frame in [s.right, s.left]:
		var rgt := f == s.right
		var b0 := 0.0 if rgt else z.x - bl
		var b1 := b0 + bl
		k.rect(f, b0, b1, 0.98, z.z, 0, white, Kit.PAINT, 0.5)
		k.rect(f, b0, b1, 0.98, 1.08, 0.015, Color(0.3, 0.3, 0.3), Kit.PAINT, 0.8)
		k.rect(f, b0, b1, z.z - 0.09, z.z, 0.015, Color(0.3, 0.3, 0.3), Kit.PAINT, 0.8)
		for i in 10:
			var u := lerpf(b0, b1, i / 9.0)
			k.rect(f, u - 0.018, u + 0.018, 1.08, z.z - 0.09, 0.008, white * 0.75, Kit.PAINT, 0.6)
		k.lit_rect(f, (b0 + b1) * 0.5 - 1.6, (b0 + b1) * 0.5 + 1.6, 1.95, 2.45, 0.012, Facades.board_px(6), Color.WHITE, 0.16)
		k.rect(f, 0.3, z.x - 0.5, 0.55, 0.95, -0.35, dark, Kit.PAINT, 0.2)
		var c0 := z.x - cl if rgt else 0.0
		var c1 := c0 + cl
		# the cab: a door, a window, a sloped screen
		var fr := c1 if rgt else c0 # u at the nose
		var bk := c0 if rgt else c1
		var sg := 1.0 if rgt else -1.0
		k.rect(f, c0, c1, 0.42, 1.42, -0.06, cab, Kit.PAINT, 0.85)
		var p0 := f.at(bk, 1.42, -0.06)
		var p1 := f.at(fr - sg * 0.62, 1.42, -0.06)
		var p2 := f.at(fr - sg * 0.95, 2.42, -0.14)
		var p3 := f.at(bk, 2.42, -0.14)
		var pn := f.at(fr, 1.42, -0.06)
		if rgt:
			k.quad(p0, p1, p2, p3, cab, Kit.PAINT, 0.85)
		else:
			k.quad(p1, p0, p3, p2, cab, Kit.PAINT, 0.85)
		var w0 := f.at(bk + sg * 0.28, 1.52, -0.04)
		var w1 := f.at(fr - sg * 0.76, 1.52, -0.04)
		var w2 := f.at(fr - sg * 1.0, 2.25, -0.11)
		var w3 := f.at(bk + sg * 0.28, 2.25, -0.11)
		if rgt:
			k.quad(w0, w1, w2, w3, Color(0.02, 0.02, 0.024), Kit.GLASS, 0.9)
		else:
			k.quad(w1, w0, w3, w2, Color(0.02, 0.02, 0.024), Kit.GLASS, 0.9)
		var a := z.x - 1.05 if rgt else 1.05
		k.rect(f, a - 0.55, a + 0.55, 0.42, 0.98, -0.05, dark, Kit.PAINT, 0.2)
		k.rect(f, bk + minf(sg * 0.25, sg * 0.45), bk + maxf(sg * 0.25, sg * 0.45), 1.18, 1.23, -0.03, Color(0.4, 0.4, 0.4), Kit.PAINT, 0.9)
		k.bar(f.at(fr - sg * 0.7, 1.55, 0.0), f.at(fr - sg * 0.66, 1.55, 0.2), 0.04, dark)
		k.box(f, minf(fr - sg * 0.76, fr - sg * 0.58), maxf(fr - sg * 0.76, fr - sg * 0.58), 1.45, 1.9, 0.12, 0.2, dark, Kit.PAINT, 0.5, true, true)
	var f := s.front
	k.rect(f, 0.06, z.y - 0.06, 0.42, 1.42, 0, cab, Kit.PAINT, 0.85)
	k.quad(f.at(0.06, 1.42, 0), f.at(z.y - 0.06, 1.42, 0), f.at(z.y - 0.06, 1.5, -0.62), f.at(0.06, 1.5, -0.62), cab, Kit.PAINT, 0.85)
	k.quad(f.at(0.1, 1.5, -0.6), f.at(z.y - 0.1, 1.5, -0.6), f.at(z.y - 0.16, 2.42, -0.95), f.at(0.16, 2.42, -0.95), Color(0.02, 0.02, 0.024), Kit.GLASS, 0.9)
	k.quad(f.at(0.14, 2.42, -0.95), f.at(z.y - 0.14, 2.42, -0.95), f.at(z.y - 0.14, 2.46, -cl), f.at(0.14, 2.46, -cl), cab, Kit.PAINT, 0.85)
	k.rect(f, 0.5, z.y - 0.5, 0.72, 1.2, 0.012, dark, Kit.PAINT, 0.5)
	k.box(f, 0, z.y, 0.38, 0.62, -0.1, 0.12, Color(0.3, 0.3, 0.3), Kit.PAINT, 0.85)
	for x in [0.3, z.y - 0.3]:
		k.rect(f, x - 0.13, x + 0.13, 0.82, 1.06, 0.015, Color(0.5, 0.5, 0.46), Kit.PAINT, 0.95)
	k.rect(f, 0, z.y, 2.42, z.z, -cl - 0.12, white, Kit.PAINT, 0.5)
	f = s.rear
	k.rect(f, 0, z.y, 0.98, z.z, 0, white * 0.9, Kit.PAINT, 0.5)
	for i in 7:
		k.rect(f, 0.12, z.y - 0.12, 1.12 + i * 0.33, 1.14 + i * 0.33, 0.012, white * 0.5, Kit.PAINT, 0.4)
	k.box(f, 0, z.y, 0.5, 0.64, -0.3, 0.08, dark, Kit.PAINT, 0.5)
	k.rect(f, 0.2, z.y - 0.2, 0.64, 0.98, -0.02, dark, Kit.PAINT, 0.2)
	_tails(k, fac, f, [0.2, z.y - 0.2], 0.81, 0.12, 0.07, 0.02, 0.9)
	for i in 3:
		k.lit_rect(f, 1.0 + i * 0.2, 1.06 + i * 0.2, z.z - 0.07, z.z - 0.03, 0.02, Facades.flat_px(1), Color.WHITE, 2.0)
	k.quad(s.front.at(0, z.z, -cl - 0.12), s.front.at(z.y, z.z, -cl - 0.12), s.front.at(z.y, z.z, -z.x), s.front.at(0, z.z, -z.x), white * 0.7, Kit.PAINT, 0.6)
	for a in [z.x * 0.5 - 1.05, -z.x * 0.5 + 1.5]:
		for sd in [-1.0, 1.0]:
			wheel(k, s, a, sd, hw - 0.02, 0.45)


## Lit lenses on a parked or stopped car. `what`: "tail", "head" or "both".
static func car_lights(k: Kit, fac: Facades, pos: Vector3, dir: Vector3, size: Vector3, pickup: bool, what: String) -> void:
	var s := Sides.new(pos, dir, size)
	if what != "head":
		var xs := [0.17, size.y - 0.17] if pickup else [0.36, size.y - 0.36]
		_tails(k, fac, s.rear, xs, 0.86 if pickup else 0.71, 0.05 if pickup else 0.19, 0.12 if pickup else 0.055, 0.012, 1.0)
	if what != "tail":
		var y := 0.88 if pickup else 0.68
		for x in [0.27, size.y - 0.27]:
			_lens(k, s.front, x, y, 0.08, 0.015, 7.0)
			fac.halos.append([s.front.at(x, y, 0.12), Color(1.0, 0.86, 0.62) * 0.55, 3.0])
		fac.lights.append([s.front.at(size.y * 0.5, 0, 2.6), Color(1.0, 0.86, 0.62) * 0.9, 4.5])
		fac.lights.append([s.front.at(size.y * 0.5, 0, 6.0), Color(1.0, 0.86, 0.62) * 0.4, 6.0])
