extends RefCounted
## Extend the original loading room with three timber storage bays.

const SPLIT_X := 834
const BAY_WIDTH := 656
const BAY_COUNT := 3
const EXTENSION := BAY_WIDTH * BAY_COUNT
const WIDTH := 1671 + EXTENSION
const EXIT_X := 1538.0 + EXTENSION
const EXIT_REACH := EXIT_X - 108.0
const GUARD_ROUTES := [
	{"meeting_x":1200.0, "start":1000.0, "left":400.0, "right":1040.0, "facing":-1, "speed":120.0},
	{"meeting_x":1375.0, "start":1910.0, "left":1640.0, "right":2020.0, "facing":1, "speed":110.0},
	{"meeting_x":1550.0, "start":2910.0, "left":2600.0, "right":3100.0, "facing":-1, "speed":125.0},
]
const GUARD_LINES := [
	[0,"Peti yang baru diturunkan tadi sudah kau hitung?"],
	[1,"Sudah. Semuanya ada di rak tengah."],
	[2,"Baik. Aku periksa pintu belakang. Kalian awasi pintu depan dan rak tengah."],
]
const PATROL_COVERS := [604.0,1810.0,2745.0]
const PATROL_APPROACHES := [180.0,1340.0,2310.0,3340.0]
const INSPECTION_SECONDS := [6.0,6.5,7.0]

const INK := Color("392b28")
const DARK_WOOD := Color("594032")
const WALL_WOOD := Color("755443")
const BEAM := Color("92674e")
const TRIM := Color("a58b72")
const FLOOR := Color("d6b190")
const FLOOR_SHADE := Color("c19f7d")

const LEFT_STACK := [Vector2(334,668), Vector2(383,668), Vector2(383,574),
	Vector2(501,574), Vector2(501,665), Vector2(526,665), Vector2(526,809), Vector2(334,809)]
const RIGHT_STACK := [Vector2(1114,670), Vector2(1178,670), Vector2(1178,577),
	Vector2(1293,577), Vector2(1293,670), Vector2(1337,670), Vector2(1337,812), Vector2(1114,812)]
const CRATE := [Vector2(521,652), Vector2(687,652), Vector2(687,811), Vector2(521,811)]
const SACK_RACK := [Vector2(502,449), Vector2(538,449), Vector2(538,475), Vector2(570,458),
	Vector2(577,441), Vector2(630,441), Vector2(641,464), Vector2(664,477), Vector2(677,441),
	Vector2(735,441), Vector2(741,464), Vector2(760,476), Vector2(760,451), Vector2(788,451),
	Vector2(788,649), Vector2(502,649)]
const BOX_RACK := [Vector2(881,447), Vector2(912,447), Vector2(912,462), Vector2(1128,462),
	Vector2(1128,449), Vector2(1158,449), Vector2(1158,667), Vector2(881,667)]


static func build(parent: Node2D, source: Texture2D, material: ShaderMaterial) -> void:
	draw_floor(parent)
	var image := source.get_image()
	add_end(parent, image, Rect2i(0, 0, SPLIT_X, 812), 0, material)
	add_end(parent, image, Rect2i(SPLIT_X, 0, image.get_width() - SPLIT_X, 812),
		SPLIT_X + EXTENSION, material)

	for bay in range(BAY_COUNT):
		var left := float(SPLIT_X + bay * BAY_WIDTH)
		draw_bay(parent, left)
		var rack := BOX_RACK if bay == 1 else SACK_RACK
		var anchor := Vector2(881,667) if bay == 1 else Vector2(502,649)
		var rack_bottom := 690.0 if bay == 1 else 658.0
		var rack_left := left + 120.0
		for leg_x in [rack_left + 4.0, rack_left + 254.0]:
			wood(parent, Rect2(leg_x, rack_bottom - 12.0, 28, 780.0 - rack_bottom), INK)
			wood(parent, Rect2(leg_x + 7.0, rack_bottom - 12.0, 12, 776.0 - rack_bottom), BEAM)
		place_cargo(parent,source,material,rack,anchor,Vector2(rack_left,rack_bottom))
		if bay != 1:
			place_cargo(parent,source,material,CRATE,Vector2(521,811),Vector2(left + 155.0,798),0.64)

	for bay in range(BAY_COUNT + 1):
		post(parent, float(SPLIT_X + bay * BAY_WIDTH))


