extends RefCounted

# 看图的工具：读 1280×720 的截图，按颜色数像素，把走过的一段摊成格子，把路线摊成像素段。
# 这里只给数，不下结论；怎么算“是”在 env/playtest_judge.gd 里。
# 地图区按画面上的摆法算：格子边长 34，左上角在 (250, 6)，格心就是格号加半格再乘边长。

const SHOT_W := 1280
const SHOT_H := 720
const MAP_X0 := 250
const MAP_Y0 := 6
const CELL := 34.0
const MOVE_KEYS := ["run", "walk", "crouch"]


static func load_shot(path: String) -> Image:
	# 不存在、打不开、尺寸不是 1280×720 的都交回 null，由上层判否。
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load(path) != OK:
		return null
	if img.get_width() != SHOT_W or img.get_height() != SHOT_H:
		return null
	return img


static func bytes_of(img: Image) -> PackedByteArray:
	# 摊成 RGBA8 的字节数组，后头按 4 个字节一个像素直接读，比 get_pixel 快。
	img.convert(Image.FORMAT_RGBA8)
	return img.get_data()


static func count_color(data: PackedByteArray, x0: int, x1: int, y0: int, y1: int,
		target: Array, tol: int) -> int:
	var tr: int = int(target[0])
	var tg: int = int(target[1])
	var tb: int = int(target[2])
	var n: int = 0
	for y in range(y0, y1 + 1):
		var row: int = y * SHOT_W * 4
		for x in range(x0, x1 + 1):
			var i: int = row + x * 4
			if absi(int(data[i]) - tr) <= tol and absi(int(data[i + 1]) - tg) <= tol \
					and absi(int(data[i + 2]) - tb) <= tol:
				n += 1
	return n


static func ratio_color(data: PackedByteArray, x0: int, x1: int, y0: int, y1: int,
		target: Array, tol: int) -> float:
	var total: int = maxi((x1 - x0 + 1) * (y1 - y0 + 1), 1)
	return float(count_color(data, x0, x1, y0, y1, target, tol)) / float(total)


static func has_color_near(data: PackedByteArray, x: float, y: float,
		target: Array, tol: int, radius: int) -> bool:
	# 取这点周围 radius 像素的方框里有没有目标色，路线是虚线，隔几像素也算同一条。
	var tr: int = int(target[0])
	var tg: int = int(target[1])
	var tb: int = int(target[2])
	var cx: int = int(round(x))
	var cy: int = int(round(y))
	var x0: int = clampi(cx - radius, 0, SHOT_W - 1)
	var x1: int = clampi(cx + radius, 0, SHOT_W - 1)
	var y0: int = clampi(cy - radius, 0, SHOT_H - 1)
	var y1: int = clampi(cy + radius, 0, SHOT_H - 1)
	for yy in range(y0, y1 + 1):
		var row: int = yy * SHOT_W * 4
		for xx in range(x0, x1 + 1):
			var i: int = row + xx * 4
			if absi(int(data[i]) - tr) <= tol and absi(int(data[i + 1]) - tg) <= tol \
					and absi(int(data[i + 2]) - tb) <= tol:
				return true
	return false


static func _to_px(point: Array) -> Vector2:
	# 点用的是格号坐标，整数就是格心；换成像素。
	return Vector2(MAP_X0 + (float(point[0]) + 0.5) * CELL,
		MAP_Y0 + (float(point[1]) + 0.5) * CELL)


static func _cell_of(point: Array) -> Array:
	# 格心在整数，格子边界在整数加减半格，所以按四舍五入取格号。
	return [int(floor(float(point[0]) + 0.5)), int(floor(float(point[1]) + 0.5))]


# 比两张图是不是同一画面时用的尺子：换台机器字体不一样、笔画粗细不一样，只让字的笔画那一圈变，
# 整张图平均下来差得很少，也凑不出成片变了的块；真换成别的画面，成片地方的颜色就不一样了。
const SAME_MEAN_LIMIT := 8.0
const SAME_BLOCK := 8
const SAME_PIXEL_DIFF := 40
const SAME_BAD_BLOCK_LIMIT := 0.02


static func same_picture(a: Image, b: Image) -> bool:
	# 尺寸相同、整张平均差得少、成片变了的块也不多，就算同一画面。
	# 一处像素算“变了”是三个颜色通道里最大的差超过 SAME_PIXEL_DIFF；
	# 一块里变了像素占到一半以上才算这块变了。
	if a == null or b == null:
		return false
	if a.get_width() != b.get_width() or a.get_height() != b.get_height():
		return false
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	var da: PackedByteArray = a.get_data()
	var db: PackedByteArray = b.get_data()
	if da == db:
		return true
	var w: int = a.get_width()
	var h: int = a.get_height()
	var sum: int = 0
	var blocks: int = 0
	var bad_blocks: int = 0
	for by in range(0, h, SAME_BLOCK):
		var y1: int = mini(by + SAME_BLOCK, h)
		for bx in range(0, w, SAME_BLOCK):
			var x1: int = mini(bx + SAME_BLOCK, w)
			var area: int = (y1 - by) * (x1 - bx)
			var changed: int = 0
			for yy in range(by, y1):
				var row: int = yy * w * 4
				for xx in range(bx, x1):
					var i: int = row + xx * 4
					var d: int = absi(int(da[i]) - int(db[i]))
					d = maxi(d, absi(int(da[i + 1]) - int(db[i + 1])))
					d = maxi(d, absi(int(da[i + 2]) - int(db[i + 2])))
					sum += d
					if d > SAME_PIXEL_DIFF:
						changed += 1
			blocks += 1
			if changed * 2 >= area:
				bad_blocks += 1
	if float(sum) / float(maxi(w * h, 1)) > SAME_MEAN_LIMIT:
		return false
	return float(bad_blocks) / float(maxi(blocks, 1)) <= SAME_BAD_BLOCK_LIMIT


