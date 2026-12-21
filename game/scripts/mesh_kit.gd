extends RefCounted
## Collects the street's geometry into a few big meshes. Builders draw on a flat "frame" (a wall, a
## vehicle side...): u runs right, v up and d out of the surface, all in metres.
##   solid  -> city.gdshader   (tint, surface, gloss)
##   glow   -> glow.gdshader   (pictures from glow_atlas.jpg)
##   cards  -> cards.gdshader  (cut-outs from cards.png)

enum { BRICK, STONE, STUCCO, CONCRETE, ASPHALT, PLANKS, RUST, PAINT, GLASS }

const ATLAS := 2048.0
const RAILING := Rect2(0.5, 0.0, 0.5, 0.5)
const CHAIN := Rect2(0.5, 0.5, 0.5, 0.5)
const LEAVES := Rect2(0.0, 0.0, 0.5, 1.0)


class Batch:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()

	func mesh(with_uv2: bool) -> ArrayMesh:
		if v.is_empty():
			return null
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		if with_uv2:
			a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


## A drawing surface in space.
class Frame:
	var o: Vector3
	var r: Vector3
	var u: Vector3
	var n: Vector3

	func _init(origin: Vector3, out: Vector3) -> void:
		o = origin
		n = out
		u = Vector3.UP
		r = Vector3.UP.cross(out).normalized()

	func at(x: float, y: float, d: float) -> Vector3:
		return o + r * x + u * y + n * d


var solid := Batch.new()
var glow := Batch.new()
var cards := Batch.new()


## a bottom left, b bottom right, c top right, d top left, seen from the front.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, surf: int, gloss := 0.3) -> void:
	var i := solid.v.size()
	var nn := (b - a).cross(d - a).normalized()
	solid.v.append(a); solid.v.append(b); solid.v.append(c); solid.v.append(d)
	var k := Vector2(surf, gloss)
	for _j in 4:
		solid.n.append(nn)
		solid.c.append(tint)
		solid.uv.append(k)
	solid.ix.append(i); solid.ix.append(i + 3); solid.ix.append(i + 2)
	solid.ix.append(i); solid.ix.append(i + 2); solid.ix.append(i + 1)


func rect(f: Frame, u0: float, u1: float, v0: float, v1: float, d: float, tint: Color, surf: int, gloss := 0.3) -> void:
	quad(f.at(u0, v0, d), f.at(u1, v0, d), f.at(u1, v1, d), f.at(u0, v1, d), tint, surf, gloss)


## A box standing out of the surface between depths d0 (back, not drawn) and d1.
func box(f: Frame, u0: float, u1: float, v0: float, v1: float, d0: float, d1: float, tint: Color, surf: int, gloss := 0.3, bottom := true, back := false) -> void:
	rect(f, u0, u1, v0, v1, d1, tint, surf, gloss)
	quad(f.at(u0, v0, d0), f.at(u0, v0, d1), f.at(u0, v1, d1), f.at(u0, v1, d0), tint, surf, gloss)
	quad(f.at(u1, v0, d1), f.at(u1, v0, d0), f.at(u1, v1, d0), f.at(u1, v1, d1), tint, surf, gloss)
	quad(f.at(u0, v1, d1), f.at(u1, v1, d1), f.at(u1, v1, d0), f.at(u0, v1, d0), tint, surf, gloss)
	if bottom:
		quad(f.at(u0, v0, d0), f.at(u1, v0, d0), f.at(u1, v0, d1), f.at(u0, v0, d1), Color(tint.r, tint.g, tint.b, tint.a * 0.5), surf, gloss)
	if back:
		quad(f.at(u1, v0, d0), f.at(u0, v0, d0), f.at(u0, v1, d0), f.at(u1, v1, d0), tint, surf, gloss)


## A square bar from a to b.
func bar(a: Vector3, b: Vector3, w: float, tint: Color, surf := PAINT, gloss := 0.4) -> void:
	tube(a, b, w * 0.5, w * 0.5, 4, tint, surf, gloss)


