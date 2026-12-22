extends RefCounted
## A filmed scene: a list of shots, one after another, with lines said in them. Whoever speaks opens his mouth to the
## words, and people look at each other. It is played by a mission (mission.gd `film()`), can be left at any moment,
## and whatever has to be true afterwards is done by one function, played to the end or not.
##
## A shot is a dictionary; all of it may be left out but the camera:
##   eye, at     where the camera is and what it looks at: one place, or [from, to] for a slow move; each a Vector3
##               or a Callable giving one (somebody who walks)
##   lens        degrees, or [from, to]
##   lines       rows for lines.gd: the shot lasts until they are said
##   secs        and no less than this
##   tail        seconds after the last word (0.35)
##   soft        true: the move starts and ends softly, else it is even
##   caption     [large, small], for as long as the shot lasts
##   fade_in     seconds out of the dark; to_black: the shot ends in it
##   begin       called as it starts
##   tick        called every frame (seconds into it, seconds since the last frame)
##   look        {name: place, node or name of another}: who looks elsewhere than at the one he talks with

var main: Node
var lines: Node
var shots: Array = []
var i := -1
var t := 0.0
var clock := 0.0
var on := false
var cast := {} # the name his lines go by -> hero or vampire
var pairs := {} # name -> the one he looks at while nobody says otherwise
var _after := Callable()
var _still := 0.0


func play(list: Array, after: Callable, who := {}, facing := {}) -> void:
	shots = list
	_after = after
	cast = who
	pairs = facing
	i = -1
	clock = 0.0
	on = true
	_next()
	frame(0.0)


## Over, wherever it is: the same end as if it had been watched.
func skip() -> void:
	if on:
		_end()


## Dropped: the menu, or another beginning. Nothing follows.
func drop() -> void:
	on = false
	_let_go()
	_after = Callable()


func _end() -> void:
	on = false
	lines.hush()
	_let_go()
	var f := _after
	_after = Callable()
	if f.is_valid():
		f.call()


func _let_go() -> void:
	for n in cast:
		var a: Node = cast[n]
		if a == main.hero:
			a.anim.say = 0.0
			a.looks_to = null
		else:
			a.say = -1.0
			a.looks_to = null
			a.hand = {}
	cast = {}


func _next() -> void:
	i += 1
	t = 0.0
	_still = 0.0
	if i >= shots.size():
		return
	var s: Dictionary = shots[i]
	if s.has("begin"):
		s.begin.call()
	if s.has("lines"):
		lines.say(s.lines)


func tick(delta: float) -> void:
	if not on:
		return
	t += delta
	clock += delta
	var s: Dictionary = shots[i]
	_still = 0.0 if lines.busy() else _still + delta
	if t >= s.get("secs", 0.0) and (not s.has("lines") or _still >= s.get("tail", 0.35)):
		_next()
		if i >= shots.size():
			_end()
			return
	frame(delta)


func frame(delta: float) -> void:
	var s: Dictionary = shots[i]
	if s.has("tick"):
		s.tick.call(t, delta)
	if not on: # (that ended it)
		return
	var secs := _long(s)
	var f := clampf(t / secs, 0.0, 1.0)
	var hud: Control = main.mode.hud
	hud.dark = maxf(1.0 - clampf(t / s.fade_in, 0.0, 1.0) if s.has("fade_in") else 0.0, clampf((t - secs + 0.7) / 0.6, 0.0, 1.0) if s.has("to_black") else 0.0)
	hud.caption = s.get("caption", ["", ""])
	hud.caption_in = clampf(minf((t - 0.5) / 0.7, (secs - t) / 0.5), 0.0, 1.0) if s.has("caption") else 0.0
	if s.get("soft", false):
		f = smoothstep(0.0, 1.0, f)
	var l = s.get("lens", 36.0)
	main.mode.shoot(_place(s.eye, f), _place(s.at, f), lerpf(l[0], l[1], f) if l is Array else float(l))
	for n in cast:
		_act(n, s)


func _long(s: Dictionary) -> float:
	var secs := 0.0
	for r in s.get("lines", []):
		secs += lines.lasts(r[1], r[3] if r.size() > 3 else "") + lines.GAP + (r[2] if r.size() > 2 else 0.0)
	return maxf(maxf(secs + s.get("tail", 0.35), s.get("secs", 0.0)), 0.5)


func _place(p, f: float) -> Vector3:
	if p is Array:
		return _place(p[0], 0.0).lerp(_place(p[1], 0.0), f)
	return p.call() if p is Callable else p


## Head height of somebody, by his name, node or place.
func head(p) -> Vector3:
	if p is String:
		p = cast.get(p)
	if p == null:
		return Vector3.ZERO
	if p is Vector3:
		return p
	if p is Callable:
		return p.call()
	return p.model.global_transform * (p.anim.bone_at("Head").origin + Vector3.UP * 0.06)


func _act(n: String, s: Dictionary) -> void:
	var a: Node = cast[n]
	var mouth: float = lines.mouth() if lines.who == n else 0.0
	var to = s.get("look", {}).get(n, pairs.get(n))
	var at = head(to) if to != null else null
	if a == main.hero:
		a.anim.say = mouth
		a.looks_to = at
	else:
		a.say = mouth
		a.looks_to = at
