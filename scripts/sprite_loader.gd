class_name SpriteLoader
## Monta SpriteFrames a partir de <pasta>/<nome>.json (gerado por tools/pixellab_import.py).
## Cada animação vira "<anim>_<direcao>", ex.: "walk_south-east".

const DIRECTIONS := ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]

static var _cache := {}


## Devolve {frames: SpriteFrames, offsets: {anim: Vector2}}.
static func load_character(folder: String) -> Dictionary:
	if _cache.has(folder):
		return _cache[folder]
	var file := FileAccess.open(folder.path_join(folder.get_file() + ".json"), FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var offsets := {}
	for anim in data["animations"]:
		var a: Dictionary = data["animations"][anim]
		var sheet: Texture2D = load(folder.path_join(a["sheet"]))
		var size := Vector2(a["frame_size"][0], a["frame_size"][1])
		var rows: Array = a["rows"]
		for row in rows.size():
			var dir: String = rows[row]
			var name := "%s_%s" % [anim, dir]
			frames.add_animation(name)
			frames.set_animation_speed(name, a["fps"])
			frames.set_animation_loop(name, a["loop"])
			for col in int(a["frames"][dir]):
				var tex := AtlasTexture.new()
				tex.atlas = sheet
				tex.region = Rect2(Vector2(col, row) * size, size)
				frames.add_frame(name, tex)
		# o sprite é centralizado; este deslocamento põe os pés na origem do nó
		offsets[anim] = size / 2.0 - Vector2(a["pivot"][0], a["pivot"][1])
	var result := {"frames": frames, "offsets": offsets}
	_cache[folder] = result
	return result


## Vetor unitário de uma das 8 direções.
static func vector_from_direction(dir: String) -> Vector2:
	var deg := {"east": 0, "south-east": 45, "south": 90, "south-west": 135,
		"west": 180, "north-west": -135, "north": -90, "north-east": -45}
	return Vector2.RIGHT.rotated(deg_to_rad(deg[dir]))


## Direção (das 8) mais próxima de um vetor. Godot tem y para baixo: 90° = sul.
static func direction_from_vector(v: Vector2) -> String:
	var i := wrapi(roundi(rad_to_deg(v.angle()) / 45.0), 0, 8)
	return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][i]
