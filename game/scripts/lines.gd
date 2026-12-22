extends Node
## What is said, one line after another: a mission hands over rows of [who, text], and each stays as long as it takes
## to read. Whoever is on the radio is heard by its click. The words are drawn by story_hud.gd.
##   say()     a talk: waits for the one before it; `late`: not worth saying any more after so many seconds of waiting
##   cut()     now, and nothing that was still to come
##   murmur()  somebody going on to himself: only while nobody else speaks

signal began(who: String, text: String)

const READ := [1.25, 0.056] # seconds: for any line, and for every letter
const LEAST := 1.9
const GAP := 0.28 # between two lines
const RADIO := ["TESS"] # heard through the static
const KEYED := ["DOMINIC"] # his own thumb on the button
const GROWLS := {"DOORMAN": 0.75, "VESPER": 1.35, "ISOLDE": 0.5} # there are no voices yet: a breath of one as they begin

var sound: Node
var radio := true # Dominic talks on the radio; false: to somebody before him
var who := "" # being said now, or ""
var text := ""
var left := 0.0
var age := 0.0
var said: Array = [] # every line so far, for the checks
var _next: Array = [] # {who, text, late, waited, then}
var _gap := 0.0
var _low := false # what is said now is a murmur


func _init() -> void:
	name = "Lines"


static func time_for(s: String) -> float:
	return maxf(LEAST, READ[0] + READ[1] * s.length())


## `then` is called when the last of it has been said.
func say(rows: Array, late := 99.0, then := Callable()) -> void:
	for i in rows.size():
		_next.append({"who": rows[i][0], "text": rows[i][1], "wait": rows[i][2] if rows[i].size() > 2 else 0.0, "late": late if i == 0 else 99.0, "with": rows.size() - 1 - i, "waited": 0.0, "then": then if i == rows.size() - 1 else Callable()})


## How far the mouth of whoever speaks is open now, 0 to 1: it goes by the letters.
func mouth() -> float:
	if who == "":
		return 0.0
	var i := int(age / 0.066)
	if i >= text.length():
		return 0.0
	var c := text[i].to_lower()
	if c in "ao":
		return 1.0
	if c in "eiuy":
		return 0.62
	return 0.0 if c in " .,?!'—mbp" else 0.28


func cut(rows: Array, then := Callable()) -> void:
	hush()
	say(rows, 99.0, then)


func murmur(speaker: String, words: String) -> bool:
	if busy():
		return false
	_begin({"who": speaker, "text": words, "then": Callable()})
	_low = true
	return true


func hush() -> void:
	_next.clear()
	who = ""
	text = ""
	left = 0.0
	_gap = 0.0
	_now_then = Callable()


## Somebody speaks, or is about to.
func busy() -> bool:
	return who != "" or not _next.is_empty()


func tick(delta: float) -> void:
	age += delta
	for i in range(_next.size() - 1, -1, -1):
		_next[i].waited += delta
	if who != "":
		if _low and not _next.is_empty():
			left = minf(left, 0.25)
		left -= delta
		if left > 0.0:
			return
		who = ""
		text = ""
		_gap = GAP
		var then := _now_then
		_now_then = Callable()
		if then.is_valid():
			then.call()
		return
	_gap -= delta
	while not _next.is_empty() and _next[0].waited > _next[0].late: # (too late for it, and for the rest of that talk)
		for i in _next[0].with + 1:
			_next.pop_front()
	if _gap <= 0.0 and not _next.is_empty():
		_next[0].wait -= delta
		if _next[0].wait <= 0.0:
			_begin(_next.pop_front())


var _now_then := Callable()


func _begin(l: Dictionary) -> void:
	who = l.who
	text = l.text
	_now_then = l.then
	_low = false
	left = time_for(text)
	age = 0.0
	said.append([who, text])
	if sound != null:
		if who in RADIO:
			sound.play("radio")
		elif who in GROWLS:
			sound.play("growl", null, -13.0, GROWLS[who])
		elif who in KEYED and radio:
			sound.play("key")
	began.emit(who, text)
