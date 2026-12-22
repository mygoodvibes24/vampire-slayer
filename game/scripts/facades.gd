extends RefCounted
## Buildings. One call builds a whole front from a plan (storeys, style, what the ground floor holds).
## All heights come from world_scale.gd; the wall plane is d = 0 and nothing solid stands in the
## sidewalk except steps, pilasters and awnings.

const WS = preload("res://scripts/world_scale.gd")
const Kit = preload("res://scripts/mesh_kit.gd")

const SHOP_LIGHT := [Color(1.0, 0.72, 0.42), Color(0.75, 0.95, 0.85), Color(1.0, 0.42, 0.18), Color(0.75, 0.92, 1.0),
	Color(1.0, 0.70, 0.38), Color(1.0, 0.80, 0.60), Color(1.0, 0.76, 0.44), Color(1.0, 0.55, 0.55)]
const NEON := [Color(1.0, 0.70, 0.16), Color(1.0, 0.25, 0.18), Color(1.0, 0.24, 0.36), Color(0.35, 0.65, 1.0),
	Color(1.0, 0.80, 0.35), Color(1.0, 0.35, 0.15), Color(0.35, 0.92, 0.58), Color(0.45, 0.92, 0.86)]

var rng := RandomNumberGenerator.new()
var lights: Array = [] # [position, colour * strength, radius]: painted into the spill map by street.gd
var halos: Array = [] # [position, colour, size]
var leaf := Kit.new() # the one door that opens (the laundry's), drawn apart
var doors: Array = [] # {pos, normal, h, w}: measured by the scale check, used to stand people by


static func shop_px(i: int) -> Rect2:
	return Rect2(512 * (i % 4), 448 * (i / 4), 512, 448)


static func window_px(i: int) -> Rect2:
	return Rect2(128 * (i % 16), 896, 128, 256)


static func vert_px(i: int) -> Rect2:
	return Rect2(128 * i, 1152, 128, 640)


static func board_px(i: int) -> Rect2:
	return Rect2(1024 + 512 * (i / 8), 1152 + 80 * (i % 8), 512, 80)


static func flat_px(i: int) -> Rect2:
	return Rect2(64 * i + 8, 1992, 48, 48)


## plan: w, storeys, surf, wall, trim (Colors), bay (window spacing), win (Vector2), ground (Array of
## bay names), lit (share of lit windows), cornice (0..2), escape (bool), vert (sign index or -1),
## flat (bool: far walls without window depth)
func build(k: Kit, f: Kit.Frame, plan: Dictionary) -> float:
	var w: float = plan.w
	var h := WS.wall_height(plan.storeys)
	_ground_floor(k, f, plan)
	_upper(k, f, plan, h)
	_cornice(k, f, plan, h)
	if plan.get("vert", -1) >= 0:
		_blade_sign(k, f, plan)
	return h


