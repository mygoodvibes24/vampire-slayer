extends Control
## How a scene is skipped, everywhere in the game: with SKIP, which stands where CAM stands, and on keys and a controller
## with the Camera button, wherever the player has put it. No other button does it, so that nobody who still taps ATTACK
## throws the story away; it only lights SKIP up for a moment, and whoever wants out sees the way.
##
## A press counts if it begins in the scene, and not in its first WAIT seconds. What was down before counts for nothing,
## nor does a key that repeats, and one press ends one scene.
## There are three kinds:
##   TAP   a short tap ends this scene (every scene of the story)
##   BOTH  tapped, this part; held for HOLD seconds, all of it (the opening, part after part)
##   HOLD  only held (for what nobody should lose by a slip: the end of the game). A chapter says so with `skips()`.
## main.gd tells it which scene is on (`watch`) and what was pressed, and does what `done` says.

signal done(all: bool)

enum {TAP, BOTH, HOLD}
const WAIT := 0.5
const HELD := 0.7
const LIT := 1.0

const INK := Color(0.015, 0.008, 0.012)
const PALE := Color(0.93, 0.91, 0.86)
const AMBER := Color(1.0, 0.86, 0.42)

var scene := "" # which one is on, "": none
var kind := TAP
var age := 0.0 # seconds it has been on
var down_for := -1.0 # seconds SKIP has been down, -1: not
var lit := 0.0 # seconds it still shines
var quiet := false # (the title of the opening: nothing is written)
var margins := Vector4.ZERO
var _since := 0


func _init() -> void:
	name = "Skip"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## This scene is on now, or none. True: it has changed, and whatever is down was pressed before.
func watch(now: String, how := TAP) -> bool:
	kind = how as int
	if now == scene:
		return false
	scene = now
	age = 0.0
	down_for = -1.0
	lit = 0.0
	visible = now != ""
	return true


## SKIP goes down.
func press() -> void:
	if scene == "" or down_for >= 0.0:
		return
	if kind != BOTH and age < WAIT: # (that finger was on its way before he saw anything. The opening's parts follow one another under a waiting thumb)
		other()
		return
	if kind == TAP:
		done.emit(false)
		return
	down_for = 0.0
	_since = Time.get_ticks_msec()


## And up again.
func let_go() -> void:
	if down_for < 0.0:
		return
	down_for = -1.0
	if kind == BOTH:
		done.emit(false)
	elif kind == HOLD:
		other()


## Anything else was pressed.
func other() -> void:
	if scene != "":
		lit = LIT


## Pause: it may be let go while nobody listens.
func forget() -> void:
	down_for = -1.0


func tick(delta: float) -> void:
	if scene == "":
		return
	age += delta
	lit = maxf(lit - delta, 0.0)
	if down_for >= 0.0:
		down_for = maxf(down_for + delta, (Time.get_ticks_msec() - _since) / 1000.0) # (by the clock, however slowly the pictures come)
		if down_for >= HELD:
			down_for = -1.0
			done.emit(true)
	if Engine.get_process_frames() % 30 == 0:
		margins = Settings.safe_margins()
	queue_redraw()


func hint() -> String:
	if quiet or scene == "" or Controls.by_touch():
		return ""
	return Controls.fill(["{cam}: skip", "{cam}: skip   hold: skip all", "Hold {cam}: skip"][kind])


func _draw() -> void:
	if quiet:
		return
	var font := ThemeDB.fallback_font
	var right := size.x - margins.z
	var phone: bool = Settings.phone_mode
	var on := Vector2(right - 202.0, 74.0 + margins.y) # (where touch_controls.gd has it; it lies over this)
	var shine := smoothstep(0.0, 0.35, lit)
	if phone and shine > 0.0:
		draw_circle(on, 50.0, Color(AMBER, 0.62 * shine))
		draw_arc(on, 60.0, 0, TAU, 48, Color(AMBER, shine), 7.0, true)
	if phone and shine > 0.0 and kind == HOLD:
		_word("Hold", Vector2(on.x - font.get_string_size("Hold", HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x * 0.5, on.y + 92.0), 26, Color(AMBER, shine))
	var s := hint()
	if s != "":
		var px := 25 if shine <= 0.0 else 30
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		_word(s, Vector2((right - 280.0 if phone else right - 26.0) - w, 42.0 + margins.y), px, Color(PALE, 0.80).lerp(AMBER, shine))
	if down_for > 0.035: # (how long till all of it is skipped)
		var k := down_for / HELD
		if phone:
			draw_arc(on, 60.0, -PI * 0.5, -PI * 0.5 + TAU * k, 40, AMBER, 8.0, true)
		else:
			draw_rect(Rect2(right - 226.0, 52.0 + margins.y, 200.0 * k, 6.0), AMBER)


func _word(s: String, at: Vector2, px: int, col: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(INK, col.a))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
