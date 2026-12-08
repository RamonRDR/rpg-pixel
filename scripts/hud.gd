class_name Hud
extends CanvasLayer
## HUD do jogo (mock-up aprovado em 03/12/2026), na tela de 640x360:
## esfera de vida (esq.), esfera de recurso (dir.) com a fúria no aro pequeno,
## barra central com 2 slots do mouse, atalhos 1-4 e poções Q/E, e barra de XP.
## A recarga é desenhada em código: ícone escurecido + varredura no sentido horário.

const DIR := "res://assets/ui/hud/"
const LIQUID_SHADER := """
shader_type canvas_item;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float radius = 0.5;
uniform vec3 tint = vec3(1.0);
uniform float recolor = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (UV.y < 1.0 - fill || distance(UV, vec2(0.5)) > radius) {
		c.a = 0.0;
	}
	float lum = dot(c.rgb, vec3(0.3, 0.45, 0.25));
	c.rgb = mix(c.rgb, clamp(vec3(lum) * tint * 2.2, 0.0, 1.0), recolor);
	COLOR = c;
}
"""

const BAR_POS := Vector2(135, 290)
const LIFE_POS := Vector2(35, 273)
const RES_POS := Vector2(498, 273)
const XP_POS := Vector2(198, 346)
## Áreas internas dos slots, relativas à barra central.
const SLOTS := {
	"mouse_esq": Rect2(41, 5, 35, 35), "mouse_dir": Rect2(84, 5, 37, 35),
	"1": Rect2(141, 11, 26, 28), "2": Rect2(171, 11, 26, 28),
	"3": Rect2(201, 11, 26, 28), "4": Rect2(231, 11, 26, 28),
	"Q": Rect2(274, 11, 26, 28), "E": Rect2(303, 11, 26, 28),
}

var _life_mat: ShaderMaterial
var _res_mat: ShaderMaterial
var _fury_mat: ShaderMaterial
var _xp_clip: Control
var _xp_width := 0.0
var _cooldowns := {}  ## nome do slot -> fração restante (0 = pronto)
var _cd_layer: Control
var _icons := {}  ## nome do slot -> TextureRect
var _player: Player
var _level_label := Label.new()
var _labels := {}  ## slot -> Label
const PAD_NAMES := {"Q": "LB", "E": "RB"}  ## atalhos 1-4 ainda sem botão no controle


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.size = Vector2(640, 360)
	add_child(root)
	var shader := Shader.new()
	shader.code = LIQUID_SHADER
	# líquidos ficam atrás das molduras das esferas
	_life_mat = _liquid(root, shader, "liquido_vermelho", LIFE_POS + Vector2(40, 12), 0.5)
	_res_mat = _liquid(root, shader, "liquido_azul", RES_POS + Vector2(13, 12), 0.5)
	_fury_mat = _liquid(root, shader, "liquido_laranja", RES_POS + Vector2(65, 53) - Vector2(15.5, 15.5), 0.31)
	_sprite(root, "esfera_vida", LIFE_POS)
	_sprite(root, "esfera_recurso", RES_POS)
	_sprite(root, "barra_central", BAR_POS)
	for slot in SLOTS:
		var r: Rect2 = SLOTS[slot]
		var icon := TextureRect.new()
		icon.position = BAR_POS + r.position
		icon.size = r.size
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(icon)
		_icons[slot] = icon
	_cd_layer = Control.new()
	_cd_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_layer.size = Vector2(640, 360)
	_cd_layer.draw.connect(_draw_cooldowns)
	root.add_child(_cd_layer)
	_key_labels(root)
	# nível no aro pequeno da esfera da direita (fundo laranja cheio)
	_fury_mat.set_shader_parameter("fill", 1.0)
	_level_label.add_theme_font_override("font", load("res://assets/fonts/PixelOperator-Bold.ttf"))
	_level_label.add_theme_font_size_override("font_size", 16)
	_level_label.add_theme_constant_override("outline_size", 3)
	_level_label.add_theme_color_override("font_outline_color", Color(0.2, 0.08, 0))
	_level_label.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level_label.size = Vector2(20, 18)
	_level_label.position = RES_POS + Vector2(65, 53) - _level_label.size / 2 + Vector2(0, -1)
	_level_label.text = "1"
	root.add_child(_level_label)
	_sprite(root, "xp_moldura", XP_POS)
	_xp_clip = Control.new()
	_xp_clip.clip_contents = true
	_xp_clip.position = XP_POS + Vector2(6, 3)
	_xp_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_xp_clip)
	var xp := _sprite(_xp_clip, "xp_preench", Vector2.ZERO)
	_xp_width = xp.texture.get_width()
	_xp_clip.size = Vector2(0, xp.texture.get_height())


