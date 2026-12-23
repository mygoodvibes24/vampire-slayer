extends Node
## Which key, mouse button or controller button does what, as the player has it (controls_page.gd is where he changes
## it), remembered between visits. main.gd asks `read()` what an event means, `walk()`, `look()` and `runs()` where the
## sticks are; every text that names a button asks `fill()`.
##
## A button is a short word: "k80" a key (by its place on the keyboard), "m1" a mouse button, "b0" a controller's
## button, "a5" the trigger of a controller the browser knows, "a4:-1:1" an axis of one it does not know (where it
## rests, and where it is when pressed). Every move has a fixed number of places for buttons, and a button that is
## already taken changes places with the new one: so no move can ever be left without.
##
## A controller the browser knows ("standard") always has the same button in the same place, whatever its make: all of
## them share one list. One it does not know numbers its buttons as it likes: each such kind has its own list.

signal changed # a button, or which controller is in use

const PATH := "user://controls.cfg"
const MOVES := ["forward", "back", "left", "right", "sprint", "jump", "attack", "kick", "gun", "reload", "rage", "heal", "cam", "pause"]
const WALK := ["forward", "back", "left", "right"]
const NAMES := {"forward": "Walk forward", "back": "Walk back", "left": "Walk left", "right": "Walk right", "sprint": "Run", "jump": "Jump", "attack": "Attack",
	"kick": "Kick", "gun": "Gun", "reload": "Reload", "rage": "Rage", "heal": "Bandage", "cam": "Camera", "pause": "Pause"}
## (Escape always is Pause besides: it stands in no list, so nothing can take it away.)
const KEYS := {"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "sprint": [KEY_SHIFT], "jump": [KEY_SPACE],
	"attack": [-MOUSE_BUTTON_LEFT], "kick": [KEY_F, -MOUSE_BUTTON_RIGHT], "gun": [KEY_G, -MOUSE_BUTTON_MIDDLE], "reload": [KEY_R], "rage": [KEY_Q], "heal": [KEY_H], "cam": [KEY_C], "pause": [KEY_P]}
const PAD := {"sprint": ["b9", "b7"], "jump": ["b0"], "attack": ["a5", "b2"], "kick": ["b1", "b10"], "gun": ["a4"], "reload": ["b12"], "rage": ["b8", "b13"], "heal": ["b11"], "cam": ["b3"], "pause": ["b6"]}
## A controller the browser does not know: the same places, if it counts its buttons in the usual order.
const ODD_PAD := {"sprint": ["b4", "b10"], "jump": ["b0"], "attack": ["b7", "b2"], "kick": ["b1", "b5"], "gun": ["b6"], "reload": ["b13"], "rage": ["b11", "b14"], "heal": ["b12"], "cam": ["b3"], "pause": ["b9"]}
const ODD_LOOK := [2, 1, 3, 1] # the axis that looks right, which way, the one that looks down, which way
const STANDARD := "standard,Standard Gamepad Mapping,a:b0,b:b1,x:b2,y:b3,leftshoulder:b4,rightshoulder:b5,lefttrigger:+a6,righttrigger:+a7,back:b8,start:b9,leftstick:b10,rightstick:b11,dpup:b12,dpdown:b13,dpleft:b14,dpright:b15,leftx:a0,lefty:a1,rightx:a2,righty:a3,platform:Web"
const TRIGGER := 0.4 # how far a trigger is in when it counts, and is let go again
const LET_GO := 0.34
const DEAD := 0.18 # of the sticks
const KINDS := 8 # so many odd controllers are remembered
const SPECIAL := [KEY_TAB, KEY_BACKSPACE, KEY_ENTER, KEY_KP_ENTER, KEY_INSERT, KEY_DELETE, KEY_HOME, KEY_END, KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN,
	KEY_SHIFT, KEY_KP_MULTIPLY, KEY_KP_DIVIDE, KEY_KP_SUBTRACT, KEY_KP_PERIOD, KEY_KP_ADD, KEY_SECTION]

