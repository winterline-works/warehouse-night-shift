extends RefCounted

# 画面这一层要说给人听的话。规则层拒下来的每种原因都有一句，点歪地头时另给几句。
# 这里只放字，不放判断。

# 点地图点在不该去的地方。
const CLICK_WALL := "那儿是墙，过不去"
const CLICK_BREAKER := "总闸那一格站不了人"
const CLICK_CLOSED_DOOR := "门还没开，走不过去"
const CLICK_ENEMY := "那一格站着敌人"
const CLICK_NO_WAY := "绕不过去，换一处试试"

# 找不到目标、或者目标已经用不上。
const NO_DOOR := "图上找不到普通门"
const NO_LOCK := "图上找不到锁门"
const NO_BREAKER := "图上找不到总闸"
const DOOR_OPENED := "门已经开了"
const LOCK_OPENED := "锁已经开了"
const NO_DOWNED := "没人倒下，扶谁呢"

# 规则层的十三种拒因。
const REASONS := {
	"bad_order": "这条指令不作数",
	"wrong_unit": "这个人干不了这活",
	"unit_down": "这个人已经倒下了",
	"paused": "暂停中，先松开暂停",
	"queue_full": "排满了，一个人最多排五条",
	"not_paused": "没暂停不能撤",
	"queue_empty": "这个人没有排着的指令",
	"start_mismatch": "人已经走开了，这条作废",
	"no_revive_left": "扶人的次数用完了",
	"breaker_already_pulled": "总闸已经拉过了",
	"invalid_target": "这个目标现在用不上",
	"out_of_range": "够不着",
	"ended": "这一局已经结束",
}


static func reason_text(reason: String) -> String:
	return str(REASONS.get(reason, "这一步现在做不了"))
