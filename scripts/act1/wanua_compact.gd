extends "res://scripts/act1/wanua_gameplay.gd"

const WANUA_ART := "res://assets/act1/wanua/"
const ROAD_Y := 762.0


func _ready() -> void:
	player_script = JARIK_WALKER
	props_folder = WANUA_ART + "properti/"
	preserve_art_proportions = true
	trim_prop_margins = true
	native_pixel_props = ["rumah_besar", "rumah_kecil"]
	prop_source_regions = {
		"rumah_besar": Rect2i(33, 89, 1336, 990),
		"rumah_kecil": Rect2i(129, 125, 996, 1007),
	}
	for prop_name: String in ["rak_ikan", "perahu", "pondok", "meja_kerja"]:
		prop_texture_paths[prop_name] = WANUA_ART + "properti/" + prop_name + ".png"
	npc_art_directory = WANUA_ART + "npc/"
	npc_outline_width = 0.0
	village_extension = 3600.0
	map_width = MAP_WIDTH + village_extension
	route_end_x = PRANATA_X - 155.0
	village_layout = [
		["rumah_besar", Vector2(2150, 818), 700.0],
		["rumah_kecil", Vector2(3030, 818), 700.0],
		["rak_ikan", Vector2(2630, 823), 156.0],
		["rumah_besar", Vector2(4050, 818), 680.0],
		["rumah_kecil", Vector2(5900, 818), 700.0],
	]
	yard_layout = [
		["perahu", Vector2(4285 + village_extension, 804), 170.0],
		["pondok", Vector2(4530 + village_extension, 814), 650.0],
		["meja_kerja", Vector2(4860 + village_extension, 823), 162.0],
	]
	run.call_deferred()


func build_landscape(stage: Node2D) -> Sprite2D:
	var sky_image := GAME_ART.read_image(WANUA_ART + "layer/langit.png")
	var landscape := GAME_ART.read_image(WANUA_ART + "layer/vegetasi-air.png")
	var road := GAME_ART.read_image(WANUA_ART + "layer/jalan.png")
	if sky_image == null or landscape == null or road == null:
		return null
	if sky_image.get_size() != road.get_size() or landscape.get_size() != road.get_size():
		push_error("Wanua background layers must share the same canvas size.")
		return null
	var art_scale := VIEW_SIZE.y / float(road.get_height())
	var art_top := ROAD_Y - road.get_used_rect().position.y * art_scale
	var sky := add_background_panel(stage, sky_image, Vector2(0, art_top), Vector2.ONE * art_scale)
	sky.name = "WanuaSky"
	var tree_height_scale := 1.22
	var landscape_offset := road.get_used_rect().position.y * (1.0 - tree_height_scale)
	add_background_panel(sky, landscape, Vector2(0, landscape_offset), Vector2(1.0, tree_height_scale)).name = "CoastAndTrees"

	# The road is anchored to the walking floor, leaving a small gap above the sky image at normal zoom.
	var sky_edge := ColorRect.new()
	var edge_height := maxf(art_top / art_scale, 0.0) + 1.0
	sky_edge.position.y = -edge_height
	sky_edge.size = Vector2(sky_image.get_width(), edge_height + 1.0)
	sky_edge.color = sky_image.get_pixel(0, 0)
	sky_edge.show_behind_parent = true
	sky_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.add_child(sky_edge)

	var road_scale := Vector2(map_width / float(road.get_width()), art_scale)
	add_background_panel(stage, road, Vector2(0, art_top), road_scale).name = "WanuaRoad"
	var road_bottom := art_top + road.get_height() * art_scale
	var last_row := road.get_region(Rect2i(0, road.get_height() - 1, road.get_width(), 1))
	add_background_panel(stage, last_row, Vector2(0, road_bottom - 1.0), Vector2(road_scale.x, TERRAIN_HEIGHT - road_bottom + 1.0))
	return sky


func add_background_panel(parent: Node2D, image: Image, at: Vector2, art_scale: Vector2) -> Sprite2D:
	var panel := Sprite2D.new()
	panel.texture = ImageTexture.create_from_image(image)
	panel.centered = false
	panel.position = at
	panel.scale = art_scale
	parent.add_child(panel)
	return panel


func move_sky(sky: Sprite2D, camera: Camera2D) -> void:
	var visible_width := VIEW_SIZE.x / camera.zoom.x
	var camera_left := camera.position.x - visible_width * 0.5
	var progress := clampf(camera_left / (map_width - visible_width), 0.0, 1.0)
	var panorama_width := sky.texture.get_width() * sky.scale.x
	sky.position.x = camera_left - (panorama_width - visible_width) * progress
