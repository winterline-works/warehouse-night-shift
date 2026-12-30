extends RefCounted

# 底图上摆的门、总闸和撤离点：只认地图标记和快照里的门状态、总闸状态。
# 画布和地图行传进来，自己不算规则。

const Look = preload("res://ui/look.gd")
const Paint = preload("res://ui/paint.gd")
const RoomMap = preload("res://ui/room_map.gd")


static func draw_fixtures(canvas: Node2D, rows: Array, snap: Dictionary) -> void:
	draw_doors(canvas, rows, snap)
	draw_breaker(canvas, rows, snap)
	draw_extract(canvas, rows)


# ---------- 门 ----------

static func draw_doors(canvas: Node2D, rows: Array, snap: Dictionary) -> void:
	for door in snap.doors:
		var cell: Array = door.cell
		var cx: int = int(cell[0])
		var cy: int = int(cell[1])
		var is_open: bool = String(door.state) == "open"
		for board in _door_boards(rows, cx, cy, is_open):
			Paint.fill_round(canvas, board, Look.DOOR_BOARD_RADIUS, Look.DOOR)
			Paint.stroke_round(canvas, board, Look.DOOR_BOARD_RADIUS, Look.DOOR_FRAME,
				Look.DOOR_OUTLINE)
		_door_fittings(canvas, rows, cx, cy, is_open)
		if String(door.kind) == "locked" and not is_open:
			_draw_padlock(canvas, RoomMap.cell_rect(cx, cy).get_center())


static func _door_boards(rows: Array, cx: int, cy: int, is_open: bool) -> Array:
	# 门板方向照旧：南北都能走时两扇左右并排挡住，东西向时上下叠着。
	var rect := RoomMap.cell_rect(cx, cy)
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var x1: float = rect.end.x
	var y1: float = rect.end.y
	var across: bool = RoomMap.is_floor(rows, cx, cy - 1) or RoomMap.is_floor(rows, cx, cy + 1)
	var thick: float = Look.DOOR_BOARD_THICK
	var edge: float = Look.DOOR_EDGE
	var closed: float = Look.DOOR_BOARD_CLOSED
	var open_w: float = Look.DOOR_BOARD_OPEN
	var boards: Array = []
	if across:
		var y: float = y0 + (Look.CELL - thick) * 0.5
		if is_open:
			boards.append(Rect2(x0 + edge, y, open_w, thick))
			boards.append(Rect2(x1 - edge - open_w, y, open_w, thick))
		else:
			boards.append(Rect2(x0 + edge, y, closed, thick))
			boards.append(Rect2(x1 - edge - closed, y, closed, thick))
	else:
		var x: float = x0 + (Look.CELL - thick) * 0.5
		if is_open:
			boards.append(Rect2(x, y0 + edge, thick, open_w))
			boards.append(Rect2(x, y1 - edge - open_w, thick, open_w))
		else:
			boards.append(Rect2(x, y0 + edge, thick, closed))
			boards.append(Rect2(x, y1 - edge - closed, thick, closed))
	return boards


static func _door_fittings(canvas: Node2D, rows: Array, cx: int, cy: int, is_open: bool) -> void:
	# 关着的时候中间压一道亮线，两端各压一条深门套。
	var rect := RoomMap.cell_rect(cx, cy)
	var across: bool = RoomMap.is_floor(rows, cx, cy - 1) or RoomMap.is_floor(rows, cx, cy + 1)
	var thick: float = Look.DOOR_BOARD_THICK
	var edge: float = Look.DOOR_EDGE
	var frame_w: float = Look.DOOR_OUTLINE
	var c: Vector2 = rect.get_center()
	if across:
		var y: float = rect.position.y + (Look.CELL - thick) * 0.5
		if not is_open:
			canvas.draw_rect(Rect2(c.x - Look.DOOR_CENTER_LINE * 0.5, y,
				Look.DOOR_CENTER_LINE, thick), Look.DOOR_CENTER_COLOR)
			canvas.draw_rect(Rect2(rect.position.x + edge, y, frame_w, thick), Look.DOOR_FRAME)
			canvas.draw_rect(Rect2(rect.end.x - edge - frame_w, y, frame_w, thick), Look.DOOR_FRAME)
	else:
		var x: float = rect.position.x + (Look.CELL - thick) * 0.5
		if not is_open:
			canvas.draw_rect(Rect2(x, c.y - Look.DOOR_CENTER_LINE * 0.5, thick,
				Look.DOOR_CENTER_LINE), Look.DOOR_CENTER_COLOR)
			canvas.draw_rect(Rect2(x, rect.position.y + edge, thick, frame_w), Look.DOOR_FRAME)
			canvas.draw_rect(Rect2(x, rect.end.y - edge - frame_w, thick, frame_w), Look.DOOR_FRAME)


