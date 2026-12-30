extends Node2D

# 仓库底图：底色、墙上的货物和弯管、地面、格线和圈房间的管子，
# 再往上摆门、总闸和撤离点。这里只读 Sim 的地图和快照，自己不算规则。

const Look = preload("res://ui/look.gd")
const Paint = preload("res://ui/paint.gd")
const RoomMap = preload("res://ui/room_map.gd")
const Pipes = preload("res://ui/warehouse_pipes.gd")
const Fixtures = preload("res://ui/warehouse_fixtures.gd")
const Constants = preload("res://sim/constants.gd")

var sim = null

# 空墙上三条弯管接头的落脚格，固定不动。
const HOSE_CELLS := [Vector2i(3, 1), Vector2i(11, 1), Vector2i(23, 1)]
# 货物组的块大小和组内四格。
const GROUP_BLOCK := 4


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	var rows: Array = sim.map_rows()
	var snap: Dictionary = sim.snapshot()
	_draw_backdrop()
	_draw_margins()
	_draw_wall_decor(rows)
	_draw_floor(rows)
	Pipes.draw(self, rows)
	if bool(snap.breaker_pulled):
		# 总闸拉下，只把仓库压暗一档；人和牌子在别的层，不受影响。
		var area := Vector2(float(Constants.MAP_WIDTH), float(Constants.MAP_HEIGHT)) * Look.CELL
		draw_rect(Rect2(Look.MAP_ORIGIN, area), Look.VEIL)
	Fixtures.draw_fixtures(self, rows, snap)


# ---------- 空底和边缘底纹 ----------

func _draw_backdrop() -> void:
	var map_center: Vector2 = Look.MAP_ORIGIN + Vector2(float(Constants.MAP_WIDTH),
		float(Constants.MAP_HEIGHT)) * Look.CELL * 0.5
	var corners: Array = [Vector2(0, 0), Vector2(Look.CANVAS.x, 0),
		Vector2(Look.CANVAS.x, Look.CANVAS.y), Vector2(0, Look.CANVAS.y)]
	var edge_mid: Array = [Vector2(Look.CANVAS.x * 0.5, 0),
		Vector2(Look.CANVAS.x, Look.CANVAS.y * 0.5),
		Vector2(Look.CANVAS.x * 0.5, Look.CANVAS.y),
		Vector2(0, Look.CANVAS.y * 0.5)]
	var ring: Array = []
	for i in 4:
		ring.append(corners[i])
		ring.append(edge_mid[i])
	for i in ring.size():
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		draw_polygon(PackedVector2Array([map_center, a, b]),
			PackedColorArray([Look.BG_CENTER, Look.BG_EDGE, Look.BG_EDGE]))


func _draw_margins() -> void:
	# 画布左右空白铺淺底纹；左边卡片之间的几条空档留纯底色，方便检查越界。
	var step: float = Look.MARGIN_LINE_STEP
	var y: float = step * 0.5
	var row: int = 0
	while y < Look.CANVAS.y:
		var x: float = step * 0.5
		var col: int = 0
		while x < Look.CANVAS.x:
			if not _in_card_gap_band(x, y) and not _in_map(x, y):
				draw_circle(Vector2(x, y), 1.1, Color(Look.MARGIN_LINE, Look.MARGIN_LINE_ALPHA),
					true, -1.0, true)
			x += step
			col += 1
		y += step
		row += 1


func _in_map(x: float, y: float) -> bool:
	var area := Vector2(float(Constants.MAP_WIDTH), float(Constants.MAP_HEIGHT)) * Look.CELL
	return x >= Look.MAP_ORIGIN.x and x <= Look.MAP_ORIGIN.x + area.x \
		and y >= Look.MAP_ORIGIN.y and y <= Look.MAP_ORIGIN.y + area.y


func _in_card_gap_band(x: float, y: float) -> bool:
	if x > Look.CARD_X + Look.CARD_W + 12.0:
		return false
	for band in Look.MARGIN_CARD_GAP_BANDS:
		if y >= band.x and y <= band.y:
			return true
	return false


# ---------- 墙上的货物和弯管 ----------

