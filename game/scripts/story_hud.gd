extends Control
## The words of a mission, drawn small: who says what (bottom, between the thumbs on a phone), what there is to do (top
## middle, for a few seconds) with a small mark where it is, how a thing is done on the device in his hands, and for a
## scene the dark edges, the captions and the way to skip it.

signal skipped
signal flicked(i: int) # a switch of the board; -1: he lets it be

const BONE := Color(0.93, 0.91, 0.86)
const LAMP := Color(1.0, 0.80, 0.50)
const NAMES := {"TESS": Color(1.0, 0.80, 0.50), "DOMINIC": Color(0.78, 0.86, 0.95), "GIRL": Color(0.72, 0.92, 0.80), "JUNE": Color(0.72, 0.92, 0.80), "RUTH": Color(0.95, 0.80, 0.72), "ISOLDE": Color(0.86, 0.72, 0.95)}
const TOLD := Color(0.97, 0.90, 0.76)
const OTHERS := Color(0.93, 0.46, 0.38) # whoever is dead and talks
const PX := [[27, 33, 40], [30, 36, 42]] # letters: normal, large, largest, on a big screen and on a phone
const SKIP := Vector2(78, 74) # from the top right corner, where Pause is in play

var lines: Node
var hero: Node3D
var cam: Camera3D
var margins := Vector4.ZERO
var phone := false
var device := "keys" # "touch", "keys" or "pad": whose words the prompts use
var goal := ""
var goal_at = null # Vector3, or null
var goal_t := 0.0 # seconds it is still shown
var prompt := ""
var prompt_in := 0.0
var scene := false
var bars := 0.0
var dark := 0.0 # 0..1 over the whole picture
var caption := ["", ""]
var caption_in := 0.0
var card := ["", ""]
var card_in := 0.0
var use := "" # what the thing in reach is for: a hand over it
var use_at := Vector3.ZERO
var note := [] # a paper he reads: [heading, line, line, ...]
var note_in := 0.0
var board := {} # the switch board: {names, load (what each takes), on, most (what the battery carries), pick, said}
var flash := 0.0 # white, for an instant
var _goal_in := 0.0
var mark_stays := false # indoors the mark is there all the time, the words come and go
var _title: Font


func _init() -> void:
	name = "StoryHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_title = load("res://assets/fonts/CormorantGaramond-Bold.ttf")


func clear() -> void:
	goal = ""
	goal_at = null
	goal_t = 0.0
	_goal_in = 0.0
	prompt = ""
	prompt_in = 0.0
	scene = false
	bars = 0.0
	dark = 0.0
	caption = ["", ""]
	caption_in = 0.0
	card = ["", ""]
	card_in = 0.0
	use = ""
	note = []
	note_in = 0.0
	board = {}
	flash = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	if not get_tree().paused:
		goal_t -= delta
		_goal_in = move_toward(_goal_in, 1.0 if goal_t > 0.0 and goal != "" else 0.0, delta * 2.0)
		bars = move_toward(bars, 1.0 if scene and note.is_empty() and board.is_empty() else 0.0, delta * 1.6)
		note_in = move_toward(note_in, 1.0 if not note.is_empty() else 0.0, delta * 6.0)
		flash = move_toward(flash, 0.0, delta * 2.5)
	queue_redraw()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not scene or not e is InputEventScreenTouch or get_tree().paused:
		return
	if not board.is_empty():
		if e.pressed:
			for i in board.names.size() + 1:
				if _switch(i).has_point(e.position):
					flicked.emit(i if i < board.names.size() else -1)
					break
		get_viewport().set_input_as_handled()
		return
	if e.pressed and (card_in > 0.6 or (not note.is_empty() and note_in > 0.9) or e.position.distance_to(_skip_at()) < 66.0):
		skipped.emit()
	get_viewport().set_input_as_handled()


func _skip_at() -> Vector2:
	return Vector2(size.x - margins.z - SKIP.x, margins.y + SKIP.y)


## Where the words may stand: clear of the stick and of KICK, RUN and ATTACK.
func room() -> Rect2:
	if phone and not scene:
		var a := margins.x + 300.0
		var b := size.x - margins.z - 452.0
		return Rect2(a, 0, b - a, size.y - margins.w - 20.0)
	var w := minf(size.x - margins.x - margins.z - 120.0, 880.0)
	return Rect2(size.x * 0.5 - w * 0.5, 0, w, size.y - maxf(margins.w + 34.0, size.y * 0.075 * bars + 14.0))