var keys := {} # move -> its buttons
var pads := {} # "standard", or an odd controller's own name -> move -> its buttons
var looks := {} # an odd controller -> its look stick, as ODD_LOOK
var swap := false # the sticks change places
var invert := false # the look stick, up and down
var last := "keys" # what he played with last: "touch", "keys" or "pad"
var _phone := false
var pad := -1 # the controller in use
var fake := {} # (tests: number -> [name, known, how many buttons])
var _names := {} # number -> what the browser calls it
var _many := {} # number -> how many buttons it has
var _menu_down := {} # "number button" -> what it does in a menu, while it is down
var _labels := {} # key's place -> what is printed there, where it is another letter
var _on := {} # "number button" -> is in
var _rest := {} # "number axis" -> where it is when nobody touches it
var _seen := {} # "number axis" -> its last value, once it has moved at all
var _still := {} # "number axis" -> seconds it has not moved


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_phone = Settings.phone_mode
	last = "touch" if _phone else "keys"
	keys = _usual_keys()
	_load()
	if OS.has_feature("web"): # (Godot 4.3 hands on the triggers as axes 6 and 7, and its own table looks for buttons: they never arrived)
		Input.add_joy_mapping(STANDARD, true)
	_ui()
	_apply()
	get_window().window_input.connect(_see)
	Input.joy_connection_changed.connect(_plugged)


# ---------------------------------------------------------------- the lists
func _usual_keys() -> Dictionary:
	var d := {}
	for m in MOVES:
		d[m] = KEYS[m].map(func(k): return "k%d" % k if k > 0 else "m%d" % -k)
	return d


## A controller's list; `kind` is what pad_kind() says.
func pad_list(kind: String) -> Dictionary:
	if not pads.has(kind):
		pads[kind] = (PAD if kind == "standard" else ODD_PAD).duplicate(true)
	return pads[kind]


func look_axes(kind: String) -> Array:
	return ODD_LOOK if kind == "standard" else looks.get(kind, ODD_LOOK)


## `button` is now what does `move`, in that place. If something else had it, that gets the old one: returned is
## [its move, the button it has now], or [] if nobody had it.
func put(list: Dictionary, move: String, place: int, button: String) -> Array:
	var old: String = list[move][place]
	var hit := []
	for m in list:
		for i in list[m].size():
			if hit.is_empty() and same(list[m][i], button) and not (m == move and i == place):
				list[m][i] = old
				hit = [m, old]
	list[move][place] = button
	return hit


func same(a: String, b: String) -> bool:
	if a == b:
		return true
	if not (":" in a and ":" in b):
		return false
	var p := a.substr(1).split_floats(":")
	var q := b.substr(1).split_floats(":")
	return p[0] == q[0] and absf(p[2] - q[2]) < 0.2


func reset(list: String) -> void:
	if list == "keys":
		keys = _usual_keys()
	else:
		pads.erase(list)
		looks.erase(list)
		swap = false
		invert = false
	commit()


## Something was changed: from now on, and next time.
func commit() -> void:
	_apply()
	_save()
	changed.emit()


## Walking and running with keys goes through the engine's own actions, which let go of everything when the window
## loses the player.
func _apply() -> void:
	for m in MOVES:
		if not InputMap.has_action(m):
			InputMap.add_action(m, DEAD)
		if Input.is_action_pressed(m):
			Input.action_release(m)
		InputMap.action_erase_events(m)
		for b: String in keys[m]:
			if b[0] == "k":
				var e := InputEventKey.new()
				e.physical_keycode = int(b.substr(1)) as Key
				InputMap.action_add_event(m, e)
			elif not Settings.phone_mode: # (there a finger counts as a mouse)
				var e := InputEventMouseButton.new()
				e.button_index = int(b.substr(1)) as MouseButton
				e.device = -1
				InputMap.action_add_event(m, e)


## The engine's own menus know no controller.
func _ui() -> void:
	for q in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B], ["ui_up", JOY_BUTTON_DPAD_UP], ["ui_down", JOY_BUTTON_DPAD_DOWN], ["ui_left", JOY_BUTTON_DPAD_LEFT], ["ui_right", JOY_BUTTON_DPAD_RIGHT]]:
		var e := InputEventJoypadButton.new()
		e.button_index = q[1]
		e.device = -1
		InputMap.action_add_event(q[0], e)
	for q in [["ui_up", JOY_AXIS_LEFT_Y, -1.0], ["ui_down", JOY_AXIS_LEFT_Y, 1.0], ["ui_left", JOY_AXIS_LEFT_X, -1.0], ["ui_right", JOY_AXIS_LEFT_X, 1.0]]:
		var e := InputEventJoypadMotion.new()
		e.axis = q[1]
		e.axis_value = q[2]
		e.device = -1
		InputMap.action_add_event(q[0], e)


