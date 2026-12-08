class_name EfeitoFolha
extends AnimatedSprite2D
## Toca uma vez um efeito exportado do vfx_workbench do PixelLab (PNG + JSON com quadros e pivô).
## O pivô (ponto do chão) fica exatamente na posição pedida.

static var _cache := {}


static func tocar(pai: Node, base: String, pos: Vector2, fps := 18.0, z := 0) -> EfeitoFolha:
	if not _cache.has(base):
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
		var tex: Texture2D = load(base + ".png")
		var sf := SpriteFrames.new()
		sf.set_animation_loop("default", false)
		sf.set_animation_speed("default", fps)
		var pivo := Vector2.ZERO
		for q in info["frames"]:
			var a := AtlasTexture.new()
			a.atlas = tex
			var f: Dictionary = q["frame"]
			a.region = Rect2(f["x"], f["y"], f["w"], f["h"])
			sf.add_frame("default", a)
			pivo = Vector2(q["pivot"]["x"] * f["w"], q["pivot"]["y"] * f["h"])
		_cache[base] = [sf, pivo]
	var e := EfeitoFolha.new()
	e.sprite_frames = _cache[base][0]
	e.centered = false
	e.offset = -(_cache[base][1] as Vector2).round()
	e.global_position = pos
	e.z_index = z
	pai.add_child(e)
	e.animation_finished.connect(e.queue_free)
	e.play("default")
	return e
