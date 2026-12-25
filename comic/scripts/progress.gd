extends RefCounted
## Where in the story the player was, kept in the browser from one visit to the next: the chapter that began last, and in
## the street which of its fights. The title offers to go on there (opening.gd).
##
## It is kept by itself (web/shell.html vsStory), not with the options: what is wrong with the one does not touch the
## other, and the older game, which shares the options, does not write it anew. Whatever is found there, nothing breaks:
## no storage (a private tab), text that is none, a chapter a later version has and this one has not: then there is
## nothing to go on with, and what one does not know is left as it is.

const PATH := "user://story.json"
const VERSION := 1
## name in the store -> [its number in story.gd, what the player calls it]
const CHAPTERS := {
	"street": [0, "Merrow Street"],
	"doorman": [4, "The doorman"],
	"club": [5, "The club"],
	"cold": [6, "The cold room"],
	"vesper": [7, "Vesper"],
}
const FIGHTS := 4 # of the street

static var on := false # it is being played, not only made ready
static var fake = null # (the checks: a text in place of the store)


static func _text() -> String:
	if fake != null:
		return fake
	if OS.has_feature("web"):
		var s = JavaScriptBridge.eval("window.vsStory ? window.vsStory.get() : ''", true)
		return s if s is String else ""
	return FileAccess.get_file_as_string(PATH) if Settings._keeps() and FileAccess.file_exists(PATH) else ""


## All that is there, or nothing.
static func read() -> Dictionary:
	var s := _text()
	if s == "" or s.length() > 20000:
		return {}
	var j := JSON.new()
	return j.data if j.parse(s) == OK and j.data is Dictionary else {}


## Where he can go on: [what the player calls it, the number story.gd begins with], or nothing.
static func where() -> Array:
	var d := read()
	var at = d.get("at")
	if not at is String or not CHAPTERS.has(at):
		return ["Merrow Street", 0] if d.is_empty() and Settings.seen_opening() else [] # (who played before this was kept)
	var n: int = CHAPTERS[at][0]
	if at == "street":
		var f = d.get("fight", 0)
		n = clampi(int(f), 0, FIGHTS - 1) if (f is float or f is int) and is_finite(f) else 0
	return [CHAPTERS[at][1], n]


## That one has begun (story.gd's number).
static func reached(n: int) -> void:
	if not on:
		return
	var at := "street"
	for c in CHAPTERS:
		if n >= FIGHTS and CHAPTERS[c][0] == n:
			at = c
	var d := read()
	if d.get("at") is String and d.at == at and (at != "street" or d.get("fight") is float and int(d.fight) == n):
		return
	d["v"] = maxi(VERSION, int(d.v)) if d.get("v") is float and is_finite(d.v) else VERSION
	d["at"] = at
	d["fight"] = n if at == "street" else 0
	_keep(JSON.stringify(d))


static func _keep(s: String) -> void:
	if fake != null:
		fake = s
	elif OS.has_feature("web"):
		JavaScriptBridge.eval("window.vsStory && window.vsStory.set(%s)" % JSON.stringify(s), true)
	elif Settings._keeps():
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(s)
