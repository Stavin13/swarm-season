extends SceneTree
## Builds res://assets/tiles/tileset.tres from the Aseprite atlas.
## Run after re-exporting tileset.png: godot --headless --script res://tools/build_tileset.gd

const KINDS := {
	Vector2i(6, 0): "deco", Vector2i(7, 0): "deco",
	Vector2i(0, 3): "pad", Vector2i(1, 3): "spawn", Vector2i(2, 3): "base",
	Vector2i(3, 3): "deco", Vector2i(5, 3): "deco", Vector2i(7, 3): "deco",
}

func _init() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(16, 16)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "kind")
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/textures/tiles/tileset.png")
	src.texture_region_size = Vector2i(16, 16)
	ts.add_source(src, 0)
	for y in 4:
		for x in 8:
			var c := Vector2i(x, y)
			src.create_tile(c)
			var kind := "ground"
			if y == 1 or y == 2:
				kind = "lane"
			elif KINDS.has(c):
				kind = KINDS[c]
			src.get_tile_data(c, 0).set_custom_data("kind", kind)
	var err := ResourceSaver.save(ts, "res://assets/tiles/tileset.tres")
	print("tileset.tres err=", err)
	quit(err)
