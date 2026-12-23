extends Node
## The game's sounds: a few players made once, every clip loaded up front. Ogg only: a WAV on the web
## crashed the iPhone. Three volumes, all in Options: Sounds, Music, and Rain and city.

const DIR := "res://assets/audio/"
## name -> [clips, loudness (dB)]
const CLIPS := {
	"swing": [["knife_slash_1", "knife_slash_2", "sword_swing_1"], -7.0],
	"swing_heavy": [["heavy_whoosh_1", "heavy_whoosh_2"], -3.0],
	"cut": [["sword_hit_1", "sword_hit_2"], -6.0],
	"flesh": [["flesh_hit_1", "flesh_hit_2", "flesh_hit_3"], -4.0],
	"hiss": [["vamp_hiss"], -12.0],
	"growl": [["growl_1", "growl_2"], -3.0],
	"cloth": [["cloth"], -9.0],
	"heart": [["heartbeat"], -8.0],
	"fall": [["body_fall"], -5.0],
	"roar": [["rage_roar_1", "rage_roar_2"], -1.0],
	"breath": [["rage_breath"], -7.0],
	"breath_out": [["rage_out"], -8.0],
	"burn": [["vamp_burn"], -9.0],
	"step": [["step_wet_1", "step_wet_2"], -17.0],
	"draw": [["sword_draw"], -11.0],
	"sheathe": [["sword_sheathe"], -12.0],
	"shot": [["pistol_shot_1", "pistol_shot_2"], -1.0],
	"empty": [["pistol_empty"], -9.0],
	"load": [["pistol_load"], -9.0],
	"slide": [["pistol_slide"], -10.0],
	"holster": [["holster"], -14.0],
	"case": [["case_drop"], -17.0],
	"ricochet": [["ricochet"], -9.0],
	"silver": [["silver_burn"], -11.0],
	"radio": [["radio_in_1", "radio_in_2"], -17.0],
	"key": [["radio_key"], -21.0],
	"pound": [["pound_1", "pound_2"], -3.0],
	"lamp": [["lamp_out"], -9.0],
	"lamp_out": [["lamp_out"], -9.0], # (by this name the club asks for it)
	"bolt": [["bolt"], -8.0],
	"ring": [["ring"], -6.0],
	"swell": [["swell"], -9.0],
	"horn": [["horn_1"], -10.0],
	"horn_long": [["horn_2"], -14.0],
	"brakes": [["brakes"], -14.0],
	"bump": [["bump"], -3.0],
	"paper": [["paper"], -12.0],
	"door_big": [["door_big"], -6.0],
	"crowd_hiss": [["crowd_hiss"], -5.0],
	"music_stop": [["music_stop"], -5.0],
	"switch_big": [["switch_big"], -6.0],
	"lift_bell": [["lift_bell"], -12.0],
	"lift_run": [["lift_run"], -10.0],
	"bike_start": [["bike_start"], -5.0],
	"bike_stop": [["bike_stop"], -6.0],
	"bike_stand": [["bike_stand"], -11.0],
	"bike_switch": [["bike_switch"], -12.0],
	"lair_door": [["lair_door"], -6.0],
}
const BEDS := {"street": -13.0, "rain_patter": -20.0}
const ROLL := -13.0 # a car going by: its engine and its tyres on the wet street
## Music (tools/club/music.py), a loop at a time. The first two are the same music, heard in the room and through walls.
const MUSIC := {"club_party": -12.0, "club_wall": -9.0, "club_fight": -12.0, "club_dread": -13.0, "ride_music": -14.0}
## The motorcycle (tools/ride/sounds.py), and the clocks over his cellar: loops that go on together, each as loud as it is told.
const LOOPS := {"bike_idle": -9.0, "bike_run": -11.0, "bike_wind": -17.0, "lair_clocks": -20.0}
const SAME := ["club_party", "club_wall"]
const FAR := [["siren_far", -25.0], ["wind_gust_1", -22.0], ["wind_gust_2", -23.0]]
const FAR_EVERY := [22.0, 48.0] # seconds between far-off sounds

var on := false # the street is heard once play has begun (browsers hold sound back until a touch)
var played := {} # name -> times (the checks read this)
var _streams := {}
var _flat: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []
var _beds: Array[AudioStreamPlayer] = []
var traffic: Node3D # traffic.gd: the two nearest cars are heard
var _rolls: Array = [] # [player, the car it goes with, how loud it is now]
var _far := AudioStreamPlayer.new()
var _far_t := 14.0
var _bed_gain := 0.0
var _last := {}
var music_now := "" # what plays, or ""
var _music: Array = [] # {player, name, gain, to, speed}
var _loops := {} # name -> its player
var _voice: AudioStreamPlayer
const UNDER := 0.38 # what is left of the music and of what runs on (LOOPS) while the story is told over it
var told := false # it is being told (lines.gd)
var dip := 1.0 # and so much is left of them now
var _dipped := 1.0
var _muffled := 0.0
static var _dull: Array = [] # what takes the treble off the city and the music (a browser plays its sounds past it)
var _in := false # indoors: no rain, no street


