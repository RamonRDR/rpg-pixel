class_name Actor
extends CharacterBody2D
## Base comum do jogador e dos mobs: sprite em 8 direções, vida, dano e morte.

signal health_changed(current: int, maximum: int)
signal died

@export var max_hp := 100
@export var attack_damage := 10
@export var attack_range := 48.0   ## alcance do golpe, a partir dos pés
@export var attack_arc := 100.0    ## abertura do golpe em graus
@export var hit_frame := 3         ## quadro do ataque em que o dano acontece

var hp := 0
var facing := "south"
var dead := false
var attacking := false
var knockback := Vector2.ZERO

var sprite := AnimatedSprite2D.new()
var _meta := {}
var _anim := ""
var _hit_done := false


func setup_sprite(folder: String) -> void:
	var c := Assets.character(folder)
	sprite.sprite_frames = c["frames"]
	_meta = c["meta"]
	add_child(sprite)
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.animation_finished.connect(_on_animation_finished)
	hp = max_hp


func add_feet_collider(radius: float) -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	shape.position = Vector2(0, -radius * 0.5)
	add_child(shape)


func play(anim: String, restart := false) -> void:
	if not _meta.has(anim):
		return
	var dirs: Array = _meta[anim]["dirs"]
	var dir: String = facing if facing in dirs else _nearest_dir(dirs)
	var name := "%s_%s" % [anim, dir]
	if name == sprite.animation and sprite.is_playing() and not restart:
		return
	sprite.offset = _meta[anim]["offset"]
	sprite.play(name)
	_anim = anim


## Personagens com 4 direções: usa a direção disponível mais próxima da diagonal.
func _nearest_dir(dirs: Array) -> String:
	var want := Assets.vector_from_dir(facing)
	var best: String = dirs[0]
	var best_dot := -2.0
	for d in dirs:
		var dot := want.dot(Assets.vector_from_dir(d))
		if dot > best_dot + 0.01:
			best_dot = dot
			best = d
	return best


func start_attack() -> void:
	if attacking or dead:
		return
	attacking = true
	_hit_done = false
	play("attack", true)


func _on_frame_changed() -> void:
	if _anim == "attack" and not _hit_done and sprite.frame >= hit_frame:
		_hit_done = true
		_deal_damage()


func _on_animation_finished() -> void:
	if _anim == "attack":
		attacking = false


## Alvos possíveis do golpe (sobrescrito por jogador e mob).
func _targets() -> Array:
	return []


func _deal_damage() -> void:
	var forward := Assets.vector_from_dir(facing)
	for t in _targets():
		if t.dead:
			continue
		var to: Vector2 = t.global_position - global_position
		if to.length() > attack_range:
			continue
		if to.length() > 8 and rad_to_deg(abs(forward.angle_to(to))) > attack_arc / 2.0:
			continue
		t.take_damage(attack_damage, to.normalized())


func take_damage(amount: int, from_dir: Vector2) -> void:
	if dead:
		return
	hp = max(hp - amount, 0)
	health_changed.emit(hp, max_hp)
	knockback = from_dir * 160.0
	var tw := create_tween()
	sprite.modulate = Color(3, 3, 3)
	tw.tween_property(sprite, "modulate", Color.WHITE, 0.15)
	if hp == 0:
		die()


func die() -> void:
	dead = true
	attacking = false
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	died.emit()


func apply_knockback(delta: float) -> void:
	velocity += knockback
	knockback = knockback.move_toward(Vector2.ZERO, 900.0 * delta)