# ---------------------------------------------------------------- remembered
func _store() -> String:
	return JSON.stringify({"v": 1, "keys": keys, "pads": pads, "looks": looks, "swap": swap, "invert": invert, "labels": _labels})


func _save() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.vsControls && window.vsControls.set(%s)" % JSON.stringify(_store()), true)
	elif Settings._keeps():
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(_store())


func _load() -> void:
	var s = ""
	if OS.has_feature("web"):
		s = JavaScriptBridge.eval("window.vsControls ? window.vsControls.get() : ''", true)
	elif Settings._keeps() and FileAccess.file_exists(PATH):
		s = FileAccess.get_file_as_string(PATH)
	if s is String:
		restore(s)


## Whatever is in there: only what makes sense is taken, put in one after the other like the player's own changes, so
## that each move has its buttons and none has two moves.
func restore(s: String) -> void:
	keys = _usual_keys()
	pads = {}
	looks = {}
	swap = false
	invert = false
	_labels = {}
	var j := JSON.new()
	if s == "" or s.length() > 60000 or j.parse(s) != OK or not j.data is Dictionary:
		return
	var d: Dictionary = j.data
	_take(keys, d.get("keys"), "km")
	if d.get("pads") is Dictionary:
		for kind in d.pads:
			if kind is String and pads.size() < KINDS:
				_take(pad_list(kind), d.pads[kind], "ba")
	if d.get("looks") is Dictionary:
		for kind in d.looks:
			var l = d.looks[kind]
			if kind != "standard" and looks.size() < KINDS and l is Array and l.size() == 4 and l.all(func(x): return x is float) and int(l[0]) in range(2, 10) and int(l[2]) in range(2, 10) and l[0] != l[2] and absf(l[1]) == 1.0 and absf(l[3]) == 1.0:
				looks[kind] = [int(l[0]), int(l[1]), int(l[2]), int(l[3])]
	swap = d.get("swap") is bool and d.swap
	invert = d.get("invert") is bool and d.invert
	if d.get("labels") is Dictionary:
		for k in d.labels:
			if str(k).is_valid_int() and d.labels[k] is float and _printed(int(d.labels[k])):
				_labels[int(str(k))] = int(d.labels[k])


func _take(list: Dictionary, from, kinds: String) -> void:
	if not from is Dictionary:
		return
	for m in list:
		var l = from.get(m)
		if l is Array:
			for i in mini(l.size(), list[m].size()):
				if l[i] is String and l[i].length() > 1 and l[i][0] in kinds and is_button(l[i]):
					put(list, m, i, l[i])


## Is this a button at all?
func is_button(b: String) -> bool:
	var n := b.substr(1)
	match b[0]:
		"k":
			return n.is_valid_int() and usable(int(n))
		"m":
			return n.is_valid_int() and int(n) in [1, 2, 3, 8, 9]
		"b":
			return n.is_valid_int() and int(n) >= 0 and int(n) < 64
		"a":
			var p := n.split(":")
			if p.size() == 1:
				return n in ["4", "5"]
			return p.size() == 3 and p[0].is_valid_int() and int(p[0]) in range(2, 10) and p[1].is_valid_float() and p[2].is_valid_float() and absf(float(p[1])) < 5.0 and absf(float(p[2])) <= 1.05 and absf(float(p[1]) - float(p[2])) > 0.5
	return false


## Escape is Pause and the way back; Ctrl, Cmd and Alt with a letter and the F keys belong to the browser (Ctrl and W
## closes the page); the locks do not tell when they are let go.
func usable(key: int) -> bool:
	return (key >= 32 and key < 127) or key in SPECIAL or (key >= KEY_KP_0 and key <= KEY_KP_9)


# ---------------------------------------------------------------- the controllers
func _name(dev: int) -> String:
	if fake.has(dev):
		return fake[dev][0]
	if not dev in Input.get_connected_joypads():
		return ""
	if not _names.has(dev):
		_names[dev] = Input.get_joy_name(dev)
		if OS.has_feature("web"): # (the engine calls every one that it knows "Standard Gamepad Mapping")
			var id = JavaScriptBridge.eval("(() => { try { const p = navigator.getGamepads()[%d]; return p ? p.id : ''; } catch (e) { return ''; } })()" % dev, true)
			if id is String and id != "":
				_names[dev] = id
	return _names[dev]


