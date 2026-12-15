extends RefCounted

static func regions(texture: Texture2D, columns: int, rows: int) -> Array[AtlasTexture]:
	var image := texture.get_image()
	var size := image.get_size()
	var result: Array[AtlasTexture] = []
	for row in rows:
		for column in columns:
			var cell_start := Vector2i(size.x * column / columns, size.y * row / rows)
			var cell_end := Vector2i(size.x * (column + 1) / columns, size.y * (row + 1) / rows)
			var cell := Rect2i(cell_start, cell_end - cell_start)
			var used := image.get_region(cell).get_used_rect()
			var entry := AtlasTexture.new()
			entry.atlas = texture
			entry.region = Rect2(Vector2(cell.position + used.position), Vector2(used.size))
			entry.filter_clip = true
			result.append(entry)
	return result

static func fit(texture: Texture2D, at: Vector2, size: Vector2) -> Rect2:
	var extent := texture.get_size()
	extent *= minf(size.x / extent.x, size.y / extent.y)
	return Rect2(at - extent * 0.5, extent)
