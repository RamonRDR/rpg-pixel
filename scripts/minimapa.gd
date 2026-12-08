class_name Minimapa
extends CanvasLayer
## Minimapa no canto superior direito e mapa grande (tecla M, configurável).
## O mapa é desenhado ao vivo por um SubViewport que enxerga o mesmo mundo do jogo
## (mostra personagens também); uma névoa cobre o que o herói ainda não explorou.

const CELULA := 32.0  ## lado de cada célula da névoa, em px do mundo
const RAIO_VISTA := 7  ## células reveladas em volta do herói
const TAM_MINI := Vector2(81, 75)
const POS_MINI := Vector2(548, 26)  ## miolo da moldura (moldura em 539,4)
const POS_MOLDURA_GRANDE := Vector2(66, 4)
const MIOLO_GRANDE := Rect2(86, 96, 468, 236)  ## na tela
const AREA_GRANDE := Vector2(468, 236)  ## espaço do mapa grande na tela
const ESC_MINI := 1.0 / 3.0  ## escala do mundo no minimapa (o boneco usa a mesma, para ficar proporcional)
const SS := 4  ## supersampling: desenha 4x maior e reduz tirando a média (mapa nítido, sem chuvisco)
const CAMADA_HEROI := 2  ## o herói fica numa camada de desenho que o mapa não enxerga
const REDUZ := """
shader_type canvas_item;
uniform int ss = 4;
void fragment() {
	vec2 px = 1.0 / vec2(textureSize(TEXTURE, 0));
	vec4 soma = vec4(0.0);
	for (int y = 0; y < ss; y++)
		for (int x = 0; x < ss; x++)
			soma += texture(TEXTURE, UV + (vec2(float(x), float(y)) - float(ss - 1) * 0.5) * px);
	COLOR = soma / float(ss * ss);
}
"""

var mapa: Node  ## cena do mapa (mapa.gd): tem .map (TmxMap), .player e .place
var _vp := SubViewport.new()
var _cam := Camera2D.new()
var _vpm := SubViewport.new()  ## minimapa: só a região em volta do herói
var _camm := Camera2D.new()
var _boneco := TextureRect.new()
var _esc := 1.0
var _nevoa: Image
var _nevoa_tex: ImageTexture
var _mini := Control.new()
var _mini_mapa := TextureRect.new()
var _mini_nevoa := TextureRect.new()
var _grande: Control
var _t := 0.0


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.garantir_teclas()
	var tam: Vector2 = mapa.map.size
	_esc = minf(AREA_GRANDE.x / tam.x, AREA_GRANDE.y / tam.y)
	_esconder_heroi(mapa.player)
	_vp.size = (tam * _esc * SS).ceil()
	_cam.zoom = Vector2(_esc, _esc) * SS
	_cam.position = tam / 2.0
	_preparar(_vp, _cam)  ## mapa grande: só a seta marca o herói
	_vpm.size = (TAM_MINI * SS).ceil()
	_camm.zoom = Vector2(ESC_MINI, ESC_MINI) * SS
	_preparar(_vpm, _camm)
	# minimapa: o boneco do herói é desenhado à parte, na metade do tamanho e sem borrão
	_boneco.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boneco.stretch_mode = TextureRect.STRETCH_SCALE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = REDUZ
	mat.shader = sh
	mat.set_shader_parameter("ss", 3)
	_boneco.material = mat
	# névoa: uma célula por CELULA px; guardada por mapa em Game.explorado
	var chave: String = mapa.map_path
	var cels := Vector2i((tam / CELULA).ceil())
	if Game.explorado.has(chave):
		_nevoa = Game.explorado[chave]
	else:
		_nevoa = Image.create(cels.x, cels.y, false, Image.FORMAT_RGBA8)
		_nevoa.fill(Color(0.02, 0.03, 0.08, 1))
		Game.explorado[chave] = _nevoa
	_nevoa_tex = ImageTexture.create_from_image(_nevoa)
	# minimapa: recorte do mapa inteiro centrado no herói
	_mini.position = POS_MINI
	_mini.size = TAM_MINI
	_mini.clip_contents = true
	add_child(_mini)
	var fundo := ColorRect.new()
	fundo.color = Color(0.02, 0.03, 0.08)
	fundo.size = TAM_MINI
	_mini.add_child(fundo)
	_mini_mapa.texture = _vpm.get_texture()
	_reduzir(_mini_mapa, TAM_MINI)
	_mini.add_child(_mini_mapa)
	_mini_nevoa.texture = _nevoa_tex
	_mini_nevoa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mini_nevoa.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_mini_nevoa.size = tam * ESC_MINI
	_mini.add_child(_mini_nevoa)
	_mini.add_child(_boneco)
	var moldura := TextureRect.new()
	moldura.texture = load("res://assets/ui/mapa/moldura_mini.png")
	moldura.position = POS_MINI - Vector2(9, 22)
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(moldura)
	_mini.set_meta("moldura", moldura)
	_revelar()


func _process(delta: float) -> void:
	if not is_instance_valid(mapa.player):
		return
	_t += delta
	if _t >= 0.2:
		_t = 0.0
		_revelar()
	var p: Vector2 = mapa.player.global_position * _esc
	_camm.position = mapa.player.global_position
	var spr: AnimatedSprite2D = mapa.player._sprite
	var tex := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	if tex:
		_boneco.texture = tex
		_boneco.size = tex.get_size() * ESC_MINI
		_boneco.flip_h = spr.flip_h
		# alinha o pé do sprite (offset) com o centro do minimapa
		var pe: Vector2 = (spr.position + spr.offset + (Vector2.ZERO if not spr.centered else -tex.get_size() / 2.0)) * ESC_MINI
		_boneco.position = (TAM_MINI / 2.0 + pe).round()
	_mini_nevoa.position = TAM_MINI / 2.0 - mapa.player.global_position * ESC_MINI
	if _grande:
		_grande.get_node("Marcador").position = _grande.get_meta("origem") + p