## Is that a button this controller has at all? Only of an odd one can it be another: its list begins with a guess.
func has(dev: int, b: String) -> bool:
	if b[0] != "b" or pad_kind(dev) == "standard":
		return true
	if fake.has(dev):
		return fake[dev].size() < 3 or int(b.substr(1)) < fake[dev][2]
	if not _many.has(dev):
		_many[dev] = 64
		if OS.has_feature("web"): # (the engine reads the first 16)
			var n = JavaScriptBridge.eval("(() => { try { const p = navigator.getGamepads()[%d]; return p ? Math.min(p.buttons.length, 16) : 0; } catch (e) { return 0; } })()" % dev, true)
			if (n is int or n is float) and n > 0:
				_many[dev] = int(n)
	return int(b.substr(1)) < _many[dev]


func connected() -> Array:
	return fake.keys() if not fake.is_empty() else Input.get_connected_joypads()


## "standard", or a name of its own.
func pad_kind(dev: int) -> String:
	if fake.has(dev):
		return "standard" if fake[dev][1] else fake[dev][0]
	if not dev in Input.get_connected_joypads() or Input.is_joy_known(dev):
		return "standard"
	return ("%s %s" % [Input.get_joy_guid(dev), Input.get_joy_name(dev)]).left(120)


## The one in use, or the first there is; -1: none has been seen.
func pad_now() -> int:
	var all := connected()
	return pad if pad in all else all[0] if not all.is_empty() else -1


## Whose words are on it: "sony", "xbox", "nintendo", or "" for any other.
func make(dev: int) -> String:
	var n := _name(dev).to_lower()
	var id := RegEx.create_from_string("vendor: ?([0-9a-f]{4})|^([0-9a-f]{1,4})-[0-9a-f]{1,4}-").search(n)
	var v := "" if id == null else (id.get_string(1) + id.get_string(2)).lpad(4, "0")
	if ("joy-con (l)" in n or "joy-con (r)" in n) and not "l/r" in n: # (half a pair, held on its side)
		return ""
	if v == "045e" or "xbox" in n or "xinput" in n or "x-box" in n:
		return "xbox"
	if v == "054c" or "playstation" in n or "dualshock" in n or "dualsense" in n or n.begins_with("wireless controller"):
		return "sony"
	if v == "057e" or "nintendo" in n or "joy-con" in n or "switch" in n or n.begins_with("pro controller"):
		return "nintendo"
	return ""


func _plugged(dev: int, there: bool) -> void:
	_names.erase(dev)
	_many.erase(dev)
	for d in [_on, _rest, _seen, _still, _menu_down]:
		for k: String in d.keys():
			if k.begins_with("%d " % dev):
				d.erase(k)
	if not there and pad == dev:
		pad = -1
	changed.emit()


## Every event, before the game has it.
func _see(e: InputEvent) -> void:
	var now := ""
	if e is InputEventScreenTouch:
		now = "touch"
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		now = "keys"
	elif e is InputEventKey:
		now = "keys"
		if e.pressed and not (e.shift_pressed or e.alt_pressed or e.ctrl_pressed) and e.physical_keycode > 32 and e.physical_keycode < 127 and _printed(e.keycode):
			if e.keycode != e.physical_keycode:
				_labels[int(e.physical_keycode)] = int(e.keycode)
			else:
				_labels.erase(int(e.physical_keycode))
	elif e is InputEventJoypadButton and e.pressed:
		now = "pad"
	elif e is InputEventJoypadMotion:
		_moved(e.device, e.axis, e.axis_value)
		if absf(e.axis_value) > 0.6 and pad_kind(e.device) == "standard":
			now = "pad"
	if now == "" or (now == "touch" and not Settings.phone_mode):
		return
	var other: bool = now != last or (now == "pad" and e.device != pad)
	last = now
	if now == "pad":
		pad = e.device
	if other:
		changed.emit()


func _printed(k: int) -> bool:
	return k > 32 and k < KEY_SPECIAL


## Where an axis rests is learnt as it goes: a trigger that is worn, or counts from -1, or a cross that says 3.3 for
## nothing.
func _moved(dev: int, axis: int, x: float) -> void:
	var k := "%d %d" % [dev, axis]
	if pad_kind(dev) == "standard":
		if axis >= JOY_AXIS_TRIGGER_LEFT:
			_rest[k] = clampf(minf(x, _rest.get(k, x)), 0.0, 0.6)
	elif absf(x) > 1.05:
		_rest[k] = x
	elif not _seen.has(k) and axis >= 2 and axis <= 5 and x < -0.85: # (it said 0 as long as nobody had touched it)
		_rest[k] = -1.0
	_seen[k] = x
	_still[k] = 0.0


