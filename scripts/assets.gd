class_name Assets
## Carrega arte do Noru direto do disco (a pasta tem .gdignore para o editor não
## importar ~40 mil PNGs). Para exportar o jogo isso precisará mudar para recursos
## importados; para desenvolvimento local é o caminho mais leve.

const NORU := "res://assets/noru/"
const DIRS := ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]

static var _textures := {}
static var _sprites := {}


static func texture(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path]
	# Assets próprios (importados pelo Godot) entram como recurso normal.
	if ResourceLoader.exists(path):
		_textures[path] = load(path)
		return _textures[path]
	var img := Image.load_from_file(path)
	if img == null:
		push_error("Imagem não encontrada: " + path)
		return null
	var tex := ImageTexture.create_from_image(img)
	_textures[path] = tex
	return tex


static func json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("JSON não encontrado: " + path)
		return null
	return JSON.parse_string(f.get_as_text())


## Monta SpriteFrames a partir de <pasta>/<nome>.json (formato do pacote Noru).
## Animações ficam como "<anim>_<direcao>". Devolve {frames, meta}, onde
## meta[anim] = {offset: Vector2, dirs: Array, fps: float}.
static func character(folder: String) -> Dictionary:
	if _sprites.has(folder):
		return _sprites[folder]
	var data: Dictionary = json(folder + "/" + folder.get_file() + ".json")
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var meta := {}
	for anim in data["animacoes"]:
		var a: Dictionary = data["animacoes"][anim]
		var sheet := texture(folder + "/" + a["sheet"])
		var size := Vector2(a["tamanho_quadro"][0], a["tamanho_quadro"][1])
		var pivot := Vector2(a["pivo_sugerido"][0], a["pivo_sugerido"][1])
		var rows: Array = a["linhas"]
		for row in rows.size():
			var dir: String = rows[row]
			var name := "%s_%s" % [anim, dir]
			frames.add_animation(name)
			frames.set_animation_speed(name, float(a["fps"]))
			frames.set_animation_loop(name, anim in ["idle", "walking", "running", "defend_walk"])
			for col in int(a["quadros_por_direcao"][dir]):
				var at := AtlasTexture.new()
				at.atlas = sheet
				at.region = Rect2(Vector2(col, row) * size, size)
				frames.add_frame(name, at)
		# AnimatedSprite2D centraliza o quadro; o deslocamento põe o pivô (pés) na origem.
		meta[anim] = {"offset": size / 2.0 - pivot, "dirs": rows, "fps": float(a["fps"])}
	var result := {"frames": frames, "meta": meta}
	_sprites[folder] = result
	return result


## Converte um vetor em uma das 8 direções do pacote.
static func dir_from_vector(v: Vector2) -> String:
	# ângulo 0 = leste; Godot tem y para baixo, então 90° = sul
	var idx := wrapi(roundi(rad_to_deg(v.angle()) / 45.0), 0, 8)
	return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][idx]


static func vector_from_dir(dir: String) -> Vector2:
	var angles := {"east": 0, "south-east": 45, "south": 90, "south-west": 135,
		"west": 180, "north-west": -135, "north": -90, "north-east": -45}
	return Vector2.RIGHT.rotated(deg_to_rad(angles[dir]))
