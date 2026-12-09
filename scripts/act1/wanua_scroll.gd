extends Node

const GAME_ART := preload("res://scripts/core/game_art.gd")

const WORK := "res://assets/act1/wanua/"
const VIEW_SIZE := Vector2(1672.0, 941.0)
const MAP_WIDTH := 5290.0
const CROP_SCALE := 737.0 / 620.0
const WALK_FLOOR := 706.0 * CROP_SCALE
const TERRAIN_HEIGHT := VIEW_SIZE.y + 230.0
const WALK_SCRIPT := preload("res://scripts/prolog/saka_walk.gd")
var player_script: Script = WALK_SCRIPT
const CUTOUT := preload("res://assets/shaders/cutout.gdshader")
const SURF := preload("res://assets/act1/intro/surf.ogg")
const SKY_SOURCE := preload("res://assets/act1/intro/sea_clear.png")
const PROLOG_SKY := preload("res://assets/world/morning/sky.png")
var props_folder := "wanua_layers/"
var landscape_folder := "wanua_background_trees/"
var use_prolog_background := false
var preserve_art_proportions := false
var clean_landscape := false
var layered_environment := false
var trim_prop_margins := false
var prop_source_regions := {}
var prop_texture_paths := {}
var prop_outline_width := 0.0
var native_pixel_props: Array[String] = []
var map_width := MAP_WIDTH
var village_extension := 0.0
var route_end_x := 4468.0
var palm_height := 494.0
var village_layout := [
	["rumah_besar", Vector2(2130, 815), 414.0],
	["rumah_kecil", Vector2(2910, 800), 335.0],
	["rak_ikan", Vector2(2540, 823), 130.0],
]
var yard_layout := [
	["pondok", Vector2(4500, 814), 461.0],
	["perahu", Vector2(4259, 795), 145.0],
	["meja_kerja", Vector2(4732, 823), 137.0],
]
const LANDSCAPE_SHADER := """
shader_type canvas_item;

uniform sampler2D shore : filter_nearest, repeat_disable;
uniform sampler2D village : filter_nearest, repeat_disable;
uniform sampler2D yard : filter_nearest, repeat_disable;
uniform vec2 world_size;
uniform float plate_width;
uniform float terrain_uv_scale;
uniform bool prolog_background;
uniform bool preserve_art_proportions;
uniform float village_extension = 0.0;

const float PIXEL_SIZE = 6.0;
const vec3 TERRAIN_PALETTE[22] = {
	vec3(35.0, 75.0, 78.0), vec3(41.0, 84.0, 89.0), vec3(46.0, 96.0, 100.0),
	vec3(53.0, 103.0, 106.0), vec3(63.0, 113.0, 112.0), vec3(71.0, 121.0, 115.0),
	vec3(69.0, 113.0, 124.0), vec3(76.0, 130.0, 139.0), vec3(92.0, 140.0, 148.0),
	vec3(124.0, 162.0, 161.0), vec3(82.0, 119.0, 84.0), vec3(97.0, 132.0, 102.0),
	vec3(109.0, 144.0, 103.0), vec3(111.0, 149.0, 84.0), vec3(120.0, 153.0, 136.0),
	vec3(146.0, 166.0, 101.0), vec3(165.0, 139.0, 114.0), vec3(178.0, 151.0, 125.0),
	vec3(193.0, 163.0, 134.0), vec3(214.0, 177.0, 144.0), vec3(227.0, 201.0, 166.0),
	vec3(244.0, 233.0, 205.0)
};

vec3 snap_to_palette(vec3 paint) {
	vec3 rgb = paint * 255.0;
	vec3 closest = TERRAIN_PALETTE[0];
	float best_distance = 200000.0;
	for (int i = 0; i < TERRAIN_PALETTE.length(); i++) {
		vec3 difference = rgb - TERRAIN_PALETTE[i];
		float distance_squared = dot(difference, difference);
		if (distance_squared < best_distance) {
			closest = TERRAIN_PALETTE[i];
			best_distance = distance_squared;
		}
	}
	return closest / 255.0;
}

vec4 sample_prolog_ground(sampler2D plate, vec2 uv, vec2 anchors) {
	// Register each painting's horizon and edge of the path to the same world Y.
	float source_y = anchors.x + (uv.y - 0.70) * (anchors.y - anchors.x) / 0.11;
	if (preserve_art_proportions) {
		vec2 source_size = vec2(textureSize(plate, 0));
		float art_height = plate_width * source_size.y / source_size.x;
		source_y = anchors.y + (uv.y - 0.81) * world_size.y / art_height;
	}
	vec3 paint = texture(plate, vec2(uv.x, clamp(source_y, 0.0, 1.0))).rgb;
	bool is_sky = uv.y < 0.70 && paint.g > 0.58 && paint.b > paint.g + 0.023;
	vec3 sand = TERRAIN_PALETTE[19] / 255.0;
	return vec4(uv.y >= 0.90 ? sand : paint, is_sky ? 0.0 : 1.0);
}

vec4 sample_ground(sampler2D plate, vec2 uv, vec2 anchors) {
	if (prolog_background) {
		return sample_prolog_ground(plate, uv, anchors);
	}
	vec3 color = texture(plate, uv).rgb;
	bool sky_color = color.b > 0.65 && (color.b > color.g + 0.035 || color.r > 0.58);
	return vec4(color, sky_color && uv.y < 0.694 ? 0.0 : 1.0);
}

vec4 join_ground(vec4 from, vec4 to, float amount) {
	float opacity = mix(from.a, to.a, amount);
	vec3 premultiplied = mix(from.rgb * from.a, to.rgb * to.a, amount);
	return vec4(premultiplied / max(opacity, 0.001), opacity);
}

void fragment() {
	vec2 world_px = vec2(UV.x, UV.y * terrain_uv_scale) * world_size;
	if (prolog_background) {
		// Anchor the art grid to the ground so it stays put as the camera moves.
		world_px = (floor(world_px / PIXEL_SIZE) + 0.5) * PIXEL_SIZE;
	}
	float x = world_px.x;
	float y = min(world_px.y / world_size.y, 1.0);
	vec2 shore_uv = vec2(x / plate_width, y);
	vec2 village_uv = vec2((x - 1030.0) / plate_width, y);
	vec2 yard_uv = vec2((x - 2200.0 - village_extension) / plate_width, y);
	vec4 village_terrain = sample_ground(village, village_uv, vec2(0.700, 0.815));
	if (village_extension > 0.0 && x >= 4080.0) {
		float local_x = mod(x - 1880.0, 2200.0);
		float segment = floor((x - 1880.0) / 2200.0);
		float repeated_x = 1880.0 + (mod(segment, 2.0) < 1.0 ? local_x : 2200.0 - local_x);
		village_terrain = sample_ground(village, vec2((repeated_x - 1030.0) / plate_width, y), vec2(0.700, 0.815));
	}
	vec4 terrain;
	if (x < 1880.0) {
		terrain = join_ground(
			sample_ground(shore, shore_uv, vec2(0.696, 0.808)),
			village_terrain,
			smoothstep(1600.0, 1880.0, x)
		);
	} else {
		terrain = join_ground(
			village_terrain,
			sample_ground(yard, yard_uv, vec2(0.695, 0.815)),
			smoothstep(3230.0 + village_extension, 3500.0 + village_extension, x)
		);
	}
	if (prolog_background && terrain.a > 0.0) {
		terrain.rgb = snap_to_palette(terrain.rgb);
	}
	COLOR = terrain;
}
"""