func tube(a: Vector3, b: Vector3, ra: float, rb: float, sides: int, tint: Color, surf := PAINT, gloss := 0.4, cap := false) -> void:
	var ax := (b - a).normalized()
	var x := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.8 else Vector3.UP).normalized()
	var y := x.cross(ax)
	var i := solid.v.size()
	var k := Vector2(surf, gloss)
	for s in sides + 1:
		var an := TAU * (s + 0.5) / sides
		var dir := x * cos(an) + y * sin(an)
		solid.v.append(a + dir * ra)
		solid.v.append(b + dir * rb)
		for _j in 2:
			solid.n.append(dir)
			solid.c.append(tint)
			solid.uv.append(k)
	for s in sides:
		var q := i + s * 2
		solid.ix.append(q); solid.ix.append(q + 3); solid.ix.append(q + 1)
		solid.ix.append(q); solid.ix.append(q + 2); solid.ix.append(q + 3)
	if cap:
		var j := solid.v.size()
		for s in sides:
			var an := TAU * (s + 0.5) / sides
			solid.v.append(b + (x * cos(an) + y * sin(an)) * rb)
			solid.n.append(ax)
			solid.c.append(tint)
			solid.uv.append(k)
		for s in range(1, sides - 1):
			solid.ix.append(j); solid.ix.append(j + s + 1); solid.ix.append(j + s)


## A lit picture: `px` is its rectangle in the atlas in pixels, `power` its brightness (up to 8).
func lit(a: Vector3, b: Vector3, c: Vector3, d: Vector3, px: Rect2, tint := Color.WHITE, power := 1.0) -> void:
	var i := glow.v.size()
	var nn := (b - a).cross(d - a).normalized()
	glow.v.append(a); glow.v.append(b); glow.v.append(c); glow.v.append(d)
	var col := Color(tint.r, tint.g, tint.b, clampf(power / 8.0, 0.0, 1.0))
	for _j in 4:
		glow.n.append(nn)
		glow.c.append(col)
	var p := px.grow(-1.5)
	var x0 := p.position.x / ATLAS
	var x1 := p.end.x / ATLAS
	var y0 := p.position.y / ATLAS
	var y1 := p.end.y / ATLAS
	glow.uv.append(Vector2(x0, y1)); glow.uv.append(Vector2(x1, y1)); glow.uv.append(Vector2(x1, y0)); glow.uv.append(Vector2(x0, y0))
	glow.ix.append(i); glow.ix.append(i + 3); glow.ix.append(i + 2)
	glow.ix.append(i); glow.ix.append(i + 2); glow.ix.append(i + 1)


func lit_rect(f: Frame, u0: float, u1: float, v0: float, v1: float, d: float, px: Rect2, tint := Color.WHITE, power := 1.0) -> void:
	lit(f.at(u0, v0, d), f.at(u1, v0, d), f.at(u1, v1, d), f.at(u0, v1, d), px, tint, power)


## A cut-out card; `region` in 0..1 of cards.png, `rep` repeats a railing along u by splitting it.
func card(a: Vector3, b: Vector3, c: Vector3, d: Vector3, region: Rect2, tint := Color.WHITE, leaf := 0.0, nn := Vector3.ZERO) -> void:
	var i := cards.v.size()
	if nn == Vector3.ZERO:
		nn = (b - a).cross(d - a).normalized()
	cards.v.append(a); cards.v.append(b); cards.v.append(c); cards.v.append(d)
	for _j in 4:
		cards.n.append(nn)
		cards.c.append(tint)
		cards.uv2.append(Vector2(leaf, 0.0))
	var p := region.grow(-0.002)
	cards.uv.append(Vector2(p.position.x, p.end.y)); cards.uv.append(p.end); cards.uv.append(Vector2(p.end.x, p.position.y)); cards.uv.append(p.position)
	cards.ix.append(i); cards.ix.append(i + 3); cards.ix.append(i + 2)
	cards.ix.append(i); cards.ix.append(i + 2); cards.ix.append(i + 1)


func rail(a: Vector3, b: Vector3, h: float, tint := Color(0.25, 0.25, 0.26), region := RAILING, tile := 1.9) -> void:
	var l := a.distance_to(b)
	var parts := maxi(1, roundi(l / tile))
	for i in parts:
		var p := a.lerp(b, float(i) / parts)
		var q := a.lerp(b, float(i + 1) / parts)
		card(p, q, q + Vector3.UP * h, p + Vector3.UP * h, region, tint)


## One draw call each. Returns the made nodes under `parent`.
func commit(parent: Node3D, name: String, solid_mat: Material, glow_mat: Material, card_mat: Material) -> void:
	for part in [[solid, solid_mat, "Solid"], [glow, glow_mat, "Glow"], [cards, card_mat, "Cards"]]:
		var m: ArrayMesh = (part[0] as Batch).mesh(part[0] == cards)
		if m == null:
			continue
		m.surface_set_material(0, part[1])
		var mi := MeshInstance3D.new()
		mi.name = name + part[2]
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
