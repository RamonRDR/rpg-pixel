class_name Mochila
extends CanvasLayer
## Tela da mochila (tecla I, configurável): grade 6×4, detalhe do item, vender e total de moedas.
## Arte do painel feita no ChatGPT; textos e ícones montados em código. Pausa o jogo.

const PAINEL := "res://assets/ui/mochila/painel.png"
const COLS := 6
const SLOT0 := Vector2(47, 119)  ## centro do primeiro espaço
const PASSO := Vector2(48, 44)
const SLOT_TAM := Vector2(42, 38)
const ABAS_X := [54, 113, 170, 227, 284]  ## centro de cada aba desenhada
const ABA_Y := 82
const COR_TEXTO := Color(1, 0.95, 0.85)
const COR_TITULO := Color("ffe08a")

static var _aberta: Mochila

var _fundo: TextureRect
var _sel := -1
var _icones: Array[TextureRect] = []
var _qtds: Array[Label] = []
var _moldura_sel: Panel
var _det_icone: TextureRect
var _det_nome: Label
var _det_desc: Label
var _det_valor: Label
var _total: Label
var _vender_arte: TextureRect
var _vender_rot: Label
var _fonte: Font = load("res://assets/fonts/PixelOperator-Bold.ttf")


static func alternar(pai: Node) -> void:
	if is_instance_valid(_aberta):
		_aberta.fechar()
		return
	_aberta = Mochila.new()
	pai.add_child(_aberta)


func _ready() -> void:
	layer = 19
	process_mode = Node.PROCESS_MODE_ALWAYS
	var escuro := ColorRect.new()
	escuro.color = Color(0, 0, 0, 0.55)
	escuro.size = Vector2(640, 360)
	add_child(escuro)
	_fundo = TextureRect.new()
	_fundo.texture = load(PAINEL)
	_fundo.position = ((Vector2(640, 360) - _fundo.texture.get_size()) / 2.0).floor()
	add_child(_fundo)
	_texto("Mochila", Rect2(150, 30, 240, 22), COR_TITULO)
	for k in ABAS_X.size():
		var ba := _botao(Rect2(ABAS_X[k] - 26, ABA_Y - 10, 52, 20))
		ba.pressed.connect(_aba.bind(k))
	_texto("1", Rect2(ABAS_X[0] - 26, ABA_Y - 10, 52, 20), COR_TITULO)
	# fechar (X desenhado na arte)
	var x_ap := TextureRect.new()
	x_ap.texture = load("res://assets/ui/mochila/x_apertado.png")
	x_ap.position = Vector2(457, 25)
	x_ap.visible = false
	x_ap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundo.add_child(x_ap)
	var x := _botao(Rect2(459, 27, 30, 30))
	x.button_down.connect(func(): x_ap.visible = true)
	x.button_up.connect(func(): x_ap.visible = false)
	x.pressed.connect(func():
		x_ap.visible = true
		await get_tree().create_timer(0.12, true).timeout
		fechar())
	# espaços da grade
	_moldura_sel = Panel.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(1, 0.88, 0.54, 0.12)
	estilo.border_color = COR_TITULO
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(3)
	_moldura_sel.add_theme_stylebox_override("panel", estilo)
	_moldura_sel.size = SLOT_TAM + Vector2(2, 2)
	_moldura_sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moldura_sel.visible = false
	_fundo.add_child(_moldura_sel)
	for i in Game.MOCHILA_ESPACOS:
		var c := _centro(i)
		var ic := TextureRect.new()
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.position = c - SLOT_TAM / 2.0
		ic.size = SLOT_TAM
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fundo.add_child(ic)
		_icones.append(ic)
		var q := _texto("", Rect2(c + Vector2(-4, 6), Vector2(24, 16)), COR_TEXTO, HORIZONTAL_ALIGNMENT_RIGHT)
		_qtds.append(q)
		var b := _botao(Rect2(c - SLOT_TAM / 2.0, SLOT_TAM))
		b.pressed.connect(_selecionar.bind(i))
	# detalhe
	_det_icone = TextureRect.new()
	_det_icone.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_det_icone.position = Vector2(386, 84)
	_det_icone.size = Vector2(54, 52)
	_fundo.add_child(_det_icone)
	_det_nome = _texto("", Rect2(336, 146, 152, 18), COR_TITULO)
	_det_desc = _texto("", Rect2(338, 166, 148, 54), COR_TEXTO, HORIZONTAL_ALIGNMENT_LEFT)
	_det_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_det_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_det_desc.add_theme_constant_override("line_spacing", -3)
	_det_valor = _texto("", Rect2(372, 225, 108, 20), COR_TITULO, HORIZONTAL_ALIGNMENT_LEFT)
	# vender: madeira desenhada; afunda ao apertar
	_vender_arte = TextureRect.new()
	_vender_arte.texture = load("res://assets/ui/mochila/vender_apertado.png")
	_vender_arte.position = Vector2(346, 262)
	_vender_arte.visible = false
	_fundo.add_child(_vender_arte)
	_vender_rot = _texto("Vender", Rect2(354, 270, 120, 26), COR_TITULO)
	var v := _botao(Rect2(354, 270, 120, 26))
	v.button_down.connect(_apertar_vender.bind(true))
	v.button_up.connect(_apertar_vender.bind(false))
	v.pressed.connect(_vender)
	_total = _texto("", Rect2(104, 281, 160, 20), COR_TITULO, HORIZONTAL_ALIGNMENT_LEFT)
	get_tree().paused = true
	_selecionar(0 if not Game.mochila.is_empty() else -1)