# The village plate already has a palm in profile. Sample its silhouette as a
# separate near prop, keeping only the trunk where the far shrubs overlap it.
const PALM_SHADER := """
shader_type canvas_item;

void fragment() {
	vec3 source = texture(TEXTURE, UV).rgb;
	bool shrub = UV.y > 0.86 && (UV.x < 0.44 || UV.x > 0.51);
	if (source.b > 0.62 || source.g > 0.565 || shrub) {
		discard;
	}
	COLOR = vec4(source, 1.0);
}
"""

const PROP_PIXEL_SHADER := """
shader_type canvas_item;

uniform vec2 display_size;
uniform float outline_width = 0.0;
const vec3 PALETTE[8] = {
	vec3(34.0, 28.0, 25.0), vec3(59.0, 35.0, 29.0), vec3(101.0, 64.0, 46.0),
	vec3(144.0, 94.0, 66.0), vec3(182.0, 130.0, 89.0), vec3(218.0, 167.0, 123.0),
	vec3(231.0, 185.0, 140.0), vec3(244.0, 209.0, 160.0)
};

void fragment() {
	vec2 grid_uv = (floor(UV * display_size / 6.0) + 0.5) * 6.0 / display_size;
	vec4 paint = texture(TEXTURE, grid_uv);
	if (paint.a < 0.5) {
		discard;
	}
	if (outline_width > 0.0) {
		vec2 step_uv = vec2(outline_width) / display_size;
		float edge_alpha = min(
			min(texture(TEXTURE, grid_uv + vec2(step_uv.x, 0.0)).a, texture(TEXTURE, grid_uv - vec2(step_uv.x, 0.0)).a),
			min(texture(TEXTURE, grid_uv + vec2(0.0, step_uv.y)).a, texture(TEXTURE, grid_uv - vec2(0.0, step_uv.y)).a)
		);
		if (edge_alpha < 0.5) {
			paint.rgb = PALETTE[0] / 255.0;
		}
	}
	vec3 closest = PALETTE[0];
	float best = 200000.0;
	for (int i = 0; i < PALETTE.length(); i++) {
		vec3 delta = paint.rgb * 255.0 - PALETTE[i];
		float distance_squared = dot(delta, delta);
		if (distance_squared < best) {
			best = distance_squared;
			closest = PALETTE[i];
		}
	}
	COLOR = vec4(closest / 255.0, 1.0);
}
"""


