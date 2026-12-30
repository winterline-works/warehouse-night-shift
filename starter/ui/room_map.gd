extends RefCounted

# 读地图格子的小工具：底图、管子和门窗都从这里问某格是什么、格子的矩形在哪。
# 只读 map_rows() 给的字符，不碰任何规则。

const Look = preload("res://ui/look.gd")


static func char_at(rows: Array, cx: int, cy: int) -> String:
	if cy < 0 or cy >= rows.size():
		return "#"
	var row: String = rows[cy]
	if cx < 0 or cx >= row.length():
		return "#"
	return row[cx]


static func is_floor(rows: Array, cx: int, cy: int) -> bool:
	return char_at(rows, cx, cy) != "#"


static func cell_rect(cx: int, cy: int) -> Rect2:
	return Rect2(Look.MAP_ORIGIN + Vector2(float(cx), float(cy)) * Look.CELL,
		Vector2(Look.CELL, Look.CELL))


static func find_char(rows: Array, mark: String) -> Vector2i:
	for cy in rows.size():
		var row: String = rows[cy]
		for cx in row.length():
			if row[cx] == mark:
				return Vector2i(cx, cy)
	return Vector2i(-1, -1)