func _centro(i: int) -> Vector2:
	return (SLOT0 + Vector2(i % COLS, i / COLS) * PASSO).round()


func _atualizar() -> void:
	for i in Game.MOCHILA_ESPACOS:
		var tem := i < Game.mochila.size()
		var e: Dictionary = Game.mochila[i] if tem else {}
		_icones[i].texture = load(Game.item(e["id"])["icone"]) if tem else null
		_qtds[i].text = str(e["qtd"]) if tem and e["qtd"] > 1 else ""
	_total.text = "%d moedas" % Game.moedas
	var ok := _sel >= 0 and _sel < Game.mochila.size()
	_moldura_sel.visible = ok
	if ok:
		_moldura_sel.position = _centro(_sel) - _moldura_sel.size / 2.0
	var it: Dictionary = Game.item(Game.mochila[_sel]["id"]) if ok else {}
	_det_icone.texture = load(it["icone"]) if ok else null
	_det_nome.text = it.get("nome", "")
	_det_desc.text = it.get("desc", "Mochila vazia." if Game.mochila.is_empty() else "")
	_det_valor.text = "%d cada" % it["valor"] if ok else ""
	_vender_rot.modulate.a = 1.0 if ok else 0.4


## Abas 2 a 5 ainda trancadas: futuramente compradas com moedas ou ganhas em missões.
func _aba(k: int) -> void:
	if k < Game.abas_liberadas:
		return
	_sel = -1
	_atualizar()
	_det_nome.text = "Aba %d trancada" % (k + 1)
	_det_desc.text = "Libere com moedas ou completando missões."


func _selecionar(i: int) -> void:
	_sel = i
	_atualizar()


func _vender() -> void:
	if _sel < 0 or _sel >= Game.mochila.size():
		return
	Game.vender(_sel)
	if _sel >= Game.mochila.size():
		_sel = Game.mochila.size() - 1
	_atualizar()


func _apertar_vender(baixo: bool) -> void:
	_vender_arte.visible = baixo
	_vender_rot.position.y = 270 + (1 if baixo else 0)


func _botao(r: Rect2) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = r.position
	b.size = r.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_fundo.add_child(b)
	return b


func _texto(t: String, r: Rect2, cor: Color, alinh := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", _fonte)
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_constant_override("outline_size", 2)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.horizontal_alignment = alinh
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.custom_minimum_size = r.size
	l.position = r.position
	l.size = r.size
	_fundo.add_child(l)
	return l


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("abrir_mochila") or (e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		fechar()


func fechar() -> void:
	get_tree().paused = false
	_aberta = null
	queue_free()
