extends Node3D
## Merrow Street, Harrow Point: one downtown street at night after rain, with the Canal Street
## crossing. X across, Z along it (you walk toward -Z), Y up, metres. Everything is drawn into a few
## merged meshes; every size comes from world_scale.gd.

const WS = preload("res://scripts/world_scale.gd")
const Kit = preload("res://scripts/mesh_kit.gd")
const Facades = preload("res://scripts/facades.gd")
const Vehicles = preload("res://scripts/vehicles.gd")

const CROSS_Z := -14.0 # the middle of the cross street
const Z_FAR := -130.0 # the walls run on past the barriers into the haze
const Z_NEAR := 126.0
const PLAY_MIN := -100.0 # the barriers
const PLAY_MAX := 94.0
const PLAY_X := 27.0 # barriers in the cross street
const LAMP_HEAD_X := 8.0 # = LAMP_X in street_light.gdshaderinc
const LAMP_POLE_X := 9.55
const SPILL := Rect2(-48, -132, 96, 264) # = SPILL_RECT in the shader
const SPILL_PX := 3.0 # per metre

var fac := Facades.new()
var rng := RandomNumberGenerator.new()
var mats := {}
var albedo_arr: TextureLayered
var normal_arr: TextureLayered
var body: StaticBody3D
var props: StaticBody3D
var cars: Array = [] # [model, pos, yaw, paint, lights]
var footprints: Array = [] # [pos, dir, length, width] darkened on the ground
var measured := {"vehicles": {}, "lamps": [], "storeys": [], "towers": [], "trees": [], "signals": [], "props": {}, "walls": []}
var club_door := {}
var things := Kit.new() # curbs, vehicles, trees, all that stands about: one mesh for each material
var laundry := {} # its door: pos, normal, right, and `leaf`, the node that swings
var tops: Array = [] # what he can stand on: {at, x, z (its own axes, flat), hw, hl, kind, base, under}
var spill_tex: Texture2D
var _gates: Array = [] # the middle of the barriers at both ends: gate()
var _halo_mm: MultiMesh


func _init() -> void:
	name = "Street"


func build() -> void:
	rng.seed = 77
	fac.rng.seed = 4211
	_materials()
	body = StaticBody3D.new()
	body.name = "Walls"
	body.collision_layer = 1
	add_child(body)
	props = StaticBody3D.new()
	props.name = "Props"
	props.collision_layer = 2
	add_child(props)
	_ground()
	_blocks()
	_towers()
	_vehicles()
	_furniture()
	_barriers()
	_commit(things, "Things")
	_sky()
	_mist()
	_halos()
	_paint_spill()
	for i in 2:
		gate(i, true)


# ---------------------------------------------------------------- materials
func _materials() -> void:
	albedo_arr = load("res://assets/textures/surfaces_albedo.jpg")
	normal_arr = load("res://assets/textures/surfaces_normal.jpg")
	for n in ["city", "ground", "glow", "cards", "tower", "sky", "halo", "mist", "car"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % n)
		m.set_shader_parameter("albedo_arr", albedo_arr)
		m.set_shader_parameter("normal_arr", normal_arr)
		mats[n] = m
	mats.glow.set_shader_parameter("atlas", load("res://assets/textures/glow_atlas.jpg"))
	mats.cards.set_shader_parameter("cards", load("res://assets/textures/cards.png"))
	mats.tower.set_shader_parameter("windows", load("res://assets/textures/tower_windows.png"))


func _commit(k: Kit, n: String) -> void:
	k.commit(self, n, mats.city, mats.glow, mats.cards)


func _wall_box(center: Vector3, size: Vector3, small := false, yaw := 0.0) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = center
	c.rotation.y = yaw
	(props if small else body).add_child(c)


## Height of the ground under a point: the sidewalks are a curb up.
static func ground_y(x: float, z: float) -> float:
	if z > 200.0: # in The Lantern (club.gd): level floors, and a stage
		return 0.9 if z > 327.2 and z < 330.5 and absf(x) < 5.4 else 0.0
	var over_main := absf(x) - WS.ROAD_HALF
	var over_cross := absf(z - CROSS_Z) - WS.ROAD_HALF
	var into := minf(over_main, over_cross)
	return WS.CURB * smoothstep(-0.12, 0.12, into)


# ---------------------------------------------------------------- the ground
func _ground() -> void:
	var b := Kit.Batch.new()
	var add := func(x0: float, x1: float, z0: float, z1: float, y: float, kind: float) -> void:
		var i: int = b.v.size()
		b.v.append_array([Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0)])
		for _j in 4:
			b.n.append(Vector3.UP)
			b.c.append(Color.WHITE)
			b.uv.append(Vector2(kind, 0))
		b.ix.append_array([i, i + 3, i + 2, i, i + 2, i + 1])
	var r := WS.ROAD_HALF
	var c0 := CROSS_Z - r
	var c1 := CROSS_Z + r
	for seg in [[Z_FAR - 24.0, -62.0], [-62.0, c0], [c0, c1], [c1, 40.0], [40.0, Z_NEAR + 24.0]]:
		add.call(-r, r, seg[0], seg[1], 0.0, 0.0)
	add.call(-90.0, -r, c0, c1, 0.0, 0.0)
	add.call(r, 90.0, c0, c1, 0.0, 0.0)
	for s in [-1.0, 1.0]:
		var x0: float = minf(s * r, s * (WS.STREET_HALF + 0.8))
		var x1: float = maxf(s * r, s * (WS.STREET_HALF + 0.8))
		add.call(x0, x1, c1, Z_NEAR + 24.0, WS.CURB, 1.0)
		add.call(x0, x1, Z_FAR - 24.0, c0, WS.CURB, 1.0)
		var y0: float = minf(s * (WS.STREET_HALF + 0.8), s * 90.0)
		var y1: float = maxf(s * (WS.STREET_HALF + 0.8), s * 90.0)
		add.call(y0, y1, c1, c1 + WS.SIDEWALK + 0.8, WS.CURB, 1.0)
		add.call(y0, y1, c0 - WS.SIDEWALK - 0.8, c0, WS.CURB, 1.0)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = b.mesh(false)
	mi.material_override = mats.ground
	mi.layers = 2 # the reflection camera does not see it
	add_child(mi)
	# curbs
	var k := things
	var stone := Color(0.40, 0.39, 0.37)
	for s in [-1.0, 1.0]:
		var out := Vector3(-s, 0, 0)
		for z in [[c1, Z_NEAR + 24.0], [Z_FAR - 24.0, c0]]:
			var o := Vector3(s * r, 0, z[1] if s < 0 else z[0])
			var f := Kit.Frame.new(o, out)
			k.box(f, 0, z[1] - z[0], 0, WS.CURB + 0.004, -0.18, 0.0, stone, Kit.CONCRETE, 0.5, false)
		for zz in [[c1, Vector3(0, 0, -1)], [c0, Vector3(0, 0, 1)]]:
			var n: Vector3 = zz[1]
			var ox: float = (90.0 if s > 0 else -r) if n.z < 0 else (r if s > 0 else -90.0)
			k.box(Kit.Frame.new(Vector3(ox, 0, zz[0]), n), 0, 90.0 - r, 0, WS.CURB + 0.004, -0.18, 0.0, stone, Kit.CONCRETE, 0.5, false)
	# covers and grates in the road
	for p in [Vector3(3.0, 0.006, -9.0), Vector3(-2.4, 0.006, 24.0), Vector3(2.2, 0.006, 58.0), Vector3(-1.5, 0.006, -52.0)]:
		k.tube(p - Vector3.UP * 0.05, p, 0.34, 0.34, 14, Color(0.10, 0.10, 0.10), Kit.RUST, 0.8, true)


