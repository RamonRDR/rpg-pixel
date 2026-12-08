class_name Hud
extends CanvasLayer
## HUD do jogo (mock-up aprovado em 03/12/2026), na tela de 640x360:
## esfera de vida (esq.), esfera de recurso (dir.) com a fúria no aro pequeno,
## barra central com 2 slots do mouse, atalhos 1-4 e poções Q/E, e barra de XP.
## A recarga é desenhada em código: ícone escurecido + varredura no sentido horário.

const DIR := "res://assets/ui/hud/"
## Líquido das esferas: superfície em onda que se mexe, faixa de brilho na borda, corrente leve
## por dentro e bolhas subindo. Tudo em pixels inteiros da textura (não borra).
## fill = nível mostrado (já suavizado pelo código); slosh = quanto a superfície balança (0..1).
const LIQUID_SHADER := """
shader_type canvas_item;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float slosh = 0.0;
uniform float radius = 0.5;
uniform vec3 tint = vec3(1.0);
uniform float recolor = 0.0;
void fragment() {
	vec2 tp = TEXTURE_PIXEL_SIZE;
	vec2 p = floor(UV / tp);
	float w = 1.0 / tp.x;
	float h = 1.0 / tp.y;
	vec2 uv = (p + 0.5) * tp;
	float onda = sin(p.x * 0.32 + TIME * 2.2) * (0.6 + slosh * 2.6) + sin(p.x * 0.71 - TIME * 3.3) * 0.5 * (1.0 + slosh * 2.0);
	float sup = floor((1.0 - fill) * h + onda + 0.5);
	if (fill <= 0.001) { sup = h + 4.0; }
	if (fill >= 0.999) { sup = -4.0; }
	float corr = floor(sin(TIME * 0.9 + p.y * 0.18) * 1.2 + 0.5);
	vec4 c = texture(TEXTURE, uv + vec2(corr * tp.x, 0.0));
	if (p.y < sup || distance(uv, vec2(0.5)) > radius) { c.a = 0.0; }
	if (p.y < sup + 1.0) { c.rgb = mix(c.rgb, vec3(1.0, 0.95, 0.85), 0.45); }
	else if (p.y < sup + 2.0) { c.rgb = mix(c.rgb, vec3(1.0), 0.15); }
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float bx = floor(fract(sin(fi * 12.9898) * 43758.5) * w * 0.6 + w * 0.2);
		float ciclo = fract(TIME * (0.18 + fi * 0.04) + fi * 0.27);
		float by = floor(h - ciclo * h);
		if (p.y > sup + 2.0 && abs(p.x - bx - floor(sin(TIME * 2.0 + fi) + 0.5)) < 0.5 && abs(p.y - by) < 0.5) {
			c.rgb = mix(c.rgb, vec3(1.0), 0.55);
		}
	}
	float lum = dot(c.rgb, vec3(0.3, 0.45, 0.25));
	c.rgb = mix(c.rgb, clamp(vec3(lum) * tint * 2.2, 0.0, 1.0), recolor);
	COLOR = c;
}
"""
## material -> [nível mostrado, nível alvo, balanço]
var _niveis := {}