func rest(dev: int, axis: int) -> float:
	return _rest.get("%d %d" % [dev, axis], 0.0)


## 0..1 how far a button is in. An axis of an odd controller says 0 till it is first moved, which can mean anything.
func depth(dev: int, b: String) -> float:
	if b[0] == "b":
		return 1.0 if Input.is_joy_button_pressed(dev, int(b.substr(1)) as JoyButton) else 0.0
	if b[0] != "a":
		return 0.0
	var p := b.substr(1).split_floats(":")
	var x := Input.get_joy_axis(dev, int(p[0]) as JoyAxis)
	if p.size() == 1:
		var r := rest(dev, int(p[0]))
		return clampf((x - r) / (1.0 - r), 0.0, 1.0)
	if not _seen.has("%d %d" % [dev, int(p[0])]):
		return 0.0
	if absf(p[1]) > 1.05: # one of the four ways of a cross, or between it and the next
		return 1.0 if absf(x - p[2]) < 0.3 else 0.0
	var d := clampf((x - p[1]) / (p[2] - p[1]), 0.0, 1.0)
	return d if absf(p[1]) < 0.5 else clampf((d - 0.3) / 0.7, 0.0, 1.0) # (so that the middle of its way, which is 0, is not in)


## Is it in: a trigger has to come further out again before it is let go.
func _held(dev: int, b: String) -> bool:
	return depth(dev, b) >= (LET_GO if _on.get("%d %s" % [dev, b], false) else TRIGGER)


func _process(delta: float) -> void:
	for dev in connected():
		var kind := pad_kind(dev)
		if kind != "standard":
			for a in range(2, 6): # an axis that stands at its end is no stick, but a trigger at rest
				var k := "%d %d" % [dev, a]
				if _seen.has(k):
					_still[k] += delta
					var x: float = _seen[k]
					if _still[k] > 1.5 and absf(x) > 0.95 and absf(x) < 1.05:
						_rest[k] = signf(x)
					elif _still[k] > 0.5 and absf(x) < 0.25:
						_rest[k] = 0.0
		var list := pad_list(kind)
		for m in list: # (what the game did not get to see: it was paused, or somebody else took the event)
			for b: String in list[m]:
				if b[0] == "a":
					_on["%d %s" % [dev, b]] = _held(dev, b)
		if kind == "standard":
			for b in ["a4", "a5"]: # (one that has no move is still a button: press())
				_on["%d %s" % [dev, b]] = _held(dev, b)


## Any button at all, a trigger too, but not Pause: the scene is skipped, the fight begins again.
func press(e: InputEvent, held := false) -> bool: # (`held`: a key that repeats counts too)
	if e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton or e is InputEventScreenTouch:
		return e.is_pressed() and (held or not e.is_echo()) and not is_pause(e)
	if not e is InputEventJoypadMotion:
		return false
	var kind := pad_kind(e.device)
	var list := pad_list(kind)
	var all := [] # (only looked at: what is not taken here, read() must still find)
	for m in list:
		for b: String in list[m]:
			if b[0] == "a" and int(b.substr(1).get_slice(":", 0)) == e.axis and _held(e.device, b) and not _on.get("%d %s" % [e.device, b], false):
				if m == "pause":
					return false
				all.append(b)
	var free := "a%d" % e.axis
	if kind == "standard" and free in ["a4", "a5"] and not free in all and _held(e.device, free) and not _on.get("%d %s" % [e.device, free], false):
		all.append(free)
	for b in all:
		_on["%d %s" % [e.device, b]] = true
	return not all.is_empty()