# ---------------------------------------------------------------- upper floors
func _upper(k: Kit, f: Kit.Frame, p: Dictionary, h: float) -> void:
	var w: float = p.w
	var n := maxi(2, roundi(w / float(p.bay)))
	var bw := w / n
	var win: Vector2 = p.win
	var wall: Color = p.wall
	var trim: Color = p.trim
	var surf: int = p.surf
	var deep := 0.24
	var escape_bay := int(n / 2) if p.get("escape", false) else -9
	for s in range(1, p.storeys):
		var y0 := WS.GROUND_FLOOR + WS.UPPER_FLOOR * (s - 1)
		var y1 := y0 + WS.UPPER_FLOOR
		var sill := y0 + 0.85
		var head := sill + win.y
		var shade: float = 0.82 + 0.18 * float(s) / p.storeys
		var wc := Color(wall.r, wall.g, wall.b, shade)
		# one strip under and one over the whole row of windows, piers between
		k.rect(f, 0, w, y0, sill, 0, wc, surf)
		k.rect(f, 0, w, head, y1, 0, wc, surf)
		for i in n + 1:
			var a: float = 0.0 if i == 0 else bw * (i - 0.5) + win.x * 0.5
			var b: float = w if i == n else bw * (i + 0.5) - win.x * 0.5
			k.rect(f, a, b, sill, head, 0, wc, surf)
		for i in n:
			var c := bw * (i + 0.5)
			var a := c - win.x * 0.5
			var b := c + win.x * 0.5
			var is_lit := rng.randf() < float(p.lit)
			var dark := Color(wall.r * 0.7, wall.g * 0.7, wall.b * 0.7, 0.55)
			if not p.get("flat", false):
				k.quad(f.at(a, sill, 0), f.at(a, sill, -deep), f.at(a, head, -deep), f.at(a, head, 0), dark, surf)
				k.quad(f.at(b, sill, -deep), f.at(b, sill, 0), f.at(b, head, 0), f.at(b, head, -deep), dark, surf)
				k.quad(f.at(a, head, -deep), f.at(b, head, -deep), f.at(b, head, 0), f.at(a, head, 0), Color(dark.r, dark.g, dark.b, 0.3), surf)
				k.box(f, a - 0.12, b + 0.12, sill - 0.16, sill, -deep, 0.12, trim, Kit.STONE)
				if p.cornice > 0:
					k.box(f, a - 0.14, b + 0.14, head, head + 0.24, 0, 0.09 if p.cornice == 1 else 0.17, trim, Kit.STONE)
			var gd := 0.0 if p.get("flat", false) else -deep
			var fr := Color(0.30, 0.28, 0.25, 0.8) if int(p.storeys) % 2 == 0 else Color(0.10, 0.10, 0.10, 0.8)
			if is_lit:
				var t := rng.randf_range(0.45, 1.25)
				k.lit_rect(f, a, b, sill, head, gd, window_px(rng.randi() % 16), Color(1, 0.94, 0.86), t)
			else:
				k.rect(f, a, b, sill, head, gd, Color(0.02, 0.022, 0.026, rng.randf_range(0.6, 1.0)), Kit.GLASS, 0.9)
			if not p.get("flat", false):
				var m := (sill + head) * 0.5
				k.rect(f, a, b, m - 0.035, m + 0.035, gd + 0.03, fr, Kit.PAINT) # sash bar
				k.rect(f, a, a + 0.06, sill, head, gd + 0.025, fr, Kit.PAINT)
				k.rect(f, b - 0.06, b, sill, head, gd + 0.025, fr, Kit.PAINT)
				if rng.randf() < 0.06 and i != escape_bay:
					k.box(f, a + 0.25, b - 0.25, sill, sill + 0.42, -deep, 0.34, Color(0.34, 0.34, 0.32), Kit.PAINT)
		if s > 1 and p.cornice == 2:
			k.box(f, 0, w, y0 + 0.02, y0 + 0.2, 0, 0.08, trim, Kit.STONE, 0.3)
	if escape_bay >= 0:
		_fire_escape(k, f, bw * (escape_bay + 0.5), p.storeys)


func _fire_escape(k: Kit, f: Kit.Frame, c: float, storeys: int) -> void:
	var iron := Color(0.035, 0.033, 0.032)
	var hw := 2.1
	var out := 1.05
	for s in range(1, storeys):
		var y := WS.GROUND_FLOOR + WS.UPPER_FLOOR * (s - 1) + 0.62
		k.box(f, c - hw, c + hw, y - 0.07, y, 0, out, iron, Kit.PAINT, 0.5)
		k.rail(f.at(c - hw, y, out), f.at(c + hw, y, out), 0.95, iron * 3.0)
		k.rail(f.at(c - hw, y, 0), f.at(c - hw, y, out), 0.95, iron * 3.0)
		k.rail(f.at(c + hw, y, out), f.at(c + hw, y, 0), 0.95, iron * 3.0)
		for x in [c - hw + 0.1, c + hw - 0.1]:
			k.bar(f.at(x, y - 0.9, 0.02), f.at(x, y - 0.07, out - 0.1), 0.05, iron)
		if s < storeys - 1:
			var dir := 1.0 if s % 2 == 0 else -1.0
			var a := c - dir * 1.7
			var b := c + dir * 1.2
			for d in [0.32, 0.86]:
				k.bar(f.at(a, y, d), f.at(b, y + WS.UPPER_FLOOR, d), 0.07, iron)
				k.bar(f.at(a, y + 0.8, d), f.at(b, y + WS.UPPER_FLOOR + 0.8, d), 0.035, iron)
			for t in range(1, 13):
				var q := t / 13.0
				var x := lerpf(a, b, q)
				var yy := y + WS.UPPER_FLOOR * q
				k.quad(f.at(x - 0.1, yy, 0.86), f.at(x + 0.1, yy, 0.86), f.at(x + 0.1, yy, 0.32), f.at(x - 0.1, yy, 0.32), iron * 1.5, Kit.PAINT, 0.6)
	# the drop ladder
	for x in [c + 1.4, c + 1.8]:
		k.bar(f.at(x, 2.9, out - 0.1), f.at(x, WS.GROUND_FLOOR + 0.6, out - 0.1), 0.05, iron)
	for t in 7:
		k.bar(f.at(c + 1.4, 3.05 + t * 0.3, out - 0.1), f.at(c + 1.8, 3.05 + t * 0.3, out - 0.1), 0.03, iron)