const BAR_POS := Vector2(135, 290)
const LIFE_POS := Vector2(35, 273)
const RES_POS := Vector2(498, 273)
const XP_POS := Vector2(198, 346)
## Áreas internas dos slots, relativas à barra central.
const SLOTS := {
	"mouse_esq": Rect2(40, 5, 34, 35), "mouse_dir": Rect2(85, 5, 34, 35),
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


var _moedas_lbl: Label
var _moedas_ic: TextureRect


## Contador de moedas no canto superior direito (aparece depois de ganhar a mochila).
func _criar_moedas() -> void:
	_moedas_ic = TextureRect.new()
	_moedas_ic.texture = load("res://assets/ui/mochila/moedas_hud.png")
	_moedas_ic.position = Vector2(560, 116)
	add_child(_moedas_ic)
	_moedas_lbl = Label.new()
	_moedas_lbl.add_theme_font_override("font", load("res://assets/fonts/PixelOperator-Bold.ttf"))
	_moedas_lbl.add_theme_font_size_override("font_size", 16)
	_moedas_lbl.add_theme_color_override("font_color", Color("ffe08a"))
	_moedas_lbl.add_theme_constant_override("outline_size", 2)
	_moedas_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_moedas_lbl.position = Vector2(575, 110)
	_moedas_lbl.size = Vector2(48, 18)
	add_child(_moedas_lbl)


func _ready() -> void:
	_criar_moedas()
	Game.garantir_teclas()
	if "--mochila" in OS.get_cmdline_user_args() and Game.mochila.is_empty():  # teste: mochila com itens
		for id in ["pocao_vida_pequena", "pocao_vida_media", "pocao_vida_grande", "pocao_mana_pequena", "pocao_mana_media", "pocao_mana_grande"]:
			Game.guardar(id, randi_range(1, 4))
		Game.moedas = 37
	if "--mochila" in OS.get_cmdline_user_args():
		Game.tem_mochila = true
	if "--cards" in OS.get_cmdline_user_args():  # teste: mostra os dois cards de aviso
		(func():
			await get_tree().create_timer(1.0).timeout
			Game.skill_unlocked = false
			_on_level_up(3)).call()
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
	# mouses por cima do desenho da barra, com o botão de cada slot destacado em dourado
	_sprite(root, "mouse_esq", BAR_POS + Vector2(50, 35))
	_sprite(root, "mouse_dir", BAR_POS + Vector2(95, 35))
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


## Novo nível de uma esfera: o líquido desliza até lá e a superfície chacoalha conforme o tamanho da mudança.
func _nivel(m: ShaderMaterial, f: float) -> void:
	f = clampf(f, 0.0, 1.0)
	if not _niveis.has(m):
		_niveis[m] = [f, f, 0.0]
		m.set_shader_parameter("fill", f)
		return
	var n: Array = _niveis[m]
	if absf(f - n[1]) > 0.004:
		n[2] = minf(1.0, n[2] + absf(f - n[1]) * 4.0)
	n[1] = f


func _animar_liquidos(delta: float) -> void:
	for m in _niveis:
		var n: Array = _niveis[m]
		var dif: float = n[1] - n[0]
		# sobe enchendo (mais devagar) e desce escoando (mais rápido)
		n[0] += dif * minf(1.0, delta * (3.0 if dif > 0.0 else 5.0))
		n[2] *= exp(-delta * 1.8)
		m.set_shader_parameter("fill", n[0])
		m.set_shader_parameter("slosh", n[2])


func _process(delta: float) -> void:
	_moedas_ic.visible = Game.tem_mochila
	_moedas_lbl.visible = Game.tem_mochila
	_moedas_lbl.text = str(Game.moedas)
	_animar_liquidos(delta)
	if _player and is_instance_valid(_player):
		_update_skill_icons()
		_update_potion_icons()
		set_cooldown("mouse_esq", _player.cooldown_fraction())
		set_cooldown("mouse_dir", _player.skill_fraction() if Game.skill_unlocked else 0.0)
		if Game.skill2_unlocked:
			set_cooldown("1", _player.skill2_fraction())
		set_cooldown("Q", _player.potion_fraction("Q"))
		set_cooldown("E", _player.potion_fraction("E"))


func _on_xp(xp: int, next: int, level: int) -> void:
	set_xp(float(xp) / maxf(next, 1))
	_level_label.text = str(level)


func set_health(current: float, maximum: float) -> void:
	_nivel(_life_mat, current / maxf(maximum, 1.0))


const RESOURCE_TINT := {"raiva": Color(1.0, 0.45, 0.1), "energia": Color(1.0, 0.85, 0.2)}


func set_resource(current: float, maximum: float, kind := "mana") -> void:
	var tint: Color = RESOURCE_TINT.get(kind, Color.WHITE)
	_res_mat.set_shader_parameter("recolor", 1.0 if RESOURCE_TINT.has(kind) else 0.0)
	_res_mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	_nivel(_res_mat, current / maxf(maximum, 1.0))


func set_fury(current: float, maximum: float) -> void:
	_nivel(_fury_mat, current / maxf(maximum, 1.0))


func set_xp(fraction: float) -> void:
	_xp_clip.size.x = roundf(_xp_width * clampf(fraction, 0.0, 1.0))


## Ícones dos botões do mouse conforme a habilidade da classe atual (troca no Tab).
const SKILL_ICONS := {"spin": "guerreiro", "blast": "mago", "triple": "arqueiro"}
var _icon_class := ""


func _update_skill_icons() -> void:
	var cls: String = SKILL_ICONS.get(_player.skill.get("kind", ""), "")
	var key := cls + ("+" if Game.skill_unlocked else "") + ("2" if Game.skill2_unlocked else "")
	if key == _icon_class:
		return
	_icon_class = key
	if cls == "":
		set_icon("mouse_esq", null)
		set_icon("mouse_dir", null)
		set_icon("1", null)
		return
	set_icon("mouse_esq", load(DIR + "skills/%s_ataque.png" % cls))
	set_icon("mouse_dir", load(DIR + "skills/%s_skill.png" % cls) if Game.skill_unlocked else null)
	set_icon("1", load(DIR + "skills/%s_skill2.png" % cls) if Game.skill2_unlocked else null)


## Nível 2: pausa e apresenta a habilidade do botão direito; o ícone só entra na HUD após o OK.
func _on_level_up(level: int) -> void:
	if level >= Game.SKILL2_LEVEL and Game.skill_unlocked:
		await _liberar_skill2(level)
		return
	if level == Game.POINTS_FROM_LEVEL:
		var j3 := JanelaAviso.mostrar_pontos(self, level)
		await j3.fechada
	if Game.skill_unlocked or level < Game.SKILL_LEVEL or _player.skill.is_empty():
		return
	var sk: Dictionary = _player.skill
	var dano := int(round(_player.damage() * float(sk["mult"])))
	var txt_dano := str(dano)
	if sk.has("mult_max"):
		txt_dano = "%d a %d" % [dano, int(round(_player.damage() * float(sk["mult_max"])))]
	var cls: String = SKILL_ICONS.get(sk.get("kind", ""), "")
	var j := JanelaAviso.mostrar_habilidade(self, level, sk["name"], sk.get("desc", ""),
			load(DIR + "skills/%s_skill.png" % cls) if cls != "" else null,
			str(int(sk.get("cost", 0))), txt_dano, "%s s" % str(sk.get("cooldown", 0)))
	await j.fechada
	Game.skill_unlocked = true


## Nível 5: segunda habilidade na tecla 1.
func _liberar_skill2(level: int) -> void:
	if Game.skill2_unlocked or level < Game.SKILL2_LEVEL or _player.skill2.is_empty():
		return
	var sk: Dictionary = _player.skill2
	var icone_path := DIR + "skills/%s_skill2.png" % _classe_icone()
	var j := JanelaAviso.mostrar_habilidade(self, level, sk["name"], sk.get("desc", ""),
			load(icone_path) if ResourceLoader.exists(icone_path) else null,
			str(int(sk.get("cost", 0))), str(int(round(_player.damage() * float(sk["mult"])))),
			"%s s" % str(sk.get("cooldown", 0)), "na tecla %s" % Game.tecla("habilidade_2"))
	await j.fechada
	Game.skill2_unlocked = true
	_update_skill_icons()


func _classe_icone() -> String:
	return SKILL_ICONS.get(_player.skill_base.get("kind", ""), "")


## Teclas C (habilidades) e V (atributos): telas do personagem, com a ficha no meio.
func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("abrir_mochila") and Game.tem_mochila and _player and not get_tree().paused:
		get_viewport().set_input_as_handled()
		Mochila.alternar(self)
		return
	if (e.is_action_pressed("abrir_atributos") or e.is_action_pressed("abrir_habilidades")) and _player and not get_tree().paused:
		get_viewport().set_input_as_handled()
		TelaPersonagem.abrir(self, _player, "skill" if e.is_action_pressed("abrir_habilidades") else "attr")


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
const POTION_ICON := {"Q": "frasco_vermelha", "E": "frasco_azul"}
var _potion_full := {}  ## slot -> textura do frasco cheio (o ícone mostra o vazio enquanto recarrega)
var _potion_shown := {}
var _was_cooling := {"Q": false, "E": false}


func _update_potion_icons() -> void:
	for slot in POTION_ICON:
		var size: String = _player.potion_size[slot]
		var cooling: bool = _player.potion_cd[slot] > 0.0
		var estado := "%s_%s" % [size, cooling]
		if _potion_shown.get(slot, "") != estado:
			_potion_shown[slot] = estado
			var base: String = DIR + POTION_ICON[slot] + "_" + size
			_potion_full[slot] = load(base + ".png")
			# recarregando: frasco vazio no fundo e o líquido sobe por cima (_draw_potion_fill)
			set_icon(slot, load(base + "_vazio.png") if cooling else _potion_full[slot])
		if cooling:
			_icons[slot].modulate = Color.WHITE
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
	for slot in _labels:  # no controle, Q/E viram LB/RB: por ora só some a letra do teclado
		_labels[slot].visible = not (pad and slot in PAD_NAMES)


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
	var tex: Texture2D = _potion_full.get(slot)
	if tex == null:
		return
	var ts := tex.get_size()
	var origin := (icon.position + (icon.size - ts) / 2.0).floor()
	var cut := roundf(ts.y * f)
	if cut >= ts.y:
		return
	var src := Rect2(0, cut, ts.x, ts.y - cut)
	_cd_layer.draw_texture_rect_region(tex, Rect2(origin + src.position, src.size), src)


## Letras das teclas em pixel art (5×7) na faixa de madeira logo abaixo de cada slot.
## No controle (LB/RB) volta a usar texto, pois não há glifo desenhado para isso.
func _key_labels(root: Control) -> void:
	for slot in ["1", "2", "3", "4", "Q", "E"]:
		var r: Rect2 = SLOTS[slot]
		var t := TextureRect.new()
		t.texture = load("res://assets/ui/hud/teclas/%s.png" % slot)
		t.position = BAR_POS + Vector2(roundf(r.get_center().x - 2.5), 40)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_labels[slot] = t
		root.add_child(t)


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
