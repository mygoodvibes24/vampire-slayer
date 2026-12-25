extends RefCounted
## Made by make/cellar/cellar.py: what is solid in the cellar under The Lantern, and where things stand. Metres; z = 0 is its side of
## the wall between it and the lift, he walks along +Z and his left is +X.

## [layer, x, y, z, wide, high, deep]: 1 walls, which stop the camera too, 2 things, 32 only people
const SOLID := [
	[2, 6.720, 0.510, 3.000, 0.560, 1.020, 1.300],
	[32, 6.720, 2.500, 3.000, 0.560, 5.000, 1.300],
	[2, -6.720, 0.510, 3.000, 0.560, 1.020, 1.300],
	[32, -6.720, 2.500, 3.000, 0.560, 5.000, 1.300],
	[2, 6.720, 0.510, 9.000, 0.560, 1.020, 1.300],
	[32, 6.720, 2.500, 9.000, 0.560, 5.000, 1.300],
	[2, -6.720, 0.510, 9.000, 0.560, 1.020, 1.300],
	[32, -6.720, 2.500, 9.000, 0.560, 5.000, 1.300],
	[2, 0.000, 0.310, 11.500, 1.900, 0.620, 0.600],
	[32, 0.000, 2.500, 11.500, 1.900, 5.000, 0.600],
	[2, -3.400, 2.000, 4.500, 1.240, 4.000, 1.240],
	[32, -3.400, 2.500, 4.500, 2.140, 5.000, 2.140],
	[2, -3.400, 2.000, 8.500, 1.240, 4.000, 1.240],
	[32, -3.400, 2.500, 8.500, 2.140, 5.000, 2.140],
	[2, 3.400, 2.000, 4.500, 1.240, 4.000, 1.240],
	[32, 3.400, 2.500, 4.500, 2.140, 5.000, 2.140],
	[2, 3.400, 2.000, 8.500, 1.240, 4.000, 1.240],
	[32, 3.400, 2.500, 8.500, 2.140, 5.000, 2.140],
	[1, -7.500, 1.900, 6.500, 1.000, 3.800, 13.000],
	[1, 7.500, 1.900, 6.500, 1.000, 3.800, 13.000],
	[1, 0.000, 4.300, 5.250, 14.000, 1.000, 15.500],
	[1, -4.050, 1.900, -0.150, 5.900, 3.800, 0.300],
	[1, 4.050, 1.900, -0.150, 5.900, 3.800, 0.300],
	[1, 0.000, 3.150, -0.150, 2.200, 1.300, 0.300],
	[1, -1.600, 1.900, -1.900, 1.000, 3.800, 3.200],
	[1, 1.600, 1.900, -1.900, 1.000, 3.800, 3.200],
	[1, 0.000, 1.900, -3.000, 2.200, 3.800, 1.000],
	[1, -3.400, 1.900, 13.150, 7.200, 3.800, 0.300],
	[1, 4.900, 1.900, 13.150, 4.200, 3.800, 0.300],
	[1, 1.500, 3.400, 13.150, 2.600, 0.800, 0.300],
	[1, -0.300, 1.900, 18.800, 1.000, 3.800, 11.000],
	[1, 3.300, 1.900, 17.800, 1.000, 3.800, 9.000],
	[1, 1.500, 2.500, 24.500, 2.600, 5.000, 1.000],
]
const LIFT := Vector3(0.00, 0.00, -1.40) # the middle of its floor
const LIFT_GATE := Vector3(0.00, 0.00, -0.12) # the middle of its gate
const LIFT_WIDE := 2.20
const LADDER := Vector3(-0.16, 0.00, -2.40) # its foot, in the lift
const GATE := Vector3(1.50, 0.00, 13.00) # the middle of the iron gate, on the floor
const HINGE := Vector3(2.77, 0.00, 13.08)
const GATE_WIDE := 2.60
const PILLARS := [Vector3(3.40, 0.00, 4.50), Vector3(-3.40, 0.00, 4.50), Vector3(3.40, 0.00, 8.50), Vector3(-3.40, 0.00, 8.50)]
const PILLAR := 0.90 # so wide is each
const CANDLES := [Vector3(6.73, 1.02, 3.00), Vector3(-6.73, 1.02, 3.00), Vector3(6.73, 1.02, 9.00), Vector3(-6.73, 1.02, 9.00), Vector3(0.62, 0.62, 11.50)] # the foot of each group: two at his left and right by the lift, two farther on, one on the block
const BLOCK := Vector3(0.00, 0.62, 11.50) # the middle of its top, where one can sit
const PLACES := [Vector3(6.15, 0.00, 1.35), Vector3(-6.15, 0.00, 1.35), Vector3(6.15, 0.00, 6.20), Vector3(-6.15, 0.00, 6.20), Vector3(6.15, 0.00, 11.00), Vector3(-6.15, 0.00, 11.00)] # where she stands in the black: left, right, from the lift on
const STAIR := Vector3(1.50, 0.51, 21.25) # the third step behind the gate
const PASSAGE := Rect2(0.20, 13.30, 2.60, 7.00) # x, z
const BOX := Vector3(-1.75, 0.98, 0.20) # the bandages
const AREA := Rect2(-5.80, 0.90, 11.60, 9.40) # x, z: the ground of the fight
