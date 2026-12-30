extends RefCounted

# 分派画人：站着的队员、获救的被困者和倒下的交给 squad_art，
# 敌人和灰影、没救出来的被困者交给 cast_art。这里只挑画法，不算规则。

const Look = preload("res://ui/look.gd")
const Art = preload("res://ui/look_art.gd")
const SquadArt = preload("res://ui/squad_art.gd")
const CastArt = preload("res://ui/cast_art.gd")


static func draw_person(canvas: CanvasItem, kind: String, center: Vector2,
		opts: Dictionary = {}) -> void:
	if kind == "enemy":
		CastArt.draw_foe(canvas, center, bool(opts.get("ghost", false)),
			str(opts.get("facing", "east")), bool(opts.get("short_gun", false)))
		return
	if bool(opts.get("down", false)):
		SquadArt.draw_down(canvas, kind, center)
		return
	if kind == "trapped":
		if bool(opts.get("freed", false)):
			SquadArt.draw(canvas, "trapped_freed", center, Art.ART_MAP_SCALE, false)
		else:
			CastArt.draw_trapped(canvas, center)
		return
	SquadArt.draw(canvas, kind, center, Art.ART_MAP_SCALE, false, opts)


static func muzzle_point(center: Vector2, facing: String, short_gun: bool = false) -> Vector2:
	return CastArt.gun_end(center, facing, short_gun)