static func in_rows(f: Font, s: String, px: int, wide: float) -> PackedStringArray:
	var out := PackedStringArray()
	var row := ""
	for w in s.split(" "):
		var more := w if row == "" else row + " " + w
		if row != "" and f.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
			out.append(row)
			row = w
		else:
			row = more
	out.append(row)
	if out.size() == 2 and wide > 120.0: # (not one word left over: two rows of much the same length)
		var less := in_rows(f, s, px, wide * 0.92)
		if less.size() == 2:
			return less
	return out


func _draw() -> void:
	if dark > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.006, 0.006, 0.008, dark))
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.92, 0.90, flash))
	if not note.is_empty():
		_paper()
		return
	if not board.is_empty():
		_board()
		return
	if bars > 0.0:
		var h := size.y * 0.075 * smoothstep(0.0, 1.0, bars)
		draw_rect(Rect2(0, 0, size.x, h), Color.BLACK)
		draw_rect(Rect2(0, size.y - h, size.x, h), Color.BLACK)
	if card_in > 0.0:
		_card()
		return
	if caption_in > 0.0:
		var at := Vector2(margins.x + 84.0, size.y * 0.62)
		_put(_title, caption[0], at, 62, Color(BONE, caption_in))
		_put(ThemeDB.fallback_font, caption[1], at + Vector2(2, 40), 26, Color(BONE, 0.8 * caption_in))
	if scene:
		_skip()
	elif not hero.dead():
		if _goal_in > 0.0 or mark_stays and goal_at != null:
			_goal()
		if use != "" and cam != null and not cam.is_position_behind(use_at):
			var p := cam.unproject_position(use_at)
			var s: String = use if device == "touch" else ("E: " if device == "keys" else "D-pad right: ") + use
			_put(ThemeDB.fallback_font, s, Vector2(clampf(p.x, 200.0, size.x - 200.0), clampf(p.y - 20.0, 190.0, size.y * (0.72 if prompt_in <= 0.0 else 0.56))), 27 if phone else 24, LAMP, true)
		if prompt_in > 0.0 and hero.held_by == null:
			_prompt()
	if Settings.subtitles and lines.who != "" and not hero.dead():
		_say()


## Bone letters on a soft dark edge.
func _put(f: Font, s: String, at: Vector2, px: int, col: Color, middle := false) -> float:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at - Vector2(w * 0.5 if middle else 0.0, 0)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(0, 0, 0, 0.75 * col.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	return w


## He tells it, twelve years later: his words stand alone, in the letters of a book, with no name and no box.
func telling() -> bool:
	return lines.who == "NARRATOR"


func subtitle_rows() -> PackedStringArray:
	if telling():
		return in_rows(_title, lines.text, _book_px(), room().size.x)
	return in_rows(ThemeDB.fallback_font, lines.who + ": " + lines.text, PX[1 if phone else 0][Settings.subtitle_size], room().size.x)


func _book_px() -> int:
	return roundi(PX[1 if phone else 0][Settings.subtitle_size] * 1.36)


func _tell() -> void:
	var px := _book_px()
	var r := room()
	var rows := subtitle_rows()
	var a := clampf(minf(lines.age * 2.6, lines.left * 4.0), 0.0, 1.0)
	var step := px * 1.08
	var top := r.end.y - step * rows.size() - 6.0
	for i in rows.size():
		_put(_title, rows[i], Vector2(r.get_center().x, top + step * i + px * 0.86), px, Color(TOLD, a), true)


func _say() -> void:
	if telling():
		_tell()
		return
	var f := ThemeDB.fallback_font
	var px: int = PX[1 if phone else 0][Settings.subtitle_size]
	var r := room()
	var rows := subtitle_rows()
	var a := clampf(minf(lines.age * 8.0, lines.left * 6.0), 0.0, 1.0)
	var step := px * 1.24
	var wide := 0.0
	for s in rows:
		wide = maxf(wide, f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var top := r.end.y - step * rows.size()
	draw_rect(Rect2(r.get_center().x - wide * 0.5 - 14, top - 4, wide + 28, step * rows.size() + 10), Color(0, 0, 0, 0.42 * a))
	for i in rows.size():
		var at := Vector2(r.get_center().x, top + step * i + px * 0.98)
		if i > 0:
			_put(f, rows[i], at, px, Color(BONE, a), true)
			continue
		var n: String = lines.who + ":"
		at.x -= f.get_string_size(rows[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
		_put(f, rows[0], at, px, Color(BONE, a))
		draw_string(f, at, n, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(NAMES.get(lines.who, OTHERS), a))


func _goal() -> void:
	var f := ThemeDB.fallback_font
	var left := margins.x + (400.0 if phone else 330.0) # (his health stands left of it, the buttons right)
	var right := size.x - margins.z - (280.0 if phone else 330.0)
	var mid := (left + right) * 0.5
	var px := 26 if phone else 24
	var y := margins.y + 44.0
	for s in in_rows(f, goal, px, right - left):
		_put(f, s, Vector2(mid, y), px, Color(BONE, 0.95 * _goal_in), true)
		y += px * 1.2
	draw_rect(Rect2(mid - 34, y - px * 0.72, 68, 2), Color(LAMP, 0.7 * _goal_in))
	if goal_at == null or cam == null:
		return
	var seen := maxf(_goal_in, 0.65 if mark_stays else 0.0)
	# the mark: over the place itself, or at the side of the picture it lies beyond
	var p: Vector3 = goal_at
	var l := cam.global_transform.affine_inverse() * p
	var at: Vector2
	var lo := Vector2(margins.x + 60.0, 150.0 + margins.y)
	var hi := Vector2(size.x - margins.z - 60.0, size.y * 0.56)
	if l.z < -0.1:
		at = cam.unproject_position(p)
	else:
		at = Vector2(hi.x if l.x > 0.0 else lo.x, size.y * 0.4)
	at = at.clamp(lo, hi)
	var k := 9.0
	for q in [[k + 3.0, Color(0, 0, 0, 0.55 * seen)], [k, Color(LAMP, 0.95 * seen)]]:
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -q[0]), at + Vector2(q[0], 0), at + Vector2(0, q[0]), at + Vector2(-q[0], 0)]), q[1])


