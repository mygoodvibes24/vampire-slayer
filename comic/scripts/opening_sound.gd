extends Node
## What is heard in the opening: Dominic telling it, the clocks of his cellar, the engine, the wind, the music. The
## voice always lies above the rest: while he speaks, everything else here falls back. Built and freed by opening.gd.

const DIR := "res://assets/opening/audio/"
const LOOPS := {"lair_clocks": -9.0, "bike_idle": -13.0, "bike_run": -11.0, "bike_wind": -15.0, "ride_music": -10.0} # dB when it is full on
const ONCE := {"lair_door": -6.0, "bike_start": -7.0, "bike_stop": -7.0, "bike_stand": -10.0, "bike_switch": -8.0, "bump": -5.0, "paper": -12.0}
const VOICE := 3.0
const DUCK := 0.42 # what is left of the others while he speaks

var want := {} # loop -> 0..1
var pitch := {"bike_run": 1.0, "bike_wind": 1.0}
var lines := {} # (the checks: which were told)
var played := {}
var _quiet := false # headless: nothing plays there (sound.gd)
var _loops := {}
var _gain := {}
var _once: Array[AudioStreamPlayer] = []
var _voice := AudioStreamPlayer.new()
var _left := 0.0 # seconds he still speaks
var _duck := 1.0
var _tick := 0.0


func _init() -> void:
	name = "OpeningSound"
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	_quiet = DisplayServer.get_name() == "headless"
	for n in LOOPS:
		var p := AudioStreamPlayer.new()
		var s: AudioStreamOggVorbis = load(DIR + n + ".ogg")
		s.loop = true
		p.stream = s
		p.bus = "Music" if n == "ride_music" else "Sounds"
		p.volume_db = -60.0
		add_child(p)
		_loops[n] = p
		_gain[n] = 0.0
		want[n] = 0.0
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = "Sounds"
		add_child(p)
		_once.append(p)
	_voice.bus = "Sounds"
	_voice.volume_db = VOICE
	add_child(_voice)


func play(n: String, louder := 0.0) -> void:
	played[n] = int(played.get(n, 0)) + 1
	if _quiet:
		return
	var p: AudioStreamPlayer = _once[0]
	for q in _once:
		if not q.playing:
			p = q
			break
	p.stream = load(DIR + n + ".ogg")
	p.volume_db = ONCE[n] + louder
	p.play()


## He says a line; back comes how long it lasts.
func say(n: int) -> float:
	var s: AudioStream = load(DIR + "intro_%02d.ogg" % n)
	lines[n] = int(lines.get(n, 0)) + 1
	_left = s.get_length()
	if not _quiet:
		_voice.stream = s
		_voice.play()
	return _left


func hush() -> void:
	_left = 0.0
	_voice.stop()


func speaking() -> bool:
	return _left > 0.0


func tick(delta: float) -> void:
	_left -= delta
	_duck = move_toward(_duck, DUCK if _left > 0.0 else 1.0, delta * 2.2)
	for n in _loops:
		_gain[n] = move_toward(_gain[n], want[n], delta * (0.9 if n == "ride_music" else 2.4))
	_tick -= delta
	if _quiet or _tick > 0.0: # (not every frame: each write costs the browser something)
		return
	_tick = 0.06
	for n in _loops:
		var p: AudioStreamPlayer = _loops[n]
		if _gain[n] > 0.004:
			p.volume_db = LOOPS[n] + linear_to_db(_gain[n] * _duck)
			p.pitch_scale = pitch.get(n, 1.0)
			if not p.playing:
				p.play()
		elif p.playing:
			p.stop()


## The engine and the wind as fast as he goes (0..1).
func engine(on: bool, fast: float) -> void:
	want.bike_idle = (1.0 - smoothstep(0.02, 0.25, fast)) if on else 0.0
	want.bike_run = smoothstep(0.0, 0.25, fast) * (0.75 + 0.25 * fast) if on else 0.0
	want.bike_wind = smoothstep(0.25, 1.0, fast) if on else 0.0
	pitch.bike_run = 0.72 + 0.62 * fast
	pitch.bike_wind = 0.85 + 0.35 * fast
