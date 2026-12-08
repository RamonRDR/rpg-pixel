class_name TelaPersonagem
extends CanvasLayer
## Telas do personagem, no estilo Diablo. Pausa o jogo.
##   V = painel de Atributos (esquerda)   C = Árvore de habilidades (direita)
## Com qualquer um aberto aparece a ficha no meio (personagem em idle + números atuais).
## Os dois podem ficar abertos juntos; V/C alternam cada um, Esc fecha tudo.
## Arte: mock-up limpo do ChatGPT recortado em painel_atributos / painel_habilidades / painel_ficha.
## As posições dos textos foram medidas no painel inteiro antigo (640×360); _off desloca para cada recorte.

const DIR := "res://assets/ui/tela_personagem/"
const ATTRS := [["forca", "Força", "dano"], ["destreza", "Destreza", "vel. de ataque"],
		["vitalidade", "Vitalidade", "vida"], ["velocidade", "Velocidade", "movimento"]]
const MODS := [["dano", "Dano"], ["alcance", "Alcance"], ["recarga", "Recarga"], ["custo", "Custo"]]
const CLASSE_DA_SKILL := {"spin": "guerreiro", "blast": "mago", "triple": "arqueiro"}
const CENTROS_ATTR := [121.5, 154.5, 185.5, 217.5]  ## no recorte painel_atributos
const LINHAS_MOD := [145, 176, 203, 230]
const NOS := {"III": Vector2(321, 114), "IIa": Vector2(290, 174), "IIb": Vector2(357, 174), "I": Vector2(321, 255)}
## Onde cada recorte fica na tela e quanto deslocar as coordenadas antigas.
const POS_ATTR := Vector2(-7, 32)
const POS_SKILL := Vector2(284, 32)
const OFF_SKILL := Vector2(50, -8)
const POS_FICHA := Vector2(177, 42)
const TEXTO := Color(1, 0.95, 0.85)
const AMARELO := Color("ffe08a")
const CINZA := Color(0.62, 0.62, 0.68)

static var _atual: TelaPersonagem

var player: Player
var ver_attr := false
var ver_skill := false
var _sel := "I"  ## nó da árvore selecionado
var _raiz := Control.new()
var _fonte: Font
var _fonte_fina: Font
var _off := Vector2.ZERO


## aba: "attr" (V) ou "skill" (C). Se a tela já está aberta, alterna o painel.
static func abrir(pai: Node, p: Player, aba: String) -> void:
	if is_instance_valid(_atual):
		_atual.alternar(aba)
		return
	var t := TelaPersonagem.new()
	t.player = p
	t.ver_attr = aba == "attr"
	t.ver_skill = aba == "skill"
	_atual = t
	pai.add_child(t)


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fonte = load("res://assets/fonts/PixelOperator-Bold.ttf")
	_fonte_fina = load("res://assets/fonts/PixelOperator.ttf")
	_raiz.size = Vector2(640, 360)
	add_child(_raiz)
	get_tree().paused = true
	_montar()


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.is_action_pressed("abrir_habilidades"):
		alternar("skill")
	elif e.is_action_pressed("abrir_atributos"):
		alternar("attr")
	elif e.keycode == KEY_ESCAPE:
		fechar()
	else:
		return
	get_viewport().set_input_as_handled()


func alternar(aba: String) -> void:
	if aba == "attr":
		ver_attr = not ver_attr
	else:
		ver_skill = not ver_skill
	if not ver_attr and not ver_skill:
		fechar()
	else:
		_montar()


func fechar() -> void:
	get_tree().paused = false
	_atual = null
	queue_free()


# ---------- montagem ----------