# ---------------------------------------------------------------- the buildings
const STYLES := [
	# surf, wall tint, trim tint, window bay, window, cornice
	[Kit.BRICK, Color(0.52, 0.50, 0.50), Color(0.52, 0.48, 0.42), 2.7, Vector2(1.15, 1.95), 1],
	[Kit.STONE, Color(0.66, 0.62, 0.55), Color(0.70, 0.66, 0.58), 3.1, Vector2(1.35, 2.1), 2],
	[Kit.BRICK, Color(0.36, 0.38, 0.40), Color(0.40, 0.38, 0.35), 2.5, Vector2(1.1, 1.85), 1],
	[Kit.CONCRETE, Color(0.62, 0.60, 0.56), Color(0.45, 0.44, 0.42), 2.3, Vector2(1.6, 1.9), 0],
	[Kit.BRICK, Color(0.66, 0.64, 0.60), Color(0.60, 0.55, 0.46), 2.9, Vector2(1.25, 2.05), 2],
	[Kit.STUCCO, Color(0.34, 0.30, 0.26), Color(0.42, 0.38, 0.33), 2.8, Vector2(1.2, 2.0), 1],
	[Kit.STONE, Color(0.50, 0.50, 0.50), Color(0.55, 0.54, 0.50), 2.6, Vector2(1.2, 2.05), 2],
]

## The street fronts: [width, storeys, style, ground bays, options]
const RIGHT_NEAR := [ # from the crossing (z = -1) toward +Z
	[20.0, 9, 1, ["shop:0:0", "shop:0:14", "door:3", "dark:5:9"], {"lit": 0.16, "vert": 0, "vert_u": 19.2}],
	[14.0, 6, 0, ["club", "dark:2:10", "door:1"], {"escape": true, "vert": 3, "vert_u": 13.3}],
	[17.0, 8, 4, ["shop:5:5", "door:2", "dark:1:11", "gate"], {}],
	[12.0, 5, 2, ["dark:3:12", "door:0", "shop:4:4"], {"escape": true}],
	[19.0, 9, 6, ["dark:4:15", "shop:6:6", "door:3", "dark:1:13"], {"vert": 1, "vert_u": 1.0}],
	[15.0, 7, 3, ["gate", "door:1", "dark:0:10"], {}],
	[16.0, 8, 5, ["dark:5:13", "door:2", "dark:2:15"], {"escape": true}],
	[14.0, 6, 1, ["dark:1:9", "door:0", "gate"], {}],
]
const LEFT_NEAR := [
	[18.0, 8, 6, ["shop:1:1", "shop:1:1", "door:0", "dark:3:9"], {"vert": 6, "vert_u": 0.8}],
	[13.0, 6, 2, ["door:2", "shop:6:6", "dark:4:12"], {"escape": true}],
	[21.0, 9, 1, ["dark:0:8", "door:1", "door:1", "dark:5:8", "shop:7:7"], {"lit": 0.20, "vert": 5, "vert_u": 20.2}],
	[14.0, 7, 0, ["dark:1:13", "door:3", "laundry:3:3"], {"escape": true}], # Dove Laundry: its door opens (story)
	[12.0, 5, 5, ["shop:4:4", "door:0"], {}],
	[18.0, 8, 4, ["dark:1:15", "door:2", "gate", "dark:0:10"], {"vert": 4, "vert_u": 17.2}],
	[15.0, 9, 3, ["gate", "door:1", "dark:3:12"], {}],
	[16.0, 6, 0, ["dark:4:9", "door:3", "dark:1:13"], {"escape": true}],
]
const RIGHT_FAR := [ # from the crossing (z = -27) toward -Z
	[19.0, 8, 4, ["dark:1:9", "door:1", "shop:7:7", "shop:7:7"], {"vert": 2, "vert_u": 18.2}],
	[15.0, 9, 3, ["door:0", "dark:3:13", "gate"], {"lit": 0.22}],
	[13.0, 6, 0, ["shop:6:6", "door:2", "dark:2:12"], {"escape": true}],
	[20.0, 7, 6, ["dark:0:15", "door:3", "shop:5:5", "dark:1:10"], {"vert": 7, "vert_u": 1.0}],
	[17.0, 9, 1, ["dark:4:9", "door:1", "dark:5:11", "gate"], {}],
	[19.0, 8, 2, ["gate", "door:2", "dark:0:13", "dark:1:12"], {}],
]
const LEFT_FAR := [
	[21.0, 9, 1, ["shop:5:5", "shop:0:14", "door:1", "door:1", "dark:2:9"], {"lit": 0.18, "vert": 1, "vert_u": 0.8}],
	[14.0, 6, 5, ["dark:3:12", "door:0", "shop:4:4"], {"escape": true}],
	[18.0, 8, 0, ["dark:1:11", "door:3", "gate", "dark:4:15"], {"vert": 0, "vert_u": 17.2}],
	[16.0, 7, 4, ["shop:1:1", "door:2", "dark:0:10"], {}],
	[15.0, 9, 6, ["dark:5:9", "door:1", "gate"], {}],
	[19.0, 8, 3, ["gate", "door:0", "dark:2:13", "dark:4:12"], {}],
]


func _plan(row: Array, flat := false) -> Dictionary:
	var st: Array = STYLES[row[2]]
	var p := {"w": row[0], "storeys": row[1], "surf": st[0], "wall": st[1], "trim": st[2], "bay": st[3], "win": st[4],
		"cornice": st[5], "ground": row[3], "lit": 0.11, "flat": flat}
	p.merge(row[4], true)
	return p


