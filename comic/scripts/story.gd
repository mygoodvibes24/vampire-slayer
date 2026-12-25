extends Node
## Merrow Street as it is played: Dominic comes in at the near end, the woman in red stands by the road and smiles at
## him, and from there it is three more fights down to The Lantern's door, each bigger than the last, with a box of
## bandages on a bench before the bigger two (docs/STORY.md, docs/CAMPAIGN.md beats 0, 1 and the way to 5).
## main.gd runs the fights themselves as it does the single ones; this says who stands where, when the next ones
## come, what is told him, where the cars must not go, and where he begins again.

const Progress = preload("res://scripts/progress.gd")
const Street = preload("res://scripts/street.gd")
const DoorFight = preload("res://scripts/door_fight.gd")
const ClubFight = preload("res://scripts/club_fight.gd")
const ColdFight = preload("res://scripts/cold_fight.gd")
const VesperFight = preload("res://scripts/vesper_fight.gd")

const START := Vector3(10.7, 0, -81.0)
const START_YAW := -0.13
## A fight: who (main.gd LOTS), where each of them waits [x, z], where he begins again when it is lost [x, z, yaw],
## and what is said when it is on.
const FIGHTS := [
	{"who": ["w0"], "at": [[6.7, -70.0]], "from": [10.7, -81.0, -0.13], "say": ""},
	{"who": ["m1", "w1"], "at": [[10.9, -31.5], [-10.4, -34.5]], "from": [6.6, -49.5, -0.05], "say": "Two of them"},
	{"who": ["m2", "w2", "m0"], "at": [[10.7, -2.8], [-10.8, 0.5], [-10.3, 3.8]], "from": [10.7, -20.5, -0.10], "say": "Three. Keep them before you"},
	{"who": ["m3", "w3", "w4", "m1"], "at": [[11.2, 28.6], [8.0, 32.8], [-10.7, 29.5], [-7.3, 27.0]], "from": [10.7, 8.5, -0.10], "say": "The last four before the door"},
]
const BOX := Vector3(10.35, 0.62, -23.2) # on the bench
const REST := Vector3(9.6, 0, -23.2)
const SMILES := 8.5 # metres from her
const SMILE := 2.6 # seconds one sees her face
const LOST := 24.0 # metres: one who hunts him and has fallen so far behind for LOST_FOR seconds is fetched
const LOST_FOR := 5.0
## What he can do besides, told once each, at the moment it matters, if he has not found it out himself: [with a thumb, with keys].
const HINTS := {
	"rage": ["RAGE is full: tap it", "Your rage is full: {rage} lets it out"],
	"dash": ["Tap RUN as they strike: you dash clear", "Tap {sprint} as they strike: you dash clear"],
	"heavy": ["Hold ATTACK for a heavy cut", "Hold {attack} for a heavy cut"],
}
## And whenever they have seen through him (pack.gd `learnt`).
const LEARNT := {
	"cut": ["They know that cut. KICK, or the GUN", "They know that cut. Kick ({kick}), or the gun ({gun})"],
	"heavy": ["They see it coming. Quicker: KICK, or the GUN", "They see it coming. Quicker: kick ({kick}), or the gun ({gun})"],
	"kick": ["They know that kick. Use the sword", "They know that kick. Use the sword"],
	"gun": ["They see the shots coming. Go in with the sword", "They see the shots coming. Go in with the sword"],
}
const HINT := 4.0 # seconds one stands there
const CLUB := 5 # = FIGHTS.size() + 1
const COLD := 6
const CELLAR := 7
const CARS := [7, 5] # how many drive (the second: Phone Mode)

var main: Node
var door: DoorFight # what happens at The Lantern's door once the street is his
var club: ClubFight # and inside. `fight` counts on: the doorman's is FIGHTS.size(), the club's the one after (CLUB)
var cold: ColdFight # and behind the staff door (COLD)
var vesper: VesperFight # and in the cellar, where the lift stops (CELLAR)
var on := false
var fight := 0
var running := false # they are after him
var smiled := false
var rested := false
var ended := false
var tries := 0
var _t := 0.0
var _remind := 0.0
var _won := -1.0
var _behind := {}
var known := {} # of HINTS: told, or done without being told
var _hint_t := 0.0
var _hint_of := "" # which one stands there
var _hurts := 0
var _quick := 0
var _eye: Camera3D
var _cut := -1.0 # seconds into her smile, -1: not
var _frame: Control
var _card: Control
var _card_t := 0.0
var _box: Node3D
var _again: Button
var _once_more: Button
var _where: Label
const WHERE := "THE LANTERN"