@onready var root: Window = get_tree().root

var process_frame: Signal:
	get:
		return get_tree().process_frame


func create_timer(seconds: float) -> SceneTreeTimer:
	return get_tree().create_timer(seconds, false)


func quit(code := 0) -> void:
	get_tree().quit(code)


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var stage := Node2D.new()
	stage.name = "WanuaStage"
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(stage)
	var sky := build_landscape(stage)
	if sky == null:
		quit(1)
		return

	var cutout := ShaderMaterial.new()
	cutout.shader = CUTOUT
	var village_props := Node2D.new()
	village_props.name = "KampungProps"
	stage.add_child(village_props)
	for prop: Array in village_layout:
		place_prop(village_props, cutout, prop[0], prop[1], prop[2])
	var yard_props := Node2D.new()
	yard_props.name = "GalanganProps"
	stage.add_child(yard_props)
	for prop: Array in yard_layout:
		place_prop(yard_props, cutout, prop[0], prop[1], prop[2])

	var saka := Node2D.new()
	saka.set_script(player_script)
	saka.position = Vector2(345.0 * CROP_SCALE, WALK_FLOOR)
	saka.display_height = 249.0 * CROP_SCALE
	saka.move_speed = 245.0
	saka.right_limit = route_end_x
	var shadow := Polygon2D.new()
	shadow.color = Color(0.26, 0.17, 0.23, 0.28)
	shadow.polygon = PackedVector2Array([Vector2(-48, 4), Vector2(-35, -3), Vector2(30, -3), Vector2(49, 5), Vector2(30, 12), Vector2(-30, 12)])
	saka.add_child(shadow)
	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	saka.add_child(sprite)
	stage.add_child(saka)
	saka.set_physics_process(false)
	saka.set_belt_equipped(true)
	var camera := Camera2D.new()
	camera.position = VIEW_SIZE * 0.5
	stage.add_child(camera)
	camera.make_current()
	var surf := AudioStreamPlayer.new()
	surf.stream = SURF
	surf.volume_db = -14.0
	stage.add_child(surf)
	surf.play()

	await play_route(stage, saka, camera, sky, surf)
	if not is_inside_tree():
		return
	surf.stop()
	surf.stream = null
	await create_timer(0.05).timeout
	stage.queue_free()
	await process_frame
	if get_tree().current_scene != self:
		quit()


func build_landscape(stage: Node2D) -> Sprite2D:
	var shore := load_landscape("shore_crop.png", "pesisir.png")
	var village := load_landscape("kampung_base.png", "kampung.png")
	var yard := load_landscape("galangan_base.png", "galangan.png")
	if shore == null or village == null or yard == null or shore.is_empty() or village.is_empty() or yard.is_empty():
		return null
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -1
	stage.add_child(sky_layer)
	var sky := Sprite2D.new()
	sky_layer.add_child(sky)
	var sky_source := (PROLOG_SKY if use_prolog_background else SKY_SOURCE).get_image()
	var sky_region := Rect2i(0, 0, 1280, sky_source.get_height()) if use_prolog_background else Rect2i(0, 0, sky_source.get_width(), 549)
	var sky_image := sky_source.get_region(sky_region)
	if use_prolog_background:
		sky_image.flip_x()
	sky.texture = ImageTexture.create_from_image(sky_image)
	sky.centered = false
	var sky_size := Vector2(1972.0, 941.0 if use_prolog_background else 690.0)
	sky_size.x = maxf(sky_size.x, VIEW_SIZE.x + (map_width - VIEW_SIZE.x) * 0.06 + 64.0)
	sky.scale = sky_size / Vector2(sky_image.get_size())
	if clean_landscape:
		pass

	var landscape := ColorRect.new()
	landscape.name = "Terrain"
	landscape.size = Vector2(map_width, TERRAIN_HEIGHT)
	landscape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = LANDSCAPE_SHADER
	var terrain_material := ShaderMaterial.new()
	terrain_material.shader = shader
	terrain_material.set_shader_parameter("shore", ImageTexture.create_from_image(shore))
	terrain_material.set_shader_parameter("village", ImageTexture.create_from_image(village))
	terrain_material.set_shader_parameter("yard", ImageTexture.create_from_image(yard))
	terrain_material.set_shader_parameter("world_size", Vector2(map_width, VIEW_SIZE.y))
	terrain_material.set_shader_parameter("village_extension", village_extension)
	terrain_material.set_shader_parameter("plate_width", 3300.0 if preserve_art_proportions else 2134.0 * VIEW_SIZE.y / 620.0)
	terrain_material.set_shader_parameter("terrain_uv_scale", TERRAIN_HEIGHT / VIEW_SIZE.y)
	terrain_material.set_shader_parameter("prolog_background", use_prolog_background)
	terrain_material.set_shader_parameter("preserve_art_proportions", preserve_art_proportions)
	landscape.material = terrain_material
	stage.add_child(landscape)
	return sky


