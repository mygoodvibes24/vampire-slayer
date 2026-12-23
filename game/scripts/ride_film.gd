extends RefCounted
## The opening of The Long Night, shot by shot (cinema.gd): Dominic leaves his cellar, rides into Harrow Point and tells
## of it, twelve years later. ride.gd is the place and the motorcycle; long_night.gd starts this and takes over in
## Merrow Street, where Tess comes on the radio. Every line of his has the name of its voice file (lines.gd).

const Ride = preload("res://scripts/ride.gd")

const TELLS := [ # voice file, words
	["intro_01", "My name's Dominic Rourke. I kill vampires."],
	["intro_02", "Twelve years back, I was twenty-two. Stayin' down under an old clock repair shop."],
	["intro_03", "Had me a sword. A pistol. All the silver I could melt."],
	["intro_04", "My big sister Tess led us. The Lamplighters. She'd already gone in ahead of me."],
	["intro_05", "Harrow Point been dark two nights. Few old lamps. No police nowhere."],
	["intro_06", "Somethin' had come up from under that city. And it was hungry."],
	["intro_07", "Everybody with a car was gettin' out. I was goin' in."],
	["intro_08", "She was the first one I ever seen. She smiled at me."],
	["intro_09", "They was all comin' from one place. A nightclub on Merrow Street. The Lantern."],
	["intro_10", "I was only human back then. Remember that."],
	["intro_11", "That was the last quiet I ever had."],
]

var ride: Ride
var mode: Node # long_night.gd
var main: Node
var her: Node3D # the one at the roadside


func _init(m: Node, r: Ride, woman: Node3D) -> void:
	mode = m
	main = m.main
	ride = r
	her = woman


func tell(i: int, wait := 0.0) -> Array:
	return ["NARRATOR", TELLS[i][1], wait, TELLS[i][0]]