static func _draw_padlock(canvas: Node2D, center: Vector2) -> void:
	var plate_size: Vector2 = Look.LOCK_PLATE
	var plate := Rect2(center - plate_size * 0.5, plate_size)
	Paint.fill_round(canvas, plate, Look.LOCK_PLATE_RADIUS, Look.LOCK_PLATE_FILL)
	Paint.stroke_round(canvas, plate, Look.LOCK_PLATE_RADIUS, Look.LOCK_YELLOW,
		Look.LOCK_PLATE_BORDER)
	var body_size: Vector2 = Look.LOCK_BODY
	var body := Rect2(center.x - body_size.x * 0.5, center.y - 1.0, body_size.x, body_size.y)
	var shackle_c := Vector2(center.x, body.position.y)
	Paint.arc(canvas, shackle_c, Look.LOCK_SHACKLE_RADIUS, PI, TAU, Look.LOCK_YELLOW,
		Look.LOCK_SHACKLE_W, 14)
	Paint.fill_round(canvas, body, Look.LOCK_BODY_RADIUS, Look.LOCK_YELLOW)
	Paint.stroke_round(canvas, body, Look.LOCK_BODY_RADIUS, Look.WALL_DARK, 1.4)
	var key_c := Vector2(center.x, body.position.y + body.size.y * 0.42)
	Paint.dot(canvas, key_c, Look.LOCK_KEY_DOT, Look.PLATE)
	Paint.line(canvas, key_c, key_c + Vector2(0.0, Look.LOCK_KEY_STEM), Look.PLATE, 1.6)


# ---------- 总闸 ----------

static func draw_breaker(canvas: Node2D, rows: Array, snap: Dictionary) -> void:
	var cell := RoomMap.find_char(rows, "B")
	if cell.x < 0:
		return
	var pulled: bool = bool(snap.breaker_pulled)
	var tint: Color = Look.BREAKER_OFF if pulled else Look.LOCK_YELLOW
	var rect := RoomMap.cell_rect(cell.x, cell.y)
	var pad: float = (Look.CELL - Look.BREAKER_PLATE) * 0.5
	var plate := Rect2(rect.position + Vector2(pad, pad),
		Vector2(Look.BREAKER_PLATE, Look.BREAKER_PLATE))
	Paint.fill_round(canvas, plate, Look.BREAKER_RADIUS,
		Look.BREAKER_OFF_FILL if pulled else Look.BREAKER_FILL)
	Paint.stroke_round(canvas, plate, Look.BREAKER_RADIUS, tint, Look.BREAKER_BORDER)
	var c := rect.get_center()
	# 左侧 11×18 实心闪电。
	var bolt_c := c + Vector2(-Look.BREAKER_PLATE * 0.22, 0.0)
	_draw_bolt(canvas, bolt_c, Look.BREAKER_BOLT, tint)
	# 右侧 7×6 珊瑚色闸柄，拉下后往下移 7 像素。
	var drop: float = Look.BREAKER_HANDLE_DROP if pulled else 0.0
	var handle_c := c + Vector2(Look.BREAKER_PLATE * 0.24, drop)
	var handle := Rect2(handle_c - Look.BREAKER_HANDLE * 0.5, Look.BREAKER_HANDLE)
	var handle_color: Color = Look.BREAKER_OFF if pulled else Look.BREAKER_HANDLE_COLOR
	Paint.fill_round(canvas, handle, 2.0, handle_color)


static func _draw_bolt(canvas: Node2D, c: Vector2, size: Vector2, color: Color) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var pts := PackedVector2Array([
		c + Vector2(hx * 0.3, -hy), c + Vector2(-hx, hy * 0.12),
		c + Vector2(-hx * 0.12, hy * 0.12), c + Vector2(-hx * 0.3, hy),
		c + Vector2(hx, -hy * 0.12), c + Vector2(hx * 0.12, -hy * 0.12),
	])
	canvas.draw_colored_polygon(pts, color)


# ---------- 撤离点 ----------

static func draw_extract(canvas: Node2D, rows: Array) -> void:
	var cell := RoomMap.find_char(rows, "X")
	if cell.x < 0:
		return
	var rect := RoomMap.cell_rect(cell.x, cell.y)
	var c := rect.get_center()
	var half: float = Look.EXTRACT_BOX * 0.5
	var box := Rect2(c - Vector2(half, half), Vector2(Look.EXTRACT_BOX, Look.EXTRACT_BOX))
	Paint.fill_round(canvas, box, Look.EXTRACT_RADIUS, Look.EXTRACT_FILL)
	Paint.stroke_round(canvas, box, Look.EXTRACT_RADIUS, Look.EXTRACT_LINE, Look.EXTRACT_BORDER)
	_draw_extract_corners(canvas, box)
	_draw_extract_runner(canvas, c)
	_draw_extract_label(canvas, c)


