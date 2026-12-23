extends ColorRect
## Pause, Controls: every move with the keys and mouse buttons, or the controller's buttons, that do it (controls.gd).
## Choose one, press what it shall be. All of it can be done with a finger, the mouse, keys or a controller alone.

signal closed

const WAIT := 10.0 # seconds till it stops waiting for a press
const WAIT_PAD := 6.0 # with a controller, whose every button can be the one: waiting is the only way back
const UNSET := "Set it" # no button of this controller does it yet
const ROW := 76.0
const BONE := Color(0.93, 0.91, 0.86)
const DIM := Color(0.66, 0.62, 0.60)
const RED := Color(0.95, 0.40, 0.32)
const NOTES := {"sprint": "tap: dash", "attack": "hold: heavy cut", "gun": "hold: aim", "pause": "Esc works too"}
const PAD_ROWS := ["sprint", "jump", "attack", "kick", "gun", "reload", "rage", "heal", "cam", "pause"]

var main: Node
var tab := "keys" # or "pad"
var waiting := {} # what a press is awaited for: {"move", "place"} or {"stick": 0 right, 1 down}
var _left := 0.0 # seconds
var _by_pad := false # and it was a controller that asked for it
var _kind := "standard"
var _hinting := true # the line on top says what to do, not what was done
var _at := 0 # when that was last counted
var _base := {} # "number axis" -> where it was when the waiting began
var _swallow := [] # [button, controller]: what was just chosen does nothing till it is let go
var _found := [] # of the stick: the axis and the way it went to the right
var _sheet: PanelContainer
var _tabs := {}
var _reset: Button
var _sure := 0.0 # Reset asks once more for so long
var _note: Label
var _lists := {}
var _chips := {} # "keys jump 0" -> its button
var _ask: ColorRect
var _what: Label
var _how: Label
var _count: Label
var _cancel: Button


func _init() -> void:
	name = "ControlsPage"
	color = Color(0.02, 0.012, 0.018, 0.80)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _ready() -> void:
	_sheet = PanelContainer.new()
	_sheet.add_theme_stylebox_override("panel", main._box(Color(0.055, 0.045, 0.058), Color(0.62, 0.09, 0.09), 3, 16))
	_sheet.set_anchors_preset(Control.PRESET_CENTER)
	_sheet.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_sheet)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 8)
	_sheet.add_child(all)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	all.add_child(top)
	top.add_child(_button("Back", 150, close))
	for t in [["keys", "Keyboard and mouse"], ["pad", "Controller"]]:
		_tabs[t[0]] = _button(t[1], 300, func(): _show(t[0]))
		top.add_child(_tabs[t[0]])
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	_reset = _button("Reset", 210, _on_reset)
	top.add_child(_reset)
	_note = _label("", 23, BONE)
	_note.custom_minimum_size.y = 34
	_note.clip_text = true
	all.add_child(_note)
	_lists["keys"] = _list(all, Controls.MOVES.map(func(m): return [m, Controls.NAMES[m], NOTES.get(m, "")]))
	_lists["pad"] = _list(all, [["walk", "Walk", ""], ["look", "Look", ""]] + PAD_ROWS.map(func(m): return [m, Controls.NAMES[m], NOTES.get(m, "") if m != "pause" else ""]) + [["swap", "Swap the sticks", ""], ["invert", "Invert look", "up and down"]])
	_make_ask()
	Controls.changed.connect(_words)
	get_viewport().size_changed.connect(_fit)


func _label(t: String, px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l


func _button(t: String, wide: float, then: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(wide, 66)
	b.add_theme_font_size_override("font_size", 25)
	main.dress(b)
	b.pressed.connect(then)
	return b


## Two columns, down the left one first.
func _list(to: Control, rows: Array) -> Control:
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 30)
	to.add_child(two)
	var half := ceili(rows.size() * 0.5)
	for c in 2:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		two.add_child(col)
		for r in rows.slice(c * half, (c + 1) * half):
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row.custom_minimum_size.y = ROW - 6
			col.add_child(row)
			var words := VBoxContainer.new()
			words.alignment = BoxContainer.ALIGNMENT_CENTER
			words.add_theme_constant_override("separation", -8)
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(words)
			words.add_child(_label(r[1], 26, BONE))
			if r[2] != "":
				words.add_child(_label(r[2], 23, DIM))
			var kind := "pad" if _lists.has("keys") else "keys"
			var many: int = (Controls.KEYS if kind == "keys" else Controls.PAD).get(r[0], [0]).size()
			for i in many:
				var b := _button("", 180, _pick.bind(r[0], i))
				b.custom_minimum_size.y = ROW - 6.0
				b.clip_text = true
				row.add_child(b)
				_chips["%s %s %d" % [kind, r[0], i]] = b
			if many < 2: # (its first place under the first of the others)
				var free := Control.new()
				free.custom_minimum_size.x = 180
				row.add_child(free)
	return two


func _make_ask() -> void:
	_ask = ColorRect.new()
	_ask.color = Color(0.02, 0.012, 0.018, 0.72)
	_ask.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ask.visible = false
	add_child(_ask)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ask.add_child(mid)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", main._box(Color(0.10, 0.035, 0.045), Color(0.88, 0.20, 0.16), 4, 30))
	box.custom_minimum_size = Vector2(720, 0)
	mid.add_child(box)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 14)
	box.add_child(all)
	_what = _label("", 28, DIM)
	_how = _label("", 42, BONE)
	_count = _label("", 24, DIM)
	for l in [_what, _how, _count]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		all.add_child(l)
	_cancel = _button("Cancel", 300, _stop.bind("Nothing was changed"))
	_cancel.custom_minimum_size.y = 80
	_cancel.focus_mode = Control.FOCUS_NONE # (Space and the controller's button are what is waited for)
	_cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	all.add_child(_cancel)