func _cornice(k: Kit, f: Kit.Frame, p: Dictionary, h: float) -> void:
	var w: float = p.w
	var t: Color = p.trim
	if p.cornice == 0:
		k.box(f, 0, w, h, h + 0.9, -0.4, 0.05, p.wall, p.surf)
		k.box(f, -0.02, w + 0.02, h + 0.9, h + 1.05, -0.45, 0.14, t, Kit.CONCRETE)
		return
	var big := 1.0 if p.cornice == 1 else 1.35
	k.box(f, 0, w, h, h + 0.35 * big, 0, 0.12, t, Kit.STONE)
	k.box(f, -0.05, w + 0.05, h + 0.35 * big, h + 0.62 * big, 0, 0.42 * big, t, Kit.STONE)
	k.box(f, -0.12, w + 0.12, h + 0.62 * big, h + 0.85 * big, -0.4, 0.68 * big, t, Kit.STONE)
	var n := int(w / (0.62 * big))
	for i in n:
		var u := w * (i + 0.5) / n
		k.box(f, u - 0.1, u + 0.1, h + 0.02, h + 0.35 * big, 0.12, 0.36 * big, Color(t.r, t.g, t.b, 0.8), Kit.STONE)


# ---------------------------------------------------------------- the ground floor
func _ground_floor(k: Kit, f: Kit.Frame, p: Dictionary) -> void:
	var bays: Array = p.ground
	var w: float = p.w
	var bw := w / bays.size()
	var pier := 0.32
	var trim: Color = p.trim
	var gf := WS.GROUND_FLOOR
	var base_y := WS.CURB
	for i in bays.size():
		var u0 := bw * i
		var u1 := u0 + bw
		# piers and the band over the shop
		k.box(f, u0, u0 + pier, base_y, gf - 0.55, 0, 0.14, trim, Kit.STONE, 0.45, false)
		k.box(f, u1 - pier, u1, base_y, gf - 0.55, 0, 0.14, trim, Kit.STONE, 0.45, false)
		_bay(k, f, p, String(bays[i]), u0 + pier, u1 - pier)
	k.box(f, 0, w, gf - 0.55, gf - 0.18, 0, 0.18, trim, Kit.STONE, 0.4)
	k.box(f, 0, w, gf - 0.18, gf, 0, 0.36, trim, Kit.STONE, 0.4)


