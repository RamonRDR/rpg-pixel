class_name Projectile
extends Node2D
## Projétil que voa em linha reta até o alcance (flecha, magia, lança).
## Acerta o primeiro alvo do time oposto que encostar; se tiver efeito de
## impacto, toca o efeito ao acertar ou ao terminar o alcance.

const HIT_RADIUS := 14.0

var direction := Vector2.RIGHT
var speed := 300.0
var max_distance := 150.0
var damage := 0
var impact := ""
var area := 0.0  ## > 0: explode em área no fim (dano em todos dentro do raio)
var source: Node = null  ## quem disparou (NPC: dano reduzido contra NPC)
var team := "player"  ## "player" acerta grupo "enemies"; "enemy" acerta grupo "player"

var _travelled := 0.0


static func create(effect: String, dir: Vector2, spd: float, dist: float, dmg: int,
		impact_fx := "", from_team := "player") -> Projectile:
	var p := Projectile.new()
	p.direction = dir.normalized()
	p.speed = spd
	p.max_distance = dist
	p.damage = dmg
	p.impact = impact_fx
	p.team = from_team
	var s := AnimatedSprite2D.new()
	s.sprite_frames = Effects.frames(effect)
	s.sprite_frames.set_animation_loop("default", true)  # o orbe gira enquanto voa
	p.add_child(s)
	s.play("default")
	p.rotation = p.direction.angle()  # os efeitos foram desenhados apontando para a direita
	p.z_index = 5
	return p


func _physics_process(delta: float) -> void:
	var step := speed * delta
	position += direction * step
	_travelled += step
	var group := "enemies" if team == "player" else "player"
	for t in get_tree().get_nodes_in_group(group):
		if t.is_dead():
			continue
		if Combat.body_center(t).distance_to(global_position) <= HIT_RADIUS:
			if area <= 0.0:
				t.take_damage(damage, direction, source)
			_finish()
			return
	if _travelled >= max_distance:
		_finish()


func _finish() -> void:
	if impact != "":
		var fx := Effects.spawn(get_parent(), impact, position)
		if area > 0.0 and fx:
			fx.scale = Vector2.ONE * 2.0
	if area > 0.0:
		var group := "enemies" if team == "player" else "player"
		for t in get_tree().get_nodes_in_group(group):
			if not t.is_dead() and Combat.body_center(t).distance_to(global_position) <= area:
				t.take_damage(damage, (Combat.body_center(t) - global_position).normalized(), source)
	queue_free()
