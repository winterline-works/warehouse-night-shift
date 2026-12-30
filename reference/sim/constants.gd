class_name SimConstants
extends RefCounted

const MAP_WIDTH := 28
const MAP_HEIGHT := 18
const TICKS_PER_SECOND := 60
const TICK_LIMIT := 36000

const ENEMY_VISION_RANGE := 7.0
const ENEMY_VISION_HALF_ANGLE := 45.0
const ENEMY_VISION_RANGE_BLACKOUT := 3.5
const LEAD_FLASHLIGHT_RANGE := 8.0
const LEAD_DARK_RANGE := 4.0
const SQUAD_BASE_RANGE := 4.0

const RUN_SPEED := 0.1
const WALK_SPEED := 0.05
const CROUCH_SPEED := 0.025
const SOUND_RADIUS_RUN := 6.0
const SOUND_RADIUS_WALK := 3.0
const SOUND_RADIUS_CROUCH := 1.0

const PATROL_SPEED := 1.0 / 150.0
const INSPECT_SPEED := 0.025
const CHASE_SPEED := 1.0 / 15.0
const RETURN_SPEED := 0.1
const SEARCH_SPEED := 0.025
const CHASE_MAX_DISTANCE := 6.0
const AIM_TO_FIRE := 48
const FIRE_INTERVAL := 30
const INSPECT_DURATION := 360
const LOST_TOTAL := 600
const SEARCH_WINDOW := 60

const SQUAD_MAX_HP := 100
const TRAPPED_MAX_HP := 80
const BULLET_DAMAGE := 40
const BULLET_SPEED := 0.2

const REVIVE_DURATION := 180
const UNLOCK_DURATION := 180
const BREAKER_DURATION := 120
const OPEN_DOOR_DURATION := 90
const INTERACT_RANGE := 1.5
const MAX_QUEUE := 5
const START_TOLERANCE := 0.01
const RESCUE_RANGE := 1.5
const FOLLOW_GAP := 1.0
const FOLLOW_CATCHUP_SPEED := 0.1
const SEARCH_MAX_DISTANCE := 1.5
const REVIVE_LIMIT := 2
const BULLET_VELOCITY_CAP := 1.0

# 格子中心在整数坐标，半格就是这个偏移；上界扫描和分格判断都用它。
const CELL_HALF := 0.5
# 一道墙把脚步声半径除以这个数；连续阻断格并成一道墙后再连除。
const SOUND_WALL_HALVING := 2.0
# 锁门西侧小房间的内部地板格范围，其余可走格算地面。
const TRAP_ROOM_MIN_X := 2
const TRAP_ROOM_MAX_X := 6
const TRAP_ROOM_MIN_Y := 13
const TRAP_ROOM_MAX_Y := 16
# 没有可行路径时给的超长回程，比任何地图内路程都大。
const NO_PATH_LENGTH := 999999.0
# 浮点核对的容差：一格内线段比较、速度比较；构局折线两端用更宽一点的。
const EPS := 1e-9
const POINT_EPS := 1e-4

const DEFAULT_MAP := [
	"############################",
	"####################.#######",
	"####################.#######",
	"############################",
	"##..............####.#######",
	"##.2.1..3.......####b#######",
	"##..............####.#######",
	"#####.######D###############",
	"#####.##B.#..#........######",
	"#####.##d....#.h......######",
	"#####a##..#..#........######",
	"############.###############",
	"########...................#",
	"##.....#.###.#######.#######",
	"##.....#.c.X.....#......g.##",
	"##.P...L.........#........##",
	"##.....#.........#.e..f...##",
	"############################",
]

const DEFAULT_SQUAD := {
	"lead": {"pos": [5, 5], "flashlight": true, "revive_left": null},
	"medic": {"pos": [3, 5], "flashlight": null, "revive_left": REVIVE_LIMIT},
	"engineer": {"pos": [8, 5], "flashlight": null, "revive_left": null},
}

const DEFAULT_TRAPPED := {
	"pos": [3, 15],
	"hp": 80,
	"freed": false,
}

const DEFAULT_DOORS := [
	{"cell": [12, 7], "kind": "normal", "state": "closed"},
	{"cell": [7, 15], "kind": "locked", "state": "locked"},
]

const DEFAULT_ENEMIES := [
	{"id": "a", "index": 0, "pos": [5, 10], "facing": "south", "route": [[5, 10]], "anchor": [5, 10]},
	{"id": "b", "index": 1, "pos": [20, 5], "facing": "south", "route": [[20, 5]], "anchor": [20, 5]},
	{"id": "c", "index": 2, "pos": [9, 14], "facing": "east", "route": [[9, 14], [15, 14]], "anchor": [9, 14]},
	{"id": "d", "index": 3, "pos": [8, 9], "facing": "west", "route": [[8, 9]], "anchor": [8, 9]},
	{"id": "e", "index": 4, "pos": [19, 16], "facing": "north", "route": [[19, 16]], "anchor": [19, 16]},
	{"id": "f", "index": 5, "pos": [22, 16], "facing": "north", "route": [[22, 16]], "anchor": [22, 16]},
	{"id": "g", "index": 6, "pos": [24, 14], "facing": "west", "route": [[24, 14]], "anchor": [24, 14]},
	{"id": "h", "index": 7, "pos": [15, 9], "facing": "east", "route": [[15, 9], [20, 9]], "anchor": [15, 9]},
]

const ENEMY_IDS := ["a", "b", "c", "d", "e", "f", "g", "h"]
const SQUAD_IDS := ["lead", "medic", "engineer"]
const FRIENDLY_ORDER := ["lead", "medic", "engineer", "trapped"]
const ENEMY_STATES := ["巡逻", "查看", "追击", "开火", "返回"]
const FACINGS := ["north", "east", "south", "west"]
const DIRECTIONS := {
	"north": [0, -1],
	"east": [1, 0],
	"south": [0, 1],
	"west": [-1, 0],
}