func _bay(k: Kit, f: Kit.Frame, p: Dictionary, what: String, a: float, b: float) -> void:
	var top := WS.GROUND_FLOOR - 0.55
	var y := WS.CURB
	var parts := what.split(":")
	var kind := parts[0]
	var idx := int(parts[1]) if parts.size() > 1 else 0
	match kind:
		"shop", "dark", "laundry":
			var is_lit := kind != "dark"
			var board := int(parts[2]) if parts.size() > 2 else idx
			var frame: Color = [Color(0.05, 0.10, 0.08), Color(0.12, 0.05, 0.04), Color(0.05, 0.05, 0.06), Color(0.10, 0.08, 0.05)][idx % 4]
			var band := 3.12
			# door on one side, the window on the rest
			var left := idx % 2 == 0
			var dw := WS.DOOR_W + 0.16
			var d0 := a if left else b - dw
			var w0 := d0 + dw if left else a
			var w1 := b if left else d0
			_shop_door(k, f, d0, d0 + dw, y, band, frame, is_lit, idx, kind == "laundry")
			# bulkhead, glass, mullions
			k.box(f, w0, w1, y, y + 0.55, -0.3, -0.04, frame, Kit.PAINT, 0.6, false)
			if is_lit:
				_room(k, f, w0, w1, y + 0.55, band, idx, 136.0 if kind == "laundry" else 0.0)
				var c := f.at((w0 + w1) * 0.5, 1.5, 1.2)
				lights.append([c, SHOP_LIGHT[idx] * 0.62, 5.2])
			else:
				k.rect(f, w0, w1, y + 0.55, band, -0.16, Color(0.02, 0.02, 0.024), Kit.GLASS, 0.9)
				if idx % 3 == 1: # a rolled steel shutter
					for s in 13:
						var sy := y + 0.55 + (band - y - 0.55) * s / 13.0
						var se := y + 0.55 + (band - y - 0.55) * (s + 1) / 13.0
						k.quad(f.at(w0, sy, -0.05), f.at(w1, sy, -0.05), f.at(w1, se, -0.10), f.at(w0, se, -0.10), Color(0.16, 0.17, 0.17), Kit.PAINT, 0.5)
			var nm := maxi(1, roundi((w1 - w0) / 1.5))
			for i in nm + 1:
				var u := lerpf(w0 + 0.03, w1 - 0.03, float(i) / nm)
				k.box(f, u - 0.03, u + 0.03, y + 0.55, band, -0.16, -0.06, frame, Kit.PAINT, 0.6, false)
			k.box(f, a, b, band, band + 0.09, -0.3, 0.02, frame, Kit.PAINT, 0.6)
			# the sign board above
			k.rect(f, a, b, band + 0.09, top, 0, Color(frame.r, frame.g, frame.b, 0.9), Kit.PAINT, 0.5)
			var sw := minf(b - a - 0.2, 3.9)
			var mid := (a + b) * 0.5
			k.box(f, mid - sw * 0.5 - 0.05, mid + sw * 0.5 + 0.05, band + 0.13, top - 0.03, 0, 0.1, Color(0.03, 0.03, 0.03), Kit.PAINT, 0.5)
			var neon := board in [0, 1, 2, 3, 7, 14]
			var pw := (2.2 if neon else 0.5) if is_lit else (0.10 if neon else 0.12)
			k.lit_rect(f, mid - sw * 0.5, mid + sw * 0.5, band + 0.15, top - 0.05, 0.115, board_px(board), Color.WHITE, pw)
			if is_lit and neon:
				lights.append([f.at(mid, 3.2, 1.0), SHOP_LIGHT[board % 8] * 0.3, 4.5])
				halos.append([f.at(mid, 3.55, 0.3), SHOP_LIGHT[board % 8] * 0.30, 3.6])
			if idx % 3 != 2:
				_awning(k, f, a - 0.1, b + 0.1, band + 0.1, idx)
		"door":
			_house_door(k, f, p, a, b, y, top, idx)
		"club":
			_club(k, f, a, b, y, top)
		"wall":
			k.rect(f, a, b, y, top, 0, p.wall, p.surf)
		"gate":
			k.quad(f.at(a, y, 0), f.at(a, y, -0.5), f.at(a, top, -0.5), f.at(a, top, 0), p.trim * 0.6, Kit.STONE)
			k.quad(f.at(b, y, -0.5), f.at(b, y, 0), f.at(b, top, 0), f.at(b, top, -0.5), p.trim * 0.6, Kit.STONE)
			for s in 16:
				var sy := y + (top - y) * s / 16.0
				var se := y + (top - y) * (s + 1) / 16.0
				k.quad(f.at(a, sy, -0.42), f.at(b, sy, -0.42), f.at(b, se, -0.48), f.at(a, se, -0.48), Color(0.14, 0.15, 0.14), Kit.PAINT, 0.45)