func _prompt() -> void:
	var f := ThemeDB.fallback_font
	var px := 27 if phone else 25
	var r := room()
	var rows := in_rows(f, prompt, px, r.size.x - 40.0)
	var wide := 0.0
	for s in rows:
		wide = maxf(wide, f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var low := size.y - margins.w - (190.0 if phone else 180.0)
	var top := low - rows.size() * px * 1.25 - 12.0
	var box := Rect2(r.get_center().x - wide * 0.5 - 20, top, wide + 40, low - top + 6)
	draw_rect(box, Color(0.02, 0.02, 0.024, 0.62 * prompt_in))
	draw_rect(Rect2(box.position, Vector2(3, box.size.y)), Color(LAMP, 0.9 * prompt_in))
	for i in rows.size():
		_put(f, rows[i], Vector2(r.get_center().x, top + 8 + px * (1.0 + 1.25 * i)), px, Color(BONE, prompt_in), true)


## A sheet of paper before him, with typewriter-plain words.
func _paper() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55 * note_in))
	var f := ThemeDB.fallback_font
	var px := 27 if phone else 25
	var wide := minf(size.x - margins.x - margins.z - 160.0, 720.0)
	var rows: Array = []
	for i in range(1, note.size()):
		rows.append_array(in_rows(f, note[i], px, wide - 90.0) if note[i] != "" else [""])
	var high := 118.0 + rows.size() * px * 1.32 + 30.0
	var at := Vector2(size.x * 0.5 - wide * 0.5, size.y * 0.5 - high * 0.5 + 24.0 * (1.0 - note_in))
	var ink := Color(0.13, 0.10, 0.09, note_in)
	draw_rect(Rect2(at + Vector2(7, 9), Vector2(wide, high)), Color(0, 0, 0, 0.5 * note_in))
	draw_rect(Rect2(at, Vector2(wide, high)), Color(0.83, 0.78, 0.67, note_in))
	draw_rect(Rect2(at + Vector2(45, 82), Vector2(wide - 90, 2)), Color(0.50, 0.05, 0.04, 0.8 * note_in))
	draw_string(_title, at + Vector2(45, 66), note[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 44, ink)
	for i in rows.size():
		draw_string(f, at + Vector2(45, 122 + i * px * 1.32), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	_put(f, {"touch": "Tap to put it down", "pad": "A: put it down"}.get(device, "Space: put it down"), Vector2(size.x * 0.5, minf(at.y + high + 40.0, size.y - 14.0)), 22, Color(BONE, 0.85 * note_in), true)


## Where switch `i` of the board is; the one after the last is the way out.
func _switch(i: int) -> Rect2:
	var n: int = board.names.size()
	var w := minf((size.x - margins.x - margins.z - 200.0) / n, 210.0)
	var x := size.x * 0.5 - w * n * 0.5
	if i == n:
		return Rect2(size.x * 0.5 - 130.0, size.y - margins.w - 96.0, 260.0, 72.0)
	return Rect2(x + w * i + 10.0, size.y * 0.5 - 150.0, w - 20.0, 270.0)


func _board() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.62))
	var f := ThemeDB.fallback_font
	var used := 0
	for i in board.names.size():
		used += board.load[i] if board.on[i] else 0
	var all := _switch(0).merge(_switch(board.names.size() - 1)).merge(_switch(board.names.size())).grow(34.0)
	draw_rect(all.grow_side(SIDE_TOP, 90.0), Color(0.03, 0.035, 0.035, 0.94))
	draw_rect(all.grow_side(SIDE_TOP, 90.0), Color(BONE, 0.25), false, 1.5)
	# what the battery carries, and what hangs on it
	var c := Vector2(size.x * 0.5, _switch(0).position.y - 74.0)
	_put(f, "BATTERY: carries %d" % board.most, c, 32 if phone else 28, BONE, true)
	for i in maxi(board.most, used):
		draw_circle(c + Vector2((i - (maxi(board.most, used) - 1) * 0.5) * 34.0, 34.0), 11.0, (Color(0.95, 0.20, 0.12) if i >= board.most else LAMP) if i < used else Color(1, 1, 1, 0.16))
	for i in board.names.size():
		var r := _switch(i)
		var on: bool = board.on[i]
		draw_rect(r, Color(0.13, 0.155, 0.15, 0.96))
		draw_rect(r, LAMP if on else Color(BONE, 0.35), false, 3.0 if on or board.pick == i and device != "touch" else 1.5)
		if board.pick == i and device != "touch":
			draw_rect(r.grow(7.0), Color(BONE, 0.8), false, 2.0)
		var m := r.position.x + r.size.x * 0.5
		_put(f, board.names[i], Vector2(m, r.position.y + 42.0), 28, BONE, true)
		for k in board.load[i]:
			draw_circle(Vector2(m + (k - (board.load[i] - 1) * 0.5) * 26.0, r.position.y + 70.0), 8.0, LAMP if on else Color(BONE, 0.35))
		# the lever
		var t := Rect2(m - 21.0, r.position.y + 96.0, 42.0, 112.0)
		draw_rect(t, Color(0.03, 0.03, 0.03))
		draw_rect(Rect2(t.position + Vector2(-14.0, 6.0 if on else 64.0), Vector2(70.0, 42.0)), Color(0.72, 0.10, 0.07) if on else Color(0.34, 0.33, 0.31))
		_put(f, "ON" if on else "OFF", Vector2(m, r.end.y - 18.0), 25, LAMP if on else Color(BONE, 0.6), true)
	if board.said != "":
		_put(f, board.said, Vector2(size.x * 0.5, _switch(0).end.y + 46.0), 27 if phone else 25, BONE, true)
	var b := _switch(board.names.size())
	draw_rect(b, Color(0.03, 0.03, 0.035, 0.9))
	draw_rect(b, Color(BONE, 0.4), false, 1.5)
	_put(f, {"touch": "Leave it", "pad": "B: leave it"}.get(device, "Q: leave it"), b.get_center() + Vector2(0, 9), 25, BONE, true)


func _skip() -> void:
	var at := _skip_at()
	if device == "touch":
		draw_circle(at, 50.0, Color(0, 0, 0, 0.40))
		draw_arc(at, 50.0, 0, TAU, 48, Color(BONE, 0.4), 2.0, true)
		_put(ThemeDB.fallback_font, "SKIP", at + Vector2(0, 8), 23, Color(BONE, 0.85), true)
	else:
		_put(ThemeDB.fallback_font, "A: skip" if device == "pad" else "Space: skip", at + Vector2(-20, 14), 20, Color(BONE, 0.6), true)


func _card() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.006, 0.006, 0.008, card_in))
	var c := size * 0.5
	_put(_title, card[0], c + Vector2(0, -6), 88, Color(BONE, card_in), true)
	draw_rect(Rect2(c.x - 60, c.y + 22, 120, 2), Color(0.62, 0.05, 0.04, card_in))
	_put(ThemeDB.fallback_font, card[1], c + Vector2(0, 66), 27, Color(BONE, 0.8 * card_in), true)