static func draw_bay(parent: Node2D, left: float) -> void:
	wood(parent, Rect2(left,0,BAY_WIDTH,799), WALL_WOOD)
	wood(parent, Rect2(left,0,BAY_WIDTH,189), BEAM)
	for delta_x in range(48,BAY_WIDTH,94):
		wood(parent, Rect2(left+delta_x,0,10,181), DARK_WOOD)
	for delta_x in range(48,BAY_WIDTH,62):
		wood(parent, Rect2(left+delta_x,268,8,531), DARK_WOOD)
	wood(parent, Rect2(left,20,BAY_WIDTH,18), INK)
	wood(parent, Rect2(left,82,BAY_WIDTH,13), INK)
	wood(parent, Rect2(left,105,BAY_WIDTH,5), TRIM)
	wood(parent, Rect2(left,178,BAY_WIDTH,29), INK)
	wood(parent, Rect2(left,207,BAY_WIDTH,47), BEAM)
	wood(parent, Rect2(left,254,BAY_WIDTH,26), INK)
	wood(parent, Rect2(left,334,BAY_WIDTH,16), DARK_WOOD)
	wood(parent, Rect2(left,749,BAY_WIDTH,50), DARK_WOOD)
	wood(parent, Rect2(left,799,BAY_WIDTH,13), FLOOR_SHADE)

	# A slatted vent distinguishes the middle roof bays from the two door bays.
	wood(parent, Rect2(left+188,372,254,60), INK)
	wood(parent, Rect2(left+196,378,238,7), TRIM)
	for delta_x in range(208,429,29):
		wood(parent, Rect2(left+delta_x,386,12,34), Color("806550"))
	wood(parent, Rect2(left+196,422,238,6), BEAM)


static func draw_floor(parent: Node2D) -> void:
	wood(parent, Rect2(0,797,WIDTH,144), FLOOR)
	wood(parent, Rect2(0,829,WIDTH,33), FLOOR_SHADE)
	for y in [822,858,902]:
		wood(parent, Rect2(0,y,WIDTH,5), TRIM)
	for x in range(192,WIDTH,512):
		wood(parent, Rect2(x,824,5,34), TRIM)
	for x in range(80,WIDTH,448):
		wood(parent, Rect2(x,862,6,40), TRIM)
	for x in range(376,WIDTH,544):
		wood(parent, Rect2(x,907,5,34), TRIM)


static func post(parent: Node2D, x: float) -> void:
	wood(parent, Rect2(x-37,48,74,711), INK)
	wood(parent, Rect2(x-25,48,50,711), BEAM)
	wood(parent, Rect2(x-38,237,76,53), INK)
	wood(parent, Rect2(x-33,242,66,39), BEAM)
	wood(parent, Rect2(x-37,737,74,62), INK)
	wood(parent, Rect2(x-31,744,62,50), WALL_WOOD)


static func add_end(parent: Node2D, image: Image, region: Rect2i, x: int,
		material: ShaderMaterial) -> void:
	var section := Sprite2D.new()
	section.centered = false
	section.texture = ImageTexture.create_from_image(image.get_region(region))
	section.position.x = x
	section.material = material
	parent.add_child(section)


static func place_cargo(parent: Node2D, source: Texture2D, material: ShaderMaterial,
		vertices: Array, anchor: Vector2, at: Vector2, size := 1.0) -> Polygon2D:
	var cargo := Polygon2D.new()
	cargo.polygon = PackedVector2Array(vertices)
	cargo.uv = cargo.polygon
	cargo.texture = source
	cargo.material = material
	cargo.scale = Vector2.ONE * size
	cargo.position = at - anchor * size
	parent.add_child(cargo)
	return cargo


static func wood(parent: Node2D, area: Rect2, paint: Color) -> void:
	var piece := Polygon2D.new()
	piece.polygon = PackedVector2Array([area.position, Vector2(area.end.x,area.position.y),
		area.end, Vector2(area.position.x,area.end.y)])
	piece.color = paint
	parent.add_child(piece)