# ---------------------------------------------------------------- the page
func open() -> void:
	visible = true
	get_parent().move_child(self, -1)
	_fit()
	_show("keys" if Controls.last == "keys" else "pad") # (to a phone one ties a controller sooner than a keyboard)
	if not Controls.by_touch():
		_tabs[tab].grab_focus()


## Without a word: the game goes on.
func shut() -> void:
	waiting = {}
	_ask.visible = false
	visible = false


func close() -> void:
	shut()
	closed.emit()


func _show(t: String) -> void:
	tab = t
	_sure = 0.0
	_say("")
	_words()


func _say(s: String, col := BONE) -> void:
	_hinting = s == ""
	_note.text = s
	_note.add_theme_color_override("font_color", col)


func _hint() -> String:
	if tab == "keys":
		return "Choose a move, then press the key or mouse button you want for it"
	var dev: int = Controls.pad_now()
	if dev < 0:
		return "Press any button on your controller"
	if _unset(dev):
		return "What is red has no button on this controller yet: choose it, then press one"
	return "Choose a move, then press the button you want for it"


func _unset(dev: int) -> bool:
	return Controls.pad_list(Controls.pad_kind(dev)).values().any(func(l): return l.any(func(b): return not Controls.has(dev, b)))


## As wide as the notch lets it, and within its height.
func _fit() -> void:
	var m: Vector4 = Settings.safe_margins()
	var s := get_viewport_rect().size
	_sheet.custom_minimum_size.x = minf(s.x - 2.0 * maxf(m.x, m.z) - 16.0, 1420.0)
	_sheet.offset_top = -m.w * 0.5
	_sheet.offset_bottom = -m.w * 0.5


func _process(delta: float) -> void:
	if not _swallow.is_empty() and not _down(_swallow):
		_swallow = []
	if not visible:
		return
	if _sure > 0.0:
		_sure -= delta
		if _sure <= 0.0:
			_words()
	if waiting.is_empty():
		return
	var now := Time.get_ticks_msec()
	_left -= maxf(delta, (now - _at) * 0.001) # (by the clock: his rage, or a slow phone, slows the game's own time)
	_at = now
	_count.text = "%s%d" % ["Wait to go back    " if _by_pad else "Any controller button goes back    " if Controls.last == "pad" else "Esc or Cancel goes back    " if not Controls.by_touch() else "", ceili(_left)]
	if _left <= 0.0:
		_stop("Nothing was pressed: nothing was changed")