func shots() -> Array:
	var h: Node3D = main.hero
	var b: Node3D = ride.bike
	var L := Ride.LAIR
	var Y := Ride.YARD
	var tall := main.get_viewport().get_visible_rect().size.aspect() < 1.0 # (a phone held upright: he would be off its edge)
	var by := func(l: float, u: float, a: float) -> Callable: return func() -> Vector3: return ride.by(l, u, a)
	var face := func() -> Vector3: return b.global_transform * b.head # (it has moved on since he was last posed)
	return [
		# an ordinary house
		{"begin": _shop, "tick": _sounds, "eye": [Y + Vector3(5.4, 1.15, 7.6), Y + Vector3(3.9, 0.95, 6.4)], "at": [Y + Vector3(-7.0, 3.1, 1.6), Y + Vector3(-7.0, 1.9, 2.2)], "lens": 46.0, "soft": true, "fade_in": 1.4,
			"caption": ["Across the river", "Harrow Point, twelve years ago. The second night without power"], "lines": [tell(0, 0.8)], "tail": 0.1},
		# and what is under it
		{"begin": _cellar, "tick": _loads, "eye": [L + Vector3(2.9, 1.42, 8.1), L + Vector3(2.35, 1.38, 7.7)], "at": [L + (Vector3(-3.0, 0.95, 4.2) if tall else Vector3(-1.9, 0.95, 2.8)), L + (Vector3(-3.1, 1.0, 4.2) if tall else Vector3(-2.2, 1.0, 3.2))], "lens": 47.0, "soft": true, "lines": [tell(1, 0.4)]},
		{"begin": _silver, "tick": _loads, "eye": [L + Vector3(-4.62, 1.10, 2.62), L + Vector3(-4.66, 1.14, 2.74)], "at": [L + Vector3(-3.98, 1.24, 4.0), L + Vector3(-3.94, 1.28, 4.02)], "lens": 46.0, "lines": [tell(2)]},
		{"tick": _reads, "eye": [L + Vector3(-4.32, 1.40, 4.96), L + Vector3(-4.42, 1.38, 5.04)], "at": [L + Vector3(-4.97, 1.33, 5.13), L + Vector3(-4.97, 1.33, 5.13)], "lens": 74.0 if tall else 40.0, "lines": [tell(3, 0.2)]},
		{"begin": _sword, "tick": _sheathes, "eye": [L + Vector3(-1.7, 1.30, 5.1), L + Vector3(-1.85, 1.35, 5.0)], "at": [L + Vector3(-3.62, 1.32, 4.15), L + Vector3(-3.62, 1.36, 4.15)], "lens": 40.0, "secs": 2.0},
		{"begin": _mount, "tick": _starts, "eye": [Ride.STAND + Vector3(0.95, 0.72, 2.2), Ride.STAND + Vector3(0.80, 0.80, 2.05)], "at": [Ride.STAND + Vector3(0.0, 0.98, 0.35), Ride.STAND + Vector3(0.0, 1.06, 0.25)], "lens": 42.0, "secs": 3.0},
		{"begin": _door, "tick": _goes, "eye": [Ride.STAND + Vector3(1.15, 1.12, -2.9), Ride.STAND + Vector3(0.95, 1.05, -2.5)], "at": [Ride.STAND + Vector3(-0.1, 1.05, 2.0), Ride.STAND + Vector3(0.0, 1.05, 2.4)], "lens": 46.0, "secs": 3.1},
		{"begin": _out, "tick": _comes_out, "eye": [Y + Vector3(1.9, 0.62, 17.6), Y + Vector3(1.7, 0.60, 17.9)], "at": func() -> Vector3: return b.global_position.lerp(Y + Vector3(-5.5, 1.0, 9.8), 0.45) + Vector3.UP * 0.75, "lens": 44.0, "secs": 2.5},
		# the ride
		{"begin": func(): _road(36.0, 17.0, [150.0, 340.0], 14.0), "tick": func(_t, d): _rolls(d, 0.9, Vector3(2.2, 2.6, -3.0), 5.0), "eye": [by.call(1.15, 1.75, -5.2), by.call(0.55, 1.35, -3.9)], "at": [by.call(-0.1, 1.15, 5.0), by.call(0.0, 1.15, 5.0)], "lens": 52.0, "lines": [tell(4, 0.2)]},
		{"begin": func(): _road(190.0, 20.5, [], 0.0), "tick": func(_t, d): _rolls(d, 0.0, Vector3(1.8, 1.0, 1.4), 2.6), "eye": [by.call(0.80, 0.26, -1.55), by.call(0.78, 0.24, -1.15)], "at": by.call(0.05, 0.50, 1.6), "lens": 56.0, "secs": 2.0},
		{"begin": func(): _road(268.0, 20.5, [], 0.0), "tick": func(_t, d): _rolls(d, 0.0, Vector3(1.5, 1.75, 2.0), 3.4), "eye": [by.call(0.85, 1.42, 2.15), by.call(0.62, 1.44, 1.85)], "at": face, "lens": [31.0, 27.0], "lines": [tell(5)]},
		{"begin": func(): _road(452.0, 21.5, [505.0, 519.0, 536.0, 552.0, 575.0, 590.0, 612.0, 640.0, 668.0, 700.0], 6.0), "tick": func(_t, d): _rolls(d, 0.0, Vector3(-2.0, 2.8, -2.5), 5.0), "eye": [by.call(-1.35, 2.5, -7.2), by.call(-0.95, 2.05, -6.2)], "at": [by.call(1.5, 3.6, 14.0), by.call(1.0, 3.2, 14.0)], "lens": 50.0, "lines": [tell(6, 0.3)]},
		{"begin": _somebody, "tick": _she_looks, "eye": [Ride.at(842.5, -5.6, 1.35), Ride.at(842.3, -5.2, 1.38)], "at": func() -> Vector3: return her.global_position + Vector3(0.1, 1.42, 0), "lens": [36.0, 30.0], "lines": [tell(7, 1.1)]},
		{"begin": func(): _road(876.0, 19.0, [], 0.0), "tick": func(_t, d): _rolls(d, -0.4, Vector3(2.6, 1.7, 0.6), 5.5), "eye": [by.call(3.0, 0.85, 1.3), by.call(2.7, 1.0, 0.6)], "at": [by.call(0.0, 0.95, 0.15), by.call(0.0, 1.0, 0.1)], "lens": 45.0, "lines": [tell(8)]},
		# Merrow Street
		{"begin": _street, "tick": _comes_in, "eye": [Vector3(-4.6, 0.62, -84.2), Vector3(-4.2, 0.92, -85.6)], "at": func() -> Vector3: return b.global_position.lerp(Ride.PARK, 0.25) + Vector3.UP * 0.95, "lens": 40.0, "lines": [tell(9, 1.0)], "secs": Ride.COMES_T + 0.2},
		{"begin": _stands, "tick": _goes_quiet, "eye": [Ride.PARK + Vector3(2.0, 0.50, 1.9), Ride.PARK + Vector3(2.0, 0.85, 1.9)], "at": [Ride.PARK + Vector3(0.0, 0.88, -0.05), Ride.PARK + Vector3(0.0, 1.10, -0.05)], "lens": 50.0, "soft": true, "lines": [tell(10, 1.3)], "tail": 0.4},
	]


func _sounds(_t: float, delta: float) -> void:
	ride.hear(delta)


# ---------------------------------------------------------------- the shop, the cellar
func _shop() -> void:
	ride.go_to("yard")
	ride.bike.global_position = Ride.STAND
	main.hero.place(Ride.BENCH, -PI / 2)
	main.sound.music("ride_music", 3.0)