func _init() -> void:
	name = "Sound"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	for b in ["Sounds", "Street", "Music"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	if _dull.is_empty() and not OS.has_feature("web"):
		for b in ["Street", "Music"]:
			var f := AudioEffectLowPassFilter.new()
			f.cutoff_hz = 20000.0
			AudioServer.add_bus_effect(AudioServer.get_bus_index(b), f)
			_dull.append(f)
	for n in CLIPS:
		for c in CLIPS[n][0]:
			_streams[c] = load(DIR + c + ".ogg")
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = "Sounds"
		add_child(p)
		_flat.append(p)
	for i in 5:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Sounds"
		p.unit_size = 5.0
		p.max_distance = 45.0
		p.attenuation_filter_cutoff_hz = 20500.0
		add_child(p)
		_placed.append(p)
	for i in 2:
		var p := AudioStreamPlayer3D.new()
		var s: AudioStreamOggVorbis = load(DIR + "car_by.ogg")
		s.loop = true
		p.stream = s
		p.bus = "Sounds"
		p.unit_size = 4.5
		p.max_distance = 60.0
		p.attenuation_filter_cutoff_hz = 20500.0
		add_child(p)
		_rolls.append([p, null, 0.0])
	for b in BEDS:
		var p := AudioStreamPlayer.new()
		var s: AudioStreamOggVorbis = load(DIR + b + ".ogg")
		s.loop = true
		p.stream = s
		p.bus = "Street"
		p.volume_db = -60.0
		add_child(p)
		_beds.append(p)
	_far.bus = "Street"
	add_child(_far)
	Settings.changed.connect(apply)
	apply()


## The city and the music fall back (0..1) behind his heart while he rages (main.gd). What he strikes stays as loud as it is.
func muffle(much: float) -> void:
	much = snappedf(much, 0.02)
	if much == _muffled:
		return
	_muffled = much
	for f in _dull:
		f.cutoff_hz = 20000.0 * pow(0.035, much)
	apply()


func apply() -> void:
	for b in [["Sounds", Settings.sound_volume], ["Street", Settings.street_volume], ["Music", Settings.music_volume]]:
		var i := AudioServer.get_bus_index(b[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(b[1], 0.001)) - (0.0 if b[0] == "Sounds" else (9.0 if b[0] == "Street" else 6.5)) * _muffled)
		AudioServer.set_bus_mute(i, b[1] < 0.01)


func start() -> void:
	on = true
	if DisplayServer.get_name() == "headless": # (see play())
		return
	for p in _beds:
		if not p.playing:
			p.play()


func play(n: String, at = null, louder := 0.0, pitch := 1.0) -> void:
	if not on:
		return
	if DisplayServer.get_name() == "headless":
		# The checks only count. Nothing plays there: Godot's mixer runs in a thread of its own, and at thousands of
		# frames a second it now and then read a player's volumes after the engine had freed them, and crashed.
		played[n] = int(played.get(n, 0)) + 1
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, -1000)) < 45:
		return
	_last[n] = now
	played[n] = int(played.get(n, 0)) + 1
	var c: Array = CLIPS[n]
	var p = _free(_flat if at == null else _placed)
	p.stream = _streams[(c[0] as Array).pick_random()]
	p.volume_db = c[1] + louder
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	if at != null:
		p.global_position = at
	p.play()


## The two cars that matter, each with a player of its own till it is far away.
func _roll(delta: float) -> void:
	if traffic == null:
		return
	var ear := get_viewport().get_camera_3d()
	if ear == null:
		return
	var paused := get_tree().paused
	for r in _rolls:
		var p: AudioStreamPlayer3D = r[0]
		var c = r[1]
		var gone: bool = c == null or not c.on or c.at.origin.distance_to(ear.global_position) > 52.0
		var loud := 0.0 if gone or paused else clampf(0.30 + c.v / 9.0, 0.0, 1.1)
		r[2] = move_toward(r[2], loud, delta * 2.5)
		if gone and r[2] <= 0.01:
			r[1] = null
			if p.playing:
				p.stop()
			var least := 48.0
			for o in traffic.out():
				var d: float = o.at.origin.distance_to(ear.global_position)
				if d < least and not _rolls.any(func(q): return q[1] == o):
					least = d
					r[1] = o
			continue
		if not p.playing:
			p.play(randf() * 3.0)
		if c.on:
			p.global_position = c.at.origin + Vector3.UP * 0.5
		p.volume_db = ROLL + linear_to_db(maxf(r[2], 0.001))
		p.pitch_scale = clampf(0.72 + c.v * 0.045 + maxf(c.a, 0.0) * 0.03, 0.6, 1.35)


