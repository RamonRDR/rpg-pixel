class_name LifeBar
extends Node2D
## Barrinha de vida acima da cabeça (inimigos e aliados), desenhada em código:
## contorno escuro de 1 px, preenchimento na cor do time e um rastro claro que
## desce devagar mostrando o dano recém-levado. Some sozinha após HIDE_AFTER s sem dano.

const W := 24
const H := 3
const HIDE_AFTER := 4.0

var max_value := 1.0
var value := 1.0
var color := Color("c8323c")
var _trail := 1.0  ## valor do rastro claro (persegue value)
var _timer := 0.0


func _ready() -> void:
	visible = false
	z_index = 10


func set_value(v: float) -> void:
	value = clampf(v, 0.0, max_value)
	visible = value > 0.0
	_timer = HIDE_AFTER
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	if _trail > value:
		_trail = maxf(value, _trail - max_value * 0.6 * delta)
		queue_redraw()
	_timer -= delta
	if _timer <= 0.0:
		visible = false


func _draw() -> void:
	var x := -W / 2
	draw_rect(Rect2(x - 1, -1, W + 2, H + 2), Color("14101a"))  # contorno
	draw_rect(Rect2(x, 0, W, H), Color("3a2c34"))  # fundo vazio
	var tw := roundi(W * _trail / max_value)
	draw_rect(Rect2(x, 0, tw, H), Color("f2e6c8"))  # rastro do dano
	var fw := roundi(W * value / max_value)
	draw_rect(Rect2(x, 0, fw, H), color)
	draw_rect(Rect2(x, 0, fw, 1), color.lightened(0.35))  # brilho no topo
