extends RefCounted
## His moves as data: the sword's swings, the kicks and the shots. `play` is a move's rhythm: [seconds since it began,
## seconds into the clip] marks, even speed between them. The ref_* clips are posed at their real speed
## (tools/ref_moves.gd: a short wind-up, a fast cut, the end pose held), so theirs is one to one.
##   hit     [on, off] in clip seconds: it can hurt between these
##   chain   (since it began) the next move may start     cancel  walking off may end it
##   ideal   metres he wants to the target's middle when it lands
##   extra   the most metres he adds to the step to reach someone;  less  the most he keeps back
##   stop    the short freeze when it lands (seconds)     kick  how hard the camera is knocked
##   pre     [seconds, clip time]: played first when nothing has wound him up yet
##   limb    what hits, when it is not the sword: [from joint, to joint]
##   shove   metres a second a vampire is thrown back      dir  -1: it goes out behind him
##   round   radians the camera comes round him for it (+ to his right)     drag  seconds the blade labours after the stop
##   over    the foot he stands on throughout: his body stays over it     reach  farther than REACH
##   round, dip  radians the camera comes round to his right and looks down
##   grab    the clip of the one he has by the throat; hit is when the sword goes in
##   fire    the pistol goes off at this moment of the clip (its `hit` is the same moment)     more  its damage times this
##   air     he is off the ground: held at clip time `hang` until `land` seconds of it are what is left to fall
##   dash    he only goes somewhere: his hands are free, and the clip's own steps carry him     rush  `extra` starts at full speed
##   shot    a press of GUN may break in this soon (since it began)     down  it is meant for one lying on the street

const HOLD := 0.35 # the button held this long swings heavy, by itself
const WIND := [0.0, 0.26] # the heavy clip's coil, shown while the button is down
const REACH := 2.3 # he turns and steps toward someone this near (metres, middle to middle)
const CONE := 1.35 # radians to either side of where he is headed
const CAM_CONE := 0.7 # or of where the camera looks
const BEHIND := 2.1 # radians off his nose: he stabs back instead of turning
const CROWD := 1.72 # two or more this near and the heavy swing goes all the way round
const LUNGE := 4.0 # metres: ATTACK out of a dash reaches this far
const RUN_CUT := 2.2 # m/s and more: the first cut is made in his stride
const SPRINT_KICK := 3.0 # m/s and more: KICK leaves the ground