## In a menu the cross of an odd controller, where it is buttons, moves as anybody's would; and on one of Nintendo's the
## right button, A, says yes and the lower one, B, goes back.
func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton and e.button_index <= 1:
		var k := "%d b%d" % [e.device, e.button_index]
		var does: String = _menu_down.get(k, "")
		if e.pressed and make(e.device) == "nintendo" and (get_tree().paused or get_viewport().gui_get_focus_owner() != null):
			does = ["ui_cancel", "ui_accept"][e.button_index]
			_menu_down[k] = does
		if does != "":
			if not e.pressed:
				_menu_down.erase(k)
			var a := InputEventAction.new()
			a.action = does
			a.pressed = e.pressed
			Input.parse_input_event(a)
			get_viewport().set_input_as_handled()
			return
	if e is InputEventJoypadButton and get_tree().paused and e.button_index >= 11 and pad_kind(e.device) != "standard" and not is_pause(e):
		if e.button_index in range(12, 16):
			var a := InputEventAction.new()
			a.action = ["ui_up", "ui_down", "ui_left", "ui_right"][e.button_index - 12]
			a.pressed = e.pressed
			Input.parse_input_event(a)
		get_viewport().set_input_as_handled()


## What an event means: [[move, down?, which of its places], ...]. One press is one, however long it is held or however
## much a trigger trembles.
func read(e: InputEvent) -> Array:
	if e is InputEventKey:
		if e.echo:
			return []
		if e.physical_keycode == KEY_ESCAPE or e.keycode == KEY_ESCAPE:
			return [["pause", e.pressed, 0]]
		return _find(keys, "k%d" % e.physical_keycode, e.pressed)
	if e is InputEventMouseButton:
		return [] if Settings.phone_mode else _find(keys, "m%d" % e.button_index, e.pressed)
	if e is InputEventJoypadButton:
		return _find(pad_list(pad_kind(e.device)), "b%d" % e.button_index, e.pressed)
	var all := []
	if e is InputEventJoypadMotion:
		var list := pad_list(pad_kind(e.device))
		for m in list:
			for i in list[m].size():
				var b: String = list[m][i]
				if b[0] == "a" and int(b.substr(1).get_slice(":", 0)) == e.axis:
					var k := "%d %s" % [e.device, b]
					var now := _held(e.device, b)
					if now != _on.get(k, false):
						_on[k] = now
						all.append([m, now, i])
	return all


func _find(list: Dictionary, b: String, down: bool) -> Array:
	for m in list:
		var i: int = list[m].find(b)
		if i >= 0:
			return [[m, down, i]]
	return []


## (of a key or a button, not of a trigger)
func is_pause(e: InputEvent) -> bool:
	return not e is InputEventJoypadMotion and read(e).any(func(q): return q[0] == "pause")


func _stick(walks: bool) -> Vector2: # x right, y down
	var most := [0.0, 0.0, 0.0, 0.0]
	for dev in connected() if not connected().is_empty() else [0]:
		var kind := pad_kind(dev)
		var l: Array = [0, 1, 1, 1] if walks != swap else look_axes(kind)
		var v := [0.0, 0.0]
		for i in 2:
			var a: int = l[i * 2]
			if kind != "standard" and (absf(rest(dev, a)) > 0.5 or _bound(kind, a)): # (a trigger, not a stick)
				continue
			v[i] = clampf(Input.get_joy_axis(dev, a as JoyAxis) * l[i * 2 + 1], -1.0, 1.0)
		for q in [[0, -v[0]], [1, v[0]], [2, -v[1]], [3, v[1]]]:
			most[q[0]] = maxf(most[q[0]], q[1])
	return Vector2(most[1] - most[0], most[3] - most[2])


func _bound(kind: String, axis: int) -> bool:
	return pad_list(kind).values().any(func(l): return l.any(func(b): return b.begins_with("a%d:" % axis)))


func _dead(v: Vector2) -> Vector2:
	var l := v.length()
	return Vector2.ZERO if l <= DEAD else v / l * minf(1.0, inverse_lerp(DEAD, 1.0, l))


## x right, y forward: the keys and the stick, whichever says more.
func walk() -> Vector2:
	var s := _stick(true)
	var f := func(m: String, x: float) -> float: return maxf(Input.get_action_raw_strength(m), x)
	return _dead(Vector2(f.call("right", s.x) - f.call("left", -s.x), f.call("forward", -s.y) - f.call("back", s.y)))


func look() -> Vector2:
	var v := _dead(_stick(false))
	return Vector2(v.x, -v.y) if invert else v


func runs() -> bool:
	if Input.is_action_pressed("sprint"):
		return true
	for dev in connected() if not connected().is_empty() else [0]:
		if pad_list(pad_kind(dev)).sprint.any(func(b): return _held(dev, b)):
			return true
	return false