func _preparar(vp: SubViewport, cam: Camera2D) -> void:
	vp.world_2d = get_viewport().world_2d
	vp.canvas_cull_mask = 1  ## não desenha a camada do herói
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.add_child(cam)
	add_child(vp)
	cam.make_current()


## Mostra a textura grande do SubViewport no tamanho de tela, tirando a média dos pixels.
func _reduzir(t: TextureRect, tam: Vector2) -> void:
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.size = tam
	t.set_deferred("size", tam)  ## o Godot volta ao tamanho da textura ao entrar na árvore
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = REDUZ
	mat.shader = sh
	mat.set_shader_parameter("ss", SS)
	t.material = mat


## O herói (e o que ele carrega) vai para outra camada: aparece só a seta no mapa.
func _esconder_heroi(n: Node) -> void:
	if n is CanvasItem:
		n.visibility_layer = 1 << (CAMADA_HEROI - 1)
	for c in n.get_children():
		_esconder_heroi(c)


## Revela as células em volta do herói (círculo de RAIO_VISTA células).
func _revelar() -> void:
	var c := Vector2i(mapa.player.global_position / CELULA)
	var mudou := false
	for y in range(c.y - RAIO_VISTA, c.y + RAIO_VISTA + 1):
		for x in range(c.x - RAIO_VISTA, c.x + RAIO_VISTA + 1):
			if x < 0 or y < 0 or x >= _nevoa.get_width() or y >= _nevoa.get_height():
				continue
			if Vector2(x - c.x, y - c.y).length() > RAIO_VISTA:
				continue
			if _nevoa.get_pixel(x, y).a > 0.0:
				_nevoa.set_pixel(x, y, Color(0, 0, 0, 0))
				mudou = true
	if mudou:
		_nevoa_tex.update(_nevoa)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("abrir_mapa"):
		if _grande:
			_fechar_grande()
		elif not get_tree().paused:
			_abrir_grande()
		get_viewport().set_input_as_handled()
	elif _grande and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		_fechar_grande()
		get_viewport().set_input_as_handled()


func _abrir_grande() -> void:
	_grande = Control.new()
	_grande.size = Vector2(640, 360)
	var escuro := ColorRect.new()
	escuro.color = Color(0, 0, 0, 0.75)
	escuro.size = _grande.size
	_grande.add_child(escuro)
	var fundo_m := ColorRect.new()
	fundo_m.color = Color(0.02, 0.03, 0.08)
	fundo_m.position = MIOLO_GRANDE.position
	fundo_m.size = MIOLO_GRANDE.size
	_grande.add_child(fundo_m)
	var tam_tela: Vector2 = mapa.map.size * _esc
	var origem := (MIOLO_GRANDE.position + (MIOLO_GRANDE.size - tam_tela) / 2.0).floor()
	_grande.set_meta("origem", origem)
	var m := TextureRect.new()
	m.texture = _vp.get_texture()
	m.position = origem
	_reduzir(m, tam_tela)
	_grande.add_child(m)
	var n := TextureRect.new()
	n.texture = _nevoa_tex
	n.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	n.position = origem
	n.size = tam_tela
	_grande.add_child(n)
	var mk := Marcador.new()
	mk.name = "Marcador"
	_grande.add_child(mk)
	var titulo := Label.new()
	titulo.text = mapa.place
	titulo.add_theme_font_override("font", load("res://assets/fonts/PixelOperator-Bold.ttf"))
	titulo.add_theme_font_size_override("font_size", 16)
	titulo.add_theme_color_override("font_color", Color("ffe08a"))
	titulo.add_theme_constant_override("outline_size", 2)
	titulo.add_theme_color_override("font_outline_color", Color.BLACK)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var moldura := TextureRect.new()
	moldura.texture = load("res://assets/ui/mapa/moldura_grande.png")
	moldura.position = POS_MOLDURA_GRANDE
	_grande.add_child(moldura)
	titulo.position = Vector2(180, 52)
	titulo.size = Vector2(300, 18)
	_grande.add_child(titulo)
	var x_ap := TextureRect.new()
	x_ap.texture = load("res://assets/ui/mapa/x_apertado.png")
	x_ap.position = POS_MOLDURA_GRANDE + Vector2(449, 31)
	x_ap.visible = false
	x_ap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grande.add_child(x_ap)
	var x := Button.new()
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.position = Vector2(518, 38)
	x.size = Vector2(32, 32)
	x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	x.button_down.connect(func(): x_ap.visible = true)
	x.button_up.connect(func(): x_ap.visible = false)
	x.pressed.connect(func():
		x_ap.visible = true
		await get_tree().create_timer(0.12, true).timeout
		if _grande:
			_fechar_grande())
	_grande.add_child(x)
	add_child(_grande)
	_mini.visible = false
	_mini.get_meta("moldura").visible = false
	get_tree().paused = true


func _fechar_grande() -> void:
	_grande.queue_free()
	_grande = null
	_mini.visible = true
	_mini.get_meta("moldura").visible = true
	get_tree().paused = false


## Seta amarela do herói (aponta para onde ele olha) com contorno escuro.
class Marcador extends Node2D:
	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(0, -4), Vector2(3, 3), Vector2(0, 1), Vector2(-3, 3)])
		draw_colored_polygon(PackedVector2Array([Vector2(0, -6), Vector2(5, 5), Vector2(0, 3), Vector2(-5, 5)]), Color.BLACK)
		draw_colored_polygon(pts, Color("ffe08a"))