## The shop behind the glass: the picture stands 1.3 m back with side walls, floor and ceiling, so it
## shifts as you walk past.
func _room(k: Kit, f: Kit.Frame, a: float, b: float, v0: float, v1: float, idx: int, skip := 0.0) -> void: # (`skip`: pixels of the picture left out at its left: somebody stands there)
	var d := -1.5
	var px := shop_px(idx)
	k.lit_rect(f, a, b, v0, v1, d, Rect2(px.position + Vector2(40 + skip, 20), px.size - Vector2(80 + skip, 50)), Color.WHITE, 0.95)
	var wall := Rect2(px.position + Vector2(8, 60), Vector2(60, 330))
	var ceil := Rect2(px.position + Vector2(100, 8), Vector2(300, 40))
	k.lit(f.at(a, v0, -0.16), f.at(a, v0, d), f.at(a, v1, d), f.at(a, v1, -0.16), wall, Color.WHITE, 1.3)
	k.lit(f.at(b, v0, d), f.at(b, v0, -0.16), f.at(b, v1, -0.16), f.at(b, v1, d), wall, Color.WHITE, 1.3)
	k.lit(f.at(a, v1, d), f.at(b, v1, d), f.at(b, v1, -0.16), f.at(a, v1, -0.16), ceil, Color.WHITE, 0.8)
	k.quad(f.at(a, v0, -0.16), f.at(b, v0, -0.16), f.at(b, v0, d), f.at(a, v0, d), Color(0.4, 0.36, 0.3), Kit.PLANKS, 0.6)


func _note_door(f: Kit.Frame, u: float, v0: float, v1: float, w: float, kind: String) -> void:
	doors.append({"pos": f.at(u, v0, 0), "normal": f.n, "right": f.r, "h": v1 - v0, "w": w, "kind": kind})


func _shop_door(k: Kit, f: Kit.Frame, a: float, b: float, y: float, band: float, frame: Color, is_lit: bool, idx: int, opens := false) -> void:
	var back := -0.55
	var c := (a + b) * 0.5
	var l := c - WS.DOOR_W * 0.5
	var r := c + WS.DOOR_W * 0.5
	var top := y + WS.DOOR_H
	k.quad(f.at(a, y, 0.0), f.at(a, y, back), f.at(a, band, back), f.at(a, band, 0.0), frame * 0.8, Kit.PAINT, 0.5)
	k.quad(f.at(b, y, back), f.at(b, y, 0.0), f.at(b, band, 0.0), f.at(b, band, back), frame * 0.8, Kit.PAINT, 0.5)
	k.quad(f.at(a, y + 0.01, 0.02), f.at(b, y + 0.01, 0.02), f.at(b, y + 0.01, back), f.at(a, y + 0.01, back), Color(0.3, 0.3, 0.3, 0.6), Kit.CONCRETE)
	k.rect(f, a, l, y, band, back, frame, Kit.PAINT, 0.5)
	k.rect(f, r, b, y, band, back, frame, Kit.PAINT, 0.5)
	k.rect(f, l, r, top, top + 0.08, back, frame, Kit.PAINT, 0.5)
	var door := k
	if opens: # behind it: a dim passage with a light on somewhere at its end
		door = leaf
		var deep := back - 1.3
		var warm := Color(1.0, 0.72, 0.42)
		var px := flat_px(0)
		k.lit(f.at(l, y, back), f.at(l, y, deep), f.at(l, top, deep), f.at(l, top, back), px, warm, 0.42)
		k.lit(f.at(r, y, deep), f.at(r, y, back), f.at(r, top, back), f.at(r, top, deep), px, warm, 0.10)
		k.lit(f.at(l, top, back), f.at(r, top, back), f.at(r, top, deep), f.at(l, top, deep), px, warm, 0.10)
		k.lit(f.at(l, y + 0.012, back), f.at(r, y + 0.012, back), f.at(r, y + 0.012, deep), f.at(l, y + 0.012, deep), px, warm, 0.09)
		k.lit_rect(f, l, r, y, top, deep, window_px(7), warm, 0.55)
	# glass over the door, then the leaf itself: stiles, kick plate, glass, a push bar
	if is_lit:
		k.lit_rect(f, l, r, top + 0.08, band, back, Rect2(shop_px(idx).position + Vector2(170, 6), Vector2(170, 60)), Color.WHITE, 1.0)
		if opens: # (the blind is down: whoever is in there does not want to be looked at)
			door.lit_rect(f, l + 0.1, r - 0.1, y + 0.32, top - 0.12, back + 0.03, flat_px(0), Color(1.0, 0.78, 0.50), 0.13)
			for j in 13:
				var at := lerpf(y + 0.36, top - 0.16, j / 12.0)
				door.rect(f, l + 0.1, r - 0.1, at, at + 0.012, back + 0.034, Color(0.20, 0.15, 0.09), Kit.PAINT, 0.1)
		else:
			door.lit_rect(f, l + 0.1, r - 0.1, y + 0.32, top - 0.12, back + 0.03, Rect2(shop_px(idx).position + Vector2(196, 40), Vector2(170, 390)), Color.WHITE, 0.95)
	else:
		k.rect(f, l, r, top + 0.08, band, back, Color(0.02, 0.02, 0.024), Kit.GLASS, 0.9)
		k.rect(f, l + 0.1, r - 0.1, y + 0.32, top - 0.12, back + 0.03, Color(0.02, 0.02, 0.024), Kit.GLASS, 0.9)
	door.rect(f, l, l + 0.1, y, top, back + 0.045, frame * 1.4, Kit.PAINT, 0.6)
	door.rect(f, r - 0.1, r, y, top, back + 0.045, frame * 1.4, Kit.PAINT, 0.6)
	door.rect(f, l, r, top - 0.12, top, back + 0.045, frame * 1.4, Kit.PAINT, 0.6)
	door.rect(f, l, r, y, y + 0.32, back + 0.045, frame * 1.2, Kit.PAINT, 0.6)
	door.box(f, l + 0.1, r - 0.1, y + 1.02, y + 1.07, back + 0.05, back + 0.1, Color(0.4, 0.33, 0.2), Kit.PAINT, 0.9)
	_note_door(f, c, y, top, WS.DOOR_W, "laundry" if opens else "shop")


