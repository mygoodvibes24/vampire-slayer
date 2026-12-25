extends SceneTree
## How three kinds of players get on with Vesper, each from the lift to the card, as often as it takes them:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/cellar_runs.gd [-- runs=8 only=slow,quick,attack]
## slow: a thumb 1.6 times as slow, that bandages itself, has no answer to the first rush and is late or asleep now and then;
## quick: the checks' own; attack: ATTACK now and then and nothing else. Besides: cut, gun, run (only that answer), none (it never
## answers), still (it does nothing at all).
const Bot = preload("res://tests/cellar_bot.gd")
const TICK := 1.0 / 60.0
var o := {"runs": "8", "only": "slow,quick,attack", "most": "400", "seed": "100"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.split("=", true, 1)
		o[k[0]] = k[1]
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1560, 720)
	var main: Node = load("res://scenes/street.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	main.opening.stop()
	root.get_node("Settings").phone_mode = true
	main._layout()
	var c = main.story.vesper
	var h = main.hero
	c.next = Callable()
	for who in String(o.only).split(","):
		for run in int(o.runs):
			seed(int(o.seed) + run)
			main.begin("street", main.story.CELLAR)
			var bot = _bot(main, who, run)
			var falls := 0
			var least := 100.0
			var fight := 0.0 # seconds of fighting, all tries together
			var last := 0.0 # and those of each part, in the try that got through
			var parts := {}
			var t := 0.0
			var rows: Array = []
			while not main.story.ended and falls < 9 and t < float(o.most):
				bot.play(TICK)
				await process_frame
				t += TICK
				if c.part >= c.PLAYS and c.part <= c.NO_TIME:
					fight += TICK
					least = minf(least, h.health)
					parts[c.part] = parts.get(c.part, 0.0) + TICK
				if main._lost > main.DEAD_FOR + 0.1:
					falls += 1
					rows.append(c.NAMES[c.part])
					main._lost = -1.0
					main.story.again()
					bot = _bot(main, who, run)
			print("%-6s run %d: %s, fight %3.0f s (plays %.0f, hunts %.0f, no time %.0f), struck down %d%s, least health %2.0f, bandages left %d, rushes %d (cut %d, gun %d, run %d)" % [who, run + 1, "through" if main.story.ended else "NOT THROUGH (%s)" % c.NAMES[c.part], fight, parts.get(c.PLAYS, 0.0), parts.get(c.HUNTS, 0.0), parts.get(c.NO_TIME, 0.0), falls, " (%s)" % ", ".join(rows) if falls > 0 else "", least, h.bandages, c.rushes, c.answers.cut, c.answers.gun, c.answers.run])
	quit()


func _bot(main: Node, who: String, n: int):
	var b = Bot.new(main)
	b._n = n
	b.heals = who in ["slow", "quick", "cut", "gun", "run", "none"]
	match who:
		"slow":
			b.hand = 1.6
			b.wits = 0.32
			b.blur = 0.12
			b.sleeps = 0.2
			b.learns = 1
			b.dashes = 0.5
		"attack":
			b.rows = ["attack attack attack"]
			b.answer = "tap"
			b.dashes = 0.0
		"cut", "gun", "run": b.answer = who
		"none": b.answer = ""
		"still": b.lazy = true
	return b