func setup(m: Node) -> void:
	name = "Story"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	main = m
	_eye = Camera3D.new()
	_eye.fov = 27.0
	_eye.near = 0.08
	_eye.far = 900.0
	add_child(_eye)
	_make_box()
	_frame = Panel_.new()
	_frame.visible = false
	main.hud.add_child(_frame)
	main.hud.move_child(_frame, main.touch.get_index()) # (under the thumb's buttons)
	_make_card()
	door = DoorFight.new()
	add_child(door)
	door.setup(main)
	club = ClubFight.new()
	add_child(club)
	club.setup(main)
	door.next = into_the_club
	cold = ColdFight.new()
	add_child(cold)
	cold.setup(main)
	club.next = into_the_cold
	vesper = VesperFight.new()
	add_child(vesper)
	vesper.setup(main)
	cold.next = into_the_cellar
	main.hero.hurt.connect(func(_d, _f, _h): _hurts += 1)
	main.hero.dashed.connect(func(): known["dash"] = true)
	main.hero.rage.broke.connect(func(): known["rage"] = true)
	main.hero.struck.connect(_cuts)


func _cuts(_who, _at: Vector3, _along: Vector3, m: Dictionary) -> void:
	if m.has("limb") or m.has("grab") or m.has("down"):
		return
	if m.heavy:
		known["heavy"] = true
	else:
		_quick += 1


func _learnt(what: String) -> void:
	if on and running and fight != FIGHTS.size() and cold.out < 0.0 and not vesper.on() and not known.has("not " + what):
		known["not " + what] = true
		_hint_t = HINT + 1.0
		_hint_of = "learnt"
		main._say(Controls.say(LEARNT[what][0], LEARNT[what][1]), HINT)


## The same once more, with the button lit (club_fight.gd, for whoever has fallen).
func again_cut() -> void:
	known["not cut"] = true
	_hint_t = HINT + 1.0
	_hint_of = "cut"
	main._say(Controls.say(LEARNT.cut[0], LEARNT.cut[1]), HINT)
	if Controls.by_touch():
		main.touch.show_me = "kick"


## One line at a time, and none over another.
func _hints(live: Array, delta: float) -> void:
	_hint_t -= delta
	if live.is_empty() and _hint_t > 0.0 and _hint_of in ["dash", "heavy", "cut"]: # (there is nobody left to do it to)
		_hint_t = 0.0
		main._say("", 0.0)
		main.touch.show_me = ""
	if _hint_t <= 1.0 and main.touch.show_me != "":
		main.touch.show_me = ""
	if _hint_t > 0.0 or main.toast_busy():
		return
	var h: Node3D = main.hero
	if not known.has("rage") and h.rage.ready():
		_hint("rage", "rage")
	elif not running or h.held_by != null or live.is_empty():
		return
	elif not known.has("dash") and _hurts >= 2 and live.any(func(v): return v.state == v.ATTACK and v.global_position.distance_to(h.global_position) < 3.5):
		_hint("dash", "run")
	elif not known.has("heavy") and fight > 0 and _quick >= 5:
		_hint("heavy", "attack")


func _hint(n: String, button: String) -> void:
	known[n] = true
	_hint_t = HINT + 1.0
	_hint_of = n
	main._say(Controls.say(HINTS[n][0], HINTS[n][1]), HINT)
	if Controls.by_touch():
		main.touch.show_me = button


