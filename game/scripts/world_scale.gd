extends RefCounted
## Every size in the game, in real metres. The numbers match docs/RE9_STUDY.md; everything that is
## built reads them from here, and tests/scale_checks.gd measures the built world against them.
## Never enlarge the hero or shrink the world to make a shot work.

# ---- people (feet to the top of the hair)
const HERO_H := 1.83
const DRIVER_H := 1.78
const WAITRESS_H := 1.68
const DOORMAN_H := 2.30

# ---- the camera
const LENS := 43.0 # vertical degrees, on every screen shape
const CAM_NORMAL := 2.3 # walking in the open
const CAM_CLOSE := 1.9 # fight and aim
const CAM_FAR := 3.2
const HERO_SHARE_MIN := 0.18 # of a 16:9 frame's width, Normal camera
const HERO_SHARE_MAX := 0.24
const HAIR_TOP := 0.30 # share of the frame above his hair

# ---- doors and storeys
const DOOR_H := 2.13
const DOOR_W := 0.95
const TRANSOM_TOP := 2.9
const GROUND_FLOOR := 4.5
const UPPER_FLOOR := 3.5
const STOREYS_MIN := 5
const STOREYS_MAX := 9
const TOWER_MIN := 80.0
const TOWER_MAX := 220.0

# ---- the street, wall to wall: sidewalk, parking, two lanes, two lanes, parking, sidewalk
const LANE := 3.3
const PARKING := 2.4
const SIDEWALK := 4.0
const CURB := 0.15
const ROAD_HALF := LANE * 2.0 + PARKING # 9.0: centre line to curb
const STREET_HALF := ROAD_HALF + SIDEWALK # 13.0: centre line to the walls
const STREET_W := STREET_HALF * 2.0 # 26.0

# ---- vehicles: length, width, height
const SEDAN := Vector3(4.9, 1.86, 1.45)
const PICKUP := Vector3(5.4, 1.98, 1.8)
const BOX_TRUCK := Vector3(7.5, 2.4, 3.5)
const CITY_BUS := Vector3(12.0, 2.55, 3.1)

# ---- street furniture
const LAMP_H := 9.0
const LAMP_GAP := 28.0
const SIGNAL_CLEAR := 5.3 # under a traffic signal
const TREE_MIN := 7.0
const TREE_MAX := 10.0
const HYDRANT_H := 0.75
const MAILBOX_H := 1.25
const BIN_H := 1.0
const RAIL_H := 1.05


## The storey count's wall height, without the cornice.
static func wall_height(storeys: int) -> float:
	return GROUND_FLOOR + UPPER_FLOOR * float(storeys - 1)