## Liga a HUD ao jogador: vida pelo sinal, recarga do ataque lida a cada quadro.
## Recurso da classe pelo sinal (cor da esfera muda: mana azul, raiva laranja, energia amarela).
func bind(p: Player) -> void:
	_player = p
	p.health_changed.connect(set_health)
	p.resource_changed.connect(set_resource)
	p.xp_changed.connect(_on_xp)
	p.leveled_up.connect(_on_level_up)
	_on_xp(Game.xp, Game.xp_to_next(Game.level), Game.level)
	set_health(p.life, p.max_life)
	set_resource(p.resource, p.max_resource, p.resource_kind)


func _process(_delta: float) -> void:
	if _player and is_instance_valid(_player):
		_update_skill_icons()
		_update_potion_icons()
		set_cooldown("mouse_esq", _player.cooldown_fraction())
		set_cooldown("mouse_dir", _player.skill_fraction() if Game.skill_unlocked else 0.0)
		set_cooldown("Q", _player.potion_fraction("Q"))
		set_cooldown("E", _player.potion_fraction("E"))


func _on_xp(xp: int, next: int, level: int) -> void:
	set_xp(float(xp) / maxf(next, 1))
	_level_label.text = str(level)


func set_health(current: float, maximum: float) -> void:
	_life_mat.set_shader_parameter("fill", clampf(current / maxf(maximum, 1.0), 0.0, 1.0))


const RESOURCE_TINT := {"raiva": Color(1.0, 0.45, 0.1), "energia": Color(1.0, 0.85, 0.2)}


func set_resource(current: float, maximum: float, kind := "mana") -> void:
	var tint: Color = RESOURCE_TINT.get(kind, Color.WHITE)
	_res_mat.set_shader_parameter("recolor", 1.0 if RESOURCE_TINT.has(kind) else 0.0)
	_res_mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	_res_mat.set_shader_parameter("fill", clampf(current / maxf(maximum, 1.0), 0.0, 1.0))


func set_fury(current: float, maximum: float) -> void:
	_fury_mat.set_shader_parameter("fill", clampf(current / maxf(maximum, 1.0), 0.0, 1.0))


func set_xp(fraction: float) -> void:
	_xp_clip.size.x = roundf(_xp_width * clampf(fraction, 0.0, 1.0))


## Ícones dos botões do mouse conforme a habilidade da classe atual (troca no Tab).
const SKILL_ICONS := {"spin": "guerreiro", "blast": "mago", "triple": "arqueiro"}
var _icon_class := ""


func _update_skill_icons() -> void:
	var cls: String = SKILL_ICONS.get(_player.skill.get("kind", ""), "")
	var key := cls + ("+" if Game.skill_unlocked else "")
	if key == _icon_class:
		return
	_icon_class = key
	if cls == "":
		set_icon("mouse_esq", null)
		set_icon("mouse_dir", null)
		return
	set_icon("mouse_esq", load(DIR + "skills/%s_ataque.png" % cls))
	set_icon("mouse_dir", load(DIR + "skills/%s_skill.png" % cls) if Game.skill_unlocked else null)


## Nível 2: pausa e apresenta a habilidade do botão direito; o ícone só entra na HUD após o OK.
func _on_level_up(level: int) -> void:
	if Game.skill_unlocked or level < Game.SKILL_LEVEL or _player.skill.is_empty():
		return
	var sk: Dictionary = _player.skill
	var dano := int(round(_player.damage() * float(sk["mult"])))
	var txt_dano := "%d por inimigo" % dano
	if sk.has("mult_max"):
		txt_dano = "%d a %d por inimigo (carregando)" % [dano, int(round(_player.damage() * float(sk["mult_max"])))]
	if sk.get("kind") == "triple":
		txt_dano = "%d por flecha" % dano
	var texto := "Nível %d! Nova habilidade no botão direito do mouse.\n%s\nCusto: %d de %s   ·   Dano: %s   ·   Recarga: %s s" % [
			level, sk.get("desc", ""), int(sk.get("cost", 0)), _player.resource_kind, txt_dano, str(sk.get("cooldown", 0))]
	var cls: String = SKILL_ICONS.get(sk.get("kind", ""), "")
	var j := JanelaAviso.mostrar(self, sk["name"], texto, load(DIR + "skills/%s_skill.png" % cls) if cls != "" else null)
	await j.fechada
	Game.skill_unlocked = true


