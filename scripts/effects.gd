class_name Effects
## Efeitos visuais separados dos personagens (gerados no PixelLab):
## folha <nome>.png + <nome>.json (quadros e durações) em assets/effects.
## Imagens soltas (ex.: flecha.png, sem json) viram um quadro único.

const DIR := "res://assets/effects/"

static var _cache := {}


static func frames(name: String) -> SpriteFrames:
	if _cache.has(name):
		return _cache[name]
	var sf := SpriteFrames.new()
	var sheet: Texture2D = load(DIR + name + ".png")
	var json_path := DIR + name + ".json"
	if FileAccess.file_exists(json_path):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(json_path))
		var list: Array = data["frames"]
		var ms := 0.0
		for f in list:
			var r: Dictionary = f["frame"]
			var tex := AtlasTexture.new()
			tex.atlas = sheet
			tex.region = Rect2(r["x"], r["y"], r["w"], r["h"])
			sf.add_frame("default", tex)
			ms += float(f.get("duration", 80))
		sf.set_animation_speed("default", 1000.0 * list.size() / maxf(ms, 1.0))
	else:
		sf.add_frame("default", sheet)
	sf.set_animation_loop("default", false)
	_cache[name] = sf
	return sf


## Toca um efeito uma vez e some (rastro de golpe, impacto).
static func spawn(parent: Node, name: String, pos: Vector2, rotation := 0.0) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames(name)
	s.position = pos
	s.rotation = rotation
	s.z_index = 5
	s.animation_finished.connect(s.queue_free)
	parent.add_child(s)
	s.play("default")
	return s