func _draw_wall_decor(rows: Array) -> void:
	_draw_hoses(rows)
	for cy in range(1, int(Constants.MAP_HEIGHT), GROUP_BLOCK):
		for cx in range(1, int(Constants.MAP_WIDTH), GROUP_BLOCK):
			if RoomMap.is_floor(rows, cx, cy):
				continue
			_draw_group(rows, cx, cy)


func _draw_group(rows: Array, ax: int, ay: int) -> void:
	# 一组 2 到 4 件，都在墙格里；组与组之间隔着空格。
	var want: int = 2 + _hash(ax, ay) % 3
	var offsets: Array = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	var spots: Array = []
	for off in offsets:
		var cx: int = ax + off.x
		var cy: int = ay + off.y
		if cx >= int(Constants.MAP_WIDTH) - 1 or cy >= int(Constants.MAP_HEIGHT) - 1:
			continue
		if RoomMap.is_floor(rows, cx, cy):
			continue
		spots.append(Vector2i(cx, cy))
	if spots.size() < 2:
		return
	for i in mini(want, spots.size()):
		var spot: Vector2i = spots[i]
		_draw_decor_item(RoomMap.cell_rect(spot.x, spot.y).get_center(), _hash(spot.x, spot.y) % 4)


func _hash(x: int, y: int) -> int:
	return absi((x * 37 + y * 61 + x * y * 17) % 97)


func _draw_decor_item(c: Vector2, kind: int) -> void:
	match kind:
		0:
			_draw_cross_crate(c)
		1:
			_draw_buckle_crate(c)
		2:
			_draw_shelf(c)
		_:
			_draw_fan(c)


func _box_base(rect: Rect2) -> void:
	Paint.fill_round(self, rect, 3.0, Look.CRATE_FILL)
	Paint.stroke_round(self, rect, 3.0, Look.CRATE_LINE, Look.CRATE_LINE_WIDTH)
	var inner := rect.grow(-Look.CRATE_DARK_INSET)
	Paint.stroke_round(self, inner, 2.0, Look.CRATE_DARK, 1.2)


func _draw_cross_crate(c: Vector2) -> void:
	var size: Vector2 = Look.CRATE_X_SIZE
	var rect := Rect2(c - size * 0.5, size)
	_box_base(rect)
	var pad: float = 6.0
	Paint.line(self, rect.position + Vector2(pad, pad), rect.end - Vector2(pad, pad),
		Look.CRATE_LINE, 1.5)
	Paint.line(self, Vector2(rect.end.x - pad, rect.position.y + pad),
		Vector2(rect.position.x + pad, rect.end.y - pad), Look.CRATE_LINE, 1.5)


func _draw_buckle_crate(c: Vector2) -> void:
	var size: Vector2 = Look.CRATE_BUCKLE_SIZE
	var rect := Rect2(c - size * 0.5, size)
	_box_base(rect)
	# 横竖两条扣带，交叉处一块浅色带扣。
	var step: float = Look.CRATE_BUCKLE_STEP
	Paint.line(self, Vector2(c.x, rect.position.y + 3.0), Vector2(c.x, rect.end.y - 3.0),
		Look.CRATE_LINE, 1.6)
	var y: float = c.y + step * 0.2
	Paint.line(self, Vector2(rect.position.x + 3.0, y), Vector2(rect.end.x - 3.0, y),
		Look.CRATE_LINE, 1.6)
	var buckle := Rect2(c - Vector2(3.0, 3.0), Vector2(6.0, 6.0))
	Paint.fill_round(self, buckle, 1.5, Look.WALL_LIGHT)


func _draw_shelf(c: Vector2) -> void:
	var size: Vector2 = Look.CRATE_SHELF_SIZE
	var rect := Rect2(c - size * 0.5, size)
	_box_base(rect)
	for k in [1, 2]:
		var y: float = rect.position.y + rect.size.y * float(k) / 3.0
		Paint.line(self, Vector2(rect.position.x + 5.0, y), Vector2(rect.end.x - 5.0, y),
			Look.CRATE_LINE, Look.CRATE_SHELF_LINE_WIDTH)