static func _draw_extract_corners(canvas: Node2D, box: Rect2) -> void:
	# 四角短亮角标，贴在外沿；中间留白。
	var arm: float = Look.EXTRACT_CORNER
	var w: float = Look.EXTRACT_CORNER_W
	var inset: float = Look.EXTRACT_BORDER * 0.5 + w * 0.5
	var left: float = box.position.x + inset
	var top: float = box.position.y + inset
	var right: float = box.end.x - inset
	var bottom: float = box.end.y - inset
	var corners: Array = [
		[Vector2(left, top + arm), Vector2(left, top), Vector2(left + arm, top)],
		[Vector2(right - arm, top), Vector2(right, top), Vector2(right, top + arm)],
		[Vector2(right, bottom - arm), Vector2(right, bottom), Vector2(right - arm, bottom)],
		[Vector2(left + arm, bottom), Vector2(left, bottom), Vector2(left, bottom - arm)],
	]
	for corner in corners:
		Paint.polyline(canvas, PackedVector2Array(corner), Look.EXTRACT_LINE, w)


static func _draw_extract_runner(canvas: Node2D, c: Vector2) -> void:
	# 宽 11 高 16 的前倾跑者，圆头直径 4，折臂屈膝，旁边 8 长向右箭头。
	var color: Color = Look.EXTRACT_LINE
	var w: float = Look.EXTRACT_RUNNER_LINE
	var anchor := c + Vector2(-Look.EXTRACT_ARROW_LEN * 0.5 - Look.EXTRACT_ARROW_GAP * 0.5
		- Look.EXTRACT_RUNNER_W * 0.5 - 2.0, 0.0)
	# 头
	Paint.dot(canvas, anchor + Vector2(2.5, -6.0), Look.EXTRACT_HEAD_D * 0.5, color)
	# 前倾的躯干
	Paint.line(canvas, anchor + Vector2(1.5, -4.0), anchor + Vector2(-0.5, 2.0), color, w)
	# 折臂
	Paint.line(canvas, anchor + Vector2(0.8, -2.2), anchor + Vector2(4.5, -0.8), color, w)
	Paint.line(canvas, anchor + Vector2(4.5, -0.8), anchor + Vector2(4.0, -3.4), color, w)
	# 屈膝的两条腿
	Paint.line(canvas, anchor + Vector2(-0.5, 2.0), anchor + Vector2(3.0, 4.4), color, w)
	Paint.line(canvas, anchor + Vector2(3.0, 4.4), anchor + Vector2(2.0, 7.0), color, w)
	Paint.line(canvas, anchor + Vector2(-0.5, 2.0), anchor + Vector2(-4.6, 4.4), color, w)
	Paint.line(canvas, anchor + Vector2(-4.6, 4.4), anchor + Vector2(-3.4, 7.0), color, w)
	var arrow_x: float = anchor.x + 4.5 + w * 0.5 + Look.EXTRACT_ARROW_GAP
	var arrow_tip := Vector2(arrow_x + Look.EXTRACT_ARROW_LEN, anchor.y)
	Paint.line(canvas, Vector2(arrow_x, anchor.y), arrow_tip, color, w)
	Paint.line(canvas, arrow_tip, arrow_tip + Vector2(-3.0, -2.6), color, w)
	Paint.line(canvas, arrow_tip, arrow_tip + Vector2(-3.0, 2.6), color, w)


static func _draw_extract_label(canvas: Node2D, c: Vector2) -> void:
	var font := Look.font()
	var base: float = c.y + Look.EXTRACT_LABEL_DY
	var outline: float = Look.EXTRACT_LABEL_OUTLINE
	var dark: Color = Look.EXTRACT_LABEL_DARK
	for off in [Vector2(-outline, 0), Vector2(outline, 0), Vector2(0, -outline),
			Vector2(0, outline), Vector2(-outline, -outline), Vector2(outline, outline)]:
		Paint.text_center(canvas, font, c.x + off.x, base + off.y, "撤离点",
			Look.EXTRACT_LABEL_FONT, dark)
	Paint.text_center(canvas, font, c.x, base, "撤离点", Look.EXTRACT_LABEL_FONT,
		Look.EXTRACT_LINE)