const QUICK := ["ref_cut_down", "ref_cut_rise", "ref_cut_over", "ref_cut_long"] # from his right, his left, his right, his left
const FURY := ["ref_hack", "ref_rip", "ref_reap", "ref_hew"] # and while he rages (rage.gd)
const FURY_LUNGE := 5.2 # then ATTACK goes for the next one from this far
const FURY_EXTRA := 1.3
const NECK := 2.5 # metres: one on his knees this near loses his head to the next cut
const BED := 2.3 # one who sleeps on his feet (cold_fight.gd)
const PIN := 2.4 # and one on the ground gets the boot
const WALL := 2.0 # metres of wall behind a reeling or kneeling one: he is driven up against it
const RUN_UP := 4.6 # farther off than that but this near: he runs to them first
const TAP := 0.20 # GUN held longer than this is aiming
const SHOT_EVERY := 0.24 # seconds between two shots
const SHOT := {"head": 15.0, "body": 12.0, "left arm": 8.0, "right arm": 8.0, "left leg": 8.0, "right leg": 8.0}
const GUN_REACH := 24.0 # metres: a quick shot finds its own target this far
const GUN_CONE := 0.75 # radians to either side
const BESIDE := 2.6 # metres: one this near may be shot out of the middle of a cut, wherever he stands
const KICKS := ["ref_kick", "ref_kick_again", "ref_kick_again"]
const ALL := {
	# over his right shoulder and down across them, a long step in
	"ref_cut_down": {"play": [[0.0, 0.0], [0.98, 0.98]], "hit": [0.155, 0.285], "chain": 0.30, "cancel": 0.38,
		"ideal": 1.05, "extra": 0.95, "less": -0.55, "damage": 10.0, "heavy": false, "stop": 0.05, "kick": 0.5},
	# back up through them from his left hip, and on over his head
	"ref_cut_rise": {"play": [[0.0, 0.0], [0.98, 0.98]], "hit": [0.11, 0.24], "chain": 0.29, "cancel": 0.36,
		"ideal": 1.02, "extra": 0.95, "less": -0.4, "damage": 10.0, "heavy": false, "stop": 0.05, "kick": 0.5},
	# from there down through them, his weight on the front knee
	"ref_cut_over": {"play": [[0.0, 0.0], [1.05, 1.05]], "hit": [0.14, 0.285], "chain": 0.33, "cancel": 0.40,
		"ideal": 1.02, "extra": 0.95, "less": -0.45, "damage": 14.0, "heavy": false, "stop": 0.07, "kick": 0.8},
	# and the long level one from left to right that ends it, in a deep lunge with the blade up behind him
	"ref_cut_long": {"play": [[0.0, 0.0], [1.25, 1.25]], "hit": [0.145, 0.30], "chain": 0.44, "cancel": 0.50,
		"ideal": 1.06, "extra": 0.95, "less": -0.6, "damage": 13.0, "heavy": false, "stop": 0.08, "kick": 0.9},
	# the first one out of a run, in his stride
	"ref_cut_run": {"round": 0.42, "play": [[0.0, 0.0], [1.02, 1.02]], "hit": [0.155, 0.28], "chain": 0.30, "cancel": 0.36,
		"ideal": 1.05, "extra": 0.95, "less": -0.8, "damage": 10.0, "heavy": false, "stop": 0.05, "kick": 0.6},
	# in a rage: from over his shoulder down across them, torn back up the other way, once round himself with the blade out,
	# and a leap down on what is left
	"ref_hack": {"play": [[0.0, 0.0], [0.80, 0.80]], "hit": [0.15, 0.285], "chain": 0.31, "cancel": 0.40,
		"ideal": 1.02, "extra": 1.25, "less": -0.6, "damage": 13.0, "heavy": false, "stop": 0.06, "kick": 0.9},
	"ref_rip": {"play": [[0.0, 0.0], [0.80, 0.80]], "hit": [0.10, 0.235], "chain": 0.29, "cancel": 0.36,
		"ideal": 1.02, "extra": 1.15, "less": -0.5, "damage": 13.0, "heavy": false, "stop": 0.06, "kick": 0.9},
	"ref_reap": {"play": [[0.0, 0.0], [0.98, 0.98]], "hit": [0.10, 0.41], "chain": 0.41, "cancel": 0.48,
		"ideal": 0.98, "extra": 1.1, "less": -0.5, "damage": 15.0, "heavy": false, "stop": 0.05, "kick": 1.0},
	"ref_hew": {"play": [[0.0, 0.0], [0.95, 0.95]], "hit": [0.19, 0.30], "chain": 0.42, "cancel": 0.50,
		"ideal": 1.05, "extra": 1.1, "less": -0.6, "damage": 21.0, "heavy": true, "stop": 0.10, "drag": 0.08, "kick": 1.5},
	"ref_stab_back": {"play": [[0.0, 0.0], [1.0, 1.0]], "hit": [0.17, 0.30], "chain": 0.38, "cancel": 0.48,
		"ideal": 0.92, "extra": 1.0, "less": -0.4, "dir": -1.0, "damage": 12.0, "heavy": false, "stop": 0.08, "kick": 0.7},
	"ref_spin": {"play": [[0.0, 0.0], [1.30, 1.30]], "hit": [0.17, 0.58], "chain": 0.64, "cancel": 0.68,
		"ideal": 0.0, "extra": 0.0, "damage": 27.0, "heavy": true, "stop": 0.045, "kick": 1.0},
	# the whole of his back wound up over his right shoulder, then hips, shoulders, blade, down through them and round
	"ref_heavy": {"play": [[0.0, 0.26], [1.24, 1.50]],
		"pre": [0.24, 0.0], "hit": [0.355, 0.50], "chain": 0.47, "cancel": 0.54, "ideal": 1.05,
		"extra": 0.75, "less": -0.6, "damage": 27.0, "heavy": true, "stop": 0.10, "drag": 0.12, "kick": 1.4},
	# one on his knees loses his head
	"ref_behead": {"play": [[0.0, 0.0], [1.40, 1.40]], "hit": [0.19, 0.32], "chain": 0.52, "shot": 0.40, "cancel": 0.60, "ideal": 1.08,
		"extra": 1.0, "less": -0.6, "damage": 40.0, "heavy": true, "stop": 0.12, "drag": 0.14, "kick": 1.2},
	"ref_stab_pin": {"play": [[0.0, 0.0], [1.02, 1.02]], "hit": [0.19, 0.30], "chain": 0.56, "cancel": 0.60, "ideal": 0.56, "boot": 0.26, "down": true, "dip": -0.26, "round": 0.3,
		"extra": 1.5, "less": -0.8, "damage": 40.0, "heavy": true, "stop": 0.12, "kick": 1.0},
	# the doorman, on his knee for the third time (door_keeper.gd)
	"ref_door_stab": {"play": [[0.0, 0.0], [2.05, 2.05]], "hit": [0.33, 0.42], "chain": 1.75, "cancel": 1.80, "ideal": 1.62, "ends": true,
		"extra": 1.6, "less": -1.2, "damage": 40.0, "heavy": true, "stop": 0.14, "kick": 1.4},
	# by the throat and down on the road, or up against a wall (hero.gd _grab_at())
	"ref_grab_road": {"play": [[0.0, 0.0], [2.0, 2.0]], "hit": [0.50, 0.50], "grab": "ref_grab_down", "chain": 1.15, "cancel": 1.22, "ideal": 0.24,
		"extra": 1.8, "less": -1.0, "damage": 40.0, "heavy": true, "stop": 0.10, "kick": 1.3, "round": 0.50, "dip": -0.36},
	"ref_grab_wall": {"play": [[0.0, 0.0], [2.0, 2.0]], "hit": [0.50, 0.50], "grab": "ref_grab_up", "chain": 1.15, "cancel": 1.22, "ideal": 0.72,
		"extra": 2.6, "less": -1.0, "damage": 40.0, "heavy": true, "stop": 0.10, "kick": 1.3, "round": 0.55},
	# out of a jump: up over his head, and down as he comes down
	"ref_fall_cut": {"air": true, "hang": 0.17, "land": 0.27, "play": [[0.0, 0.0], [1.25, 1.25]], "hit": [0.18, 0.34], "chain": 0.46, "cancel": 0.60, "ideal": 1.0,
		"extra": 0.0, "damage": 24.0, "heavy": true, "stop": 0.10, "drag": 0.12, "kick": 1.4},
	"ref_jump_kick": {"air": true, "hang": 0.14, "land": 0.34, "play": [[0.0, 0.0], [0.95, 0.95]], "hit": [0.09, 0.27], "chain": 0.46, "cancel": 0.60, "shot": 0.42, "limb": ["RightLeg", "RightToeBase"],
		"ideal": 0.72, "extra": 0.0, "shove": 7.0, "damage": 14.0, "heavy": true, "stop": 0.08, "kick": 1.3},
	# out of a dash: long and low, flat across them
	"ref_lunge": {"rush": true, "play": [[0.0, 0.0], [1.10, 1.10]], "hit": [0.15, 0.285], "chain": 0.34, "cancel": 0.44, "ideal": 1.10,
		"extra": 1.9, "less": -1.1, "damage": 14.0, "heavy": true, "stop": 0.07, "kick": 0.9},
	"ref_dash_ahead": {"dash": true, "play": [[0.0, 0.0], [0.70, 0.70]], "hit": [0.0, 0.0], "chain": 0.10, "cancel": 0.35, "ideal": 0.0, "extra": 0.0, "heavy": false, "damage": 0.0, "stop": 0.0, "kick": 0.0},
	"ref_dash_back": {"dash": true, "play": [[0.0, 0.0], [0.72, 0.72]], "hit": [0.0, 0.0], "chain": 0.18, "cancel": 0.40, "ideal": 0.0, "extra": 0.0, "heavy": false, "damage": 0.0, "stop": 0.0, "kick": 0.0},
	"ref_dash_left": {"dash": true, "play": [[0.0, 0.0], [0.72, 0.72]], "hit": [0.0, 0.0], "chain": 0.18, "cancel": 0.38, "ideal": 0.0, "extra": 0.0, "heavy": false, "damage": 0.0, "stop": 0.0, "kick": 0.0},
	"ref_dash_right": {"dash": true, "play": [[0.0, 0.0], [0.72, 0.72]], "hit": [0.0, 0.0], "chain": 0.18, "cancel": 0.38, "ideal": 0.0, "extra": 0.0, "heavy": false, "damage": 0.0, "stop": 0.0, "kick": 0.0},
	# the pistol out of the middle of a fight (hero.gd _choose() picks by what went before and where they are)
	"ref_shot": {"play": [[0.0, 0.0], [0.66, 0.66]], "hit": [0.14, 0.14], "fire": 0.14, "chain": 0.27, "cancel": 0.32, "ideal": 0.0, "extra": 0.0, "stop": 0.0, "round": 0.64, "heavy": false, "damage": 0.0, "kick": 0.5},
	"ref_shot_close": {"play": [[0.0, 0.0], [0.72, 0.72]], "hit": [0.135, 0.135], "fire": 0.135, "more": 1.4, "chain": 0.28, "cancel": 0.36, "ideal": 0.98, "extra": 1.0, "less": -0.5, "stop": 0.06, "round": 0.64, "heavy": false, "damage": 0.0, "kick": 0.9},
	"ref_shot_air": {"play": [[0.0, 0.0], [0.78, 0.78]], "hit": [0.10, 0.10], "fire": 0.10, "chain": 0.30, "cancel": 0.38, "ideal": 0.0, "extra": 0.0, "stop": 0.0, "round": 0.64, "heavy": false, "damage": 0.0, "kick": 0.6},
	"ref_shot_side": {"play": [[0.0, 0.0], [0.80, 0.80]], "hit": [0.14, 0.14], "fire": 0.14, "chain": 0.28, "cancel": 0.38, "ideal": 0.0, "extra": 0.0, "stop": 0.0, "round": 0.64, "heavy": false, "damage": 0.0, "kick": 0.5},
	"ref_shot_spin": {"play": [[0.0, 0.0], [0.84, 0.84]], "hit": [0.17, 0.17], "fire": 0.17, "chain": 0.34, "cancel": 0.42, "ideal": 0.0, "extra": 0.0, "stop": 0.0, "round": 0.64, "heavy": false, "damage": 0.0, "kick": 0.6},
	"ref_shot_pin": {"play": [[0.0, 0.0], [0.90, 0.90]], "hit": [0.215, 0.215], "fire": 0.215, "more": 3.4, "down": true, "dip": -0.26, "round": 0.3, "chain": 0.42, "cancel": 0.50, "ideal": 0.46, "boot": 0.07, "extra": 1.5, "less": -0.8, "stop": 0.05, "heavy": false, "damage": 0.0, "kick": 0.8},
	# side kick to the chest, the leg left out there a moment; pressed again it goes out again from the knee
	"ref_kick": {"shot": 0.27, "round": 0.34, "play": [[0.0, 0.0], [0.94, 0.94]], "hit": [0.165, 0.28], "chain": 0.40, "cancel": 0.62, "limb": ["RightLeg", "RightToeBase"],
		"ideal": 1.12, "extra": 1.15, "less": -0.35, "reach": 2.6, "shove": 5.2, "over": "Left", "damage": 6.0, "heavy": false, "stop": 0.07, "kick": 0.9},
	"ref_kick_again": {"shot": 0.22, "round": 0.34, "play": [[0.0, 0.0], [0.94, 0.94]], "hit": [0.095, 0.22], "chain": 0.36, "cancel": 0.62, "limb": ["RightLeg", "RightToeBase"],
		"ideal": 1.0, "extra": 1.1, "less": -0.35, "reach": 2.3, "shove": 5.6, "over": "Left", "damage": 6.0, "heavy": false, "stop": 0.07, "kick": 0.9},
	"ref_kick_fly": {"shot": 0.70, "round": 0.34, "play": [[0.0, 0.0], [1.16, 1.16]], "hit": [0.335, 0.52], "chain": 0.80, "cancel": 0.78, "limb": ["LeftLeg", "LeftToeBase"],
		"ideal": 1.15, "extra": 1.6, "reach": 4.6, "shove": 7.4, "damage": 14.0, "heavy": true, "stop": 0.09, "kick": 1.4},
}


## Clip time at `r` seconds into a swing (negative: still in the added wind-up of `pre` seconds).
static func clip_at(m: Dictionary, r: float) -> float:
	var p: Array = m.play
	if r <= 0.0:
		return p[0][1] if r >= 0.0 or not m.has("pre") else lerpf(p[0][1], m.pre[1], minf(-r / m.pre[0], 1.0))
	for i in range(1, p.size()):
		if r < p[i][0]:
			return lerpf(p[i - 1][1], p[i][1], (r - p[i - 1][0]) / (p[i][0] - p[i - 1][0]))
	return p[-1][1]


## When (since the swing began) it can first hurt.
static func strike(m: Dictionary) -> float:
	for i in range(1, m.play.size()):
		if m.play[i][1] >= m.hit[0]:
			var a: Array = m.play[i - 1]
			var b: Array = m.play[i]
			return lerpf(a[0], b[0], (m.hit[0] - a[1]) / (b[1] - a[1]))
	return 0.0
