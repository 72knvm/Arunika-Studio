extends RefCounted
## Align the illustrated warehouse and its threshold to the same floor as Saka.

const IMAGE_ANCHOR := Vector2(280,792)
const SIDE_FOUNDATION_X := 410.0
const SIDE_FOUNDATION_END := 1572.0
const REAR_DOOR_CENTER := 341.0
const REAR_WALK_OUT_X := 602.0
const REAR_THRESHOLD_Y := 821.0
const REAR_ROOF_EDGE := [
	Vector2(0,345), Vector2(12,335), Vector2(17,320), Vector2(24,295),
	Vector2(38,290), Vector2(46,283), Vector2(97,283), Vector2(97,267),
	Vector2(109,267), Vector2(114,247), Vector2(125,247), Vector2(135,225),
	Vector2(174,225), Vector2(176,243), Vector2(192,243), Vector2(192,255),
	Vector2(212,255), Vector2(212,266), Vector2(256,266), Vector2(256,258),
	Vector2(281,258), Vector2(281,270), Vector2(292,270), Vector2(292,281),
	Vector2(318,281), Vector2(318,289), Vector2(364,289), Vector2(364,282),
	Vector2(392,282), Vector2(392,270), Vector2(405,270), Vector2(405,257),
	Vector2(468,257), Vector2(468,269), Vector2(481,269), Vector2(481,281),
	Vector2(505,281), Vector2(505,288), Vector2(517,288), Vector2(517,296),
	Vector2(527,296), Vector2(527,310), Vector2(536,310), Vector2(543,317),
	Vector2(572,317), Vector2(572,333), Vector2(587,333), Vector2(587,344),
	Vector2(611,344), Vector2(611,358), Vector2(626,358),
]
const INK := Color("392b28")
const SHADOW := Color("645042")
const WOOD := Color("92674e")

# Sample the original sloping base up to the shared ground line. Only the bottom
# of the wall is remapped, so the doorway angle and the roof keep their shape.
const FLOOR_SAMPLE := """
 vec2 pixel = floor(UV * source_size / 4.0) * 4.0 + 2.0;
 float source_floor = mix(774.0, 830.0, clamp((pixel.x - 207.0) / 203.0, 0.0, 1.0));
 float edge_blend = clamp((pixel.y - 580.0) / (792.0 - 580.0), 0.0, 1.0);
 vec2 sample_uv = vec2(pixel.x, pixel.y + edge_blend * (source_floor - 792.0)) / source_size;
"""
const FLOOR_COLOR := """
 if (winner == 16 || winner == 17) { winner = 15; }
 float opaque = step(0.5, texture(TEXTURE, sample_uv).a);
 COLOR = vec4(colors[winner] / 255.0, opaque * (1.0 - step(792.0, pixel.y)));
"""


static func build(parent: Node2D, texture: Texture2D, material: ShaderMaterial,
		entry_x: float, floor_y: float) -> Node2D:
	var warehouse := Node2D.new()
	warehouse.name = "GudangRempah"
	warehouse.position = Vector2(entry_x, floor_y)
	parent.add_child(warehouse)

	var facade := Sprite2D.new()
	facade.name = "BadanGudang"
	facade.texture = texture
	facade.centered = false
	facade.position = -IMAGE_ANCHOR
	if material == null:
		facade.region_enabled = true
		facade.region_rect = Rect2(0, 0, texture.get_width(), IMAGE_ANCHOR.y)
	else:
		facade.material = make_aligned_material(material)
	warehouse.add_child(facade)

	# The doorway and the solid side wall share the walking plane.
	var side_x := SIDE_FOUNDATION_X - IMAGE_ANCHOR.x
	var side_width := SIDE_FOUNDATION_END - SIDE_FOUNDATION_X
	fill(warehouse, Rect2(side_x, -4, side_width, 116), INK)
	fill(warehouse, Rect2(side_x + 6, 6, side_width - 12, 106), SHADOW)
	fill(warehouse, Rect2(side_x + 6, 8, side_width - 12, 6), WOOD)
	fill(warehouse, Rect2(181.0 - IMAGE_ANCHOR.x, -4, 221, 10), INK)
	fill(warehouse, Rect2(188.0 - IMAGE_ANCHOR.x, -3, 207, 5), WOOD)

	warehouse.set_meta("door_center", Vector2(entry_x, floor_y))
	warehouse.set_meta("door_height", 343.0)
	return warehouse


static func make_aligned_material(material: ShaderMaterial) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = material.shader.code.replace(
		" vec2 sample_uv = (floor(UV * source_size / 4.0) * 4.0 + 2.0) / source_size;", FLOOR_SAMPLE
	).replace(
		" COLOR = vec4(colors[winner] / 255.0,texture(TEXTURE,sample_uv).a);", FLOOR_COLOR
	)
	var facade_material := ShaderMaterial.new()
	facade_material.shader = shader
	return facade_material


static func build_rear(parent: Node2D, texture: Texture2D, material: ShaderMaterial,
		floor_y: float) -> void:
	var facade := Polygon2D.new()
	facade.name = "PintuBelakangGudang"
	facade.polygon = PackedVector2Array(REAR_ROOF_EDGE + [
		Vector2(626,398), Vector2(612,398), Vector2(612,403), Vector2(572,403),
		Vector2(572,429), Vector2(558,429), Vector2(558,755), Vector2(566,755),
		Vector2(566,REAR_THRESHOLD_Y), Vector2(0,REAR_THRESHOLD_Y),
	])
	facade.uv = facade.polygon
	facade.texture = texture
	facade.material = material
	facade.position.y = floor_y - REAR_THRESHOLD_Y
	parent.add_child(facade)

	var roof_edge := Line2D.new()
	roof_edge.points = PackedVector2Array(REAR_ROOF_EDGE)
	roof_edge.width = 5.0
	roof_edge.default_color = INK
	facade.add_child(roof_edge)


static func fill(parent: Node2D, area: Rect2, paint: Color) -> void:
	var panel := Polygon2D.new()
	panel.polygon = PackedVector2Array([
		area.position, Vector2(area.end.x, area.position.y),
		area.end, Vector2(area.position.x, area.end.y)
	])
	panel.color = paint
	parent.add_child(panel)