## From the very beginning, or from one of the fights. `here`: he goes on from where he stands (off his motorcycle).
func begin(n := 0, here := false) -> void:
	on = true
	ended = false
	fight = n
	tries = 0
	door.stop()
	club.stop()
	cold.stop()
	vesper.stop()
	if n == 0:
		smiled = false
		rested = false
	_card.visible = false
	Progress.reached(n)
	if n < CLUB: # (up here there is no way into them but through the doors, and there they are made anew)
		for c in [club, cold, vesper]:
			c.away()
	if n >= CLUB:
		(into_the_cellar if n >= CELLAR else into_the_cold if n >= COLD else into_the_club).call()
		return
	if n >= FIGHTS.size(): # (the doorman's)
		running = false
		rested = true
		_box.visible = false
		_end_cut()
		main.hero.revive()
		main.traffic.drive(CARS[1 if Settings.phone_mode else 0], main.hero.global_position)
		door.begin(true)
		return
	_place(here)
	main.traffic.drive(CARS[1 if Settings.phone_mode else 0], main.hero.global_position)
	_remind = 7.0
	main._say("Go down Merrow Street to The Lantern" if n == 0 else "Go on down the street", 5.0)


func stop() -> void:
	on = false
	running = false
	door.stop()
	club.stop()
	cold.stop()
	vesper.stop()
	main.touch.show_me = ""
	_end_cut()
	_card.visible = false
	_box.visible = false
	main.traffic.fight = null
	main.traffic.clear()


## Through his doors (door_fight.gd `next`), or from Pause.
func into_the_club() -> void:
	_indoors(CLUB)
	club.begin()


## Through the staff door (club_fight.gd `next`), or from Pause.
func into_the_cold() -> void:
	_indoors(COLD)
	cold.begin()


## Down in the lift (cold_fight.gd `next`), or from Pause.
func into_the_cellar() -> void:
	_indoors(CELLAR)
	vesper.begin()


func _indoors(n: int) -> void:
	fight = n
	Progress.reached(n)
	tries = 0
	running = false
	rested = true
	_box.visible = false
	_end_cut()
	door.stop()
	club.stop()
	cold.stop()


## Who leads it now, once the street is his: the doorman, the club, the cold room, the cellar.
func leads() -> Node:
	return vesper if fight >= CELLAR else cold if fight >= COLD else club if fight >= CLUB else door


func use() -> void:
	if on and fight == COLD:
		cold.use()


## He is put before the fight he is at, whole, and they are at their places.
func _place(here := false) -> void:
	var f: Dictionary = FIGHTS[fight]
	var h: Node3D = main.hero
	_end_cut()
	running = false
	_won = -1.0
	_behind.clear()
	main.traffic.fight = null
	if not here:
		h.place(Vector3(f.from[0], 0, f.from[1]), f.from[2])
	h.bandages = 2 if fight < 2 or not rested else h.BANDAGES
	main.hero_hud.reset()
	main.cam.snap_behind(h.heading)
	_box.visible = not rested and fight <= 2
	_stand_ready()
	# (nobody's car stands where he now begins)
	for c in main.traffic.out():
		if absf(c.z - h.global_position.z) < 9.0 and absf(c.x - h.global_position.x) < 4.0:
			main.traffic._gone(c)


## Those of the next fight are at their places, a good way down the street.
func _stand_ready() -> void:
	var f: Dictionary = FIGHTS[fight]
	main._line_up(f.who, f.at.map(func(q): return Vector3(q[0], 0, q[1])))
	main.pack.wise = 1.0 if fight >= 2 else 0.0
	main.pack.mild = 0.32 if fight == 0 else 1.0 # (she takes her time over him; and it is his first)
	main.pack.on = fight > 0 or smiled # (she waits till he is near and she has smiled at him)


## Lost: this fight again.
func again() -> void:
	tries += 1
	if fight >= FIGHTS.size():
		_tell_again()
		leads().again()
		return
	_tell_again()
	_place()
	main._say("", 0.0)


func _tell_again() -> void:
	for k in LEARNT: # (told again if it was that)
		known.erase("not " + k)


