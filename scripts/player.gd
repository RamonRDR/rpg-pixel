class_name Player
extends CharacterBody2D
## Personagem controlado pelo jogador: 8 direções (WASD/setas, diagonais
## combinando teclas), ataque (Espaço, J ou clique) e câmera seguindo.
## Alcance, cadência, dano e efeitos de cada classe vêm de data/classes.json.

## Personagens jogáveis disponíveis (pastas em assets/characters).
const CHARACTERS := [
	"res://assets/characters/viking", "res://assets/characters/viking_mulher",
	"res://assets/characters/mago", "res://assets/characters/maga",
	"res://assets/characters/arqueiro", "res://assets/characters/arqueira",
]
const CLASSES_FILE := "res://data/classes.json"
const HAND_HEIGHT := 28.0  ## altura aproximada da mão/arma acima dos pés

@export var speed := 80.0

signal health_changed(current: int, maximum: int)
signal died

var facing := "south"
var attacking := false
var life := 100
var max_life := 100
var dead := false
var _invulnerable := 0.0
var _knockback := Vector2.ZERO
var character_index := 0
var stats := {}  ## dados da classe do personagem atual

var _sprite := AnimatedSprite2D.new()
var _offsets := {}
var _classes := {}
var _cooldown := 0.0
var _released := false
var _since_last_shot := 99.0
var _anim := ""


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	_classes = JSON.parse_string(FileAccess.get_file_as_string(CLASSES_FILE))
	_sprite.animation_finished.connect(_on_animation_finished)
	_sprite.frame_changed.connect(_on_frame_changed)
	add_child(_sprite)
	_apply_character()

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8
	shape.shape = circle
	shape.position = Vector2(0, -4)
	add_child(shape)

	var cam := Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	cam.position = Vector2(0, -24)
	add_child(cam)


## Troca para o próximo personagem da lista (Tab).
func next_character() -> void:
	character_index = (character_index + 1) % CHARACTERS.size()
	attacking = false
	_apply_character()


func _apply_character() -> void:
	var path: String = CHARACTERS[character_index]
	var c := SpriteLoader.load_character(path)
	_sprite.sprite_frames = c["frames"]
	_offsets = c["offsets"]
	stats = _class_of(path.get_file())
	max_life = int(stats.get("life", 100))
	life = max_life
	health_changed.emit(life, max_life)
	_since_last_shot = 99.0
	_play("idle", true)


func _class_of(character: String) -> Dictionary:
	for key in _classes:
		if key.begins_with("_"):
			continue
		if character in _classes[key]["characters"]:
			return _classes[key]
	return {}


func is_dead() -> bool:
	return dead


func take_damage(amount: int, from_dir: Vector2) -> void:
	if dead or _invulnerable > 0.0:
		return
	life = maxi(life - amount, 0)
	_invulnerable = 0.8  # documento: 0,8 s invulnerável após levar dano
	_knockback = from_dir.normalized() * 140.0
	Combat.flash(_sprite)
	Combat.damage_number(get_parent(), global_position, amount, Color(1, 0.35, 0.35))
	health_changed.emit(life, max_life)
	if life == 0:
		_die()


func _die() -> void:
	dead = true
	attacking = false
	velocity = Vector2.ZERO
	_play("idle", true)
	_sprite.pause()
	var tw := create_tween().set_parallel()
	tw.tween_property(_sprite, "rotation_degrees", 90.0, 0.4)
	tw.tween_property(_sprite, "modulate", Color(0.6, 0.35, 0.35), 0.4)
	died.emit()


func _physics_process(delta: float) -> void:
	if dead:
		return
	if _invulnerable > 0.0:
		_invulnerable -= delta
		_sprite.visible = int(_invulnerable * 20) % 2 == 0 or _invulnerable <= 0.0  # pisca
	_cooldown -= delta
	_since_last_shot += delta
	if Input.is_action_just_pressed("switch_character"):
		next_character()
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_pressed("attack") and not attacking and _cooldown <= 0.0:
		_start_attack()
	if attacking:
		velocity = Vector2.ZERO
	else:
		velocity = input * speed
		if input != Vector2.ZERO:
			facing = SpriteLoader.direction_from_vector(input)
			_play("walk")
		else:
			_play("idle")
	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	move_and_slide()


func _start_attack() -> void:
	attacking = true
	_released = false
	_cooldown = stats.get("interval", 1.0)
	# Arqueiro: "sacar" (pega a flecha da aljava) só no primeiro tiro ou após uma pausa.
	if stats.has("draw") and _since_last_shot > stats.get("draw_reset", 1.5):
		_play(stats["draw"], true)
	else:
		_play(stats.get("attack", "attack"), true)


func _on_animation_finished() -> void:
	if stats.has("draw") and _anim == stats["draw"]:
		_play(stats["attack"], true)  # sacou: agora puxa e solta
		return
	attacking = false


func _on_frame_changed() -> void:
	if not attacking or _released or _anim != stats.get("attack", "attack"):
		return
	if _sprite.frame >= int(stats.get("release_frame", 3)):
		_released = true
		_release()


## Momento do golpe/disparo: rastro do machado ou projétil saindo da mão.
func _release() -> void:
	_since_last_shot = 0.0
	var dir := SpriteLoader.vector_from_direction(facing)
	var hand := global_position + Vector2(0, -HAND_HEIGHT)
	var world := get_parent()
	if stats.has("trail"):
		Effects.spawn(world, stats["trail"], hand + dir * 18.0, dir.angle())
		_melee_hit(dir)
	if stats.has("projectile"):
		var p := Projectile.create(stats["projectile"], dir, stats.get("projectile_speed", 300.0),
			stats.get("range", 150.0), int(stats.get("damage", 0)), stats.get("impact", ""), "player")
		p.global_position = hand + dir * 14.0
		world.add_child(p)


## Golpe corpo a corpo: acerta inimigos dentro do alcance e à frente (arco de ~120°).
func _melee_hit(dir: Vector2) -> void:
	var reach: float = stats.get("range", 40.0) + 12.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var to: Vector2 = e.global_position - global_position
		if to.length() <= reach and (to.length() < 6.0 or dir.angle_to(to) > -1.05 and dir.angle_to(to) < 1.05):
			e.take_damage(int(stats.get("damage", 0)), to.normalized())


func _play(anim: String, restart := false) -> void:
	if not _offsets.has(anim):
		return
	var name := "%s_%s" % [anim, facing]
	if name == _sprite.animation and _sprite.is_playing() and not restart:
		return
	_sprite.offset = _offsets[anim]
	_sprite.play(name)
	_anim = anim
	if restart:
		_sprite.frame = 0
