class_name DialogueBox
extends CanvasLayer
## Caixa de diálogo azul de Lyonesse: texto à esquerda (letra por letra), retrato 3×4
## e nome à direita. Clique, Enter ou Espaço: completa a frase; de novo: avança.
## Uso: await dialogue.say("Rei Artos", "res://assets/portraits/rei_artos.png", "Bem-vindos...")

const FONT := preload("res://assets/fonts/PixelOperator.ttf")
const FONT_BOLD := preload("res://assets/fonts/PixelOperator-Bold.ttf")
const CHARS_PER_SEC := 45.0
const BOX := Rect2(16, 226, 608, 128)  ## na tela base 640×360

signal line_finished

var _root := Control.new()
var _text := Label.new()
var _name := Label.new()
var _portrait := TextureRect.new()
var _arrow := TextureRect.new()
var _typing := false
var _visible_chars := 0.0
var _blink := 0.0


func _ready() -> void:
	layer = 10
	_root.position = BOX.position
	_root.size = BOX.size
	_root.visible = false
	add_child(_root)
	_patch("dialogo_moldura", Rect2(Vector2.ZERO, BOX.size), 10)
	var text_rect := Rect2(10, 10, BOX.size.x - 20 - 72 - 6, BOX.size.y - 20)
	_patch("dialogo_texto", text_rect, 4)
	var por := Rect2(BOX.size.x - 10 - 72, 10, 72, 88)
	_patch("dialogo_retrato", por, 5)
	_portrait.position = por.position + Vector2(6, 4)
	_portrait.size = Vector2(60, 80)
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_portrait)
	var plate := Rect2(por.position.x, por.end.y + 2, 72, 18)
	_patch("dialogo_nome", plate, 4)
	_name.position = plate.position - Vector2(0, 2)  # 2 px acima: centraliza a caixa-alta na placa
	_name.size = plate.size
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.add_theme_font_override("font", FONT_BOLD)
	_name.add_theme_font_size_override("font_size", 16)
	_name.add_theme_color_override("font_color", Color(0.96, 0.8, 0.33))
	_root.add_child(_name)
	_text.position = text_rect.position + Vector2(9, 6)
	_text.size = text_rect.size - Vector2(18, 12)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_override("font", FONT)
	_text.add_theme_font_size_override("font_size", 16)
	_text.add_theme_constant_override("line_spacing", 2)
	_text.add_theme_color_override("font_color", Color(0.93, 0.93, 0.96))
	_root.add_child(_text)
	_arrow.texture = load("res://assets/ui/dialogo_seta.png")
	_arrow.position = text_rect.end - Vector2(14, 14)
	_arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_arrow)


func _patch(tex: String, r: Rect2, m: int) -> void:
	var p := NinePatchRect.new()
	p.texture = load("res://assets/ui/%s.png" % tex)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.position = r.position
	p.size = r.size
	p.patch_margin_left = m
	p.patch_margin_right = m
	p.patch_margin_top = m
	p.patch_margin_bottom = m
	_root.add_child(p)


## Mostra uma fala e espera o jogador avançar.
## auto > 0: fecha sozinha depois de "auto" segundos com a frase completa (falas rápidas).
func say(speaker: String, portrait: String, text: String, auto := 0.0) -> void:
	_name.text = speaker
	_portrait.texture = load(portrait) if portrait != "" else null
	_text.text = text
	_text.visible_characters = 0
	_visible_chars = 0.0
	_typing = true
	_arrow.visible = false
	_root.visible = true
	if auto > 0.0:
		while _typing:
			await get_tree().process_frame
		await get_tree().create_timer(auto).timeout
		return
	await line_finished


func close() -> void:
	_root.visible = false
	for b in _options:
		b.queue_free()
	_options.clear()


## Pergunta com opções (ex.: ["Sim", "Não"]); devolve o índice escolhido.
## Setas/A-D trocam a opção, Enter/Espaço confirma; clique escolhe direto.
var _options: Array = []
var _choice := 0
signal choice_made(index: int)


## Caixa compacta de pergunta (sem retrato), centralizada embaixo da tela.
const ASK_BOX := Rect2(110, 236, 420, 112)
var _ask_root: Control


func ask(_speaker: String, _portrait: String, text: String, options: Array) -> int:
	await get_tree().process_frame
	_ask_root = Control.new()
	_ask_root.position = ASK_BOX.position
	_ask_root.size = ASK_BOX.size
	add_child(_ask_root)
	var r := _root
	_root = _ask_root  # _patch desenha dentro da caixa compacta
	_patch("dialogo_moldura", Rect2(Vector2.ZERO, ASK_BOX.size), 10)
	_root = r
	var q := Label.new()
	q.text = text
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q.custom_minimum_size = Vector2(ASK_BOX.size.x - 40, 44)  # até 2 linhas
	q.add_theme_font_override("font", FONT)
	q.add_theme_font_size_override("font_size", 16)
	q.add_theme_color_override("font_color", Color(0.93, 0.93, 0.96))
	_ask_root.add_child(q)
	q.position = Vector2(20, 14)
	q.size = q.custom_minimum_size
	var bw := 76.0
	var gap := 16.0
	var total := options.size() * bw + (options.size() - 1) * gap
	for i in options.size():
		var b := Button.new()
		b.text = options[i]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", FONT_BOLD)
		b.add_theme_font_size_override("font_size", 16)
		b.position = Vector2((ASK_BOX.size.x - total) / 2 + i * (bw + gap), 68)
		b.size = Vector2(bw, 22)
		var bg := NinePatchRect.new()
		bg.texture = load("res://assets/ui/dialogo_nome.png")
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bg.patch_margin_left = 4; bg.patch_margin_right = 4; bg.patch_margin_top = 4; bg.patch_margin_bottom = 4
		bg.size = b.size
		bg.show_behind_parent = true
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bg)
		b.pressed.connect(func(): choice_made.emit(i))
		b.mouse_entered.connect(func(): _choice = i; _paint_options())
		_ask_root.add_child(b)
		_options.append(b)
	_choice = 0
	_paint_options()
	var res: int = await choice_made
	for o in _options:
		o.queue_free()
	_options.clear()
	_ask_root.queue_free()
	_ask_root = null
	return res


func _paint_options() -> void:
	for i in _options.size():
		var sel: bool = i == _choice
		_options[i].add_theme_color_override("font_color", Color(0.96, 0.8, 0.33) if sel else Color(0.6, 0.62, 0.7))
		_options[i].add_theme_color_override("font_hover_color", Color(0.96, 0.8, 0.33))
		_options[i].text = ("> " if sel else "") + _options[i].text.trim_prefix("> ")


func _process(delta: float) -> void:
	if not _root.visible:
		return
	if _typing:
		_visible_chars += CHARS_PER_SEC * delta
		_text.visible_characters = int(_visible_chars)
		if _text.visible_characters >= _text.get_total_character_count():
			_finish_typing()
	else:
		_blink += delta
		_arrow.visible = fmod(_blink, 0.8) < 0.5


func _finish_typing() -> void:
	_typing = false
	_text.visible_characters = -1
	_blink = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not _options.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D, KEY_TAB]:
				_choice = (_choice + 1) % _options.size()
				_paint_options()
				get_viewport().set_input_as_handled()
			elif event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				get_viewport().set_input_as_handled()
				choice_made.emit(_choice)
		return
	if not _root.visible:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]) \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if _typing:
		_finish_typing()
	else:
		line_finished.emit()
