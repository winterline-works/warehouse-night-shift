extends Node2D

# 卡片里的头像框：自己画底色和压边，人物放在单独的裁切层里，亮内沿和倒下遮罩再盖在最上面。

const Look = preload("res://ui/look.gd")
const Art = preload("res://ui/look_art.gd")
const Paint = preload("res://ui/paint.gd")

var kind: String = "lead"
var down: bool = false
var lamp_on: bool = true

var _clip: Node2D
var _char: CharNode
var _top: TopNode


class CharNode extends Node2D:
	const Look = preload("res://ui/look.gd")
	const SquadArt = preload("res://ui/squad_art.gd")
	var kind: String = "lead"
	var lamp_on: bool = true
	var down: bool = false

	func _draw() -> void:
		# 卡片里的人一直正立；倒下了就闭眼、收笑，整张脸再盖一层暗色。
		var opts: Dictionary = {"flashlight": lamp_on}
		if down:
			opts["eyes"] = "closed"
			opts["mouth"] = "flat"
		SquadArt.draw(self, kind, Vector2(Look.CARD_AVATAR, Look.CARD_AVATAR) * 0.5,
			1.0, true, opts)


class TopNode extends Node2D:
	const Look = preload("res://ui/look.gd")
	const Art = preload("res://ui/look_art.gd")
	const Paint = preload("res://ui/paint.gd")
	var down: bool = false

	func _draw() -> void:
		var edge := Rect2(Vector2(Art.AVATAR_BORDER_W, Art.AVATAR_BORDER_W),
			Vector2(Look.CARD_AVATAR, Look.CARD_AVATAR)
			- Vector2(Art.AVATAR_BORDER_W, Art.AVATAR_BORDER_W) * 2.0)
		Paint.stroke_round(self, edge, Look.CARD_AVATAR_RADIUS - Art.AVATAR_BORDER_W,
			Art.AVATAR_EDGE, Art.AVATAR_EDGE_W)
		if down:
			Paint.fill_round(self, Rect2(Vector2.ZERO,
				Vector2(Look.CARD_AVATAR, Look.CARD_AVATAR)), Look.CARD_AVATAR_RADIUS,
				Look.CARD_VEIL)


func _ready() -> void:
	var size := Vector2(Look.CARD_AVATAR, Look.CARD_AVATAR)
	_clip = Node2D.new()
	add_child(_clip)
	RenderingServer.canvas_item_set_custom_rect(_clip.get_canvas_item(), true,
		Rect2(Vector2.ZERO, size))
	RenderingServer.canvas_item_set_clip(_clip.get_canvas_item(), true)
	_char = CharNode.new()
	_char.kind = kind
	_char.lamp_on = lamp_on
	_char.down = down
	_clip.add_child(_char)
	_top = TopNode.new()
	_top.down = down
	add_child(_top)
	queue_redraw()


func set_state(new_kind: String, new_down: bool, new_lamp_on: bool) -> void:
	kind = new_kind
	down = new_down
	lamp_on = new_lamp_on
	if _char != null:
		_char.kind = kind
		_char.lamp_on = lamp_on
		_char.down = down
		_char.queue_redraw()
	if _top != null:
		_top.down = down
		_top.queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(Look.CARD_AVATAR, Look.CARD_AVATAR))
	Paint.fill_round(self, rect, Look.CARD_AVATAR_RADIUS, Art.AVATAR_BG)
	Paint.stroke_round(self, rect, Look.CARD_AVATAR_RADIUS, Art.AVATAR_BORDER,
		Art.AVATAR_BORDER_W)