func _blocks() -> void:
	var h := WS.STREET_HALF
	for side in [-1.0, 1.0]:
		var n := Vector3(-side, 0, 0)
		for far in [false, true]:
			var rows: Array = (RIGHT_FAR if far else RIGHT_NEAR) if side > 0 else (LEFT_FAR if far else LEFT_NEAR)
			var z := CROSS_Z + (-h if far else h)
			var k := Kit.new()
			var part := 0
			for i in rows.size():
				var p := _plan(rows[i], absf(z - CROSS_Z) > 92.0)
				var w: float = p.w
				var z0 := z - w if far else z
				var z1 := z if far else z + w
				var f := Kit.Frame.new(Vector3(side * h, 0, z0 if side > 0 else z1), n)
				var top := fac.build(k, f, p)
				_shell(k, f, p, top, i)
				measured.storeys.append(int(p.storeys))
				z = z0 if far else z1
				# split the long blocks so what is behind you is not drawn
				if i % 3 == 2:
					_commit(k, "Block%s%s%d" % ["R" if side > 0 else "L", "Far" if far else "Near", part])
					k = Kit.new()
					part += 1
			_commit(k, "Block%s%s%d" % ["R" if side > 0 else "L", "Far" if far else "Near", part])
			var len := absf(z - (CROSS_Z + (-h if far else h)))
			var mid := (z + CROSS_Z + (-h if far else h)) * 0.5
			_wall_box(Vector3(side * (h + 10.0), 20, mid), Vector3(20, 40, len))
			measured.walls.append(side * h)
		# the cross street's fronts
		var kc := Kit.new()
		for far in [false, true]:
			var nz := Vector3(0, 0, 1.0 if far else -1.0)
			var x := h
			var plans := [[20.0, 8, 4 if far else 1, ["dark:1:9", "gate", "door:1", "dark:0:13"], {}],
				[18.0, 6, 0, ["shop:6:6", "door:2", "dark:3:12", "dark:2:10"], {"escape": true}],
				[24.0, 9, 6, ["dark:4:15", "door:0", "shop:1:1", "dark:1:11"], {}]]
			if (side > 0) != far:
				plans[1] = [18.0, 7, 5, ["dark:5:11", "door:3", "shop:4:4", "gate"], {"vert": 4, "vert_u": 1.0}]
			# the corner building shows its own side to the cross street
			var corner: Array = ((RIGHT_FAR if far else RIGHT_NEAR) if side > 0 else (LEFT_FAR if far else LEFT_NEAR))[0]
			plans[0][1] = corner[1]
			plans[0][2] = corner[2]
			for i in plans.size():
				var p := _plan(plans[i], i == 2)
				var x0 := x
				var x1 := x + float(p.w)
				x = x1
				var a: float = side * x0
				var b: float = side * x1
				var o := Vector3(minf(a, b) if far else maxf(a, b), 0, CROSS_Z + (-h if far else h))
				var f := Kit.Frame.new(o, nz)
				var top := fac.build(kc, f, p)
				_shell(kc, f, p, top, i + 5)
			_wall_box(Vector3(side * (h + 31.0), 20, CROSS_Z + (-(h + 10.0) if far else h + 10.0)), Vector3(62, 40, 20))
		# the end of the cross street
		var pe := _plan([26.0, 9, 3, ["dark:1:9", "door:1", "dark:0:9", "dark:3:9", "gate"], {"lit": 0.2}], true)
		var fe := Kit.Frame.new(Vector3(side * 75.0, 0, CROSS_Z - h if side > 0 else CROSS_Z + h), Vector3(-side, 0, 0))
		var te := fac.build(kc, fe, pe)
		_shell(kc, fe, pe, te, 9)
		_commit(kc, "CrossR" if side > 0 else "CrossL")
	for d in fac.doors:
		if d.kind == "club":
			club_door = d
		elif d.kind == "laundry":
			laundry = d
	# the laundry's door hangs by itself. Its leaf is drawn in the street's own place, like all the rest, and the
	# node only turns it about its hinge.
	fac.leaf.commit(self, "LaundryLeaf", mats.city, mats.glow, mats.cards)
	laundry["leaf"] = [get_node("LaundryLeafSolid"), get_node("LaundryLeafGlow")]
	for n in laundry.leaf: # (from afar one dark doorway is like another)
		n.visibility_range_end = 48.0


## Opens the laundry's door inwards by that angle (radians; 0: shut).
func open_laundry(a: float) -> void:
	var hinge: Vector3 = laundry.pos + laundry.right * WS.DOOR_W * 0.5 - laundry.normal * 0.55
	var t := Transform3D(Basis(Vector3.UP, -a), hinge) * Transform3D(Basis(), -hinge)
	for n in laundry.leaf:
		n.transform = t


## Which street lamps burn: every one with z below `out_to` is out, the pair at `at` burns at `power`; `blackout`
## 0..1 darkens the windows over the street and the high-rises. Without arguments all is as usual.
static func lamps(out_to := -999.0, at := 999.0, power := 1.0, blackout := 0.0) -> void:
	RenderingServer.global_shader_parameter_set("lamps", Vector4(out_to, at, power, blackout))


## Party walls, roof and what stands on it.
func _shell(k: Kit, f: Kit.Frame, p: Dictionary, top: float, i: int) -> void:
	var w: float = p.w
	var deep := 16.0
	var dim: Color = p.wall * 0.8
	dim.a = 0.9
	k.quad(f.at(0, 0, -deep), f.at(0, 0, 0), f.at(0, top, 0), f.at(0, top, -deep), dim, Kit.BRICK)
	k.quad(f.at(w, 0, 0), f.at(w, 0, -deep), f.at(w, top, -deep), f.at(w, top, 0), dim, Kit.BRICK)
	k.quad(f.at(0, top, 0), f.at(w, top, 0), f.at(w, top, -deep), f.at(0, top, -deep), Color(0.3, 0.3, 0.3), Kit.ASPHALT, 0.6)
	var kind := i % 3
	if kind == 0: # a timber water tank on legs
		var c := f.at(w * 0.35, top, -6.0)
		var wood := Color(0.42, 0.36, 0.30)
		for a in 4:
			var q := c + Vector3(1.2 if a % 2 else -1.2, 0, 1.2 if a < 2 else -1.2)
			k.bar(q, q + Vector3.UP * 3.0, 0.16, Color(0.06, 0.055, 0.05))
		k.tube(c + Vector3.UP * 3.0, c + Vector3.UP * 6.4, 1.85, 1.75, 12, wood, Kit.PLANKS, 0.4)
		k.tube(c + Vector3.UP * 6.4, c + Vector3.UP * 7.7, 1.98, 0.05, 12, Color(0.16, 0.15, 0.14), Kit.PAINT, 0.4)
	elif kind == 1: # stair head and vents
		k.box(Kit.Frame.new(f.at(w * 0.55, top, -5.0), f.n), 0, 3.2, 0, 2.7, -3.0, 0, Color(0.6, 0.55, 0.5), Kit.BRICK)
		k.tube(f.at(w * 0.2, top, -3.0), f.at(w * 0.2, top + 2.2, -3.0), 0.3, 0.3, 8, Color(0.2, 0.2, 0.2), Kit.PAINT)
	else: # an aerial
		var c := f.at(w * 0.7, top, -4.0)
		k.bar(c, c + Vector3.UP * 5.5, 0.07, Color(0.05, 0.05, 0.05))
		for t in 4:
			k.bar(c + Vector3(-0.8, 3.6 + t * 0.5, 0), c + Vector3(0.8, 3.6 + t * 0.5, 0), 0.04, Color(0.05, 0.05, 0.05))


# ---------------------------------------------------------------- the high-rises
## [x, z, width, depth, height]
const TOWERS := [
	[-2.0, -186.0, 40.0, 30.0, 190.0], # closes the street ahead
	[-46.0, -168.0, 30.0, 30.0, 128.0], [40.0, -176.0, 26.0, 28.0, 150.0], [66.0, -140.0, 30.0, 26.0, 104.0],
	[-74.0, -120.0, 34.0, 26.0, 160.0], [48.0, -92.0, 24.0, 26.0, 118.0], [-48.0, -66.0, 24.0, 24.0, 96.0],
	[-96.0, -190.0, 36.0, 30.0, 215.0], [92.0, -210.0, 36.0, 30.0, 200.0],
	[-30.0, -250.0, 34.0, 30.0, 170.0], [26.0, -262.0, 30.0, 30.0, 220.0],
	[56.0, 44.0, 26.0, 28.0, 110.0], [-58.0, 52.0, 28.0, 26.0, 132.0],
	[4.0, 178.0, 44.0, 30.0, 170.0], [-48.0, 160.0, 28.0, 28.0, 120.0], [50.0, 168.0, 28.0, 28.0, 140.0],
	[118.0, -14.0, 30.0, 40.0, 150.0], [-120.0, -16.0, 30.0, 40.0, 172.0], [128.0, 60.0, 30.0, 30.0, 105.0], [-130.0, -84.0, 30.0, 30.0, 120.0],
]


