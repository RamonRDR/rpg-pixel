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
		_fechar()


func _fechar() -> void:
	get_tree().paused = false
	fechada.emit()
	queue_free()
