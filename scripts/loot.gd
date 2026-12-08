class_name Loot
extends Node2D
## Item caído no chão (moedas ou item da mochila). Salta ao cair, flutua e brilha.
## O jogador coleta clicando nele, perto o bastante (sem ímã por enquanto).

const ALCANCE := 70.0  ## distância máxima do herói para coletar
const RAIO_CLIQUE := 10.0

var id := ""  ## "" = moedas
var qtd := 1
var _spr := Sprite2D.new()
var _t := randf() * TAU


## Solta o loot de um inimigo derrotado (só depois que o herói ganhou a mochila).
static func soltar(pai: Node, pos: Vector2, tabela: Dictionary) -> void:
	if not Game.tem_mochila:
		return
	var m := randi_range(int(tabela.get("moedas_min", 1)), int(tabela.get("moedas_max", 3)))
	if m > 0:
		_criar(pai, pos, "", m)
	for it in tabela.get("itens", []):
		if randf() < float(it["chance"]):
			_criar(pai, pos, it["id"], 1)


static func _criar(pai: Node, pos: Vector2, item_id: String, n: int) -> void:
	var l := Loot.new()
	l.id = item_id
	l.qtd = n
	l.global_position = pos
	pai.add_child(l)
	l._saltar(pos + Vector2(randf_range(-22, 22), randf_range(-10, 14)))


func _ready() -> void:
	add_to_group("loot")
	z_index = 1
	_spr.texture = load("res://assets/ui/mochila/moedas_chao.png") if id == "" else load(Game.item(id)["icone"])
	if id != "":
		_spr.scale = Vector2(0.6, 0.6)
	_spr.offset.y = -6
	add_child(_spr)


func _saltar(destino: Vector2) -> void:
	var tw := create_tween()
	tw.tween_property(self, "global_position:x", destino.x, 0.45)
	tw.parallel().tween_property(self, "global_position:y", destino.y, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var tw2 := create_tween()
	tw2.tween_property(_spr, "position:y", -16.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw2.tween_property(_spr, "position:y", 0.0, 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _process(delta: float) -> void:
	_t += delta * 3.0
	_spr.modulate = Color.WHITE * (1.0 + 0.35 * maxf(sin(_t), 0.0))
	_spr.modulate.a = 1.0


func perto_do_mouse(m: Vector2) -> bool:
	return global_position.distance_to(m + Vector2(0, 6)) <= RAIO_CLIQUE


## Coleta se o herói estiver perto; devolve true se o clique foi "gasto" no loot.
func coletar(heroi: Node2D) -> bool:
	if heroi.global_position.distance_to(global_position) > ALCANCE:
		Loot.aviso(get_parent(), global_position, "Longe demais", Color(1, 0.6, 0.5))
		return true
	var txt := ""
	if id == "":
		Game.moedas += qtd
		txt = "+%d moedas" % qtd
	else:
		if not Game.guardar(id, qtd):
			Loot.aviso(get_parent(), global_position, "Mochila cheia", Color(1, 0.6, 0.5))
			return true
		txt = Game.item(id)["nome"]
	Loot.aviso(get_parent(), global_position, txt, Color("ffe08a"))
	queue_free()
	return true


## Texto curto que sobe e some (ex.: "+3 moedas").
static func aviso(pai: Node, pos: Vector2, t: String, cor: Color) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", load("res://assets/fonts/PixelOperator-Bold.ttf"))
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_constant_override("outline_size", 2)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.z_index = 50
	pai.add_child(l)
	l.reset_size()
	l.global_position = (pos + Vector2(-l.size.x / 2.0, -30)).round()
	var tw := l.create_tween()
	tw.tween_property(l, "global_position:y", l.global_position.y - 18, 0.9)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.4)
	tw.tween_callback(l.queue_free)