func _draw_fan(c: Vector2) -> void:
	var r: float = Look.FAN_DIAMETER * 0.5
	Paint.dot(self, c, r, Look.CRATE_FILL)
	Paint.ring(self, c, r, Look.CRATE_LINE, Look.CRATE_LINE_WIDTH)
	Paint.dot(self, c, r - 3.0, Look.CRATE_DARK)
	for i in Look.FAN_BLADE_COUNT:
		var a: float = TAU * float(i) / float(Look.FAN_BLADE_COUNT)
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x)
		var base: Vector2 = c + dir * 2.0
		var tip: Vector2 = c + dir * Look.FAN_BLADE_LEN
		draw_colored_polygon(PackedVector2Array([
			base + side * 1.2, tip + side * Look.FAN_BLADE_W * 0.35,
			tip - side * Look.FAN_BLADE_W * 0.35, base - side * 1.2,
		]), Look.CRATE_LINE)
	Paint.dot(self, c, Look.FAN_HUB_R, Look.WALL_LIGHT)


func _draw_hoses(rows: Array) -> void:
	for cell in HOSE_CELLS:
		if RoomMap.is_floor(rows, cell.x, cell.y):
			continue
		var base: Vector2 = RoomMap.cell_rect(cell.x, cell.y).get_center()
		_draw_hose(base)


func _draw_hose(base: Vector2) -> void:
	var pts := PackedVector2Array()
	for step in Look.WALL_HOSE_STEPS:
		pts.append(base + step - Vector2(15.0, 8.0))
	draw_polyline(pts, Look.WALL_HOSE_DARK, Look.WALL_HOSE_DARK_W, true)
	draw_polyline(pts, Look.WALL_HOSE_COLOR, Look.WALL_HOSE_W, true)
	for p in pts:
		draw_circle(p, Look.WALL_HOSE_DARK_W * 0.5, Look.WALL_HOSE_DARK, true, -1.0, true)
	for p in pts:
		draw_circle(p, Look.WALL_HOSE_W * 0.5, Look.WALL_HOSE_COLOR, true, -1.0, true)


# ---------- 地面和格线 ----------

func _floor_tint(rows: Array, cx: int, cy: int) -> Color:
	# 靠近墙的地面偏暗，往里逐渐变亮。
	var nearest: int = 99
	for dy in range(-Look.FLOOR_NEAR_CELLS, Look.FLOOR_NEAR_CELLS + 1):
		for dx in range(-Look.FLOOR_NEAR_CELLS, Look.FLOOR_NEAR_CELLS + 1):
			if RoomMap.is_floor(rows, cx + dx, cy + dy):
				continue
			var d: int = maxi(absi(dx), absi(dy))
			nearest = mini(nearest, d)
	var t: float = clampf(float(nearest - 1) / float(maxi(Look.FLOOR_NEAR_CELLS - 1, 1)),
		0.0, 1.0)
	return Look.FLOOR_NEAR.lerp(Look.FLOOR, t)