## Everything that is written on the page, as it is now.
func _words() -> void:
	if not visible:
		return
	for t in _tabs:
		_lists[t].visible = t == tab
		_tabs[t].add_theme_stylebox_override("normal", main._box(Color(0.42, 0.07, 0.07) if t == tab else Color(0.13, 0.11, 0.135), Color(0.88, 0.24, 0.20) if t == tab else Color(0.30, 0.27, 0.31), 2, 8))
	_reset.text = "Sure? Reset" if _sure > 0.0 else "Reset"
	var dev: int = Controls.pad_now()
	if tab == "pad" and Controls.pad_kind(dev) != _kind: # (another controller: what was said was not about this one)
		_kind = Controls.pad_kind(dev)
		_hinting = true
	if _hinting:
		_say(_hint(), RED if tab == "pad" and (dev < 0 or _unset(dev)) else DIM)
		_hinting = true
	var kind: String = Controls.pad_kind(dev)
	for k: String in _chips:
		var p := k.split(" ")
		var list: Dictionary = Controls.keys if p[0] == "keys" else Controls.pad_list(kind)
		var w := ""
		var red := false
		match p[1]:
			"walk", "look":
				w = "Right stick" if (p[1] == "look") != Controls.swap else "Left stick"
				if kind != "standard":
					_chips[k].disabled = p[1] == "walk"
					w = w if p[1] == "walk" or Controls.looks.has(kind) else UNSET
				else:
					_chips[k].disabled = true
			"swap":
				w = "Yes" if Controls.swap else "No"
			"invert":
				w = "Yes" if Controls.invert else "No"
			_:
				red = p[0] == "pad" and not Controls.has(dev, list[p[1]][int(p[2])])
				w = UNSET if red else Controls.word(list[p[1]][int(p[2])], dev)
		_chips[k].focus_mode = Control.FOCUS_NONE if _chips[k].disabled else Control.FOCUS_ALL
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			if red:
				_chips[k].add_theme_color_override(c, RED)
			else:
				_chips[k].remove_theme_color_override(c)
		_write(_chips[k], w)
	var first: Button = _chips["keys forward 0"] if tab == "keys" else _chips["pad look 0"] if kind != "standard" else _chips["pad sprint 0"]
	for t in _tabs:
		_tabs[t].focus_neighbor_bottom = _tabs[t].get_path_to(first)


func _write(b: Button, w: String) -> void:
	b.text = w
	var px := 25
	while px > 17 and ThemeDB.fallback_font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 160.0:
		px -= 1
	b.add_theme_font_size_override("font_size", px)


func _on_reset() -> void:
	if _sure <= 0.0:
		_sure = 4.0
		_say("Reset the %s to the usual buttons? Press Reset once more" % ("keyboard and mouse" if tab == "keys" else "controller"))
	else:
		_sure = 0.0
		Controls.reset("keys" if tab == "keys" else Controls.pad_kind(Controls.pad_now()))
		_say("All as it was at first")
	_words()


func _pick(row: String, place: int) -> void:
	_sure = 0.0
	match row:
		"swap", "invert":
			Controls.set(row, not Controls.get(row))
			Controls.commit()
			_words()
		"walk":
			pass
		"look":
			_found = []
			_wait({"stick": 0})
		_:
			_wait({"move": row, "place": place})


# ---------------------------------------------------------------- waiting for a press
func _wait(for_: Dictionary) -> void:
	waiting = for_
	_by_pad = tab == "pad" and Controls.last == "pad"
	_left = WAIT_PAD if _by_pad else WAIT
	_at = Time.get_ticks_msec()
	_base = {}
	for dev in Controls.connected():
		for a in 10:
			_base["%d %d" % [dev, a]] = Input.get_joy_axis(dev, a as JoyAxis)
	_ask.visible = true
	if for_.has("stick"):
		_what.text = "Look"
		_how.text = "Push the look stick %s" % ["to the right", "down"][for_.stick]
	else:
		_what.text = Controls.NAMES[for_.move]
		_how.text = "Press a key or mouse button" if tab == "keys" else "Press a button" if Controls.pad_now() >= 0 else "Press a button on your controller"
	_count.text = ""


func _stop(why: String) -> void:
	waiting = {}
	_ask.visible = false
	_say(why)
	_words()