func _cellar() -> void:
	ride.go_to("lair")
	var b: Node3D = ride.bike
	b.global_position = Ride.STAND
	b.yaw = 0.0
	b.lean = b.LEAN_STAND
	b.steer = 0.28
	b.down = 1.0
	b.speed = 0.0
	b.shake = 0.0
	b.light(0.0)
	b.settle()
	var h: Node3D = main.hero
	h.place(Ride.BENCH, -PI / 2)
	h.pistol.draw()
	ride.room(0.0, 0.0)


func _loads(t: float, delta: float) -> void:
	var h: Node3D = main.hero
	h.calm = 0.0 # (he keeps it in his hand)
	h.looks_to = Ride.BENCH + Vector3(-0.7, 0.95, -0.1)
	if t > 0.5 and ride_shot() == 2 and h.pistol.mode == h.pistol.HAND and mode.once("loads"):
		h.pistol.rounds = 7
		h.pistol.begin_reload()
	ride.room(0.0, 0.0)
	ride.hear(delta)


func _silver() -> void:
	main.hero.pistol.rounds = 10


func ride_shot() -> int:
	return mode.cinema.i


func _reads(_t: float, delta: float) -> void:
	ride.room(0.0, 0.0)
	ride.hear(delta)


func _sword() -> void:
	var h: Node3D = main.hero
	h.place(Ride.BENCH + Vector3(0.15, 0, 0.1), -PI / 2 - 0.25)
	h.anim.sheath.mode = h.anim.sheath.HAND
	h.anim.sheath.out = h.anim.sheath.OUT
	h.anim.sheath.close = 1.0


func _sheathes(t: float, delta: float) -> void:
	if t > 0.45 and mode.once("sheathe"):
		main.hero.anim.sheath.stow()
	ride.room(0.0, 0.0)
	ride.hear(delta)


func _mount() -> void:
	var b: Node3D = ride.bike
	main.hero.anim.sheath.reset()
	main.hero.pistol.reset()
	b.planted = 1.0
	b.down = 0.0
	b.lean = 0.05
	b.steer = 0.0
	b.hang = 0.25
	b.mount(main.hero)


func _starts(t: float, delta: float) -> void:
	var b: Node3D = ride.bike
	if t > 0.35 and mode.once("lamp on"):
		main.sound.play("bike_switch")
	b.light((1.0 if t > 0.55 else 0.35) if t > 0.40 else 0.0, 240.0)
	if t > 0.75 and mode.once("starts"):
		main.sound.play("bike_start")
	if t > 1.55:
		ride.running = true
	b.shake = 1.6 * smoothstep(1.3, 1.5, t) - 0.7 * smoothstep(1.8, 2.6, t)
	ride.gas = 0.9 * exp(-pow((t - 2.35) * 4.0, 2.0))
	b.watch = b.global_position + Vector3(0.0, 1.35, 6.0)
	b.go(delta)
	ride.room(b.lit, 0.0)
	ride.hear(delta)
	Ride.put("ride_fill", Vector4(b.global_position.x + 0.2, 1.35, b.global_position.z + 1.7, 0.75 + 0.9 * b.lit))


func _door() -> void:
	main.sound.play("lair_door")


func _goes(t: float, delta: float) -> void:
	var b: Node3D = ride.bike
	var go := maxf(t - 2.05, 0.0)
	b.global_position = Ride.STAND + Vector3(0, 0, 1.7 * go * go)
	ride.v = 3.4 * go
	b.speed = ride.v
	b.planted = 1.0 - smoothstep(2.1, 2.6, t)
	b.hang = 0.25 + 0.6 * smoothstep(2.0, 2.7, t)
	b.lean = 0.05 * (1.0 - smoothstep(2.0, 2.4, t))
	b.shake = 1.0
	ride.gas = 0.2 + 0.8 * smoothstep(1.9, 2.3, t)
	b.go(delta)
	ride.room(1.0, smoothstep(0.25, 2.3, t))
	ride.hear(delta)


func _out() -> void:
	ride.go_to("yard")
	ride.gate.position.z += 3.05
	ride.bike.planted = 0.0
	ride.bike.hang = 0.8
	ride.bike.watch = null
	ride.bike.light(1.0, 420.0)
	Ride.put("ride_fill", Vector4(Ride.YARD.x - 3.0, 1.6, Ride.YARD.z + 13.0, 2.0))


func _comes_out(t: float, delta: float) -> void:
	ride.come_out(0.6 + 5.0 * t + 1.1 * t * t, delta, 5.0 + 2.2 * t)
	ride.hear(delta)