func _draw_floor(rows: Array) -> void:
	for cy in int(Constants.MAP_HEIGHT):
		for cx in int(Constants.MAP_WIDTH):
			if not RoomMap.is_floor(rows, cx, cy):
				continue
			draw_rect(RoomMap.cell_rect(cx, cy), _floor_tint(rows, cx, cy))
	# 靠墙 0 到 10 像素的内影：越离开墙越淡。
	var shadow := Color(Look.FLOOR_SHADOW, Look.FLOOR_SHADOW_ALPHA)
	var clear := Color(Look.FLOOR_SHADOW, 0.0)
	for cy in int(Constants.MAP_HEIGHT):
		for cx in int(Constants.MAP_WIDTH):
			if not RoomMap.is_floor(rows, cx, cy):
				continue
			var r := RoomMap.cell_rect(cx, cy)
			var d: float = Look.FLOOR_SHADOW_DEPTH
			if not RoomMap.is_floor(rows, cx, cy - 1):
				draw_polygon(PackedVector2Array([Vector2(r.position.x, r.position.y),
					Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + d),
					Vector2(r.position.x, r.position.y + d)]), PackedColorArray([shadow, shadow, clear, clear]))
			if not RoomMap.is_floor(rows, cx, cy + 1):
				draw_polygon(PackedVector2Array([Vector2(r.position.x, r.end.y),
					Vector2(r.end.x, r.end.y), Vector2(r.end.x, r.end.y - d),
					Vector2(r.position.x, r.end.y - d)]), PackedColorArray([shadow, shadow, clear, clear]))
			if not RoomMap.is_floor(rows, cx - 1, cy):
				draw_polygon(PackedVector2Array([Vector2(r.position.x, r.position.y),
					Vector2(r.position.x, r.end.y), Vector2(r.position.x + d, r.end.y),
					Vector2(r.position.x + d, r.position.y)]), PackedColorArray([shadow, shadow, clear, clear]))
			if not RoomMap.is_floor(rows, cx + 1, cy):
				draw_polygon(PackedVector2Array([Vector2(r.end.x, r.position.y),
					Vector2(r.end.x, r.end.y), Vector2(r.end.x - d, r.end.y),
					Vector2(r.end.x - d, r.position.y)]), PackedColorArray([shadow, shadow, clear, clear]))
	# 格线只画地面与地面之间，上边和左边各一次。
	var grid := Color(Look.GRID_LINE, Look.GRID_ALPHA)
	for cy in int(Constants.MAP_HEIGHT):
		for cx in int(Constants.MAP_WIDTH):
			if not RoomMap.is_floor(rows, cx, cy):
				continue
			var r := RoomMap.cell_rect(cx, cy)
			if RoomMap.is_floor(rows, cx, cy - 1):
				draw_line(r.position, Vector2(r.end.x, r.position.y), grid, Look.GRID_WIDTH)
			if RoomMap.is_floor(rows, cx - 1, cy):
				draw_line(r.position, Vector2(r.position.x, r.end.y), grid, Look.GRID_WIDTH)
	_draw_corridor_dashes(rows)


func _draw_corridor_dashes(rows: Array) -> void:
	var col := Color(Look.CORRIDOR_DASH, Look.CORRIDOR_DASH_ALPHA)
	# 横向长走廊
	for cy in int(Constants.MAP_HEIGHT):
		var cx: int = 0
		while cx < int(Constants.MAP_WIDTH):
			if not RoomMap.is_floor(rows, cx, cy):
				cx += 1
				continue
			var start: int = cx
			while cx < int(Constants.MAP_WIDTH) and RoomMap.is_floor(rows, cx, cy):
				cx += 1
			if cx - start >= Look.CORRIDOR_MIN_CELLS:
				var y: float = RoomMap.cell_rect(start, cy).position.y + Look.CELL * 0.5
				var x: float = RoomMap.cell_rect(start, cy).position.x
				var end_x: float = RoomMap.cell_rect(cx - 1, cy).end.x
				_dash_run(Vector2(x, y), Vector2(end_x, y), col)
	# 纵向长走廊
	for cx in int(Constants.MAP_WIDTH):
		var cy: int = 0
		while cy < int(Constants.MAP_HEIGHT):
			if not RoomMap.is_floor(rows, cx, cy):
				cy += 1
				continue
			var start: int = cy
			while cy < int(Constants.MAP_HEIGHT) and RoomMap.is_floor(rows, cx, cy):
				cy += 1
			if cy - start >= Look.CORRIDOR_MIN_CELLS:
				var x: float = RoomMap.cell_rect(cx, start).position.x + Look.CELL * 0.5
				var y: float = RoomMap.cell_rect(cx, start).position.y
				var end_y: float = RoomMap.cell_rect(cx, cy - 1).end.y
				_dash_run(Vector2(x, y), Vector2(x, end_y), col)


func _dash_run(a: Vector2, b: Vector2, color: Color) -> void:
	var length: float = a.distance_to(b)
	if length < 1.0:
		return
	var dir: Vector2 = (b - a) / length
	var side: Vector2 = Vector2(-dir.y, dir.x) * Look.CORRIDOR_DASH_W * 0.5
	var t: float = 0.0
	while t < length:
		var t1: float = minf(t + Look.CORRIDOR_DASH_LEN, length)
		var p0: Vector2 = a + dir * t
		var p1: Vector2 = a + dir * t1
		draw_colored_polygon(PackedVector2Array([p0 + side, p0 - side, p1 - side, p1 + side]),
			color)
		t += Look.CORRIDOR_DASH_PERIOD

