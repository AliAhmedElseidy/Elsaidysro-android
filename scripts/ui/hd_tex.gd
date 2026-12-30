extends RefCounted







const REV: = 3

static func wrap(t: Texture2D, factor: float) -> Texture2D:
	if t == null or factor >= 0.999:
		return t
	var img: = t.get_image()
	if img == null:
		return t
	var it: = ImageTexture.create_from_image(img)
	it.set_size_override(Vector2i(maxi(1, int(round(t.get_width() * factor))), maxi(1, int(round(t.get_height() * factor)))))
	return it