# ---------------------------------------------------------------- what they are called
const POSITION := {0: "Bottom button", 1: "Right button", 2: "Left button", 3: "Top button", 4: "Select", 5: "Home", 6: "Start", 7: "Left stick press", 8: "Right stick press",
	9: "Left shoulder", 10: "Right shoulder", 11: "D-pad up", 12: "D-pad down", 13: "D-pad left", 14: "D-pad right", "4": "Left trigger", "5": "Right trigger"}
const OWN := {
	"xbox": {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 6: "Menu", 7: "LS press", 8: "RS press", 9: "LB", 10: "RB", "4": "LT", "5": "RT"},
	"sony": {0: "Cross", 1: "Circle", 2: "Square", 3: "Triangle", 4: "Share", 5: "PS", 6: "Options", 7: "L3", 8: "R3", 9: "L1", 10: "R1", "4": "L2", "5": "R2"},
	"nintendo": {0: "B", 1: "A", 2: "Y", 3: "X", 4: "Minus", 6: "Plus", 7: "L stick press", 8: "R stick press", 9: "L", 10: "R", "4": "ZL", "5": "ZR"},
}
const KEY_WORDS := {KEY_SPACE: "Space", KEY_UP: "Up arrow", KEY_DOWN: "Down arrow", KEY_LEFT: "Left arrow", KEY_RIGHT: "Right arrow", KEY_PAGEUP: "Page up", KEY_PAGEDOWN: "Page down",
	KEY_KP_ENTER: "Num Enter", KEY_KP_ADD: "Num +", KEY_KP_SUBTRACT: "Num -", KEY_KP_MULTIPLY: "Num *", KEY_KP_DIVIDE: "Num /", KEY_KP_PERIOD: "Num .", KEY_SECTION: "Key by left Shift"}
const MICE := {1: "Left click", 2: "Right click", 3: "Middle click", 8: "Mouse side 1", 9: "Mouse side 2"}


func word(b: String, dev := -1) -> String:
	var n := int(b.substr(1).get_slice(":", 0))
	match b[0]:
		"m":
			return MICE.get(n, "Mouse %d" % n)
		"k":
			if KEY_WORDS.has(n):
				return KEY_WORDS[n]
			if n >= KEY_KP_0 and n <= KEY_KP_9:
				return "Num %d" % (n - KEY_KP_0)
			if n < 127:
				return String.chr(_labels.get(n, n)).to_upper()
			return OS.get_keycode_string(n)
	if pad_kind(dev) != "standard":
		if b[0] == "b":
			return "Button %d" % (n + 1)
		var p := b.substr(1).split_floats(":")
		if p.size() == 3 and absf(p[1]) > 1.05:
			return ["D-pad up", "D-pad right", "D-pad down", "D-pad left"][clampi(roundi((p[2] + 1.0) / 0.571), 0, 3)]
		return "Axis %d %s" % [n + 1, "+" if p.size() == 3 and p[2] > p[1] else "-"]
	var what = n if b[0] == "b" else str(n)
	var own: Dictionary = OWN.get(make(dev), {})
	if what is int and what == 4 and own.get(4) == "Share" and ("dualsense" in _name(dev).to_lower() or "0ce6" in _name(dev).to_lower() or "0df2" in _name(dev).to_lower()):
		return "Create"
	return own.get(what, POSITION.get(what, "Button %d" % (n + 1)))


## A thumb on the screen, and no controller in his hands.
func by_touch() -> bool:
	if _phone != Settings.phone_mode: # (Phone Mode was turned on or off: it begins from there)
		_phone = Settings.phone_mode
		last = "touch" if _phone else "keys"
	return Settings.phone_mode and last == "touch"


func _in_use() -> Dictionary:
	return pad_list(pad_kind(pad_now())) if last == "pad" else keys


## A text with the player's own buttons in it: "{kick}" is the first one that kicks, "{kick+}" all of them.
func fill(s: String) -> String:
	var list := _in_use()
	for m in MOVES:
		if not list.has(m):
			continue
		var w: Array = list[m].filter(func(b): return last != "pad" or has(pad_now(), b)).map(func(b): return word(b, pad_now()))
		if w.is_empty():
			w = ["Set it in Controls"]
		s = s.replace("{%s}" % m, w[0]).replace("{%s+}" % m, " or ".join(w))
	return s


## What it says with a thumb, or with buttons.
func say(thumb: String, buttons: String) -> String:
	return thumb if by_touch() else fill(buttons)