func load_landscape(original: String, revised: String) -> Image:
	var file_name := landscape_folder + revised if use_prolog_background else original
	return GAME_ART.read_image(WORK + file_name)


func play_route(_stage: Node2D, saka: Node2D, camera: Camera2D, sky: Sprite2D, surf: AudioStreamPlayer) -> void:
	await create_timer(0.65).timeout
	while saka.position.x < saka.right_limit:
		saka.advance(1.0, 1.0 / 24.0)
		update_view(saka.position.x, camera, sky, surf)
		await process_frame
	saka.advance(0.0, 0.0)
	await create_timer(1.0).timeout


func update_view(player_x: float, camera: Camera2D, sky: Sprite2D, surf: AudioStreamPlayer, focus_x := 0.0, focus_amount := 0.0) -> void:
	var zoom := lerpf(1.0, 1.19, focus_amount)
	var half_width := VIEW_SIZE.x * 0.5 / zoom
	var focused_y := WALK_FLOOR + (VIEW_SIZE.y * 0.5 - 606.0) / 1.19
	camera.zoom = Vector2.ONE * zoom
	camera.position = Vector2(
		clampf(lerpf(player_x + 140.0, focus_x, focus_amount), half_width, map_width - half_width),
		lerpf(VIEW_SIZE.y * 0.5, focused_y, focus_amount)
	)
	camera.force_update_scroll()
	move_sky(sky, camera)
	surf.volume_db = lerpf(-14.0, -29.0, smoothstep(700.0, 2350.0, player_x))


func move_sky(sky: Sprite2D, camera: Camera2D) -> void:
	sky.position.x = -maxf(camera.position.x - VIEW_SIZE.x * 0.5, 0.0) * 0.06
	var sky_parallax := 0.14 if use_prolog_background else 0.62
	sky.position.y = -(camera.position.y - VIEW_SIZE.y * 0.5) * sky_parallax


func place_near_palm(stage: Node2D, village: Image) -> void:
	var root_shadow := Polygon2D.new()
	root_shadow.position = Vector2(1782.0, 760.0)
	root_shadow.color = Color(0.10, 0.28, 0.18, 0.32)
	root_shadow.polygon = PackedVector2Array([
		Vector2(-39, 5), Vector2(-28, 1), Vector2(-8, 1), Vector2(0, -5),
		Vector2(31, -5), Vector2(40, 0), Vector2(20, 0), Vector2(16, 7), Vector2(-30, 7)
	])
	stage.add_child(root_shadow)
	var palm := Sprite2D.new()
	palm.name = "PalemDekatJalur"
	var art := village.get_region(Rect2i(768, 312, 108, 114))
	palm.texture = ImageTexture.create_from_image(art)
	palm.offset.y = -art.get_height() * 0.5
	palm.scale = Vector2.ONE * palm_height / art.get_height()
	palm.position = Vector2(1795.0, 763.0)
	var shader := Shader.new()
	shader.code = PALM_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	palm.material = material
	stage.add_child(palm)


func place_prop(parent: Node2D, material: ShaderMaterial, prop_name: String, feet: Vector2, height: float) -> void:
	var path: String = prop_texture_paths.get(prop_name, props_folder + prop_name + ".png" if props_folder.begins_with("res://") else WORK + props_folder + prop_name + ".png")
	var baked_art := prop_texture_paths.has(prop_name)
	var art := GAME_ART.read_image(path)
	if prop_source_regions.has(prop_name):
		art = art.get_region(prop_source_regions[prop_name])
	elif trim_prop_margins:
		art = art.get_region(art.get_used_rect())
	var prop := Sprite2D.new()
	prop.name = prop_name
	prop.texture = ImageTexture.create_from_image(art)
	prop.material = null if baked_art else material
	prop.offset.y = -art.get_height() * 0.5
	prop.scale = Vector2.ONE * height / art.get_height()
	if preserve_art_proportions and not baked_art and not native_pixel_props.has(prop_name):
		var shader := Shader.new()
		shader.code = PROP_PIXEL_SHADER
		var pixel_material := ShaderMaterial.new()
		pixel_material.shader = shader
		pixel_material.set_shader_parameter("display_size", Vector2(art.get_size()) * prop.scale)
		pixel_material.set_shader_parameter("outline_width", prop_outline_width)
		prop.material = pixel_material
	prop.position = feet
	parent.add_child(prop)
