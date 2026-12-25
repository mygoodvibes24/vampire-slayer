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
	"burn": [["vamp_burn"], -9.0],
	"cloth": [["cloth"], -9.0],
	"heart": [["heartbeat"], -8.0],
	"fall": [["body_fall"], -5.0],
	"roar": [["rage_roar_1", "rage_roar_2"], -1.0],
	"breath": [["rage_breath"], -7.0],
	"breath_out": [["rage_out"], -8.0],
	"step": [["step_wet_1", "step_wet_2"], -17.0],
	"draw": [["sword_draw"], -11.0],
	"sheathe": [["sword_sheathe"], -12.0],
	"shot": [["pistol_shot_1", "pistol_shot_2"], -6.5],
	"empty": [["pistol_empty"], -9.0],
	"load": [["pistol_load"], -9.0],
	"slide": [["pistol_slide"], -10.0],
	"holster": [["holster"], -14.0],
	"case": [["case_drop"], -17.0],
	"ricochet": [["ricochet"], -9.0],
	"silver": [["silver_burn"], -11.0],
	"doors": [["door_big"], -4.0],
	"crowd": [["crowd_hiss"], -9.0],
	"stop": [["music_stop"], -5.0],
	"switch": [["switch_big"], -6.0],
	"pound": [["pound_1", "pound_2"], -5.0],
	"lamp": [["lamp_out"], -6.0],
	"lift": [["lift_run"], -13.0],
	"swell": [["wind_gust_1"], -8.0],
	"bell": [["lift_bell"], -8.0],
	"radio": [["radio_in_1", "radio_in_2"], -2.0],
	"noise": [["radio_noise"], -7.0],
	"radio_key": [["radio_key"], -2.0],
	"horn": [["horn_1", "horn_2"], -13.0],
	"brakes": [["brakes"], -14.0],
}
const BEDS := {"street": -13.0}
const PULSE := -7.0 # the low drum and bass under a fight (make/music.py)
const FAR := [["siren_far", -25.0], ["wind_gust_1", -22.0], ["wind_gust_2", -23.0]]
const FAR_EVERY := [22.0, 48.0] # seconds between far-off sounds

var on := false # the street is heard once play has begun (browsers hold sound back until a touch)
var played := {} # name -> times (the checks read this)
var _streams := {}
var _flat: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []
var _beds: Array[AudioStreamPlayer] = []
var _rolls: Array[AudioStreamPlayer3D] = [] # tyres on the wet road: the two nearest cars
var _far := AudioStreamPlayer.new()
var _far_t := 14.0
var _bed_gain := 0.0
var beat := 0.0 # 0..1 how much of a fight there is: so loud the pulse becomes (main.gd)
var _beat_gain := 0.0
var _pulse := AudioStreamPlayer.new()
var _last := {}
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
	AudioServer.set_bus_volume_db(0, -4.0) # (room for a roar, a shot and a blow at once)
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
		p.volume_db = -60.0
		add_child(p)
		_rolls.append(p)
	for b in BEDS:
		var p := AudioStreamPlayer.new()
		var s: AudioStreamOggVorbis = load(DIR + b + ".ogg")
		s.loop = true
		p.stream = s
		p.bus = "Street"
		p.volume_db = -60.0
		add_child(p)
		_beds.append(p)
	var tune: AudioStreamOggVorbis = load(DIR + "fight_pulse.ogg")
	tune.loop = true
	_pulse.stream = tune
	_pulse.bus = "Music"
	add_child(_pulse)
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


## The cars that are heard: [place, how fast], the nearest first (main.gd).
func roll(list: Array) -> void:
	if not on or DisplayServer.get_name() == "headless":
		return
	for i in _rolls.size():
		var p := _rolls[i]
		var loud := 0.0
		if i < list.size():
			p.global_position = list[i][0]
			loud = clampf(absf(list[i][1]) / 8.0, 0.0, 1.0)
		if loud > 0.03:
			p.volume_db = -13.0 + linear_to_db(loud)
			p.pitch_scale = 0.85 + 0.25 * loud
			if not p.playing:
				p.play()
		elif p.playing:
			p.stop()


func _free(list: Array) -> Node:
	for p in list:
		if not p.playing:
			return p
	var oldest: Node = list.pop_front()
	list.append(oldest)
	return oldest


func _process(delta: float) -> void:
	if not on or DisplayServer.get_name() == "headless":
		return
	var gain := move_toward(_bed_gain, 0.0 if _in else 0.35 if get_tree().paused else 1.0, delta * 0.8)
	if gain != _bed_gain: # (every write makes the engine swap a block its mixer may be reading)
		_bed_gain = gain
		for i in _beds.size():
			_beds[i].volume_db = BEDS.values()[i] + linear_to_db(maxf(_bed_gain, 0.001))
	var much := move_toward(_beat_gain, beat * (0.3 if get_tree().paused else 1.0), delta * (1.4 if beat > _beat_gain else 0.4))
	if much != _beat_gain:
		_beat_gain = much
		_pulse.volume_db = PULSE + linear_to_db(maxf(much, 0.001))
		if much > 0.0 and not _pulse.playing:
			_pulse.play()
		elif much <= 0.0:
			_pulse.stop()
	_far_t -= delta
	if _far_t <= 0.0 and not _in and not get_tree().paused:
		_far_t = randf_range(FAR_EVERY[0], FAR_EVERY[1])
		var f: Array = FAR.pick_random()
		_far.stream = load(DIR + f[0] + ".ogg")
		_far.volume_db = f[1]
		_far.play()