func tick(delta: float) -> void:
	if not on:
		return
	_t += delta
	var h: Node3D = main.hero
	var p := h.global_position
	if ended:
		_card_t += delta
		_card.modulate.a = clampf(_card_t / 1.2, 0.0, 1.0)
		if _card_t > 1.2 and _card.get_viewport().gui_get_focus_owner() == null and not Controls.by_touch():
			_again.grab_focus()
		return
	if fight >= FIGHTS.size():
		leads().tick(delta)
		return
	_first_aid(p, delta)
	if _cut >= 0.0:
		_smiling(delta)
		return
	var live: Array = main.vampires.filter(func(v): return v.alive())
	if fight == 0 and not smiled and not live.is_empty() and (p.distance_to(live[0].global_position) < SMILES or live[0].health < live[0].health_max):
		_begin_cut(live[0])
		return
	# they have seen him: all of them
	if not running and live.any(func(v): return v.mind.awake):
		running = true
		if FIGHTS[fight].say != "":
			main._say(FIGHTS[fight].say, 2.6)
		for v in live:
			v.mind.rouse(randf_range(0.1, 0.8))
	# where the cars keep away from: the middle of it, and the place of one that is about to begin
	if not live.is_empty() and (running or live.any(func(v): return p.distance_to(v.global_position) < 31.0)):
		var lo: float = p.z # (before it, too: else its middle jumps when it begins, and those just past it must back through it)
		var hi := lo
		for v in live:
			var z: float = v.global_position.z
			if not running or absf(z - p.z) < LOST: # (one left far behind is no fight)
				lo = minf(lo, z)
				hi = maxf(hi, z)
		main.traffic.fight = Vector3(0, 0, (lo + hi) * 0.5)
		main.traffic.reach = maxf(main.traffic.FIGHT, (hi - lo) * 0.5 + 9.0)
	else:
		main.traffic.fight = null
	if h.dead():
		return
	_hints(live, delta)
	if running:
		_fetch(live, p, delta)
	if live.is_empty() and running:
		_won = maxf(_won, 0.0) + delta
		if _won > 1.6:
			_after()
		return
	if not running:
		_remind -= delta
		if _remind <= 0.0 and h.ground_speed < 0.3:
			_remind = 14.0
			main._say(_errand(), 4.0)
		elif h.ground_speed >= 0.3:
			_remind = maxf(_remind, 9.0)


func _errand() -> String:
	if fight == 2 and not rested:
		return "There are bandages on the bench under the lamp"
	return "On down the street, toward the cathedral"


## That fight is won.
func _after() -> void:
	running = false
	_won = -1.0
	fight += 1
	Progress.reached(fight)
	tries = 0
	_remind = 12.0
	if fight >= FIGHTS.size():
		main._say("The door. Go into The Lantern", 4.0)
		door.begin()
		return
	_stand_ready()
	if fight == 2 and not rested:
		main._say("Take a breath. There are bandages on the bench under the lamp", 5.0)
	else:
		var hurt: bool = main.hero.health < 70.0 and main.hero.bandages > 0
		main._say(("Bandage yourself (%s), then go on" % Controls.say("the cross, top left", "{heal}")) if hurt else "Go on down the street", 4.5)


## One who hunts him and cannot find to him any more is put nearer again, where he does not look.
func _fetch(live: Array, p: Vector3, delta: float) -> void:
	for v in live:
		if v.mind.awake and v.global_position.distance_to(p) > LOST:
			_behind[v] = _behind.get(v, 0.0) + delta
			if _behind[v] > LOST_FOR:
				_behind[v] = 0.0
				var back: Vector3 = main.cam.global_basis.z * Vector3(1, 0, 1)
				for far in [11.0, -13.0]:
					var to: Vector3 = p + back.normalized() * far
					to = main.street.fit(to * Vector3(1, 0, 1))
					if to.distance_to(p) > 7.0:
						to = main.pack.way.room_near(to)
						v.global_position = Vector3(to.x, Street.ground_y(to.x, to.z), to.z)
						break
		else:
			_behind.erase(v)


# ---------------------------------------------------------------- the woman by the road
func _begin_cut(her: Node3D) -> void:
	smiled = true
	_cut = 0.0
	her.looks_to = main.hero.global_position + Vector3.UP * 1.6
	main.hero.attack_clear()
	main._say("", 0.0)
	main.toast.modulate.a = 0.0