func _house_door(k: Kit, f: Kit.Frame, p: Dictionary, a: float, b: float, y: float, top_band: float, idx: int) -> void:
	var c := (a + b) * 0.5
	var l := c - WS.DOOR_W * 0.5
	var r := c + WS.DOOR_W * 0.5
	var top := y + WS.DOOR_H
	var tr := y + WS.TRANSOM_TOP
	var back := -0.42
	var wall: Color = p.wall
	var trim: Color = p.trim
	k.rect(f, a, l - 0.12, y, top_band, 0, wall, p.surf)
	k.rect(f, r + 0.12, b, y, top_band, 0, wall, p.surf)
	k.rect(f, l - 0.12, r + 0.12, tr + 0.08, top_band, 0, wall, p.surf)
	# stone surround and hood
	k.box(f, l - 0.34, l - 0.12, y, tr + 0.08, 0, 0.12, trim, Kit.STONE, 0.4, false)
	k.box(f, r + 0.12, r + 0.34, y, tr + 0.08, 0, 0.12, trim, Kit.STONE, 0.4, false)
	k.box(f, l - 0.44, r + 0.44, tr + 0.08, tr + 0.36, 0, 0.34, trim, Kit.STONE, 0.4)
	for q in [[l - 0.12, l], [r, r + 0.12]]:
		k.rect(f, q[0], q[1], y, tr + 0.08, back, Color(0.10, 0.09, 0.08), Kit.PAINT)
	k.quad(f.at(l - 0.12, y, 0), f.at(l - 0.12, y, back), f.at(l - 0.12, tr + 0.08, back), f.at(l - 0.12, tr + 0.08, 0), Color(trim.r, trim.g, trim.b, 0.6), Kit.STONE)
	k.quad(f.at(r + 0.12, y, back), f.at(r + 0.12, y, 0), f.at(r + 0.12, tr + 0.08, 0), f.at(r + 0.12, tr + 0.08, back), Color(trim.r, trim.g, trim.b, 0.6), Kit.STONE)
	k.box(f, l - 0.12, r + 0.12, y, y + 0.03, back, 0.1, Color(0.5, 0.48, 0.44), Kit.STONE, 0.5, false)
	# the transom light, then the leaf with its panels
	k.lit_rect(f, l, r, top + 0.07, tr, back, window_px(idx % 16), Color(1, 0.86, 0.66), 1.5)
	k.rect(f, l, r, top, top + 0.07, back + 0.03, Color(0.10, 0.09, 0.08), Kit.PAINT)
	var leaf: Color = [Color(0.16, 0.035, 0.03), Color(0.03, 0.09, 0.07), Color(0.035, 0.05, 0.10), Color(0.12, 0.07, 0.035)][idx % 4]
	k.rect(f, l, r, y + 0.03, top, back, leaf, Kit.PAINT, 0.7)
	for q in [[0.14, 0.92], [1.08, 1.98]]:
		for s in [[l + 0.1, c - 0.05], [c + 0.05, r - 0.1]]:
			k.box(f, s[0], s[1], y + q[0], y + q[1], back, back + 0.03, leaf * 1.35, Kit.PAINT, 0.7)
	k.box(f, r - 0.13, r - 0.08, y + 0.98, y + 1.03, back, back + 0.08, Color(0.6, 0.46, 0.2), Kit.PAINT, 0.95)
	# a lamp in the hood
	k.box(f, c - 0.09, c + 0.09, tr - 0.02, tr + 0.08, 0.02, 0.2, Color(0.05, 0.05, 0.05), Kit.PAINT)
	k.lit(f.at(c - 0.08, tr - 0.025, 0.03), f.at(c + 0.08, tr - 0.025, 0.03), f.at(c + 0.08, tr - 0.025, 0.19), f.at(c - 0.08, tr - 0.025, 0.19), flat_px(4), Color.WHITE, 6.0)
	lights.append([f.at(c, 1.4, 0.7), Color(1.0, 0.76, 0.46) * 0.75, 3.6])
	halos.append([f.at(c, tr - 0.1, 0.16), Color(1.0, 0.74, 0.42) * 0.35, 1.7])
	_note_door(f, c, y, top, WS.DOOR_W, "house")