func _montar() -> void:
	for c in _raiz.get_children():
		c.queue_free()
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.45)
	fundo.size = Vector2(640, 360)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(fundo)
	_off = Vector2.ZERO
	_img("painel_ficha", POS_FICHA)
	if ver_attr:
		_off = Vector2.ZERO
		_img("painel_atributos", POS_ATTR)
		_off = POS_ATTR  # coordenadas locais do recorte (medidas na arte)
		_texto("ATRIBUTOS", Vector2(52, 25), AMARELO, 98, HORIZONTAL_ALIGNMENT_CENTER)
		_atributos()
	if ver_skill:
		_off = Vector2.ZERO
		_img("painel_habilidades", POS_SKILL)
		_off = OFF_SKILL
		_texto("ÁRVORE DE HABILIDADES", Vector2(303, 65), AMARELO, 161, HORIZONTAL_ALIGNMENT_CENTER, true)
		_img("fechar", Vector2(563, 42))
		var x := Button.new()
		x.flat = true
		x.position = Vector2(557, 37) + _off
		x.size = Vector2(26, 25)
		x.focus_mode = Control.FOCUS_NONE
		x.pressed.connect(fechar)
		_raiz.add_child(x)
		_arvore()
		_habilidade()
	_off = Vector2.ZERO
	_ficha()


func _classe() -> String:
	return CLASSE_DA_SKILL.get(player.skill_base.get("kind", ""), "guerreiro")


func _personagem() -> String:
	return String(player.CHARACTERS[player.character_index]).get_file()


# ---------- ficha do meio ----------