func _smiling(delta: float) -> void:
	_cut += delta
	var her: Node3D = main.vampires[0]
	var t := _cut / SMILE
	var to: Vector3 = (main.hero.global_position - her.global_position) * Vector3(1, 0, 1)
	to = to.normalized()
	her.model.rotation.y = lerp_angle(her.model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-delta * 6.0))
	var face: Vector3 = her.model.global_transform * (her.anim.bone_at("Head").origin as Vector3) + Vector3.UP * 0.045
	var side := to.cross(Vector3.UP)
	_eye.global_position = face + to * lerpf(1.55, 1.18, smoothstep(0.0, 1.0, t)) + side * 0.26 - Vector3.UP * 0.13
	_eye.look_at(face - side * 0.05)
	_eye.current = true
	_frame.visible = true
	main.hero_hud.visible = false
	main.gun_hud.visible = false
	main.bars.visible = false
	if t >= 1.0:
		_end_cut()
		her.looks_to = null
		main.pack.on = true
		her.mind.rouse(0.05)
		main._say(Controls.say("ATTACK, KICK and GUN run on into each other", "{attack}: sword    {kick}: kick    {gun}: gun    {sprint}, tapped: out of the way"), 5.0)


func _end_cut() -> void:
	if _cut < 0.0:
		return
	_cut = -1.0
	main.cam.current = true
	_frame.visible = false
	main.hero_hud.visible = true
	main.gun_hud.visible = true
	main.bars.visible = true
	main._layout()


func cutting() -> bool:
	return _cut >= 0.0 or door.cutting() or club.cutting() or cold.cutting() or vesper.cutting()


## Which scene it is, "" for none; and how it is skipped (skip.gd).
func scene() -> String:
	if _cut >= 0.0:
		return "her smile"
	for c in [door, club, cold, vesper]:
		if c.cutting():
			return "%s %d" % [["the doorman", "the club", "the cold room", "Vesper"][[door, club, cold, vesper].find(c)], c.part]
	return ""


func skips() -> String:
	return leads().skips() if _cut < 0.0 and leads().has_method("skips") else "tap"


## SKIP (skip.gd): he has seen enough of it.
func skip() -> void:
	if door.cutting():
		door.skip()
	elif club.cutting():
		club.skip()
	elif cold.cutting():
		cold.skip()
	elif vesper.cutting():
		vesper.skip()
	elif _cut >= 0.0:
		_cut = maxf(_cut, SMILE - 0.01)


## It is black for a moment: no buttons then.
func dark() -> bool:
	return club.dark() or cold.dark() or vesper.dark()


## They fight before him, and big: what is said stands at the foot of the picture, between the thumbs.
func low_lines() -> bool:
	return door.part == door.FIGHT or club.low_lines() or cold.low_lines() or vesper.low_lines()


## A drawn panel's black frame with its white gutter.
class Panel_:
	extends Control
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var h := size.y * 0.11
		var w := size.x * 0.13
		var ink := Color(0.015, 0.008, 0.012)
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, h * 0.75), Vector2(0, h * 1.25)]), ink)
		draw_colored_polygon(PackedVector2Array([Vector2(0, size.y), Vector2(size.x, size.y), Vector2(size.x, size.y - h * 1.2), Vector2(0, size.y - h * 0.8)]), ink)
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w * 0.7, 0), Vector2(w * 1.1, size.y), Vector2(0, size.y)]), ink)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x, 0), Vector2(size.x - w * 1.1, 0), Vector2(size.x - w * 0.75, size.y), Vector2(size.x, size.y)]), ink)
		var a := func(x: float) -> float: return lerpf(h * 1.25, h * 0.75, x / size.x)
		var b := func(x: float) -> float: return size.y - lerpf(h * 0.8, h * 1.2, x / size.x)
		var l := func(y: float) -> float: return lerpf(w * 0.7, w * 1.1, y / size.y)
		var r := func(y: float) -> float: return size.x - lerpf(w * 1.1, w * 0.75, y / size.y)
		var p := PackedVector2Array([Vector2(l.call(a.call(w)), a.call(w)), Vector2(r.call(a.call(size.x - w)), a.call(size.x - w)), Vector2(r.call(b.call(size.x - w)), b.call(size.x - w)), Vector2(l.call(b.call(w)), b.call(w))])
		p.append(p[0])
		draw_polyline(p, Color(0.86, 0.82, 0.76), 5.0, true)