## The Lantern's double door and marquee: where the Doorman stands.
func _club(k: Kit, f: Kit.Frame, a: float, b: float, y: float, top: float) -> void:
	var c := (a + b) * 0.5
	var hw := WS.DOOR_W
	var dt := y + WS.DOOR_H
	var back := -0.6
	var tile := Color(0.05, 0.012, 0.012)
	k.rect(f, a, c - hw - 0.1, y, top, 0, tile, Kit.PAINT, 0.45)
	k.rect(f, c + hw + 0.1, b, y, top, 0, tile, Kit.PAINT, 0.45)
	k.rect(f, c - hw - 0.1, c + hw + 0.1, dt + 0.1, top, 0, tile, Kit.PAINT, 0.45)
	k.quad(f.at(c - hw - 0.1, y, 0), f.at(c - hw - 0.1, y, back), f.at(c - hw - 0.1, dt + 0.1, back), f.at(c - hw - 0.1, dt + 0.1, 0), tile * 2.0, Kit.PAINT, 0.7)
	k.quad(f.at(c + hw + 0.1, y, back), f.at(c + hw + 0.1, y, 0), f.at(c + hw + 0.1, dt + 0.1, 0), f.at(c + hw + 0.1, dt + 0.1, back), tile * 2.0, Kit.PAINT, 0.7)
	k.rect(f, c - hw - 0.1, c + hw + 0.1, y, dt + 0.1, back - 0.01, Color(0.02, 0.012, 0.012), Kit.PAINT, 0.3) # the frame behind the leaves
	k.lit(f.at(c - hw, dt + 0.09, back), f.at(c + hw, dt + 0.09, back), f.at(c + hw, dt + 0.09, 0), f.at(c - hw, dt + 0.09, 0), flat_px(2), Color(1, 0.6, 0.4), 0.7)
	for s in [-1.0, 1.0]:
		var x0 := minf(c, c + s * hw) + 0.015
		var x1 := maxf(c, c + s * hw) - 0.015
		k.rect(f, x0, x1, y, dt, back, Color(0.10, 0.02, 0.018), Kit.PAINT, 0.75)
		var m := (x0 + x1) * 0.5
		k.lit_rect(f, m - 0.16, m + 0.16, y + 1.35, y + 1.85, back + 0.02, Rect2(shop_px(2).position + Vector2(60, 30), Vector2(110, 170)), Color.WHITE, 1.3)
		k.box(f, c + s * 0.09 - 0.02, c + s * 0.09 + 0.02, y + 0.85, y + 1.35, back, back + 0.08, Color(0.6, 0.45, 0.18), Kit.PAINT, 0.95)
	_note_door(f, c, y, dt, WS.DOOR_W * 2.0, "club")
	# the canopy with bulbs under it
	var ch := 3.05
	k.box(f, a - 0.2, b + 0.2, ch, ch + 0.62, 0, 1.9, Color(0.03, 0.02, 0.02), Kit.PAINT, 0.6)
	k.lit_rect(f, a, b, ch + 0.08, ch + 0.55, 1.91, board_px(2), Color.WHITE, 2.6)
	for i in 7:
		var u := lerpf(a, b, (i + 0.5) / 7.0)
		for d in [0.6, 1.5]:
			k.lit(f.at(u - 0.05, ch - 0.01, d - 0.05), f.at(u + 0.05, ch - 0.01, d - 0.05), f.at(u + 0.05, ch - 0.01, d + 0.05), f.at(u - 0.05, ch - 0.01, d + 0.05), flat_px(4), Color(1, 0.8, 0.5), 7.0)
	lights.append([f.at(c, 1.4, 1.2), Color(1.0, 0.55, 0.26) * 1.5, 6.0])
	halos.append([f.at(c, ch + 0.3, 2.1), Color(1.0, 0.45, 0.16) * 0.40, 5.5])


