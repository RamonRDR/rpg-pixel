class_name JanelaAviso
extends CanvasLayer
## Janela de aviso que pausa o jogo (ex.: habilidade liberada no nível 2).
## Título, ícone opcional, texto e um botão OK (clique, Enter, Espaço ou A do controle).

signal fechada

var _painel := PanelContainer.new()


static func mostrar(pai: Node, titulo: String, texto: String, icone: Texture2D = null) -> JanelaAviso:
	var j := JanelaAviso.new()
	pai.add_child(j)
	j._montar(titulo, texto, icone)
	return j


## Card ilustrado (arte do ChatGPT): habilidade nova com custo, dano e recarga em caixas.
static func mostrar_habilidade(pai: Node, nivel: int, nome: String, desc: String, icone: Texture2D,
		custo: String, dano: String, recarga: String, onde := "no botão direito do mouse") -> JanelaAviso:
	var j := JanelaAviso.new()
	pai.add_child(j)
	var c := j._card("card_habilidade")
	if icone:
		var t := TextureRect.new()
		t.texture = icone
		t.position = Vector2(41, 36) - icone.get_size() / 2.0
		c.add_child(t)
	j._texto(c, nome, Rect2(74, 26, 300, 22), Color("ffe08a"))
	j._texto(c, "Nível %d! Nova habilidade %s. %s" % [nivel, onde, desc],
			Rect2(22, 61, 404, 54), Color(1, 0.95, 0.85), HORIZONTAL_ALIGNMENT_LEFT, true, true)
	j._texto(c, custo, Rect2(46, 124, 100, 24), Color("9fd3ff"))
	j._texto(c, dano, Rect2(190, 124, 98, 24), Color(1, 0.95, 0.85))
	j._texto(c, recarga, Rect2(332, 124, 98, 24), Color(1, 0.95, 0.85))
	j._ok(c, Rect2(162, 160, 124, 30))
	return j


## Card ilustrado: pontos de atributo (V) e de habilidade (C) liberados.
static func mostrar_pontos(pai: Node, nivel: int) -> JanelaAviso:
	var j := JanelaAviso.new()
	pai.add_child(j)
	var c := j._card("card_pontos")
	j._texto(c, "Pontos liberados", Rect2(74, 26, 300, 22), Color("ffe08a"))
	j._texto(c, "Nível %d! A cada nível: +1 ponto de cada." % nivel, Rect2(18, 59, 412, 22), Color(1, 0.95, 0.85))
	j._texto(c, Game.tecla("abrir_atributos"), Rect2(111, 104, 26, 26), Color("2a1a0e"), HORIZONTAL_ALIGNMENT_CENTER, false)
	j._texto(c, Game.tecla("abrir_habilidades"), Rect2(322, 105, 26, 26), Color("2a1a0e"), HORIZONTAL_ALIGNMENT_CENTER, false)
	j._texto(c, "+1 ponto", Rect2(140, 94, 80, 16), Color("ffe08a"))
	j._texto(c, "Abre os", Rect2(140, 110, 80, 16), Color(1, 0.95, 0.85))
	j._texto(c, "Atributos", Rect2(140, 126, 80, 16), Color(1, 0.95, 0.85))
	j._texto(c, "+1 ponto", Rect2(349, 94, 82, 16), Color("ffe08a"))
	j._texto(c, "Abre as", Rect2(349, 110, 82, 16), Color(1, 0.95, 0.85))
	j._texto(c, "Habilidades", Rect2(349, 126, 82, 16), Color(1, 0.95, 0.85))
	j._ok(c, Rect2(162, 162, 124, 28))
	return j


## Card ilustrado: o herói ganhou a mochila (Sir Bors, depois da batalha do pátio).
static func mostrar_mochila(pai: Node) -> JanelaAviso:
	var j := JanelaAviso.new()
	pai.add_child(j)
	var c := j._card("card_mochila")
	j._texto(c, "Nova: Mochila", Rect2(74, 26, 300, 22), Color("ffe08a"))
	j._texto(c, Game.tecla("abrir_mochila"), Rect2(39, 72, 26, 26), Color("2a1a0e"), HORIZONTAL_ALIGNMENT_CENTER, false)
	j._texto(c, "Abre a Mochila", Rect2(80, 66, 330, 18), Color("ffe08a"), HORIZONTAL_ALIGNMENT_LEFT)
	j._texto(c, "Guarde os itens e venda por moedas.", Rect2(80, 86, 330, 18), Color(1, 0.95, 0.85), HORIZONTAL_ALIGNMENT_LEFT)
	j._texto(c, "Inimigos deixam moedas e itens: clique.", Rect2(80, 130, 340, 20), Color(1, 0.95, 0.85), HORIZONTAL_ALIGNMENT_LEFT)
	j._ok(c, Rect2(162, 160, 124, 30))
	return j


