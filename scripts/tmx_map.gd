class_name TmxMap
extends Node2D
## Carrega um mapa do Tiled (.tmx ortogonal, camadas CSV) com:
## - camadas de tiles (desenhadas no fundo, na ordem do arquivo);
## - camada de objetos "objetos" (imagens, ordenadas pela base junto com os personagens);
## - camada "colisao" (retângulos viram paredes);
## - camada "pontos" (pontos nomeados, lidos com get_point()).

var ground := Node2D.new()  ## chão: fundo, tiles e sombras
var entities := Node2D.new()  ## objetos e personagens, ordenados pela base (y)
var points := {}
var exits := []  ## camada "saidas": [{destino, cena, rect}]
var groups := {}  ## camada -> [sprites], para ligar/desligar (ex.: "destruicao")
var size := Vector2.ZERO

var _tilesets := []  ## [{firstgid, columns, tw, th, texture | images{id: Texture2D}}]
var _lights := []  ## [PointLight2D, energia base, fase] — tremulam no _process

## luz por peça com fogo: nome da imagem -> [escala da luz, energia, deslocamento do fogo a partir do topo]
const FIRE_LIGHT := {
	"braseiro": [2.2, 1.0, 10], "tocha_frente": [1.5, 0.8, 10], "tocha_lado": [1.5, 0.8, 10],
	"tocha_lado_e": [1.5, 0.8, 10], "tocha_diag": [1.5, 0.8, 10], "tocha_diag_e": [1.5, 0.8, 10], "candelabro_mesa": [1.1, 0.6, 8],
	"candelabro_pe": [2.0, 1.1, 8], "candelabro_pe_e": [2.0, 1.1, 8],
}
static var _light_tex: Texture2D


func load_map(path: String) -> void:
	var dir := path.get_base_dir()
	var parser := XMLParser.new()
	parser.open(path)
	var layer_name := ""
	var group := ""
	var cur_obj := {}
	ground.z_index = -10
	add_child(ground)
	entities.y_sort_enabled = true
	add_child(entities)
	var walls := StaticBody2D.new()
	walls.collision_layer = 1
	add_child(walls)
	var tw := 32
	var th := 32
	var width := 0
	while parser.read() == OK:
		if parser.get_node_type() == XMLParser.NODE_ELEMENT:
			var n := parser.get_node_name()
			if n == "map":
				tw = int(parser.get_named_attribute_value("tilewidth"))
				th = int(parser.get_named_attribute_value("tileheight"))
				width = int(parser.get_named_attribute_value("width"))
				size = Vector2(width * tw, int(parser.get_named_attribute_value("height")) * th)
			elif n == "tileset":
				_load_tileset(dir, parser.get_named_attribute_value("source"), int(parser.get_named_attribute_value("firstgid")))
			elif n == "layer":
				layer_name = parser.get_named_attribute_value("name")
			elif n == "imagelayer":
				group = "imagelayer"
			elif n == "image" and group == "imagelayer":
				var bg := Sprite2D.new()
				bg.texture = load(dir.path_join(parser.get_named_attribute_value("source")))
				bg.centered = false
				ground.add_child(bg)
				group = ""
			elif n == "objectgroup":
				group = parser.get_named_attribute_value("name")
			elif n == "object":
				cur_obj = {}
				for i in parser.get_attribute_count():
					cur_obj[parser.get_attribute_name(i)] = parser.get_attribute_value(i)
				_handle_object(group, cur_obj, walls)
		elif parser.get_node_type() == XMLParser.NODE_TEXT and layer_name != "":
			var txt := parser.get_node_data().strip_edges()
			if txt.length() > 0:
				var vals := txt.replace("\n", "").split(",")
				for i in vals.size():
					var gid := int(vals[i])
					if gid > 0:
						var s := _tile_sprite(gid)
						if s:
							s.position = Vector2((i % width) * tw, (i / width) * th)
							ground.add_child(s)
				layer_name = ""


func set_group_visible(group: String, on: bool) -> void:
	for s in groups.get(group, []):
		s.visible = on


func get_point(name: String, fallback := Vector2.ZERO) -> Vector2:
	return points.get(name, fallback)


## Nome do objeto -> quantos px acima da base fica a linha de ordenação (y-sort).
const SORT_LIFT := {"castelo": 101.0}