func _awning(k: Kit, f: Kit.Frame, a: float, b: float, y: float, idx: int) -> void:
	var c0: Color = [Color(0.15, 0.03, 0.028), Color(0.03, 0.09, 0.07), Color(0.04, 0.06, 0.12), Color(0.16, 0.11, 0.05)][idx % 4]
	var c1 := Color(0.30, 0.28, 0.24)
	var n := maxi(4, roundi((b - a) / 0.42))
	var out := 1.35
	var drop := 0.62
	for i in n:
		var u0 := lerpf(a, b, float(i) / n)
		var u1 := lerpf(a, b, float(i + 1) / n)
		var c := c0 if i % 2 == 0 or idx % 2 == 0 else c1
		k.quad(f.at(u0, y - drop, out), f.at(u1, y - drop, out), f.at(u1, y, 0.03), f.at(u0, y, 0.03), c, Kit.PAINT, 0.35)
		k.quad(f.at(u1, y - drop, out), f.at(u0, y - drop, out), f.at(u0, y, 0.03), f.at(u1, y, 0.03), c * 0.6, Kit.PAINT, 0.2)
		k.quad(f.at(u0, y - drop - 0.2, out), f.at(u1, y - drop - 0.2, out), f.at(u1, y - drop, out), f.at(u0, y - drop, out), c, Kit.PAINT, 0.35)
	for u in [a, b]:
		k.bar(f.at(u, y - drop, 0.03), f.at(u, y - drop, out), 0.03, Color(0.1, 0.1, 0.1))


## A tall sign standing out from the wall at first and second floor height.
func _blade_sign(k: Kit, f: Kit.Frame, p: Dictionary) -> void:
	var i: int = p.vert
	var u: float = p.get("vert_u", 0.6)
	var y := WS.GROUND_FLOOR + 0.9
	var h := 5.4
	var d0 := 0.35
	var d1 := d0 + h * 0.2
	k.box(f, u - 0.13, u + 0.13, y - 0.08, y + h + 0.08, d0 - 0.06, d1 + 0.06, Color(0.03, 0.03, 0.032), Kit.PAINT, 0.6)
	k.lit(f.at(u - 0.14, y, d0), f.at(u - 0.14, y, d1), f.at(u - 0.14, y + h, d1), f.at(u - 0.14, y + h, d0), vert_px(i), Color.WHITE, 2.4)
	k.lit(f.at(u + 0.14, y, d1), f.at(u + 0.14, y, d0), f.at(u + 0.14, y + h, d0), f.at(u + 0.14, y + h, d1), vert_px(i), Color.WHITE, 2.4)
	for v in [y + 0.5, y + h - 0.5]:
		k.bar(f.at(u, v, 0), f.at(u, v, d0), 0.07, Color(0.05, 0.05, 0.05))
	var c: Color = NEON[i]
	lights.append([f.at(u, 1.5, 1.6), c * 0.55, 7.5])
	halos.append([f.at(u, y + h * 0.5, (d0 + d1) * 0.5), c * 0.30, 6.5])
