extends RefCounted


static func read_image(path: String) -> Image:
	if FileAccess.file_exists(path):
		return Image.load_from_file(path)
	var texture := load(path) as Texture2D
	return texture.get_image() if texture != null else null