func _towers() -> void:
	var b := Kit.Batch.new()
	for t in TOWERS:
		var h: float = t[4]
		measured.towers.append(h)
		var tint := Color(1, 0.95, 0.88).lerp(Color(0.8, 0.9, 1.0), rng.randf())
		var lit := rng.randf_range(0.55, 1.0)
		var steps := 3 if h > 140.0 else 2
		var y := 0.0
		var w: float = t[2]
		var d: float = t[3]
		for s in steps:
			var y1: float = h * [0.55, 0.85, 1.0][s] if steps == 3 else h * [0.8, 1.0][s]
			_tower_box(b, Vector3(t[0], y, t[1]), w, d, y1 - y, tint, lit)
			y = y1
			w *= 0.74
			d *= 0.74
		for s in [-1.0, 1.0]:
			fac.halos.append([Vector3(t[0] + s * w * 0.6, h + 1.0, t[1]), Color(1.0, 0.06, 0.03) * 0.9, 7.0])
	var mi := MeshInstance3D.new()
	mi.name = "Towers"
	mi.mesh = b.mesh(false)
	mi.material_override = mats.tower
	add_child(mi)


func _tower_box(b: Kit.Batch, c: Vector3, w: float, d: float, h: float, tint: Color, lit: float) -> void:
	var ju := rng.randi() % 32
	var jv := rng.randi() % 64
	for s in 5:
		var n: Vector3 = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT, Vector3.UP][s]
		var i := b.v.size()
		if s == 4:
			b.v.append_array([c + Vector3(-w / 2, h, d / 2), c + Vector3(w / 2, h, d / 2), c + Vector3(w / 2, h, -d / 2), c + Vector3(-w / 2, h, -d / 2)])
		else:
			var r := Vector3.UP.cross(n)
			var half := (w if s % 2 == 0 else d) * 0.5
			var o := c + n * (d if s % 2 == 0 else w) * 0.5
			b.v.append_array([o - r * half, o + r * half, o + r * half + Vector3.UP * h, o - r * half + Vector3.UP * h])
		var cols := roundf((w if s % 2 == 0 else d) / 3.2)
		var rows := roundf(h / 3.6)
		var u0 := float(ju + s * 7)
		b.uv.append_array([Vector2(u0, jv + rows), Vector2(u0 + cols, jv + rows), Vector2(u0 + cols, jv), Vector2(u0, jv)])
		for _j in 4:
			b.n.append(n)
			b.c.append(Color(tint.r, tint.g, tint.b, 0.0 if s == 4 else lit))
		b.ix.append_array([i, i + 3, i + 2, i, i + 2, i + 1])


# ---------------------------------------------------------------- vehicles
const N := Vector3(0, 0, -1) # driving away from you
const S := Vector3(0, 0, 1)


## The height of whatever carries a foot at (x, z), not looking at anything higher than `below`: the street, a
## bonnet, a roof, a wall (Vehicles.TOPS has their shapes).
func top_y(x: float, z: float, below := 99.0) -> float:
	var y := ground_y(x, z)
	for t in tops:
		var dx: float = x - t.at.x
		var dz: float = z - t.at.z
		if absf(dx) > t.far or absf(dz) > t.far:
			continue
		var u := absf(dx * t.x.x + dz * t.x.y)
		var v: float = dx * t.z.x + dz * t.z.y
		if u > t.hw or absf(v) > t.hl:
			continue
		var h: float = t.base + Vehicles.top_of(t.kind, u, v)
		if h <= below and h > y:
			y = h
	return y


## Which of `tops` carries him at a height, or an empty one on the street.
func top_kind(x: float, z: float, y: float) -> String:
	if y < ground_y(x, z) + 0.2:
		return ""
	for t in tops:
		var d := Vector2(x - t.at.x, z - t.at.z)
		if absf(d.dot(t.x)) <= t.hw + 0.1 and absf(d.dot(t.z)) <= t.hl + 0.1 and y < t.base + 3.7:
			return t.kind
	return ""


## The underside of a roof over (x, z) for someone whose feet are at y.
func under_y(x: float, z: float, y: float) -> float:
	for t in tops:
		if t.under > 0.0 and y < t.base + t.under and absf(x - t.at.x) < t.hw + 0.15 and absf(z - t.at.z) < t.hl + 0.15:
			return t.base + t.under
	return 99.0


func _top(kind: String, pos: Vector3, dir: Vector3, size: Vector2, under := 0.0) -> void:
	var f := Vector2(dir.x, dir.z).normalized()
	tops.append({"kind": kind, "at": pos, "z": f, "x": Vector2(f.y, -f.x), "hw": size.x * 0.5, "hl": size.y * 0.5, "far": size.length() * 0.5, "base": pos.y, "under": under})


func _vehicles() -> void:
	var k := things
	var park := WS.ROAD_HALF - 1.12
	var bus_pos := Vector3(-park - 0.0, 0, 12.5)
	Vehicles.bus(k, fac, bus_pos, S)
	_solid_vehicle("bus", bus_pos, S, WS.CITY_BUS)
	var truck_pos := Vector3(park, 0, 1.6)
	Vehicles.box_truck(k, fac, truck_pos, N)
	_solid_vehicle("box_truck", truck_pos, N, WS.BOX_TRUCK)
	# [pickup?, x, z, direction, turn, paint, lights]; what stands or drives in the lanes is traffic.gd's
	var red := Color(0.20, 0.025, 0.02)
	var navy := Color(0.025, 0.04, 0.09)
	var grey := Color(0.16, 0.16, 0.16)
	var tan := Color(0.24, 0.19, 0.12)
	var black := Color(0.025, 0.025, 0.028)
	var teal := Color(0.03, 0.11, 0.11)
	var white := Color(0.36, 0.35, 0.32)
	for c in [
		[true, park, 47.0, N, 0.0, teal, ""], [false, park, 32.5, N, 0.02, tan, ""], [false, park, 59.0, N, 0.0, red, ""],
		[false, park, 72.0, N, -0.02, black, ""], [false, park, -35.0, N, 0.0, white, ""], [true, park, -49.0, N, 0.0, navy, ""],
		[false, park, -64.0, N, 0.0, teal, ""], [false, -park, 36.0, S, 0.0, navy, ""], [false, -park, 47.5, S, -0.02, white, ""],
		[true, -park, 61.0, S, 0.0, black, ""], [false, -park, 76.0, S, 0.0, teal, ""], [false, -park, -34.0, S, 0.0, red, ""],
		[true, -park, -46.0, S, 0.02, grey, ""], [false, -park, -60.0, S, 0.0, black, ""], [false, -19.0, CROSS_Z + 5.0, Vector3(1, 0, 0), 0.1, grey, "both"],
	]:
		var pick: bool = c[0]
		var size: Vector3 = WS.PICKUP if pick else WS.SEDAN
		var dir: Vector3 = (c[3] as Vector3).rotated(Vector3.UP, c[4])
		var pos := Vector3(c[1], 0, c[2])
		cars.append([pick, pos, atan2(dir.x, dir.z), c[5]])
		if c[6] != "":
			Vehicles.car_lights(k, fac, pos, dir, size, pick, c[6])
		_solid_vehicle("pickup" if pick else "sedan", pos, dir, size)
	for pick in [false, true]:
		var nm := "pickup70" if pick else "sedan70"
		var mesh: Mesh = load("res://assets/vehicles/%s.res" % nm)
		var bb := mesh.get_aabb()
		var want: Vector3 = WS.PICKUP if pick else WS.SEDAN
		var scl := Vector3(want.y / bb.size.x, want.z / bb.size.y, want.x / bb.size.z)
		var mat: ShaderMaterial = mats.car.duplicate()
		for t in ["albedo", "normal", "orm"]:
			mat.set_shader_parameter(t + "_tex", load("res://assets/vehicles/%s_%s.jpg" % [nm, t]))
		mats[nm] = mat
		# one batch per stretch of street, so a stretch behind the camera or far off costs little
		for zone in [[10.0, 999.0], [-45.0, 10.0], [-999.0, -45.0]]:
			var mine := cars.filter(func(c): return c[0] == pick and c[1].z >= zone[0] and c[1].z < zone[1])
			if mine.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = mine.size()
			for i in mine.size():
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, mine[i][2]) * Basis.from_scale(scl), mine[i][1]))
				mm.set_instance_color(i, mine[i][3])
			var mi := MultiMeshInstance3D.new()
			mi.name = nm
			mi.multimesh = mm
			mi.material_override = mat
			add_child(mi)


