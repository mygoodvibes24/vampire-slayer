extends SceneTree
## What must hold for the buttons and the page that changes them, with real presses in the real scene:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/controls_checks.gd
var main: Node
var page
var C: Node
var h
var did := [] # what he did: "jump", "kick", "cut"
var good := 0
var bad := 0
const XBOX := ["Xbox 360 Controller (XInput STANDARD GAMEPAD)", true]
const DUAL := ["DualSense Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 0ce6)", true]
const ODD := ["0079-0006-Generic USB Joystick", false]


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	good += 1 if yes else 0
	bad += 0 if yes else 1
	print("  ok    " if yes else "  FAIL  ", what)


func wait(n := 2) -> void:
	for i in n:
		await process_frame


func key(k: int, down: bool, echo := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k as Key
	e.keycode = k as Key
	e.pressed = down
	e.echo = echo
	Input.parse_input_event(e)
	await wait()


func tap(k: int) -> void:
	await key(k, true)
	await key(k, false)


func mouse(b: int, down: bool, at := Vector2(5, 5)) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b as MouseButton
	e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	await wait()


func button(b: int, down: bool, dev := 0) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b as JoyButton
	e.device = dev
	e.pressed = down
	Input.parse_input_event(e)
	await wait()


func press(b: int, dev := 0) -> void:
	await button(b, true, dev)
	await button(b, false, dev)


func axis(a: int, x: float, dev := 0) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a as JoyAxis
	e.device = dev
	e.axis_value = x
	Input.parse_input_event(e)
	await wait()


## Chooses a place on the page as a press on it does.
func pick(t: String, move: String, place := 0) -> void:
	page._show(t)
	page._chips["%s %s %d" % [t, move, place]].pressed.emit()
	await wait()


func open() -> void:
	if not paused:
		main._pause()
	main._menu_button("Controls").pressed.emit()
	await wait()


func play() -> void:
	if paused:
		main._pause()
	h.attack_clear()
	h.leap.want = 0.0
	main._quiet = 0.0
	await wait(70)


## No move without a button, and no button with two moves.
func whole(list: Dictionary, moves: int) -> bool:
	var all := []
	for m in list:
		if list[m].is_empty():
			return false
		all += list[m]
	var once := {}
	for b in all:
		once[b] = true
	return list.size() == moves and once.size() == all.size()


func _run() -> void:
	C = root.get_node("Controls")
	root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await wait(20)
	h = main.hero
	page = main.page
	h.leapt.connect(func(): did.append("jump"))
	h.swung.connect(func(m): did.append("kick" if m.has("limb") else "cut"))
	await _usual()
	await _keys()
	await _mice()
	await _pads()
	await _odd()
	await _alone()
	await _small()
	await _kept()
	await _pause()
	_words()
	print("\n%d ok, %d failed" % [good, bad])
	quit(1 if bad > 0 else 0)


func _usual() -> void:
	print("AT FIRST")
	C.last = "keys"
	var k := {"forward": ["W", "Up arrow"], "back": ["S", "Down arrow"], "left": ["A", "Left arrow"], "right": ["D", "Right arrow"], "sprint": ["Shift"], "jump": ["Space"], "attack": ["Left click"], "kick": ["F", "Right click"],
		"gun": ["G", "Middle click"], "reload": ["R"], "rage": ["Q"], "heal": ["H"], "cam": ["C"], "pause": ["P"]}
	ok(C.MOVES.all(func(m): return C.keys[m].map(C.word) == k[m]), "keys and mouse are those the game always had")
	C.fake = {0: XBOX}
	var p := {"sprint": ["LB", "LS press"], "jump": ["A"], "attack": ["RT", "X"], "kick": ["B", "RB"], "gun": ["LT"], "reload": ["D-pad down"], "rage": ["RS press", "D-pad left"], "heal": ["D-pad up"], "cam": ["Y"], "pause": ["Menu"]}
	ok(p.keys().all(func(m): return C.pad_list("standard")[m].map(func(b): return C.word(b, 0)) == p[m]), "and so are the controller's")
	C.fake = {}
	await key(KEY_W, true)
	var s: Vector2 = h.stick
	await key(KEY_SHIFT, true)
	ok(s == Vector2(0, 1) and h.sprint, "W walks, Shift runs")
	await key(KEY_W, false)
	await key(KEY_SHIFT, false)
	await axis(0, 0.59)
	ok(absf(h.stick.x - 0.5) < 0.01 and h.stick.y == 0.0, "the stick walks as before (%.2f)" % h.stick.x)
	await axis(0, 0.15)
	ok(h.stick == Vector2.ZERO, "and a stick that rests a little off walks nobody")
	await axis(0, 0.0)
	var yaw: float = main.cam.yaw
	await axis(2, 1.0)
	await wait(10)
	await axis(2, 0.0)
	ok(absf(main.cam.yaw - yaw) > 0.1, "the other one looks")
	await button(2, true)
	ok(h._press >= 0.0, "X attacks")
	await button(2, false)
	await play()
	await axis(5, 0.05)
	await axis(5, 0.5)
	var began: bool = h._press >= 0.0
	for x in [0.9, 1.0, 0.96, 0.7, 0.39, 0.41]:
		await axis(5, x)
	ok(began and h._press > 0.2, "a trigger held and trembling is one press, not many")
	await axis(5, 0.0)
	ok(h._press < 0.0, "and let go it is let go")
	await play()
	await axis(4, 1.0)
	await wait(30)
	await button(10, true)
	ok(h.aiming and h._pull + (1 if h._shot_since else 0) > 0, "LT held, RB fires")
	await button(10, false)
	await axis(4, 0.0)
	await play()


func _keys() -> void:
	print("A KEY")
	await open()
	ok(paused and page.visible and not main._menu.visible, "Pause has Controls, and it opens the page")
	await pick("keys", "pause")
	ok(page._ask.visible and page._how.text.begins_with("Press a key"), "choose a move, and it says: %s" % page._how.text)
	var view: int = main.cam.view if "view" in main.cam else 0
	await key(KEY_C, true)
	await key(KEY_C, true, true)
	ok(C.keys.pause == ["k67"] and C.keys.cam == ["k80"] and page._note.text == "Swapped: Pause is now C, and Camera is P", "C for Pause: \"%s\"" % page._note.text)
	ok(paused and page.visible and page.waiting.is_empty() and (main.cam.view if "view" in main.cam else 0) == view, "the press that chose it did nothing else")
	await key(KEY_C, false)
	await play()
	await tap(KEY_P)
	ok(not paused and main.toast.text.begins_with("Camera"), "P is the camera now")
	await tap(KEY_C)
	ok(paused, "and C pauses")
	await tap(KEY_C)
	ok(not paused, "and goes on again")
	await open()
	await pick("keys", "jump")
	await tap(KEY_J)
	ok(C.keys.jump == ["k74"] and page._note.text == "Jump is now J", "a key nobody had: \"%s\"" % page._note.text)
	await pick("keys", "jump")
	await tap(KEY_ESCAPE)
	ok(C.keys.jump == ["k74"] and page.visible and page.waiting.is_empty(), "Escape backs out of the waiting, not of the page")
	await pick("keys", "jump")
	for k in [KEY_CTRL, KEY_META, KEY_ALT, KEY_F5, KEY_CAPSLOCK]:
		await tap(k)
	ok(C.keys.jump == ["k74"] and not page.waiting.is_empty(), "keys the browser needs are refused: \"%s\"" % page._how.text)
	await wait(60 * 11)
	ok(page.waiting.is_empty() and C.keys.jump == ["k74"], "left alone it stops waiting: \"%s\"" % page._note.text)
	await pick("keys", "kick", 0)
	await mouse(MOUSE_BUTTON_RIGHT, true)
	await mouse(MOUSE_BUTTON_RIGHT, false)
	ok(C.keys.kick == ["k70", "m2"], "the same button twice for one move is not taken: \"%s\"" % page._note.text)
	await pick("keys", "forward", 0)
	await tap(KEY_I)
	await play()
	await key(KEY_W, true)
	var none: Vector2 = h.stick
	await key(KEY_W, false)
	await key(KEY_I, true)
	ok(none == Vector2.ZERO and h.stick == Vector2(0, 1), "walking too can have another key")
	await key(KEY_I, false)
	await key(KEY_UP, true)
	ok(h.stick == Vector2(0, 1), "and its second key is still there")
	await key(KEY_UP, false)
	did.clear()
	await key(KEY_J, true)
	await wait(20)
	ok(did == ["jump"], "J jumps")
	await key(KEY_J, false)
	await play()
	await open()
	page._show("keys")
	page._reset.pressed.emit()
	ok(C.keys.pause == ["k67"], "Reset asks first")
	page._reset.pressed.emit()
	ok(C.keys == C._usual_keys(), "and then all is as it was")


func _mice() -> void:
	print("THE MOUSE")
	await pick("keys", "jump")
	await mouse(MOUSE_BUTTON_WHEEL_UP, true)
	await mouse(MOUSE_BUTTON_WHEEL_UP, false)
	ok(not page.waiting.is_empty(), "the wheel is no button")
	await mouse(MOUSE_BUTTON_LEFT, true)
	await mouse(MOUSE_BUTTON_LEFT, false)
	ok(C.keys.jump == ["m1"] and C.keys.attack == ["k32"] and page.visible and page.waiting.is_empty(), "\"%s\"" % page._note.text)
	await pick("keys", "rage")
	var at: Vector2 = page._cancel.get_global_rect().get_center()
	await mouse(MOUSE_BUTTON_LEFT, true, at)
	await mouse(MOUSE_BUTTON_LEFT, false, at)
	ok(C.keys.rage == ["k81"] and page.waiting.is_empty(), "a click on Cancel is Cancel")
	await play()
	await key(KEY_SPACE, true)
	ok(h._press >= 0.0, "Space attacks")
	await key(KEY_SPACE, false)
	await play()
	did.clear()
	await mouse(MOUSE_BUTTON_LEFT, true)
	await wait(20)
	await mouse(MOUSE_BUTTON_LEFT, false)
	await wait(20)
	ok(did == ["jump"], "and a click jumps")
	C.reset("keys")
	await play()


func _pads() -> void:
	print("A CONTROLLER")
	C.fake = {}
	C.pad = -1
	await open()
	page._show("pad")
	ok(page._note.text == "Press any button on your controller", "none seen yet: \"%s\"" % page._note.text)
	C.fake = {0: XBOX}
	await pick("pad", "jump")
	await press(JOY_BUTTON_Y)
	ok(C.pads.standard.jump == ["b3"] and C.pads.standard.cam == ["b0"], "a button: \"%s\"" % page._note.text)
	ok(page.visible and page.waiting.is_empty() and paused, "and the press did nothing else")
	await axis(5, 0.3)
	await pick("pad", "kick", 0)
	await axis(5, 0.32)
	await axis(0, 0.95)
	await axis(0, 0.12)
	ok(not page.waiting.is_empty(), "a trigger that rests a third in, and the sticks, choose nothing")
	for x in [0.6, 0.9, 1.0, 0.95]:
		await axis(5, x)
	ok(C.pads.standard.kick == ["a5", "b10"] and C.pads.standard.attack == ["b1", "b2"], "a trigger: \"%s\"" % page._note.text)
	main._pause()
	did.clear()
	await axis(5, 0.97)
	await wait(20)
	ok(did.is_empty(), "still held when the game goes on, it does nothing")
	await axis(5, 0.3)
	await play()
	await axis(5, 0.9)
	await wait(20)
	ok(did == ["kick"], "pressed anew it kicks")
	await axis(5, 0.0)
	await play()
	await button(1, true)
	ok(h._press >= 0.0, "and B cuts")
	await button(1, false)
	await play()
	await open()
	await pick("pad", "swap")
	await pick("pad", "invert")
	await play()
	await axis(3, -1.0)
	var walks: Vector2 = h.stick
	await axis(3, 0.0)
	await axis(1, -1.0)
	var looks: Vector2 = C.look()
	await axis(1, 0.0)
	ok(walks == Vector2(0, 1) and looks.y > 0.9, "the sticks change places, and up is down")
	C.fake = {0: XBOX, 1: DUAL}
	await press(JOY_BUTTON_DPAD_RIGHT, 1)
	ok(C.pad == 1 and C.fill("{jump} {attack} {gun}") == "Triangle Circle L2", "the other controller, the same places in its own words: %s" % C.fill("{jump} {attack} {gun}"))
	await button(1, true, 0)
	await button(1, true, 1)
	ok(h._press >= 0.0, "two at once are no trouble")
	await button(1, false, 0)
	await button(1, false, 1)
	C.fake = {0: XBOX}
	C._plugged(1, false)
	ok(C.pad_now() == 0 and C.fill("{jump}") == "Y", "one unplugged, the other takes over")
	await open()
	page._show("pad")
	page._reset.pressed.emit()
	page._reset.pressed.emit()
	ok(C.pad_list("standard") == C.PAD and not C.swap and not C.invert, "Reset")
	await play()


func _odd() -> void:
	print("ONE THE BROWSER DOES NOT KNOW")
	C.fake = {0: ODD}
	await press(3)
	C._plugged(0, true)
	await axis(4, -1.0) # (it said 0 till it was touched)
	await axis(9, 3.28571)
	await open()
	await pick("pad", "gun")
	ok(not page.waiting.is_empty(), "what rests at -1 or at 3.3 chooses nothing")
	for x in [-0.7, -0.2, 0.4, 0.8, 1.0]:
		await axis(4, x)
	await axis(4, -1.0)
	ok(C.pads[ODD[0]].gun == ["a4:-1:1"], "a trigger that counts from -1: %s" % C.word("a4:-1:1", 0))
	for q in [["heal", -1.0, "D-pad up"], ["reload", 0.14286, "D-pad down"], ["rage", 0.71429, "D-pad left"]]:
		await pick("pad", q[0])
		await axis(9, q[1])
		await axis(9, 3.28571)
		ok(C.word(C.pads[ODD[0]][q[0]][0], 0) == q[2], "a cross that is one axis: %s" % page._note.text)
	await pick("pad", "jump")
	await press(29)
	ok(C.pads[ODD[0]].jump == ["b29"] and C.pad_list("standard").jump == ["b0"], "a button with any number, in this controller's own list: \"%s\"" % page._note.text)
	await pick("pad", "look")
	await axis(2, 1.0)
	await axis(2, 0.0)
	await axis(5, 1.0)
	await axis(5, 0.0)
	ok(C.looks.get(ODD[0]) == [2, 1, 5, 1] and page.waiting.is_empty(), "its look stick is found by pushing it")
	await play()
	await axis(4, 0.0)
	var half: bool = h._gun >= 0.0
	await axis(4, 1.0)
	ok(not half and h._gun >= 0.0, "the trigger aims")
	await axis(4, -1.0)
	ok(h._gun < 0.0, "and lets go")
	await axis(5, 0.8)
	ok(C.look().y > 0.5, "its stick looks")
	await axis(5, 0.0)
	await axis(3, -1.0)
	C.looks[ODD[0]] = [3, 1, 5, 1]
	await wait(120)
	ok(C.look() == Vector2.ZERO, "an axis that stands at its end does not turn the picture for ever")
	C.reset(ODD[0])
	C.fake = {}
	await play()


func _alone() -> void:
	print("WITH A CONTROLLER OR KEYS ALONE")
	C.fake = {0: XBOX}
	await press(JOY_BUTTON_START)
	ok(paused and root.gui_get_focus_owner() == main._menu_button("Go on"), "Start pauses, and something is chosen")
	for i in 2:
		await press(JOY_BUTTON_DPAD_DOWN)
	await press(JOY_BUTTON_A)
	ok(page.visible and page.tab == "pad", "down, down, A: the page, with the controller's list")
	await axis(1, 0.7)
	for x in [0.72, 0.9, 1.0, 0.95]:
		await axis(1, x)
	await axis(1, 0.0)
	var f = root.gui_get_focus_owner()
	ok(f != null and f in page._chips.values(), "the stick goes one step down however it trembles")
	var tries := 0
	while f != page._chips["pad sprint 0"] and tries < 6:
		await press(JOY_BUTTON_DPAD_DOWN)
		f = root.gui_get_focus_owner()
		tries += 1
	await press(JOY_BUTTON_A)
	ok(page.waiting.get("move") == "sprint", "A on Run waits for its button")
	await press(JOY_BUTTON_A)
	ok(C.pads.standard.sprint[0] == "b0" and C.pads.standard.jump == ["b9"] and page.waiting.is_empty() and page.visible, "and A can be that button")
	await wait(3)
	await press(JOY_BUTTON_B)
	ok(paused and main._menu.visible and not page.visible and root.gui_get_focus_owner() == main._menu_button("Controls"), "B goes back to the menu")
	await press(JOY_BUTTON_START)
	ok(not paused, "and Start on with the game")
	C.reset("standard")
	C.fake = {}
	await tap(KEY_ESCAPE)
	await tap(KEY_DOWN)
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	ok(page.visible and page.tab == "keys", "the same with keys")
	await tap(KEY_ESCAPE)
	ok(paused and main._menu.visible and not page.visible, "Escape goes back to the menu")
	await tap(KEY_ESCAPE)
	ok(not paused, "and on")


## After the second look at it.
func _small() -> void:
	print("ANY BUTTON, THE WAY BACK, SET IT, NINTENDO")
	C.restore("")
	C.fake = {0: XBOX}
	await play()
	await axis(5, 0.0)
	await axis(4, 0.0)
	main.begin("fight")
	for q in [[5, "the right trigger"], [4, "the left"]]:
		h.health = 0.0
		main._lost = main.DEAD_FOR + 0.1
		await wait()
		await axis(q[0], 0.1)
		var still: bool = main._lost > 0.0
		await axis(q[0], 0.9)
		ok(still and main._lost < 0.0 and h.health == h.HEALTH, "dead, %s begins again" % q[1])
		await axis(q[0], 0.0)
	C.put(C.pad_list("standard"), "attack", 0, "b4")
	main._lost = main.DEAD_FOR + 0.1
	await axis(5, 1.0)
	ok(main._lost < 0.0, "even one that has no move")
	await axis(5, 0.0)
	C.put(C.pad_list("standard"), "pause", 0, "a5")
	main._lost = main.DEAD_FOR + 0.1
	await axis(5, 1.0)
	ok(main._lost > 0.0 and paused, "but not where it is Pause: that pauses")
	await axis(5, 0.0)
	main._pause()
	main._lost = -1.0
	C.restore("")
	main.story._cut = 0.5
	main.story.process_mode = Node.PROCESS_MODE_DISABLED
	C.put(C.pad_list("standard"), "cam", 0, "a5")
	await wait(40)
	await axis(5, 1.0)
	ok(main.story._cut > 2.0, "and a trigger skips a scene, if it is his Camera button")
	await axis(5, 0.0)
	C.restore("")
	main.story._cut = -1.0
	main.story.process_mode = Node.PROCESS_MODE_PAUSABLE
	main.begin("dummies")
	await play()

	await press(JOY_BUTTON_START)
	await open()
	await pick("pad", "jump")
	ok(page._left < 6.1 and page._count.text.begins_with("Wait to go back"), "asked with a controller: \"%s\"" % page._count.text)
	await wait(60 * 5)
	var waits: bool = not page.waiting.is_empty()
	await wait(75)
	ok(waits and page.waiting.is_empty() and C.pad_list("standard") == C.PAD, "six seconds, and it is back")
	await pick("keys", "jump")
	ok(page._left > 9.0 and page._count.text.begins_with("Any controller button"), "on the keys' page: \"%s\"" % page._count.text)
	await press(JOY_BUTTON_Y)
	ok(page.waiting.is_empty() and page.visible, "and so it is")
	await tap(KEY_TAB)
	await pick("pad", "jump")
	ok(page._left > 9.0 and page._count.text.begins_with("Esc or Cancel"), "asked with keys: \"%s\"" % page._count.text)
	await tap(KEY_ESCAPE)
	ok(page.waiting.is_empty(), "and Escape is the way back")

	C.fake = {0: [ODD[0], false, 12]}
	await press(4)
	page._show("pad")
	var chip := func(m: String, i := 0) -> String: return page._chips["pad %s %d" % [m, i]].text
	ok(chip.call("heal") == "Set it" and chip.call("reload") == "Set it" and chip.call("rage", 1) == "Set it" and chip.call("rage") == "Button 12" and page._chips["pad heal 0"].has_theme_color_override("font_color"), "twelve buttons: Bandage and Reload say \"Set it\", in red")
	ok(C.fill("{heal}: bandage") == "Set it in Controls: bandage" and C.fill("{rage+}") == "Button 12", "and no text names a button it has not")
	await pick("pad", "heal")
	await press(0)
	ok(C.pads[ODD[0]].jump == ["b0"] and chip.call("heal") == "Set it", "nothing gives up its only button: \"%s\"" % page._note.text)
	await pick("pad", "heal")
	await press(10)
	ok(chip.call("heal") == "Button 11" and chip.call("sprint", 1) == "Set it" and chip.call("sprint") == "Button 5" and not page._chips["pad heal 0"].has_theme_color_override("font_color"), "a second one can go: \"%s\"" % page._note.text)
	await pick("pad", "reload")
	await press(8)
	ok(chip.call("reload") == "Button 9", "and a free one is simply taken: \"%s\"" % page._note.text)
	C.fake = {0: [ODD[0], false, 16]}
	page._words()
	ok(chip.call("rage", 1) == "Button 15", "sixteen buttons: all are there")
	C.reset(ODD[0])

	for q in [[["Pro Controller (STANDARD GAMEPAD Vendor: 057e Product: 2009)", true], JOY_BUTTON_B, JOY_BUTTON_A, "Nintendo's: A says yes, B goes back"], [XBOX, JOY_BUTTON_A, JOY_BUTTON_B, "any other: the lower one says yes, the right one goes back"]]:
		C.fake = {0: q[0]}
		await play()
		await press(JOY_BUTTON_START)
		await press(JOY_BUTTON_DPAD_DOWN)
		await press(JOY_BUTTON_DPAD_DOWN)
		await press(q[2])
		await wait()
		var not_yet: bool = not page.visible
		await press(q[1])
		await wait()
		var there: bool = page.visible
		await press(q[2])
		await wait()
		ok(not_yet and there and not page.visible and paused and main._menu.visible, q[3])
	C.fake = {0: ["Pro Controller (STANDARD GAMEPAD Vendor: 057e Product: 2009)", true]}
	await open()
	await pick("pad", "jump")
	await press(JOY_BUTTON_X)
	await pick("pad", "jump")
	await press(JOY_BUTTON_A)
	ok(C.pads.standard.jump == ["b0"] and page.visible, "while it waits, its B is a button like any other")
	await play()
	did.clear()
	await press(JOY_BUTTON_A)
	await wait(20)
	await press(JOY_BUTTON_B)
	await wait(70)
	ok(did == ["jump", "kick"], "and in play B jumps and A kicks as before (%s)" % ", ".join(did))
	C.reset("standard")
	C.fake = {}
	await play()


func _kept() -> void:
	print("NEXT TIME")
	C.put(C.keys, "pause", 0, "k67")
	C.put(C.keys, "jump", 0, "m1")
	C.put(C.pad_list("standard"), "jump", 0, "a5")
	C.put(C.pad_list(ODD[0]), "gun", 0, "a4:-1:1")
	C.swap = true
	var was := [C.keys.duplicate(true), C.pads.duplicate(true)]
	var s: String = C._store()
	C.restore("")
	ok(C.keys == C._usual_keys() and not C.swap, "nothing kept: all as at first")
	C.restore(s)
	ok(C.keys == was[0] and C.pads == was[1] and C.swap, "kept and read again it is the same")
	var fine := true
	for t in ["{", "[]", "null", "5", "[play]\nphone_mode=true", "{\"keys\":7,\"pads\":[1],\"looks\":\"x\",\"swap\":3}", "{\"keys\":{\"jump\":[],\"kick\":null,\"gun\":[5,{}],\"nobody\":[\"k80\"]}}",
			"{\"keys\":{\"jump\":[\"k\"],\"kick\":[\"k4194305\",\"m4\"],\"gun\":[\"b1\"],\"cam\":[\"kx\"]},\"pads\":{\"standard\":{\"jump\":[\"a0\"],\"kick\":[\"b99\"],\"gun\":[\"a4:nan:1\"]}},\"looks\":{\"x\":[2,1,2,1],\"y\":[\"a\",1,3,1]},\"labels\":{\"q\":1,\"65\":\"z\"}}"]:
		C.restore(t)
		fine = fine and C.keys == C._usual_keys() and C.pad_list("standard") == C.PAD and not C.swap and C.looks.is_empty() and C._labels.is_empty()
	ok(fine, "broken or foreign: all as at first")
	C.restore("{\"keys\":{\"jump\":[\"k80\"],\"kick\":[\"k80\",\"k80\"],\"pause\":[\"k80\"],\"cam\":[\"k80\"]},\"pads\":{\"standard\":{\"jump\":[\"b1\"],\"gun\":[\"b1\"]}}}")
	ok(whole(C.keys, 14) and whole(C.pads.standard, 10), "one button for four moves: still each move has its own")
	seed(5)
	C.restore("")
	for i in 3000:
		C.put(C.keys, C.MOVES.pick_random(), 0, ["k%d" % randi_range(65, 90), "m1", "m2", "k32"].pick_random())
	ok(whole(C.keys, 14), "after 3000 changes at random no move is without a button and none shares one")
	var many: String = C._store()
	var k: Dictionary = C.keys.duplicate(true)
	C.restore(many)
	ok(C.keys == k, "and that too is kept")
	C.restore("")
	C.commit()


func _pause() -> void:
	print("PAUSE IS ALWAYS THERE")
	C.put(C.keys, "pause", 0, "k74")
	C.commit()
	await play()
	await tap(KEY_ESCAPE)
	ok(paused, "Escape pauses whatever the list says")
	await tap(KEY_ESCAPE)
	root.get_node("Settings").phone_mode = true
	C.last = "touch"
	main._layout()
	await wait()
	var e := InputEventScreenTouch.new()
	e.position = main.touch.buttons().pause[0]
	e.pressed = true
	Input.parse_input_event(e)
	await wait()
	ok(paused, "and so does the button on the screen")
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await wait()
	await press(JOY_BUTTON_DPAD_DOWN)
	ok(root.gui_get_focus_owner() != null, "opened with a thumb, a controller can still use the menu")
	main._pause()
	root.get_node("Settings").phone_mode = false
	main._layout()
	C.reset("keys")


func _words() -> void:
	print("WHAT IT SAYS")
	C.last = "keys"
	C.put(C.keys, "rage", 0, "k74")
	ok(C.say("RAGE", "{rage} lets it out") == "J lets it out" and C.fill("{kick+}: kick") == "F or Right click: kick", "texts have his keys")
	C.last = "pad"
	for q in [[XBOX, "A X View LB RT", "xbox"], [DUAL, "Cross Square Create L1 R2", "sony"], [["Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 09cc)", true], "Cross Square Share L1 R2", "sony"],
			[["Pro Controller (STANDARD GAMEPAD Vendor: 057e Product: 2009)", true], "B Y Minus L ZR", "nintendo"], [["Joy-Con L+R (STANDARD GAMEPAD Vendor: 057e Product: 200e)", true], "B Y Minus L ZR", "nintendo"],
			[["DUALSHOCK 4 Wireless Controller Extended Gamepad", true], "Cross Square Share L1 R2", "sony"], [["Xbox Wireless Controller Extended Gamepad", true], "A X View LB RT", "xbox"], [["045e-0b13-Xbox Wireless Controller", true], "A X View LB RT", "xbox"],
			[["Gamepad (STANDARD GAMEPAD Vendor: 2dc8 Product: 3106)", true], "Bottom button Left button Select Left shoulder Right trigger", ""]]:
		C.fake = {0: q[0]}
		var w := " ".join(["b0", "b2", "b4", "b9", "a5"].map(func(b): return C.word(b, 0)))
		ok(w == q[1] and C.make(0) == q[2], "%s: %s" % [q[0][0].left(44), w])
	root.get_node("Settings").phone_mode = true
	C.last = "touch"
	ok(C.say("RAGE", "{rage} lets it out") == "RAGE", "with a thumb it is still RAGE")
	root.get_node("Settings").phone_mode = false
	C.fake = {}
	C.last = "keys"
	C.reset("keys")
	for f in ["main", "story", "hero_hud"]:
		var text := FileAccess.get_file_as_string("res://scripts/%s.gd" % f)
		ok(RegEx.create_from_string("\"[^\"\\n]*(Click:|Shift|\\([FGHQ]\\)|SPACE|D-pad)[^\"\\n]*\"").search(text) == null, "no key's name stands fixed in %s.gd" % f)
