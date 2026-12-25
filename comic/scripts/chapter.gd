extends Node
## What every part of the story that is played indoors has in common (club_fight.gd, cold_fight.gd): it is black while its
## rooms are made, he is told what to do over and over until he does it, scenes have their own camera and can be skipped,
## its music comes and goes, and at its end the `next` one follows.

const Hud = preload("res://scripts/opening_hud.gd")
const Pointer = preload("res://scripts/door_pointer.gd")

signal entered # he is through to what comes next

const OFF_ := 0 # (every `part` begins with OFF)
const BLACK := 0.4 # seconds
const AGAIN := 9.0 # seconds, and he is told again where to go

var main: Node
var part := OFF_
var next := Callable() # what follows; empty, it is the card
var hud: Hud
var pointer: Pointer
var told := {} # what he was told, and how often (the checks read it)
var tunes := {} # its music: name -> [file, dB]
var _t := 0.0
var _say_in := 0.0
var _eye: Camera3D
var _dark := -1 # pictures of the black, before the rooms are made
var _said := {}
var _tunes := {}
var _want := {}
var _loud := {}


func setup(m: Node) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	main = m
	_eye = Camera3D.new()
	_eye.near = 0.08
	_eye.far = 200.0
	add_child(_eye)
	hud = Hud.new()
	main.hud.add_child(hud)
	main.hud.move_child(hud, main.touch.get_index()) # (under the thumb's buttons)
	hud.visible = false
	pointer = Pointer.new()
	pointer.main = main
	pointer.visible = false
	main.hud.add_child(pointer)


func on() -> bool:
	return part != OFF_


# ---------------------------------------------------------------- what he is told
func _tell(s: String, secs := 4.0) -> void:
	_say_in = AGAIN
	told[s] = told.get(s, 0) + 1
	main._say(s, secs)


## What he is to do now, over and over till he does it.
func _errand(s: String, delta: float) -> void:
	_say_in -= delta
	if _say_in <= 0.0 and not main.hero.dead():
		_tell(s)


## No button is pointed out any more.
func _ring_off() -> void:
	main.touch.show_me = ""


# ---------------------------------------------------------------- who is there
## Everybody who may be in it.
func _all() -> Array:
	return []


func _nobody() -> void:
	for v in _all():
		v.leave()
	main.vampires = []
	main.folk = []
	main.hero.folk = []
	main.pack.folk = []
	main.pack.on = false
	main.bars.folk = []


func _folk(lot: Array) -> void:
	main.vampires = lot
	for o in [main, main.pack, main.hero, main.bars]:
		o.folk = lot


## The way the camera looks, turned `deg` to the left.
func _way(deg: float) -> Vector3:
	return (-main.cam.global_basis.z * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, deg_to_rad(deg))


# ---------------------------------------------------------------- a scene
## The marks of a scene, each once.
func _once(n: String) -> bool:
	if _said.has(n):
		return false
	_said[n] = true
	return true


## Its picture is on: bars above and below, and nothing of the fight.
func _film_on() -> void:
	main._say("", 0.0)
	main.toast.modulate.a = 0.0
	for c in [main.hero_hud, main.gun_hud, main.bars]:
		c.visible = false
	hud.say("", 0.0)
	hud.film = true
	_eye.current = true
	main._layout()


func _film_off() -> void:
	hud.film = false
	hud.bars = 0.0
	if _eye.current:
		main.cam.current = true
	for c in [main.hero_hud, main.gun_hud, main.bars]:
		c.visible = true
	main._layout()


## How far a mouth is open that talks for `long` seconds from `at` on.
func _talks(at: float, long: float) -> float:
	var t := _t - at
	return 0.0 if t < 0.0 or t > long else maxf(sin(t * 17.0) * 0.6 + sin(t * 9.3 + 1.0) * 0.5, 0.0) * smoothstep(long, long - 0.2, t)


func cutting() -> bool:
	return false


func skip() -> void:
	pass


## How this scene is skipped (skip.gd): with a tap; or "hold", what nobody should lose by a slip.
func skips() -> String:
	return "tap"


## It is black: no buttons.
func dark() -> bool:
	return false


## They fight, and what is said stands at the foot of the picture.
func low_lines() -> bool:
	return false


## Metres the camera stands farther off.
func back() -> float:
	return 0.0


# ---------------------------------------------------------------- the music
func _load_tunes() -> void:
	if not _tunes.is_empty() or DisplayServer.get_name() == "headless":
		return
	for n in tunes:
		var p := AudioStreamPlayer.new()
		var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % tunes[n][0])
		s.loop = true
		p.stream = s
		p.bus = "Music"
		p.volume_db = -60.0
		add_child(p)
		_tunes[n] = p


func _silence() -> void:
	for n in _tunes:
		_tunes[n].stop()
	for n in tunes:
		_want[n] = 0.0
		_loud[n] = 0.0


func _music(delta: float) -> void:
	for n in _want:
		_loud[n] = move_toward(_loud.get(n, 0.0), _want[n], delta * (3.0 if n == "fight" and _want[n] >= 1.0 else 1.1))
	if _tunes.is_empty() or not main.sound.on:
		return
	for n in _tunes:
		var p: AudioStreamPlayer = _tunes[n]
		if _loud[n] <= 0.0 and _want[n] <= 0.0:
			if p.playing:
				p.stop()
			continue
		if not p.playing:
			p.play(_from(n))
		p.volume_db = tunes[n][1] + linear_to_db(maxf(_loud[n], 0.001))


## Where in it a tune sets in.
func _from(_n: String) -> float:
	return 0.0