# ---------------------------------------------------------------- the road
func _road(s: float, pace: float, others: Array, theirs: float) -> void:
	if ride.where != "road":
		ride.go_to("road")
	ride.bike.light(1.0, 900.0)
	ride.bike.watch = null
	ride.line_up(others, theirs)
	ride.set_off(s, pace)
	ride.running = true


## `lamp`: where a little light goes along with him, so that he can be seen; and how strong it is.
func _rolls(delta: float, more: float, lamp: Vector3, power: float) -> void:
	ride.roll(delta, more)
	var p := ride.by(lamp.x, lamp.y, lamp.z)
	Ride.put("ride_fill", Vector4(p.x, p.y, p.z, power))
	Ride.put("ride_fill_col", Vector4(0.50, 0.64, 1.0, 0.0))
	Ride.put("ride_key", Vector4(ride.bike.global_position.x + 500.0, 560.0, ride.bike.global_position.z + 900.0, 0.42))
	Ride.put("ride_key_col", Vector4(0.42, 0.56, 0.95, 1.0))
	ride.hear(delta)


const HER := 846.6 # how far along the road she stands


func _somebody() -> void:
	_road(HER - 46.0, 19.0, [], 0.0)
	her.home = Ride.at(HER, -5.0)
	her.home_yaw = PI * 0.82
	her.returns = false
	her.reset()
	her.told = func(_v, _d): pass
	her.global_position = Ride.at(HER, -5.0)
	her.glow = 0.7


## His lamp finds her as he comes; she turns her head after him.
func _she_looks(t: float, delta: float) -> void:
	_rolls(delta, 0.0, Vector3(1.4, 1.4, -1.0), 1.5)
	var past := ride.u - HER
	her.looks_to = main.hero.global_position + Vector3(0, 1.45, 0) if past < 2.0 else main.cam.global_position
	her.glow = 0.7 + 1.5 * smoothstep(-20.0, 2.0, past)
	her.say = 0.35 * smoothstep(2.6, 3.2, t)
	if past > -8.0 and mode.once("she sees him"):
		main.sound.play("hiss", her.global_position, 2.0, 1.1)
	# (what is left when he has gone by: a fire somewhere behind the camera)
	var w := smoothstep(-4.0, 8.0, past)
	var p := Ride.at(HER - 3.0, -2.6, 2.4)
	Ride.put("ride_fill", Vector4(p.x, p.y, p.z, 1.0 + 5.0 * w))
	Ride.put("ride_fill_col", Vector4(lerpf(0.5, 0.9, w), lerpf(0.64, 0.5, w), lerpf(1.0, 0.34, w), 0.0))


# ---------------------------------------------------------------- Merrow Street
func _street() -> void:
	her.leave()
	ride.go_to("street")
	ride.bike.light(1.0, 700.0)
	ride.running = true
	main.sound.music("", 5.0)


func _comes_in(t: float, delta: float) -> void:
	ride.come_in(t, delta)
	ride.hear(delta)


func _stands() -> void:
	ride.come_in(99.0, 0.0)


## The stand, the engine, the lamp: one after another, and then nothing.
func _goes_quiet(t: float, delta: float) -> void:
	var b: Node3D = ride.bike
	b.kick = clampf((t - 0.25) / 0.6, 0.0, 1.0)
	b.down = smoothstep(0.35, 0.70, t)
	b.lean = lerpf(0.03, b.LEAN_STAND, smoothstep(0.75, 1.15, t))
	if t > 0.60 and mode.once("stand"):
		main.sound.play("bike_stand", b.global_position, 4.0)
	if t > 1.35 and mode.once("engine off"):
		ride.running = false
		main.sound.play("bike_stop")
	b.shake = 1.0 - smoothstep(1.35, 1.7, t)
	b.hang = 0.2 * (1.0 - smoothstep(1.6, 2.2, t))
	b.light(1.0 - smoothstep(1.75, 1.95, t) if t < 1.95 else 0.0, 700.0)
	b.watch = b.global_position + Vector3(1.2, 1.6, 8.0) if t > 1.6 else null
	b.go(delta)
	ride.hear(delta)


## Everything as it must be when it is over, seen to the end or not: he is off the motorcycle, and it stands parked.
static func park(ride: Ride, b: Node3D) -> void:
	b.dismount()
	b.global_position = Ride.PARK
	b.yaw = Ride.PARK_YAW
	b.lean = b.LEAN_STAND
	b.steer = 0.42
	b.down = 1.0
	b.kick = 0.0
	b.planted = 0.0
	b.speed = 0.0
	b.shake = 0.0
	b.bounce = 0.0
	b.hand_off = 0.0
	b.watch = null
	b.light(0.0)
	b.settle()
	if ride != null:
		ride.close()
	Ride.dark()
