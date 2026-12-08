class_name Machadinha
extends Node2D
## Machadinha arremessada do Viking: voa girando até o alcance, atravessando os inimigos,
## e volta para a mão. Cada inimigo leva dano uma vez na ida e uma vez na volta.

const VELOCIDADE := 330.0
const RAIO_ACERTO := 16.0

var dono: Node2D
var direcao := Vector2.RIGHT
var alcance := 200.0
var dano := 10
var alvo: Node2D  ## inimigo travado: a machadinha o persegue na ida
var _andado := 0.0
var _voltando := false
var _acertados := {}
var _spr := Sprite2D.new()


func _ready() -> void:
	_spr.texture = load("res://assets/effects/machadinha.png")
	add_child(_spr)
	z_index = 2


func _physics_process(delta: float) -> void:
	_spr.rotation += 22.0 * delta
	if not _voltando:
		if alvo != null and is_instance_valid(alvo) and not alvo.is_dead():
			direcao = (Combat.body_center(alvo) - global_position).normalized()
			if _acertados.has(alvo):
				alvo = null
				_voltando = true
				_acertados.clear()
		var passo := direcao * VELOCIDADE * delta
		global_position += passo
		_andado += passo.length()
		if _andado >= alcance:
			_voltando = true
			_acertados.clear()
	else:
		if not is_instance_valid(dono):
			queue_free()
			return
		var alvo := dono.global_position + Vector2(0, -24)
		var d := alvo - global_position
		if d.length() < 12.0:
			queue_free()
			return
		global_position += d.normalized() * VELOCIDADE * 1.15 * delta
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_dead() or _acertados.has(e):
			continue
		if Combat.body_center(e).distance_to(global_position) <= RAIO_ACERTO:
			_acertados[e] = true
			e.take_damage(dano, (e.global_position - global_position).normalized())
