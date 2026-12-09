extends RefCounted
## Reuse warehouse cargo in the yard; keep the patrol and hiding lane unobstructed.

const INK := Color("392b28")
const WOOD := Color("92674e")
const LIGHT := Color("b88660")
const STACK := [
	Vector2(334,670), Vector2(384,670), Vector2(384,575),
	Vector2(496,575), Vector2(496,658), Vector2(522,658),
	Vector2(522,808), Vector2(334,808)
]
const BOX := [
	Vector2(528,660), Vector2(678,660), Vector2(678,806), Vector2(528,806)
]
const SACK := [
	Vector2(546,520), Vector2(546,493), Vector2(553,493),
	Vector2(553,480), Vector2(568,467), Vector2(584,461),
	Vector2(584,450), Vector2(580,450), Vector2(580,443),
	Vector2(627,443), Vector2(627,450), Vector2(622,450),
	Vector2(622,461), Vector2(638,468), Vector2(652,481),
	Vector2(652,494), Vector2(658,494), Vector2(658,520)
]


static func build(parent: Node2D, cargo: Texture2D, material: Material) -> Node2D:
	var yard := Node2D.new()
	yard.name = "PekaranganGudang"
	yard.position.y = 42.0
	parent.add_child(yard)
	fence(yard,360,2730,797.0)
	# Fence posts and cargo now meet the walking surface, rather than its back edge.
	piece(yard,cargo,material,BOX,Vector2(700,790),Vector2(528,806),0.8)
	piece(yard,cargo,material,SACK,Vector2(680,674),Vector2(546,520),1.0)
	piece(yard,cargo,material,BOX,Vector2(1000,792),Vector2(528,806),0.78)
	piece(yard,cargo,material,SACK,Vector2(1580,792),Vector2(546,520),1.25)
	piece(yard,cargo,material,SACK,Vector2(1708,792),Vector2(546,520),1.0)
	piece(yard,cargo,material,STACK,Vector2(2390,796),Vector2(334,808),0.75)
	piece(yard,cargo,material,BOX,Vector2(2528,796),Vector2(528,806),0.7)
	piece(yard,cargo,material,BOX,Vector2(2910,792),Vector2(528,806),0.82)
	piece(yard,cargo,material,SACK,Vector2(2760,792),Vector2(546,520),1.15)
	return yard


static func fence(parent: Node2D, start_x: int, end_x: int, ground_y: float) -> void:
	for x in range(start_x,end_x,260):
		wood(parent,Rect2(x,ground_y - 103,264,15),INK)
		wood(parent,Rect2(x,ground_y - 100,264,7),WOOD)
		wood(parent,Rect2(x,ground_y - 49,264,13),INK)
		wood(parent,Rect2(x,ground_y - 46,264,6),WOOD)
		wood(parent,Rect2(x,ground_y - 132,21,132),INK)
		wood(parent,Rect2(x + 5,ground_y - 127,11,122),WOOD)
		wood(parent,Rect2(x + 5,ground_y - 127,11,7),LIGHT)


static func wood(parent: Node2D, rectangle: Rect2, paint: Color) -> void:
	var shape := Polygon2D.new()
	shape.polygon = PackedVector2Array([
		rectangle.position,rectangle.position + Vector2(rectangle.size.x,0),
		rectangle.end,rectangle.position + Vector2(0,rectangle.size.y)
	])
	shape.color = paint
	parent.add_child(shape)


static func piece(parent: Node2D, cargo: Texture2D, material: Material,
		outline: Array, at: Vector2, anchor: Vector2, factor: float) -> void:
	var shape := Polygon2D.new()
	var count: int = parent.get_meta("cargo_count",0)
	shape.name = "Muatan%02d" % count
	parent.set_meta("cargo_count",count + 1)
	shape.texture = cargo
	shape.material = material
	shape.polygon = PackedVector2Array(outline)
	shape.uv = shape.polygon
	shape.scale = Vector2.ONE * factor
	shape.position = at - anchor * factor
	shape.z_index = 1
	parent.add_child(shape)
