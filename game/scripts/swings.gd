extends RefCounted
## The sword's swings as data. `play` is the swing's rhythm: [seconds since it began, seconds into the
## clip] marks. A short wind-up, a fast cut, then the end pose held still for a few frames before he
## flows on (docs/FIGHT_STYLE.md). Even speed between marks.
##   hit     [on, off] in clip seconds: the blade can wound between these
##   chain   (since it began) the next swing may start     cancel  walking off may end it
##   front   the foot that steps in; `clip_step`: the clip itself already steps with it
##   stands  the foot that bears his weight as the swing starts, and when (clip time) it lets go
##   extra   the most metres he adds to the step to reach someone
##   stop    the short freeze when it lands (seconds)     kick  how hard the camera is knocked
##   pre     [seconds, clip time]: played first when nothing has wound him up yet

const HOLD := 0.35 # the button held this long swings heavy, by itself
const WIND := [0.22, 0.98] # the heavy clip's coil, shown while the button is down
const REACH := 2.3 # he turns and steps toward someone this near (metres, middle to middle)
const IDEAL := 1.02 # and wants to be this far from them when the blade lands
const CONE := 1.35 # radians to either side of where he is headed
const CAM_CONE := 0.7 # or of where the camera looks

const QUICK := ["quick1", "quick2", "quick3"]
const ALL := {
	# right to left, rising across the neck
	"quick1": {"play": [[0.0, 0.26], [0.11, 0.42], [0.19, 0.60], [0.22, 0.645], [0.34, 0.67], [0.50, 0.74]],
		"hit": [0.43, 0.60], "chain": 0.27, "cancel": 0.30, "stands": ["Right", 0.36, 0.48], "front": "Left", "clip_step": false,
		"extra": 0.80, "damage": 10.0, "heavy": false, "stop": 0.05, "kick": 0.5},
	# back again, left to right, with a long step
	"quick2": {"play": [[0.0, 0.10], [0.14, 0.30], [0.23, 0.47], [0.27, 0.525], [0.40, 0.57], [0.55, 0.64]],
		"hit": [0.30, 0.47], "chain": 0.32, "cancel": 0.35, "stands": ["Left", 0.15, 0.34], "front": "Left", "clip_step": true,
		"extra": 0.50, "damage": 10.0, "heavy": false, "stop": 0.05, "kick": 0.5},
	# the turn goes on all the way round into a wide flat cut, blade held out at the end of it
	"quick3": {"play": [[0.0, 0.32], [0.29, 0.82], [0.39, 1.00], [0.45, 1.10], [0.64, 1.17], [0.84, 1.34]],
		"hit": [0.82, 1.03], "chain": 0.60, "cancel": 0.56, "stands": ["Left", 0.64, 0.80], "front": "Right", "clip_step": false,
		"extra": 0.85, "damage": 14.0, "heavy": false, "stop": 0.07, "kick": 0.8},
	# coiled over his left hip, then everything at once
	"heavy": {"play": [[0.0, 0.98], [0.12, 1.06], [0.16, 1.10], [0.29, 1.30], [0.34, 1.39], [0.62, 1.47], [0.86, 1.62]],
		"pre": [0.26, 0.46], "hit": [1.10, 1.32], "chain": 0.56, "cancel": 0.56, "stands": ["Right", 1.32, 1.50], "front": "Left", "clip_step": false,
		"extra": 0.55, "damage": 27.0, "heavy": true, "stop": 0.10, "kick": 1.4},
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


## When (since the swing began) the blade can first wound.
static func strike(m: Dictionary) -> float:
	for i in range(1, m.play.size()):
		if m.play[i][1] >= m.hit[0]:
			var a: Array = m.play[i - 1]
			var b: Array = m.play[i]
			return lerpf(a[0], b[0], (m.hit[0] - a[1]) / (b[1] - a[1]))
	return 0.0