## Dica temporária no alto da tela (ex.: controles ao começar a jogar).
func show_hint(text: String, secs := 6.0) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", load("res://assets/fonts/PixelOperator-Bold.ttf"))
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(640, 40)
	l.position = Vector2(0, 60)
	add_child(l)
	var t := create_tween()
	t.tween_interval(secs)
	t.tween_property(l, "modulate:a", 0.0, 0.8)
	t.tween_callback(l.queue_free)


## Ícone de cada poção conforme o tamanho equipado (média = arte original).
const POTION_ICON := {"Q": "pocao_vermelha", "E": "pocao_azul"}
var _potion_shown := {}
var _was_cooling := {"Q": false, "E": false}


func _update_potion_icons() -> void:
	for slot in POTION_ICON:
		var size: String = _player.potion_size[slot]
		if _potion_shown.get(slot, "") != size:
			_potion_shown[slot] = size
			var suf := "" if size == "media" else "_" + size
			set_icon(slot, load(DIR + POTION_ICON[slot] + suf + ".png"))
		# frasco escuro enquanto recarrega; brilho rápido quando enche
		var cooling: bool = _player.potion_cd[slot] > 0.0
		if cooling:
			_icons[slot].modulate = Color(0.25, 0.25, 0.3)
		elif _was_cooling[slot]:
			_icons[slot].modulate = Color(2.2, 2.2, 2.2)
			create_tween().tween_property(_icons[slot], "modulate", Color.WHITE, 0.35)
		_was_cooling[slot] = cooling


func set_icon(slot: String, tex: Texture2D) -> void:
	_icons[slot].texture = tex


## fraction = quanto da recarga ainda falta (1 = acabou de usar, 0 = pronto).
func set_cooldown(slot: String, fraction: float) -> void:
	_cooldowns[slot] = clampf(fraction, 0.0, 1.0)
	_cd_layer.queue_redraw()


## Troca os nomes das teclas quando o jogador usa o controle (e volta no teclado).
func _input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5)
	if not pad and not (event is InputEventKey or event is InputEventMouseButton):
		return
	for slot in _labels:
		_labels[slot].text = PAD_NAMES.get(slot, slot) if pad else slot


func _draw_cooldowns() -> void:
	for slot in _cooldowns:
		var f: float = _cooldowns[slot]
		if f <= 0.0:
			continue
		if slot in POTION_ICON:
			_draw_potion_fill(slot, f)
			continue
		var r: Rect2 = SLOTS[slot]
		r.position += BAR_POS
		# escurece o ícone e desenha a parte que falta como fatia (sentido horário a partir do topo)
		_cd_layer.draw_rect(r, Color(0, 0, 0, 0.5))
		var c := r.get_center()
		var rad := r.size.length() / 2.0
		var pts := PackedVector2Array([c])
		var start := -PI / 2.0 + TAU * (1.0 - f)
		var steps := 24
		for i in steps + 1:
			var a := start + TAU * f * i / steps
			pts.append(c + Vector2(cos(a), sin(a)) * rad)
		var clipped := Geometry2D.intersect_polygons(pts, PackedVector2Array([
				r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]))
		for poly in clipped:
			_cd_layer.draw_colored_polygon(poly, Color(0, 0, 0, 0.6))


## Poção recarregando: a parte de baixo do frasco aparece colorida e sobe até encher.
func _draw_potion_fill(slot: String, f: float) -> void:
	var icon: TextureRect = _icons[slot]
	var tex := icon.texture
	if tex == null:
		return
	var ts := tex.get_size()
	var origin := (icon.position + (icon.size - ts) / 2.0).floor()
	var cut := roundf(ts.y * f)
	if cut >= ts.y:
		return
	var src := Rect2(0, cut, ts.x, ts.y - cut)
	_cd_layer.draw_texture_rect_region(tex, Rect2(origin + src.position, src.size), src)


func _key_labels(root: Control) -> void:
	var font: Font = load("res://assets/fonts/PixelOperator-Bold.ttf")
	for slot in ["1", "2", "3", "4", "Q", "E"]:
		var r: Rect2 = SLOTS[slot]
		var l := Label.new()
		l.text = slot
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 8)
		l.add_theme_constant_override("outline_size", 2)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_color_override("font_color", Color(1, 0.93, 0.7))
		l.position = BAR_POS + (r.position + Vector2(2, -1) if slot in ["Q", "E"] else r.end - Vector2(7, 11))
		_labels[slot] = l
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(l)


func _sprite(parent: Node, name: String, pos: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(DIR + name + ".png")
	t.position = pos
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _liquid(parent: Node, shader: Shader, name: String, pos: Vector2, radius: float) -> ShaderMaterial:
	var t := _sprite(parent, name, pos)
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("radius", radius)
	t.material = m
	return m