func _handle_object(group: String, o: Dictionary, walls: StaticBody2D) -> void:
	var x := float(o.get("x", 0))
	var y := float(o.get("y", 0))
	if group == "colisao":
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(float(o.get("width", 0)), float(o.get("height", 0)))
		cs.shape = r
		cs.position = Vector2(x, y) + r.size / 2.0
		walls.add_child(cs)
	elif group == "pontos":
		points[o.get("name", "")] = Vector2(x, y)
	elif group == "saidas":
		exits.append({"destino": o.get("name", ""), "cena": o.get("type", o.get("class", "")),
				"rect": Rect2(x, y, float(o.get("width", 0)), float(o.get("height", 0)))})
	elif o.has("gid"):
		var tex := _object_texture(int(o["gid"]))
		if tex:
			var s = _fire_sprite(tex)
			if s == null:
				var sp := Sprite2D.new()
				sp.texture = tex
				s = sp
			s.centered = false
			# Tiled: y do objeto é a base. SORT_LIFT sobe o ponto de ordenação de peças com
			# chão andável na frente (escadaria do castelo): quem pisa nela fica por cima.
			var lift: float = SORT_LIFT.get(o.get("name", ""), 0.0)
			s.offset = Vector2(0, -tex.get_height() + lift)
			s.position = Vector2(x, y - lift)
			if group in ["sombras", "chao", "chao_obj"]:
				ground.add_child(s)  # no chão, sob personagens e objetos
			else:
				entities.add_child(s)
			if not groups.has(group):
				groups[group] = []
			groups[group].append(s)
			_add_light(tex, Vector2(x, y))


## Se existir "<imagem>_fogo.png" (quadros lado a lado), a peça vira animação.
func _fire_sprite(tex: Texture2D) -> AnimatedSprite2D:
	var strip_path := tex.resource_path.get_basename() + "_fogo.png"
	if not ResourceLoader.exists(strip_path):
		return null
	var strip: Texture2D = load(strip_path)
	var w := tex.get_width()
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", 9)
	for i in strip.get_width() / w:
		var at := AtlasTexture.new()
		at.atlas = strip
		at.region = Rect2(i * w, 0, w, tex.get_height())
		frames.add_frame("default", at)
	var a := AnimatedSprite2D.new()
	a.sprite_frames = frames
	a.play("default")
	a.frame = randi() % frames.get_frame_count("default")
	a.speed_scale = randf_range(0.85, 1.15)
	return a


func _add_light(tex: Texture2D, base: Vector2) -> void:
	var key := tex.resource_path.get_file().get_basename()
	if not FIRE_LIGHT.has(key):
		return
	var cfg: Array = FIRE_LIGHT[key]
	if _light_tex == null:
		var g := GradientTexture2D.new()
		g.width = 128
		g.height = 128
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		g.gradient = gr
		_light_tex = g
	var l := PointLight2D.new()
	l.texture = _light_tex
	l.texture_scale = cfg[0]
	l.energy = cfg[1]
	l.color = Color(1.0, 0.62, 0.3)
	l.position = base + Vector2(tex.get_width() / 2.0, -tex.get_height() + cfg[2])
	add_child(l)
	_lights.append([l, float(cfg[1]), randf() * 100.0])


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for e in _lights:
		var ph: float = e[2]
		e[0].energy = e[1] * (1.0 + 0.10 * sin(t * 7.0 + ph) + 0.06 * sin(t * 13.3 + ph * 2.0))


func _load_tileset(dir: String, source: String, firstgid: int) -> void:
	var p := XMLParser.new()
	var tsx := dir.path_join(source)
	p.open(tsx)
	var ts := {"firstgid": firstgid, "images": {}}
	var tile_id := -1
	while p.read() == OK:
		if p.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		var n := p.get_node_name()
		if n == "tileset":
			ts["tw"] = int(p.get_named_attribute_value("tilewidth"))
			ts["th"] = int(p.get_named_attribute_value("tileheight"))
			ts["columns"] = int(p.get_named_attribute_value("columns"))
		elif n == "tile":
			tile_id = int(p.get_named_attribute_value("id"))
		elif n == "image":
			var tex: Texture2D = load(tsx.get_base_dir().path_join(p.get_named_attribute_value("source")))
			if tile_id >= 0:
				ts["images"][tile_id] = tex
			else:
				ts["texture"] = tex
	_tilesets.append(ts)
	_tilesets.sort_custom(func(a, b): return a["firstgid"] < b["firstgid"])


func _find(gid: int) -> Dictionary:
	var best := {}
	for ts in _tilesets:
		if ts["firstgid"] <= gid:
			best = ts
	return best


func _tile_sprite(gid: int) -> Sprite2D:
	var ts := _find(gid)
	if not ts.has("texture"):
		return null
	var i := gid - int(ts["firstgid"])
	var at := AtlasTexture.new()
	at.atlas = ts["texture"]
	at.region = Rect2((i % int(ts["columns"])) * ts["tw"], (i / int(ts["columns"])) * ts["th"], ts["tw"], ts["th"])
	var s := Sprite2D.new()
	s.texture = at
	s.centered = false
	return s


func _object_texture(gid: int) -> Texture2D:
	var ts := _find(gid)
	return ts.get("images", {}).get(gid - int(ts.get("firstgid", 0)))