## The whole of what is pressed while it waits comes here first, and goes no further.
func _input(e: InputEvent) -> void:
	if not _swallow.is_empty() and _is(e, _swallow):
		get_viewport().set_input_as_handled()
		return
	if waiting.is_empty() or not visible:
		return
	if e is InputEventMouse and (e.device == InputEvent.DEVICE_ID_EMULATION or tab == "pad" or Settings.phone_mode or e is InputEventMouseMotion or _cancel.get_global_rect().has_point(e.position)):
		return # (a finger, or the way to Cancel)
	if not (e is InputEventMouseButton or e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()
	if e is InputEventKey:
		if e.pressed and (e.physical_keycode == KEY_ESCAPE or e.keycode == KEY_ESCAPE):
			_swallow = ["k%d" % e.physical_keycode, 0]
			_stop("Nothing was changed")
		elif e.pressed and not e.echo and tab == "keys":
			if Controls.usable(e.physical_keycode):
				_take("k%d" % e.physical_keycode, 0)
			else:
				_how.text = "Not that key: the browser needs it"
	elif e is InputEventMouseButton:
		if e.pressed and Controls.is_button("m%d" % e.button_index):
			_take("m%d" % e.button_index, 0)
	elif tab == "keys":
		if e is InputEventJoypadButton and e.pressed: # (somebody with a controller, on the wrong page)
			_swallow = ["b%d" % e.button_index, e.device]
			_stop("That is the controller. Its buttons are on the other page")
	elif e is InputEventJoypadButton:
		if e.pressed and waiting.has("move"):
			_take("b%d" % e.button_index, e.device)
	else:
		_axis(e.device, e.axis, e.axis_value)


## An axis moved: is it a press, and not a trigger that never quite rests or a stick that drifts?
func _axis(dev: int, axis: int, x: float) -> void:
	var k := "%d %d" % [dev, axis]
	var base: float = _base.get(k, 0.0)
	if Controls.pad_kind(dev) == "standard":
		if axis >= JOY_AXIS_TRIGGER_LEFT and waiting.has("move"):
			base = minf(base, x)
			_base[k] = base
			if x - base > 0.55 * (1.0 - base) and x > 0.5:
				_take("a%d" % axis, dev)
		return
	if absf(x) > 1.05: # the cross, let go
		_base[k] = x
		return
	if base == 0.0 and absf(Controls.rest(dev, axis)) > 0.9:
		base = Controls.rest(dev, axis)
		_base[k] = base
	if waiting.has("stick"):
		if axis >= 2 and absf(base) < 0.5 and absf(x) > 0.7 and (_found.is_empty() or _found[0] != axis):
			_found += [axis, int(signf(x))]
			if _found.size() == 2:
				_wait({"stick": 1})
			else:
				Controls.looks[Controls.pad_kind(dev)] = _found
				Controls.commit()
				_stop("That is the look stick now")
	elif axis >= 2: # (0 and 1 are the walk stick)
		if absf(base) > 1.05:
			var way := (x + 1.0) / 0.571
			if absf(way - roundf(way)) < 0.15:
				_take("a%d:%.2f:%.2f" % [axis, base, x], dev)
		elif absf(x - base) > 0.6 and absf(x) > 0.6:
			_take("a%d:%d:%d" % [axis, roundi(base), int(signf(x))], dev)


func _take(b: String, dev: int) -> void:
	_swallow = [b, dev]
	var list: Dictionary = Controls.keys if tab == "keys" else Controls.pad_list(Controls.pad_kind(dev))
	if tab == "pad":
		Controls.pad = dev
	var m: String = waiting.move
	var word: String = Controls.word(b, dev)
	var who: String = Controls.NAMES[m]
	if list[m].any(func(q): return Controls.same(q, b)):
		_stop("%s is on %s already" % [who, word])
		return
	if tab == "pad" and not Controls.has(dev, list[m][waiting.place]): # there is nothing to give for it
		for o in list:
			if o != m and list[o].any(func(q): return Controls.same(q, b)) and list[o].filter(func(q): return Controls.has(dev, q)).size() < 2:
				_stop("%s is all that %s has. Choose another for %s" % [word, Controls.NAMES[o], who])
				return
	var hit: Array = Controls.put(list, m, waiting.place, b)
	Controls.commit()
	_stop("%s is now %s" % [who, word] if hit.is_empty() else "%s is now %s, which %s gives up" % [who, word, Controls.NAMES[hit[0]]] if tab == "pad" and not Controls.has(dev, hit[1]) else "Swapped: %s is now %s, and %s is %s" % [who, word, Controls.NAMES[hit[0]], Controls.word(hit[1], dev)])


func _is(e: InputEvent, what: Array) -> bool:
	var b: String = what[0]
	if e is InputEventKey:
		return b == "k%d" % e.physical_keycode
	if e is InputEventMouseButton:
		return b == "m%d" % e.button_index and e.device != InputEvent.DEVICE_ID_EMULATION
	if e is InputEventJoypadButton:
		return b == "b%d" % e.button_index and e.device == what[1]
	return e is InputEventJoypadMotion and b[0] == "a" and int(b.substr(1).get_slice(":", 0)) == e.axis and e.device == what[1]


func _down(what: Array) -> bool:
	var b: String = what[0]
	match b[0]:
		"k":
			return Input.is_physical_key_pressed(int(b.substr(1)) as Key)
		"m":
			return Input.is_mouse_button_pressed(int(b.substr(1)) as MouseButton)
	return Controls.depth(what[1], b) >= Controls.LET_GO


## Escape, the controller's right button or Pause: back to the menu.
func _unhandled_input(e: InputEvent) -> void:
	if not visible:
		return
	if e.is_action_pressed("ui_cancel") or (not e.is_echo() and Controls.read(e).any(func(q): return q[0] == "pause" and q[1])):
		close()
		get_viewport().set_input_as_handled()
	elif get_viewport().gui_get_focus_owner() == null and ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"].any(func(a): return e.is_action_pressed(a)):
		_tabs[tab].grab_focus()
		get_viewport().set_input_as_handled()