static func cell_center(cx: int, cy: int) -> Vector2i:
	return Vector2i(int(round(MAP_X0 + (float(cx) + 0.5) * CELL)),
		int(round(MAP_Y0 + (float(cy) + 0.5) * CELL)))


static func _corner_bg(data: PackedByteArray, center: Vector2i) -> Array:
	# 取本格四角各 6×6 的众数色当这格的地面底色；灰影和实影都盖在它上头。
	var hist := {}
	for q in [[-16, -16], [-16, 11], [11, -16], [11, 11]]:
		for dy in range(0, 6):
			for dx in range(0, 6):
				var x: int = clampi(center.x + int(q[0]) + dx, 0, SHOT_W - 1)
				var y: int = clampi(center.y + int(q[1]) + dy, 0, SHOT_H - 1)
				var i: int = (y * SHOT_W + x) * 4
				var key: int = (int(data[i]) << 16) | (int(data[i + 1]) << 8) | int(data[i + 2])
				hist[key] = int(hist.get(key, 0)) + 1
	var best_key: int = 0
	var best_n: int = -1
	for k in hist:
		if int(hist[k]) > best_n:
			best_n = int(hist[k])
			best_key = int(k)
	return [(best_key >> 16) & 255, (best_key >> 8) & 255, best_key & 255]


static func cell_stats(data: PackedByteArray, cx: int, cy: int) -> Dictionary:
	# 数这一格心 ±17 像素里的三类像素：
	# diff 跟本格底色差得远的（人影或路线），grey 是其中灰蓝的影色，red 是实影红盔色。
	var center: Vector2i = cell_center(cx, cy)
	var bg: Array = _corner_bg(data, center)
	var diff_n: int = 0
	var grey_n: int = 0
	var red_n: int = 0
	for dy in range(-17, 18):
		var y: int = clampi(center.y + dy, 0, SHOT_H - 1)
		var row: int = y * SHOT_W * 4
		for dx in range(-17, 18):
			var x: int = clampi(center.x + dx, 0, SHOT_W - 1)
			var i: int = row + x * 4
			var r: int = int(data[i])
			var g: int = int(data[i + 1])
			var b: int = int(data[i + 2])
			var d: int = maxi(absi(r - int(bg[0])), maxi(absi(g - int(bg[1])), absi(b - int(bg[2]))))
			if d > 25:
				diff_n += 1
				if absi(r - g) <= 18 and b - r >= 8:
					grey_n += 1
			if absi(r - 215) <= 30 and absi(g - 96) <= 30 and absi(b - 115) <= 30:
				red_n += 1
	return {"bg": bg, "diff": diff_n, "grey": grey_n, "red": red_n}


static func _route_moves(snap: Dictionary, unit_id: String) -> Array:
	# 把这一人排着的每一条移动拆成一条折线，起点接着手里的移动或当下位置。
	var out: Array = []
	var squad = snap.get("squad")
	if typeof(squad) != TYPE_DICTIONARY:
		return out
	var unit = squad.get(unit_id)
	if typeof(unit) != TYPE_DICTIONARY:
		return out
	var pos = unit.get("pos")
	if typeof(pos) != TYPE_ARRAY or pos.size() < 2:
		return out
	var cursor: Array = [float(pos[0]), float(pos[1])]
	var order = unit.get("order")
	if typeof(order) == TYPE_DICTIONARY and not order.is_empty():
		var okey: String = str(order.keys()[0])
		if MOVE_KEYS.has(okey):
			var raw_o = order[okey]
			if typeof(raw_o) == TYPE_ARRAY and raw_o.size() >= 2:
				var last_o = raw_o[raw_o.size() - 1]
				if typeof(last_o) == TYPE_ARRAY and last_o.size() >= 2:
					cursor = [float(last_o[0]), float(last_o[1])]
	var queue = unit.get("queue")
	if typeof(queue) != TYPE_ARRAY:
		return out
	for item in queue:
		if typeof(item) != TYPE_DICTIONARY or item.is_empty():
			continue
		var key: String = str(item.keys()[0])
		if not MOVE_KEYS.has(key):
			continue
		var raw = item[key]
		if typeof(raw) != TYPE_ARRAY or raw.size() < 2:
			continue
		var pts: Array = []
		if raw[0] == null:
			pts.append(cursor)
		elif typeof(raw[0]) == TYPE_ARRAY and raw[0].size() >= 2:
			pts.append([float(raw[0][0]), float(raw[0][1])])
		for j in range(1, raw.size()):
			var p = raw[j]
			if typeof(p) == TYPE_ARRAY and p.size() >= 2:
				pts.append([float(p[0]), float(p[1])])
		if pts.size() < 2:
			continue
		out.append(pts)
		cursor = pts[pts.size() - 1]
	return out