func _solid_vehicle(kind: String, pos: Vector3, dir: Vector3, size: Vector3) -> void:
	for hull in Vehicles.SOLID[kind]: # (stepped like the thing itself, so that he and a bullet can pass over a bonnet)
		var c := CollisionShape3D.new()
		var s := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for p in hull: # [along, up, half the width there]
			pts.append(Vector3(p[2], p[1], p[0]))
			pts.append(Vector3(-p[2], p[1], p[0]))
		s.points = pts
		c.shape = s
		c.position = pos
		c.rotation.y = atan2(dir.x, dir.z)
		body.add_child(c)
	_top(kind, pos, dir, Vector2(size.y, size.x))
	footprints.append([pos, dir, size.x, size.y])
	if not measured.vehicles.has(kind):
		measured.vehicles[kind] = []
	measured.vehicles[kind].append(pos)


# ---------------------------------------------------------------- street furniture
func _furniture() -> void:
	for part in [[Z_FAR + 14.0, -28.0], [-27.9, 44.0], [44.1, Z_NEAR]]:
		var k := Kit.new()
		for i in range(-4, 5):
			var z := i * WS.LAMP_GAP
			if z >= part[0] and z <= part[1]:
				for s in [-1.0, 1.0]:
					_lamp(k, s, z)
		_commit(k, "Lamps%d" % int(part[1]))
	var k := things
	_signal(k, Vector3(9.9, WS.CURB, CROSS_Z - 10.2), Vector3(-1, 0, 0), S, 2, "MERROW")
	_signal(k, Vector3(-9.9, WS.CURB, CROSS_Z + 10.2), Vector3(1, 0, 0), N, 2, "MERROW")
	_signal(k, Vector3(-10.2, WS.CURB, CROSS_Z - 9.9), Vector3(0, 0, 1), Vector3(1, 0, 0), 0, "CANAL")
	_signal(k, Vector3(10.2, WS.CURB, CROSS_Z + 9.9), Vector3(0, 0, -1), Vector3(-1, 0, 0), 0, "CANAL")
	for p in [[9.62, 21.0], [-9.62, 31.0], [9.62, -44.0], [-9.62, -70.0], [9.62, 66.0]]:
		_hydrant(k, Vector3(p[0], WS.CURB, p[1]))
	for p in [[9.95, 38.6, -1.0], [-9.95, 20.35, 1.0], [-9.95, -31.0, 1.0]]:
		_mailbox(k, Vector3(p[0], WS.CURB, p[1]), Vector3(p[2], 0, 0))
	for p in [[9.8, 26.2], [-9.8, 3.4], [-9.8, 41.0], [9.8, -29.6], [-9.8, -54.0], [9.8, 54.5]]:
		_bin(k, Vector3(p[0], WS.CURB, p[1]))
	for p in [[12.3, 34.6], [12.2, 35.4], [-12.3, 26.4], [-12.2, -47.0]]:
		_bags(k, Vector3(p[0], WS.CURB, p[1]))
	_shelter(k, Vector3(-10.6, WS.CURB, 17.6))
	var kt := things
	for p in [[9.95, 34.8, 8.6], [-9.95, 28.2 + 9.0, 9.4], [9.95, 63.0, 9.0], [-9.95, 67.0, 8.2], [9.95, 10.4 + 5.2, 7.4],
			[-9.95, -39.5, 9.2], [9.95, -40.5, 8.4], [9.95, -70.0, 9.6], [-9.95, -76.0, 8.0], [9.95, 84.0, 9.0]]:
		_tree(kt, Vector3(p[0], WS.CURB, p[1]), p[2])


func _lamp(k: Kit, s: float, z: float) -> void:
	var iron := Color(0.035, 0.045, 0.04)
	var base := Vector3(s * LAMP_POLE_X, WS.CURB, z)
	var top := WS.LAMP_H
	k.tube(base, base + Vector3.UP * 0.9, 0.17, 0.13, 8, iron, Kit.PAINT, 0.6)
	k.tube(base + Vector3.UP * 0.9, Vector3(base.x, top - 0.5, z), 0.10, 0.065, 8, iron, Kit.PAINT, 0.6)
	# a curved arm out over the road
	var prev := Vector3(base.x, top - 0.5, z)
	for i in range(1, 6):
		var a := PI * 0.5 * i / 5.0
		var q := Vector3(base.x - s * (LAMP_POLE_X - LAMP_HEAD_X - 0.25) * (1.0 - cos(a)), top - 0.5 + 0.42 * sin(a), z)
		k.bar(prev, q, 0.08, iron)
		prev = q
	var head := Vector3(s * LAMP_HEAD_X, top - 0.1, z)
	k.tube(head + Vector3.UP * 0.1, head - Vector3.UP * 0.10, 0.08, 0.30, 10, iron, Kit.PAINT, 0.6)
	var y := head.y - 0.11
	k.lit(Vector3(head.x - 0.22, y, z - 0.22), Vector3(head.x + 0.22, y, z - 0.22), Vector3(head.x + 0.22, y, z + 0.22), Vector3(head.x - 0.22, y, z + 0.22), Facades.flat_px(4), Color.WHITE, 8.0)
	# the globe under the hood
	for a in 6:
		var r0 := Vector3(cos(TAU * a / 6.0), 0, sin(TAU * a / 6.0)) * 0.17
		var r1 := Vector3(cos(TAU * (a + 1) / 6.0), 0, sin(TAU * (a + 1) / 6.0)) * 0.17
		var c := Vector3(head.x, y, z)
		var dn := Vector3.DOWN * 0.24
		k.lit(c + r1 * 0.6 + dn, c + r0 * 0.6 + dn, c + r0, c + r1, Facades.flat_px(4), Color.WHITE, 8.0)
	fac.halos.append([Vector3(head.x, y - 0.12, z), Color(1.0, 0.74, 0.44) * 0.62, 6.5])
	_wall_box(base + Vector3.UP * 4.0, Vector3(0.36, 8.0, 0.36), true)
	measured.lamps.append(top)