# ---------------------------------------------------------------- the bandages on the bench
func _make_box() -> void:
	_box = first_aid_box()
	add_child(_box)
	_box.position = BOX
	_box.visible = false


## (the club has one on its bar)
static func first_aid_box() -> Node3D:
	var box := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [[Vector3(0.24, 0.16, 0.34), Vector3.ZERO], [Vector3(0.25, 0.05, 0.16), Vector3(0, 0, 0)], [Vector3(0.25, 0.14, 0.05), Vector3(0, 0, 0)], [Vector3(0.10, 0.165, 0.16), Vector3.ZERO], [Vector3(0.16, 0.165, 0.05), Vector3.ZERO]]:
		var b := BoxMesh.new()
		b.size = q[0]
		st.set_color(Color.WHITE)
		var a := b.get_mesh_arrays()
		for i in a[Mesh.ARRAY_INDEX]:
			st.set_color(Color(1, 0, 0) if q[0] == Vector3(0.24, 0.16, 0.34) else Color(0, 0, 0))
			st.set_normal(a[Mesh.ARRAY_NORMAL][i])
			st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + q[1])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flat.gdshader")
	m.set_shader_parameter("tone", Color(0.88, 0.85, 0.80))
	m.set_shader_parameter("band", Color(0.72, 0.05, 0.05))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box.add_child(mi)
	return box


func _first_aid(p: Vector3, _delta: float) -> void:
	if rested or not _box.visible or running:
		return
	if Vector2(p.x - REST.x, p.z - REST.z).length() < 1.5:
		rested = true
		_box.visible = false
		main.hero.bandages = main.hero.BANDAGES
		main.hero.health = minf(main.hero.health + 40.0, main.hero.HEALTH)
		main.sound.play("cloth", BOX, 4.0)
		main._say("Bandages. %s: put one on" % Controls.say("The cross, top left", "{heal}"), 4.5)


# ---------------------------------------------------------------- the end of the street
func _make_card() -> void:
	_card = ColorRect.new()
	(_card as ColorRect).color = Color(0.02, 0.004, 0.006, 0.93)
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.process_mode = Node.PROCESS_MODE_ALWAYS
	_card.visible = false
	main.hud.add_child(_card)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 18)
	_card.add_child(box)
	for l in [["TO BE CONTINUED:", 40, Color(0.93, 0.91, 0.86)], [WHERE, 68, Color(0.86, 0.14, 0.11)], ["", 10, Color.WHITE]]:
		var t := Label.new()
		t.text = l[0]
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", l[1])
		t.add_theme_color_override("font_color", l[2])
		box.add_child(t)
		if l[0] == WHERE:
			_where = t
	_again = Button.new()
	_once_more = Button.new()
	for b in [[_again, "Play it again", func(): main.begin("street")], [_once_more, "The doorman again", func(): main.begin("street", fight)]]:
		b[0].text = b[1]
		b[0].custom_minimum_size = Vector2(380, 70)
		b[0].add_theme_font_size_override("font_size", 28)
		b[0].pressed.connect(func():
			if _card_t > 0.8:
				b[2].call()
				main._grab_mouse())
		box.add_child(b[0])


## `where`: what stands on the card, and what one may play once more is what one has just played.
func _end(where := WHERE) -> void:
	ended = true
	_where.text = where
	_once_more.text = "Vesper again" if fight >= CELLAR else "The cold room again" if fight >= COLD else "The club again" if fight >= CLUB else "The doorman again"
	_card_t = 0.0
	_card.modulate.a = 0.0
	_card.visible = true
	main.touch.reset()
	main.hero.stick = Vector2.ZERO
	main.hero.attack_clear()
	main.sound.play("sheathe", null, 2.0, 0.7)
	main._layout()
	main._locked = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