static func _occluder_cells(snap: Dictionary) -> Dictionary:
	# 压在路线上面的人和动作圆点所在的格子；这些地方看不到路线不算缺。
	var occ := {}
	var squad = snap.get("squad")
	if typeof(squad) == TYPE_DICTIONARY:
		for id in ["lead", "medic", "engineer"]:
			var u = squad.get(id)
			if typeof(u) == TYPE_DICTIONARY:
				var p = u.get("pos")
				if typeof(p) == TYPE_ARRAY and p.size() >= 2:
					var c: Array = _cell_of(p)
					occ["%d,%d" % [int(c[0]), int(c[1])]] = true
				var q = u.get("queue")
				if typeof(q) == TYPE_ARRAY:
					var cursor: Array = _pos_or_empty(u.get("pos"))
					for item in q:
						if typeof(item) != TYPE_DICTIONARY or item.is_empty():
							continue
						var key: String = str(item.keys()[0])
						var spot: Variant = null
						if MOVE_KEYS.has(key):
							var raw = item[key]
							if typeof(raw) == TYPE_ARRAY and raw.size() >= 2:
								for j in range(raw.size() - 1, -1, -1):
									var p2 = raw[j]
									if typeof(p2) == TYPE_ARRAY and p2.size() >= 2:
										cursor = [float(p2[0]), float(p2[1])]
										break
							continue
						match key:
							"open_door", "unlock":
								spot = item[key]
							"revive":
								var target = str(item[key])
								var tu = squad.get(target)
								if typeof(tu) == TYPE_DICTIONARY:
									spot = tu.get("pos")
							"toggle_flashlight":
								spot = cursor
						if typeof(spot) == TYPE_ARRAY and spot.size() >= 2:
							var sc: Array = _cell_of(spot)
							occ["%d,%d" % [int(sc[0]), int(sc[1])]] = true
	var trapped = snap.get("trapped")
	if typeof(trapped) == TYPE_DICTIONARY:
		var tp = trapped.get("pos")
		if typeof(tp) == TYPE_ARRAY and tp.size() >= 2:
			var tc: Array = _cell_of(tp)
			occ["%d,%d" % [int(tc[0]), int(tc[1])]] = true
	var enemies = snap.get("enemies")
	if typeof(enemies) == TYPE_ARRAY:
		for e in enemies:
			if typeof(e) == TYPE_DICTIONARY:
				var ep = e.get("pos")
				if typeof(ep) == TYPE_ARRAY and ep.size() >= 2:
					var ec: Array = _cell_of(ep)
					occ["%d,%d" % [int(ec[0]), int(ec[1])]] = true
	return occ


static func _pos_or_empty(v: Variant) -> Array:
	if typeof(v) == TYPE_ARRAY and v.size() >= 2:
		return [float(v[0]), float(v[1])]
	return [0.0, 0.0]


static func route_visibility(data: PackedByteArray, snap: Dictionary, unit_id: String,
		target: Array, tol: int = 25, radius: int = 5, step_px: float = 4.0) -> Dictionary:
	# 沿这一人排着的每条移动每 4 像素取一点，跳过被人或图标占着的格子，
	# 看每点附近有没有这条路线自己的颜色。
	var out := {"moves": [], "samples": 0, "hits": 0}
	var occ: Dictionary = _occluder_cells(snap)
	for pts in _route_moves(snap, unit_id):
		var mtotal: int = 0
		var mhits: int = 0
		for seg in range(pts.size() - 1):
			var a: Array = pts[seg]
			var b: Array = pts[seg + 1]
			var pa: Vector2 = _to_px(a)
			var pb: Vector2 = _to_px(b)
			var length: float = pa.distance_to(pb)
			if length < 0.01:
				continue
			var count: int = maxi(2, int(ceil(length / step_px)) + 1)
			for k in count:
				var t: float = float(k) / float(count - 1)
				var g: Array = [float(a[0]) + (float(b[0]) - float(a[0])) * t,
					float(a[1]) + (float(b[1]) - float(a[1])) * t]
				var cell: Array = _cell_of(g)
				if occ.has("%d,%d" % [int(cell[0]), int(cell[1])]):
					continue
				mtotal += 1
				var p: Vector2 = _to_px(g)
				if has_color_near(data, p.x, p.y, target, tol, radius):
					mhits += 1
		out["moves"].append({"samples": mtotal, "hits": mhits})
		out["samples"] = int(out["samples"]) + mtotal
		out["hits"] = int(out["hits"]) + mhits
	return out