func _ficha() -> void:
	var o := POS_FICHA
	_texto(Game.nome_jogador.substr(0, Game.NOME_MAX).to_upper(), o + Vector2(16, 15), AMARELO, 79, HORIZONTAL_ALIGNMENT_CENTER)
	# personagem em idle no palco
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = player._sprite.sprite_frames
	spr.offset = player._offsets.get("idle", Vector2.ZERO)
	spr.position = o + Vector2(55, 112)
	spr.process_mode = Node.PROCESS_MODE_ALWAYS
	_raiz.add_child(spr)
	spr.play("idle_south")
	var sk := player.skill
	var linhas := [
		["attr_vitalidade_p", "Vida %d" % player.max_life, "Vida %d / %d" % [player.life, player.max_life]],
		["attr_forca_p", "Dano %d" % player.damage(), "Dano do ataque básico"],
		["attr_destreza_p", "Atq %.1f/s" % (1.0 / player.attack_interval()), "Ataques por segundo"],
		["attr_velocidade_p", "Mov %d" % roundi(player.speed * Game.attr_factor("velocidade")), "Velocidade de caminhada"],
		["gema_on_p", "Rec %.1fs" % float(sk.get("cooldown", 0.0)), "Recarga da habilidade"],
		["gema_on_p", "XP %d" % (Game.xp_to_next(Game.level) - Game.xp), "XP que falta para o nível %d" % (Game.level + 1)],
	]
	for i in linhas.size():
		var y := 142.5 + i * 16.3  # centro do quadradinho da linha (medido na arte)
		_img(linhas[i][0], o + Vector2(19, roundf(y - 5)))
		var l := _texto(linhas[i][1], o + Vector2(33, roundf(y - 8.5)), TEXTO, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
		l.tooltip_text = linhas[i][2]
		l.mouse_filter = Control.MOUSE_FILTER_STOP
	var barra := ColorRect.new()
	barra.color = Color("6fd0ff")
	barra.position = o + Vector2(14, 262)
	barra.size = Vector2(82.0 * Game.xp / maxf(1, Game.xp_to_next(Game.level)), 2)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(barra)


# ---------- atributos (V) ----------

func _atributos() -> void:
	var r := _img("res://assets/portraits/ficha/" + _personagem(), Vector2(34, 53))
	r.tooltip_text = player.stats.get("name", "")
	_texto(player.stats.get("name", ""), Vector2(85, 55), AMARELO, 81, HORIZONTAL_ALIGNMENT_CENTER)
	_texto("Nível %d" % Game.level, Vector2(102, 75), TEXTO, 47, HORIZONTAL_ALIGNMENT_CENTER, true)
	var livres := Game.attr_points()
	for i in ATTRS.size():
		var a: Array = ATTRS[i]
		var c: float = CENTROS_ATTR[i]  # centro vertical da linha
		var pts: int = Game.attrs[a[0]]
		var nome := _texto(a[1], Vector2(30, c - 8.5), TEXTO, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
		nome.tooltip_text = "+%d%% de %s por ponto (atual: +%d%%)" % [
				roundi(Game.ATTR_GAIN[a[0]] * 100), a[2], roundi(Game.ATTR_GAIN[a[0]] * pts * 100)]
		nome.mouse_filter = Control.MOUSE_FILTER_STOP
		var menos := _botao("menos", Vector2(100, c - 9), pts > 0)
		menos.pressed.connect(func():
			Game.attrs[a[0]] -= 1
			player.refresh_stats()
			_montar())
		_texto(str(pts), Vector2(120, c - 8.5), AMARELO, 26, HORIZONTAL_ALIGNMENT_CENTER)
		var b := _botao("mais", Vector2(152, c - 9), livres > 0)
		b.pressed.connect(func():
			Game.attrs[a[0]] += 1
			player.refresh_stats()
			_montar())
	_texto("Pontos: %d" % livres, Vector2(36, 242), AMARELO if livres > 0 else TEXTO, 129, HORIZONTAL_ALIGNMENT_CENTER)


# ---------- árvore (C) ----------

## Nós do andar II e III vindos do classes.json, por vaga.
func _nos_futuros() -> Dictionary:
	var vagas := {2: ["IIa", "IIb"], 3: ["III"]}
	var r := {}
	for n in player.stats.get("tree", []):
		var lista: Array = vagas.get(int(n["tier"]), [])
		if not lista.is_empty():
			r[lista.pop_front()] = n
	return r


func _arvore() -> void:
	# algarismos no meio das fitinhas (medidas na arte)
	_texto("I", Vector2(243, 242), AMARELO, 15, HORIZONTAL_ALIGNMENT_CENTER, true)
	_texto("II", Vector2(243, 167), AMARELO, 15, HORIZONTAL_ALIGNMENT_CENTER, true)
	_texto("III", Vector2(243, 108), AMARELO, 15, HORIZONTAL_ALIGNMENT_CENTER, true)
	var c: Vector2 = NOS["I"]
	# ícone preenche o círculo (42 px) e a caixa das gemas é desenhada por cima, escondendo a parte de baixo
	_img("skill_i_" + _classe(), Vector2(300, 236))
	_img("no_I_base", Vector2(274, 271))
	_no_clicavel("I", c, player.skill_base.get("name", ""))
	var ranks := Game.ranks_of(player.class_key)
	var total := 0
	for k in ranks:
		total += ranks[k]
	for g in Game.SKILL_MAX_RANK:
		_img("gema_on" if g < total else "gema_off", Vector2(291 + g * 12, 281))
	var futuros := _nos_futuros()
	for vaga in futuros:
		var n: Dictionary = futuros[vaga]
		var pos: Vector2 = NOS[vaga]
		if n.has("icon"):
			_img(n["icon"], pos - Vector2(19, 19)).modulate = Color(0.45, 0.45, 0.5)
		_img("cadeado", pos - Vector2(13, 13))
		_no_clicavel(vaga, pos, "%s (nível %d)" % [n["name"], int(n["level"])] if n["name"] != "?" else "Nível %d" % int(n["level"]))


func _no_clicavel(vaga: String, centro: Vector2, dica: String) -> void:
	var b := Button.new()
	b.flat = true
	b.position = centro - Vector2(21, 21) + _off
	b.size = Vector2(42, 42)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = dica
	b.pressed.connect(func():
		_sel = vaga
		_montar())
	_raiz.add_child(b)


func _no_aro(centro: Vector2) -> Control:
	var aro := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.border_color = AMARELO
	st.set_border_width_all(2)
	st.set_corner_radius_all(22)
	aro.add_theme_stylebox_override("panel", st)
	aro.position = centro - Vector2(23, 23) + _off
	aro.size = Vector2(46, 46)
	_raiz.add_child(aro)
	return aro


func _habilidade() -> void:
	if _sel != "I":
		var n: Dictionary = _nos_futuros().get(_sel, {})
		if n.has("icon"):
			_img(n["icon"], Vector2(413, 100)).modulate = Color(0.6, 0.6, 0.65)
		_texto(n.get("name", "?") if n.get("name", "?") != "?" else "Em breve", Vector2(460, 102), AMARELO, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
		_texto("No nível %d" % int(n.get("level", 0)), Vector2(460, 123), CINZA, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
		return
	var sk := player.skill
	if sk.is_empty():
		return
	_img("res://assets/ui/hud/skills/%s_skill" % _classe(), Vector2(415, 102))
	_texto(player.skill_base.get("name", ""), Vector2(460, 102), AMARELO, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
	var dano := int(round(player.damage() * float(sk["mult"])))
	var alc := "raio %d" % int(sk["radius"]) if sk.has("radius") else "alcance %d%%" % roundi(float(sk["range_mult"]) * 100)
	var resumo := _texto("Dano %d · %.1fs" % [dano, float(sk["cooldown"])] if Game.skill_unlocked else "No nível %d" % Game.SKILL_LEVEL,
			Vector2(460, 123), TEXTO if Game.skill_unlocked else CINZA, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
	resumo.tooltip_text = "Dano %d, %s, recarga %.1f s, custo %d" % [dano, alc, float(sk["cooldown"]), roundi(float(sk["cost"]))]
	resumo.mouse_filter = Control.MOUSE_FILTER_STOP
	var ranks := Game.ranks_of(player.class_key)
	var total := 0
	for k in ranks:
		total += ranks[k]
	var livres := Game.skill_points()
	for i in MODS.size():
		var m: Array = MODS[i]
		var y: float = LINHAS_MOD[i]
		var d: Array = Game.SKILL_MOD[m[0]]
		var nome := _texto(m[1], Vector2(414, y + 4), TEXTO, 0, HORIZONTAL_ALIGNMENT_LEFT, true)
		nome.tooltip_text = "%s%d%% por ponto, %s%d%% de %s" % ["+" if d[0] > 0 else "", roundi(d[0] * 100),
				"+" if d[1] > 0 else "", roundi(d[1] * 100), d[2]]
		nome.mouse_filter = Control.MOUSE_FILTER_STOP
		for g in Game.SKILL_MAX_RANK:
			_img("gema_on" if g < ranks[m[0]] else "gema_off", Vector2(474 + g * 9, y + 7))
		var menos := _botao("menos", Vector2(522, y + 4), ranks[m[0]] > 0)
		menos.pressed.connect(func():
			ranks[m[0]] -= 1
			player.refresh_skill()
			_montar())
		var mais := _botao("mais", Vector2(541, y + 4), Game.skill_unlocked and livres > 0 and total < Game.SKILL_MAX_RANK)
		mais.pressed.connect(func():
			ranks[m[0]] += 1
			player.refresh_skill()
			_montar())
	_texto("Pontos: %d" % livres, Vector2(419, 282), AMARELO if livres > 0 else TEXTO, 136, HORIZONTAL_ALIGNMENT_CENTER)


# ---------- peças ----------

func _img(nome: String, pos: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load((nome if nome.begins_with("res://") else DIR + nome) + ".png")
	t.position = pos + _off
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(t)
	return t


func _texto(t: String, pos: Vector2, cor: Color, largura := 0.0, alinh := HORIZONTAL_ALIGNMENT_LEFT, fina := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", _fonte_fina if fina else _fonte)
	l.add_theme_font_size_override("font_size", 16)  # tamanho nativo: nunca menor, senão borra
	l.add_theme_color_override("font_color", cor)
	l.add_theme_constant_override("outline_size", 2)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.position = pos + _off
	if largura > 0:
		l.size.x = largura
	l.horizontal_alignment = alinh
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(l)
	return l


## Botão da folha de peças: normal, desativado (cinza); clarea ao passar o mouse e escurece ao apertar.
func _botao(tipo: String, pos: Vector2, ativo: bool) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = load(DIR + tipo + ".png")
	b.texture_disabled = load(DIR + tipo + "_disabled.png")
	b.position = pos + _off
	b.disabled = not ativo
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_entered.connect(func(): if not b.disabled: b.modulate = Color(1.35, 1.35, 1.35))
	b.mouse_exited.connect(func(): b.modulate = Color.WHITE)
	b.button_down.connect(func(): b.modulate = Color(0.75, 0.75, 0.75))
	b.button_up.connect(func(): b.modulate = Color.WHITE)
	_raiz.add_child(b)
	return b