func _signal(k: Kit, base: Vector3, arm: Vector3, face: Vector3, state: int, road: String) -> void:
	var iron := Color(0.05, 0.055, 0.05)
	var y := WS.SIGNAL_CLEAR + 1.35
	var long := 8.6
	k.tube(base, base + Vector3.UP * (y + 0.5), 0.15, 0.10, 8, iron, Kit.PAINT, 0.6)
	k.tube(Vector3(base.x, y, base.z), Vector3(base.x, y + 0.25, base.z) + arm * long, 0.08, 0.045, 6, iron, Kit.PAINT, 0.6)
	for at in [4.4, 8.2]:
		var c: Vector3 = Vector3(base.x, y + 0.1 + 0.02 * at - 0.62, base.z) + arm * at + face * 0.14
		var f := Kit.Frame.new(c, face)
		k.box(f, -0.2, 0.2, -0.55, 0.55, -0.16, 0.06, Color(0.16, 0.12, 0.02), Kit.PAINT, 0.5, true, true)
		k.rect(f, -0.34, 0.34, -0.7, 0.7, -0.05, Color(0.02, 0.02, 0.02), Kit.PAINT, 0.3)
		k.quad(f.at(0.34, -0.7, -0.06), f.at(-0.34, -0.7, -0.06), f.at(-0.34, 0.7, -0.06), f.at(0.34, 0.7, -0.06), Color(0.02, 0.02, 0.02), Kit.PAINT, 0.3)
		for l in 3:
			var on: bool = l == state
			var vy := 0.36 - 0.36 * l
			k.lit_rect(f, -0.14, 0.14, vy - 0.14, vy + 0.14, 0.07, Rect2(512 + 64 * l, 1984, 64, 64), Color.WHITE, 3.6 if on else 0.05)
			if on:
				var col: Color = [Color(1, 0.08, 0.04), Color(1, 0.6, 0.1), Color(0.15, 1.0, 0.5)][l]
				fac.halos.append([f.at(0, vy, 0.12), col * 0.55, 2.8])
		measured.signals.append(c.y - 0.7)
	# street name, and the walk signal low on the pole
	var fs := Kit.Frame.new(Vector3(base.x, y + 0.22, base.z) + arm * 1.7 + face * 0.1, face)
	k.lit_rect(fs, -0.75, 0.75, -0.62, -0.25, 0, Rect2(384 if road == "MERROW" else 640, 1920, 256, 64), Color.WHITE, 0.45)
	var fw := Kit.Frame.new(Vector3(base.x, 2.6, base.z) + face * 0.14, face)
	k.box(fw, -0.2, 0.2, -0.2, 0.2, -0.05, 0.08, Color(0.04, 0.04, 0.04), Kit.PAINT)
	k.lit_rect(fw, -0.15, 0.15, -0.15, 0.15, 0.09, Rect2(704, 1984, 64, 64), Color.WHITE, 2.0)
	var spot := Vector3(base.x, 0, base.z) + arm * 6.0 + face * 3.0
	fac.lights.append([spot, ([Color(1, 0.08, 0.04), Color(1, 0.6, 0.1), Color(0.15, 1.0, 0.5)][state] as Color) * 0.22, 7.0])
	_wall_box(base + Vector3.UP * 4.0, Vector3(0.36, 8.0, 0.36), true)


func _hydrant(k: Kit, p: Vector3) -> void:
	var c := Color(0.30, 0.035, 0.025)
	var h := WS.HYDRANT_H
	k.tube(p, p + Vector3.UP * 0.05, 0.17, 0.17, 10, c, Kit.PAINT, 0.6, true)
	k.tube(p + Vector3.UP * 0.05, p + Vector3.UP * (h - 0.2), 0.11, 0.105, 10, c, Kit.PAINT, 0.7)
	k.tube(p + Vector3.UP * (h - 0.2), p + Vector3.UP * (h - 0.05), 0.135, 0.07, 10, c, Kit.PAINT, 0.7, true)
	k.tube(p + Vector3.UP * (h - 0.05), p + Vector3.UP * h, 0.03, 0.03, 6, c, Kit.PAINT, 0.7, true)
	k.tube(p + Vector3(-0.18, h * 0.6, 0), p + Vector3(0.18, h * 0.6, 0), 0.05, 0.05, 8, c, Kit.PAINT, 0.7, true)
	k.tube(p + Vector3(0, h * 0.55, 0), p + Vector3(0, h * 0.55, 0.2), 0.065, 0.065, 8, c, Kit.PAINT, 0.7, true)
	_wall_box(p + Vector3.UP * 0.4, Vector3(0.36, 0.8, 0.36), true)
	_top("hydrant", p, S, Vector2(0.36, 0.36))
	measured.props["hydrant"] = h


func _mailbox(k: Kit, p: Vector3, out: Vector3) -> void:
	var c := Color(0.02, 0.05, 0.14)
	var f := Kit.Frame.new(p - out * 0.0, out)
	var h := WS.MAILBOX_H
	for u in [-0.22, 0.22]:
		for d in [-0.45, -0.05]:
			k.bar(f.at(u, 0, d), f.at(u, 0.2, d), 0.05, c)
	k.box(f, -0.27, 0.27, 0.18, h - 0.26, -0.5, 0, c, Kit.PAINT, 0.7, true, true)
	var prev := Vector2(0, h - 0.26)
	for i in range(1, 7):
		var a := PI * i / 6.0
		var q := Vector2(-0.25 + 0.25 * cos(a), h - 0.26 + 0.26 * sin(a))
		k.quad(f.at(-0.27, prev.y, prev.x), f.at(0.27, prev.y, prev.x), f.at(0.27, q.y, q.x), f.at(-0.27, q.y, q.x), c, Kit.PAINT, 0.7)
		k.quad(f.at(0.27, h - 0.26, -0.25), f.at(0.27, h - 0.26, -0.25), f.at(0.27, q.y, q.x), f.at(0.27, prev.y, prev.x), c, Kit.PAINT, 0.7)
		k.quad(f.at(-0.27, h - 0.26, -0.25), f.at(-0.27, h - 0.26, -0.25), f.at(-0.27, prev.y, prev.x), f.at(-0.27, q.y, q.x), c, Kit.PAINT, 0.7)
		prev = q
	_wall_box(p - out * 0.25 + Vector3.UP * 0.6, Vector3(0.5, 1.2, 0.54), true)
	_top("mailbox", p - out * 0.25, out, Vector2(0.56, 0.52))
	measured.props["mailbox"] = h


func _bin(k: Kit, p: Vector3) -> void:
	var c := Color(0.04, 0.06, 0.05)
	var h := WS.BIN_H
	k.tube(p + Vector3.UP * 0.04, p + Vector3.UP * (h - 0.06), 0.25, 0.32, 12, c, Kit.PAINT, 0.5)
	k.tube(p + Vector3.UP * (h - 0.06), p + Vector3.UP * h, 0.35, 0.35, 12, c * 1.6, Kit.PAINT, 0.7)
	k.tube(p + Vector3.UP * (h - 0.12), p + Vector3.UP * (h - 0.11), 0.3, 0.3, 12, Color(0.05, 0.05, 0.05), Kit.PAINT, 0.2, true)
	for a in 12:
		var d := Vector3(cos(TAU * a / 12.0), 0, sin(TAU * a / 12.0))
		k.bar(p + d * 0.27 + Vector3.UP * 0.06, p + d * 0.34 + Vector3.UP * (h - 0.06), 0.022, c * 1.8)
	_wall_box(p + Vector3.UP * 0.5, Vector3(0.6, 1.0, 0.6), true)
	_top("bin", p, S, Vector2(0.66, 0.66))
	measured.props["bin"] = h


func _bags(k: Kit, p: Vector3) -> void:
	for i in 3:
		var c := p + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.45, 0.45))
		var r := rng.randf_range(0.26, 0.36)
		var t := Color(0.022, 0.022, 0.026)
		k.tube(c, c + Vector3.UP * r * 0.6, r * 0.8, r, 9, t, Kit.PAINT, 0.85)
		k.tube(c + Vector3.UP * r * 0.6, c + Vector3.UP * r * 1.35, r, r * 0.3, 9, t, Kit.PAINT, 0.85)
		k.tube(c + Vector3.UP * r * 1.35, c + Vector3.UP * r * 1.75, r * 0.12, r * 0.28, 7, t, Kit.PAINT, 0.85, true)


