extends SceneTree
## How three kinds of players get on in the cold room, each from the black to the lift, as often as it takes them:
##   godot --headless --path comic --fixed-fps 60 -s res://tests/cold_runs.gd [-- runs=4 only=slow,quick,attack]
## slow: a thumb `hand` times as slow (1.6), that bandages itself; quick: the checks' own; attack: ATTACK and nothing
## else. Each with a sleeper stabbed first and with none touched.
const Bot = preload("res://tests/cold_bot.gd")
const TICK := 1.0 / 60.0
var o := {"runs": "4", "hand": "1.6", "only": "slow,quick,attack"}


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
	var c = main.story.cold
	var h = main.hero
	c.next = Callable()
	var worst := 0
	for who in String(o.only).split(","):
		for stab in ["", "m0"]:
			for run in int(o.runs):
				seed(100 + run)
				main.begin("street", main.story.COLD)
				var bot = _bot(main, who, stab, run)
				var falls := 0
				var least := 100.0
				var fight := 0.0
				var t := 0.0
				var darks := 0
				var was := false
				while not main.story.ended and falls < 5 and t < 400.0:
					bot.play(TICK)
					await process_frame
					t += TICK
					if c.part == c.FIGHT:
						fight = c._t
						least = minf(least, h.health)
						if c.had_dark and not was:
							darks += 1
						was = c.had_dark
					if main._lost > main.DEAD_FOR + 0.1:
						falls += 1
						least = 100.0
						main._lost = -1.0
						main.story.again()
						bot = _bot(main, who, stab, run)
				worst = maxi(worst, falls)
				print("%-7s %-8s run %d: %s, struck down %d times, the last fight %.0f s, least health %.0f, bandages left %d, lamps out %d, all of it %.0f s" % [who, "stabs" if stab != "" else "no stab", run + 1, "in the lift" if main.story.ended else "NOT THERE (%s)" % c.NAMES[c.part], falls, fight, least, h.bandages, darks, t])
	print("at the most struck down %d times" % worst)
	quit()


func _bot(main: Node, who: String, stab: String, n: int):
	var b = Bot.new(main)
	b.stabs = stab
	b._n = n
	b.heals = who != "attack"
	b.hand = {"slow": float(o.hand), "quick": 1.0, "attack": 1.0}[who]
	if who == "attack":
		b.rows = ["attack attack attack"]
	return b