## Changes the music over `secs`; "": none. `louder` in dB.
func music(n: String, secs := 1.5, louder := 0.0) -> void:
	music_now = n
	if DisplayServer.get_name() == "headless" or not on:
		return
	var from := 0.0
	var found := false
	for m in _music:
		if m.name == n:
			m.to = db_to_linear(louder)
			found = true
		else:
			if n in SAME and m.name in SAME and m.player.playing:
				from = m.player.get_playback_position()
			m.to = 0.0
		m.speed = 1.0 / maxf(secs, 0.02)
	if n == "" or found:
		return
	var p := AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load(DIR + n + ".ogg")
	s.loop = true
	p.stream = s
	p.bus = "Music"
	p.volume_db = -60.0
	add_child(p)
	p.play(from)
	_music.append({"player": p, "name": n, "gain": 0.0, "to": db_to_linear(louder), "speed": 1.0 / maxf(secs, 0.02)})


## One of LOOPS, `gain` 0 to 1 (0: it stops), at a pitch of its own. Asked for every frame while it is heard.
func loop(n: String, gain: float, pitch := 1.0) -> void:
	if DisplayServer.get_name() == "headless" or not on:
		return
	var p: AudioStreamPlayer = _loops.get(n)
	if gain <= 0.001:
		if p != null:
			p.stop()
			p.queue_free()
			_loops.erase(n)
		return
	if p == null:
		p = AudioStreamPlayer.new()
		var s: AudioStreamOggVorbis = load(DIR + n + ".ogg")
		s.loop = true
		p.stream = s
		p.bus = "Sounds"
		p.volume_db = -60.0
		p.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(p)
		p.play()
		_loops[n] = p
	p.volume_db = LOOPS[n] + linear_to_db(maxf(gain * dip, 0.001))
	p.pitch_scale = pitch


## Somebody's recorded words (lines.gd); null: he is cut off.
func voice(s: AudioStream) -> void:
	if DisplayServer.get_name() == "headless" or (s == null and _voice == null):
		return
	if _voice == null:
		_voice = AudioStreamPlayer.new()
		_voice.bus = "Sounds"
		_voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(_voice)
	_voice.stop()
	if s != null:
		_voice.stream = s
		_voice.play()


## The rain and the street are shut out.
func indoors(yes: bool) -> void:
	_in = yes


func _play_music(delta: float) -> void:
	for i in range(_music.size() - 1, -1, -1):
		var m: Dictionary = _music[i]
		var to: float = m.to * (0.35 if get_tree().paused else 1.0)
		if absf(m.gain - to) > 0.001 or dip != _dipped and m.to > 0.0:
			m.gain = move_toward(m.gain, to, delta * m.speed)
			m.player.volume_db = MUSIC[m.name] + linear_to_db(maxf(m.gain * dip, 0.001))
		elif m.to <= 0.0:
			m.player.queue_free()
			_music.remove_at(i)
	_dipped = dip


func _free(list: Array) -> Node:
	for p in list:
		if not p.playing:
			return p
	var oldest: Node = list.pop_front()
	list.append(oldest)
	return oldest


func _process(delta: float) -> void:
	if not get_tree().paused:
		dip = move_toward(dip, UNDER if told else 1.0, delta * (3.0 if told else 1.2))
	if not on or DisplayServer.get_name() == "headless":
		return
	_play_music(delta)
	var gain := move_toward(_bed_gain, 0.0 if _in else 0.35 if get_tree().paused else 1.0, delta * 0.8)
	if gain != _bed_gain: # (every write makes the engine swap a block its mixer may be reading)
		_bed_gain = gain
		for i in _beds.size():
			_beds[i].volume_db = BEDS.values()[i] + linear_to_db(maxf(_bed_gain, 0.001))
	_roll(delta)
	_far_t -= delta
	if _far_t <= 0.0 and not _in and not get_tree().paused:
		_far_t = randf_range(FAR_EVERY[0], FAR_EVERY[1])
		var f: Array = FAR.pick_random()
		_far.stream = load(DIR + f[0] + ".ogg")
		_far.volume_db = f[1]
		_far.play()