## The bus shelter: glass, a bench and a lit poster.
func _shelter(k: Kit, p: Vector3) -> void:
	var iron := Color(0.05, 0.05, 0.052)
	var f := Kit.Frame.new(p + Vector3(-0.7, 0, 1.9), Vector3(1, 0, 0)) # back wall on the building side
	for u in [0.0, 1.9, 3.8]:
		k.bar(f.at(u, 0, 0), f.at(u, 2.4, 0), 0.07, iron)
		k.bar(f.at(u, 2.45, -0.1), f.at(u, 2.55, 1.45), 0.06, iron)
	k.box(f, -0.1, 3.9, 2.42, 2.52, -0.15, 1.5, iron, Kit.PAINT, 0.6)
	k.lit(f.at(0.2, 2.41, 0.5), f.at(3.6, 2.41, 0.5), f.at(3.6, 2.41, 0.62), f.at(0.2, 2.41, 0.62), Facades.flat_px(5), Color.WHITE, 4.0)
	k.box(f, 0.3, 2.6, 0.42, 0.5, 0.1, 0.5, Color(0.5, 0.45, 0.4), Kit.PLANKS, 0.5)
	for u in [0.5, 2.4]:
		k.bar(f.at(u, 0, 0.3), f.at(u, 0.42, 0.3), 0.06, iron)
	# the poster panel closes the far end
	var g := Kit.Frame.new(f.at(3.86, 0, 0.1), Vector3(0, 0, 1))
	k.box(g, 0, 1.2, 0.3, 2.2, -0.12, 0, iron, Kit.PAINT, 0.6, true, true)
	k.lit_rect(g, 0.06, 1.14, 0.38, 2.12, 0.01, Rect2(1536 + 20, 1792, 150, 256), Color.WHITE, 1.3)
	fac.lights.append([p + Vector3(0.3, 0, 0), Color(0.8, 0.95, 1.0) * 0.42, 3.8])
	_wall_box(p + Vector3(-0.7, 1.2, 0), Vector3(0.12, 2.4, 3.9), true)
	_wall_box(p + Vector3(0.0, 1.2, -1.95), Vector3(1.3, 2.4, 0.14), true)
	_top("shelter", p + Vector3(-0.025, 0, 0), S, Vector2(1.65, 4.0), 2.42)


func _tree(k: Kit, p: Vector3, h: float) -> void:
	measured.trees.append(h)
	var bark := Color(0.55, 0.47, 0.40)
	var lean := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
	var fork := p + Vector3.UP * h * 0.36 + lean
	k.tube(p, p + Vector3.UP * 0.25, 0.24, 0.17, 8, bark, Kit.PLANKS, 0.4)
	k.tube(p + Vector3.UP * 0.25, fork, 0.17, 0.12, 8, bark, Kit.PLANKS, 0.4)
	var tips: Array = []
	var arms := 6
	for i in arms:
		var a := TAU * i / arms + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var mid := fork + out * h * 0.13 + Vector3.UP * h * rng.randf_range(0.14, 0.24)
		k.tube(fork, mid, 0.085, 0.05, 6, bark, Kit.PLANKS, 0.4)
		for j in 2:
			var tip := mid + out.rotated(Vector3.UP, (j - 0.5) * 1.1) * h * rng.randf_range(0.10, 0.20) + Vector3.UP * h * rng.randf_range(0.08, 0.26)
			k.tube(mid, tip, 0.045, 0.012, 5, bark, Kit.PLANKS, 0.4)
			tips.append(tip)
			tips.append(mid.lerp(tip, 0.55))
	tips.append(fork + Vector3.UP * h * 0.5)
	k.tube(fork, tips[-1], 0.08, 0.02, 6, bark, Kit.PLANKS, 0.4)
	var c := p + Vector3.UP * h * 0.68
	for t: Vector3 in tips:
		for j in 3:
			var at := t + Vector3(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.5, 0.4), rng.randf_range(-0.55, 0.55))
			var sz := h * rng.randf_range(0.07, 0.135)
			at.y = minf(at.y, p.y + h - sz * 0.8)
			var bs := Basis.from_euler(Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))
			var x := bs.x * sz
			var y := bs.y * sz
			var g := rng.randf_range(0.7, 1.15)
			k.card(at - x - y, at + x - y, at + x + y, at - x + y, Kit.LEAVES, Color(g, g * 0.95, g * 0.8), 1.0, (at - c).normalized())
	# the iron grate
	k.box(Kit.Frame.new(p + Vector3(-0.7, 0, 0.7), S), 0, 1.4, 0, 0.012, -1.4, 0, Color(0.08, 0.08, 0.08), Kit.PAINT, 0.7, false)
	_wall_box(p + Vector3.UP * 3.0, Vector3(0.4, 6.0, 0.4), true)


# ---------------------------------------------------------------- the ends of the walkable street
func _barriers() -> void:
	var k := things
	for e in [[PLAY_MIN, S], [PLAY_MAX, N]]:
		var n: Vector3 = e[1]
		var f := Kit.Frame.new(Vector3(-13.0 if n.z > 0 else 13.0, 0, e[0]), n)
		_barrier_line(k, f, WS.STREET_W, [0, 1, 6, 7])
		_wall_box(Vector3(0, 6.0, e[0]) - n * 0.80, Vector3(WS.STREET_W, 12.0, 1.0))
		for s in [-1.0, 1.0]:
			_wall_box(Vector3(s * 9.75, 0.425, e[0] + n.z * 0.02), Vector3(6.5, 0.85, 0.32))
			_top("barrier", Vector3(s * 9.75, 0, e[0]), n, Vector2(6.5, 0.8))
		# across the four lanes it can be opened for the traffic (gate())
		var g := Kit.new()
		var first := fac.halos.size()
		_barrier_line(g, f, WS.STREET_W, [2, 3, 4, 5])
		var hold := Node3D.new()
		hold.name = "GateNorth" if n.z > 0 else "GateSouth"
		add_child(hold)
		g.commit(hold, "Gate", mats.city, mats.glow, mats.cards)
		_wall_box(Vector3(0, 0.425, e[0] + n.z * 0.02), Vector3(13.0, 0.85, 0.32))
		_top("barrier", Vector3(0, 0, e[0]), n, Vector2(13.0, 0.8))
		_gates.append({"node": hold, "shape": body.get_child(-1), "top": tops.pop_back(), "halos": range(first, fac.halos.size()), "open": true})
	for s in [-1.0, 1.0]:
		var n := Vector3(-s, 0, 0)
		var f := Kit.Frame.new(Vector3(s * PLAY_X, 0, CROSS_Z - 13.0 if s > 0 else CROSS_Z + 13.0), n)
		_barrier_line(k, f, WS.STREET_W)
		_fence(Vector3(s * PLAY_X, 0, CROSS_Z), n)


## The way out of the street at its north end (0) or south end (1), for cars only: he never passes, open or shut.
func gate(end: int, open: bool) -> void:
	var g: Dictionary = _gates[end]
	g.open = open
	g.node.visible = not open
	g.shape.disabled = open
	tops.erase(g.top)
	if not open:
		tops.append(g.top)
	for i in g.halos:
		_halo_mm.set_instance_custom_data(i, Color(0.0 if open else fac.halos[i][2], 0, 0, 0))


## The low concrete can be stood on; the fence behind it cannot be passed at any height.
func _fence(at: Vector3, n: Vector3) -> void:
	var yaw := atan2(n.x, n.z)
	_wall_box(at + Vector3.UP * 0.425 + n * 0.02, Vector3(WS.STREET_W, 0.85, 0.32), false, yaw)
	_wall_box(at + Vector3.UP * 6.0 - n * 0.80, Vector3(WS.STREET_W, 12.0, 1.0), false, yaw)
	_top("barrier", at, n, Vector2(WS.STREET_W, 0.8))