func _card(nome: String) -> TextureRect:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.55)
	fundo.size = Vector2(640, 360)
	add_child(fundo)
	var c := TextureRect.new()
	c.texture = load("res://assets/ui/aviso/%s.png" % nome)
	c.position = ((Vector2(640, 360) - c.texture.get_size()) / 2.0).floor()
	add_child(c)
	get_tree().paused = true
	return c


func _texto(pai: Control, t: String, r: Rect2, cor: Color,
		alinh := HORIZONTAL_ALIGNMENT_CENTER, contorno := true, quebra := false) -> Label:
	var l := _label(t, load("res://assets/fonts/PixelOperator-Bold.ttf"), 16, cor)
	if not contorno:
		l.add_theme_constant_override("outline_size", 0)
	if quebra:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing", -2)
	l.clip_text = not quebra
	l.custom_minimum_size = r.size
	l.position = r.position
	l.size = r.size
	l.horizontal_alignment = alinh
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pai.add_child(l)
	return l


## OK de madeira desenhado no card: um recorte da própria arte vira o botão,
## que afunda e escurece ao ser apertado (mouse, Enter, Espaço ou A do controle).
func _ok(pai: TextureRect, r: Rect2) -> void:
	var area := r.grow_individual(6, 6, 6, 6)
	_botao = Control.new()
	_botao.position = area.position
	_botao.size = area.size
	_botao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(_botao)
	var arte := TextureRect.new()
	arte.texture = load(pai.texture.resource_path.replace("card_", "ok_apertado_"))
	arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arte.visible = false
	_botao.add_child(arte)
	_arte_apertada = arte
	_rotulo_ok = _texto(_botao, "OK", Rect2(Vector2(6, 6), r.size), Color("ffe08a"))
	_rotulo_ok.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = r.position
	b.size = r.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.button_down.connect(_apertar.bind(true))
	b.button_up.connect(_apertar.bind(false))
	b.pressed.connect(_confirmar)
	pai.add_child(b)


func _apertar(baixo: bool) -> void:
	if _botao == null:
		return
	_arte_apertada.visible = baixo
	_rotulo_ok.position.y = 6 + (1 if baixo else 0)
	_rotulo_ok.modulate = Color(0.8, 0.75, 0.6) if baixo else Color.WHITE


var _botao: Control
var _arte_apertada: TextureRect
var _rotulo_ok: Label
var _fechando := false


func _confirmar() -> void:
	if _fechando:
		return
	_fechando = true
	if _botao:
		_apertar(true)
		await get_tree().create_timer(0.12, true).timeout
		_apertar(false)
		await get_tree().create_timer(0.06, true).timeout
	_fechar()


func _montar(titulo: String, texto: String, icone: Texture2D) -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.55)
	fundo.size = Vector2(640, 360)
	add_child(fundo)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("1b2a4a")
	estilo.border_color = Color("d9a441")
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(3)
	estilo.set_content_margin_all(10)
	_painel.add_theme_stylebox_override("panel", estilo)
	_painel.custom_minimum_size = Vector2(440, 0)
	add_child(_painel)
	var fonte: Font = load("res://assets/fonts/PixelOperator-Bold.ttf")
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_painel.add_child(col)
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 8)
	col.add_child(topo)
	if icone:
		var t := TextureRect.new()
		t.texture = icone
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		topo.add_child(t)
	var tl := _label(titulo, fonte, 16, Color("ffe08a"))
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	topo.add_child(tl)
	# uma linha por parágrafo; fonte sempre no tamanho nativo (16) para não borrar
	for linha in texto.split("\n"):
		if linha.strip_edges() == "":
			continue
		var corpo := _label(linha, fonte, 16, Color(1, 0.95, 0.85))
		corpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		corpo.custom_minimum_size = Vector2(420, 0)
		col.add_child(corpo)
	var ok := Button.new()
	ok.text = "OK"
	ok.add_theme_font_override("font", fonte)
	ok.add_theme_font_size_override("font_size", 16)
	ok.custom_minimum_size = Vector2(70, 22)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(_fechar)
	col.add_child(ok)
	get_tree().paused = true
	await get_tree().process_frame
	_painel.position = ((Vector2(640, 360) - _painel.size) / 2.0).floor()


func _label(t: String, f: Font, tam: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_constant_override("outline_size", 2)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	return l


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_accept") or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_A):
		get_viewport().set_input_as_handled()
		_confirmar()


func _fechar() -> void:
	get_tree().paused = false
	fechada.emit()
	queue_free()