func _barrier_line(k: Kit, f: Kit.Frame, w: float, parts := range(8)) -> void:
	var con := Color(0.75, 0.73, 0.70)
	var n := 8
	for i: int in parts:
		var u0 := w * i / n + 0.05
		var u1 := w * (i + 1) / n - 0.05
		var up := WS.CURB if u1 < 4.2 or u0 > w - 4.2 else 0.0
		for q in [[0.0, 0.3, 0.32, 0.12], [0.3, 0.85, 0.12, 0.08]]: # a concrete road barrier
			k.quad(f.at(u0, up + q[0], q[2]), f.at(u1, up + q[0], q[2]), f.at(u1, up + q[1], q[3]), f.at(u0, up + q[1], q[3]), con, Kit.CONCRETE, 0.5)
		k.quad(f.at(u0, up + 0.85, 0.08), f.at(u1, up + 0.85, 0.08), f.at(u1, up + 0.85, -0.08), f.at(u0, up + 0.85, -0.08), con, Kit.CONCRETE, 0.5)
		k.bar(f.at(u0, up, -0.35), f.at(u0, up + 3.0, -0.35), 0.06, Color(0.3, 0.3, 0.3))
		k.rail(f.at(u0, up + 0.1, -0.35), f.at(u1, up + 0.1, -0.35), 2.9, Color(0.4, 0.4, 0.4), Kit.CHAIN, 3.2)
		if i % 2 == 1:
			k.lit_rect(f, u0 + 0.6, u1 - 0.6, up + 1.35, up + 1.85, -0.28, Rect2(768, 1984, 256, 64), Color.WHITE, 0.30)
			var l := f.at((u0 + u1) * 0.5, up + 0.98, 0)
			k.lit_rect(Kit.Frame.new(l, f.n), -0.09, 0.09, -0.1, 0.1, 0.05, Facades.flat_px(2), Color.WHITE, 5.0)
			fac.halos.append([l + f.n * 0.1, Color(1.0, 0.5, 0.1) * 0.5, 2.2])
			if parts.size() != 4 or not 3 in parts: # (what is painted on the road cannot be put out)
				fac.lights.append([l + f.n * 1.0, Color(1.0, 0.5, 0.1) * 0.35, 3.0])


# ---------------------------------------------------------------- air
func _sky() -> void:
	var s := SphereMesh.new()
	s.radius = 400.0
	s.height = 800.0
	s.radial_segments = 24
	s.rings = 12
	var mi := MeshInstance3D.new()
	mi.name = "Sky"
	mi.mesh = s
	mi.material_override = mats.sky
	mi.extra_cull_margin = 16384.0
	mats.sky.render_priority = -10
	add_child(mi)


func _mist() -> void:
	var b := Kit.Batch.new()
	var card := func(c: Vector3, half: Vector2, col: Color, steam: float) -> void:
		var i: int = b.v.size()
		var xs := [0.0, 0.0, 0.0, 0.0] if steam > 0.5 else [-half.x, half.x, half.x, -half.x]
		for q in 4:
			b.v.append(c + Vector3(xs[q], half.y * (0.0 if q < 2 else 1.0), 0))
			b.n.append(Vector3.BACK)
			b.c.append(col)
			b.uv2.append(Vector2(steam, half.x))
		b.uv.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		b.ix.append_array([i, i + 3, i + 2, i, i + 2, i + 1])
	for z in [-118.0, -84.0, -57.0, -30.0, 2.0, 30.0, 64.0, 100.0]: # far first: they blend in order
		card.call(Vector3(0, 0, z), Vector2(15.0, 6.0), Color(1, 1, 1, 0.34), 0.0)
	for p in [Vector3(-1.5, 0, -52.0), Vector3(3.0, 0, -9.0), Vector3(-11.2, 0.15, 22.8), Vector3(-2.4, 0, 24.0), Vector3(2.2, 0, 58.0)]:
		card.call(p, Vector2(1.0, 4.4), Color(1, 1, 1, 0.85), 1.0)
	var mi := MeshInstance3D.new()
	mi.name = "Mist"
	mi.mesh = b.mesh(true)
	mi.material_override = mats.mist
	mats.mist.render_priority = 1
	mi.layers = 2
	add_child(mi)


func _halos() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = fac.halos.size()
	for i in fac.halos.size():
		var h: Array = fac.halos[i]
		var c: Color = h[1]
		mm.set_instance_transform(i, Transform3D(Basis(), h[0]))
		mm.set_instance_color(i, Color(c.r, c.g, c.b, 1.0))
		mm.set_instance_custom_data(i, Color(h[2], 0, 0, 0))
	_halo_mm = mm
	var mi := MultiMeshInstance3D.new()
	mi.name = "Halos"
	mi.multimesh = mm
	mi.material_override = mats.halo
	mats.halo.render_priority = 2
	mi.custom_aabb = AABB(Vector3(-200, 0, -300), Vector3(400, 260, 600))
	add_child(mi)


## The light of shops, signs and headlamps on the ground, painted once into a picture seen from above;
## alpha is the dark under vehicles.
func _paint_spill() -> void:
	var w := int(SPILL.size.x * SPILL_PX)
	var h := int(SPILL.size.y * SPILL_PX)
	var px := PackedFloat32Array()
	px.resize(w * h * 4)
	for l in fac.lights:
		var c: Vector3 = l[0]
		var col: Color = l[1]
		var r: float = l[2]
		var cx := (c.x - SPILL.position.x) * SPILL_PX
		var cy := (c.z - SPILL.position.y) * SPILL_PX
		var rp := r * SPILL_PX
		for y in range(maxi(0, int(cy - rp)), mini(h, int(cy + rp) + 1)):
			var dy := (y + 0.5 - cy) / rp
			for x in range(maxi(0, int(cx - rp)), mini(w, int(cx + rp) + 1)):
				var dx := (x + 0.5 - cx) / rp
				var f := 1.0 - dx * dx - dy * dy
				if f <= 0.0:
					continue
				f = f * f * f
				var i := (y * w + x) * 4
				px[i] += col.r * f
				px[i + 1] += col.g * f
				px[i + 2] += col.b * f
	for p in footprints:
		var c: Vector3 = p[0]
		var d: Vector3 = p[1]
		var hl: float = p[2] * 0.5
		var hw: float = p[3] * 0.5
		var reach := hl + 1.0
		for y in range(maxi(0, int((c.z - reach - SPILL.position.y) * SPILL_PX)), mini(h, int((c.z + reach - SPILL.position.y) * SPILL_PX) + 1)):
			for x in range(maxi(0, int((c.x - reach - SPILL.position.x) * SPILL_PX)), mini(w, int((c.x + reach - SPILL.position.x) * SPILL_PX) + 1)):
				var q := Vector3((x + 0.5) / SPILL_PX + SPILL.position.x - c.x, 0, (y + 0.5) / SPILL_PX + SPILL.position.y - c.z)
				var al := absf(q.dot(d))
				var ac := absf(q.x * -d.z + q.z * d.x)
				var a := (1.0 - smoothstep(hl - 0.35, hl + 0.45, al)) * (1.0 - smoothstep(hw - 0.35, hw + 0.5, ac))
				var i := (y * w + x) * 4
				px[i + 3] = maxf(px[i + 3], a * 0.94)
				px[i] *= 1.0 - a * 0.8
				px[i + 1] *= 1.0 - a * 0.8
				px[i + 2] *= 1.0 - a * 0.8
	var im := Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, px.to_byte_array())
	im.convert(Image.FORMAT_RGBAH)
	var tex := ImageTexture.create_from_image(im)
	for n in mats:
		mats[n].set_shader_parameter("spill_map", tex)
	spill_tex = tex
