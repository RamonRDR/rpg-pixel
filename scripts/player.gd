class_name Player
extends CharacterBody2D
## Personagem controlado pelo jogador: 8 direções (WASD/setas, diagonais
## combinando teclas), ataque (Espaço, J ou clique) e câmera seguindo.

## Personagens jogáveis disponíveis (pastas em assets/characters).
const CHARACTERS := ["res://assets/characters/viking", "res://assets/characters/mago"]

@export var speed := 80.0

var facing := "south"
var attacking := false
var character_index := 0

var _sprite := AnimatedSprite2D.new()
var _offsets := {}


func _ready() -> void:
	_sprite.animation_finished.connect(func(): attacking = false)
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
	var c := SpriteLoader.load_character(CHARACTERS[character_index])
	_sprite.sprite_frames = c["frames"]
	_offsets = c["offsets"]
	_play("idle", true)


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("switch_character"):
		next_character()
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("attack") and not attacking:
		attacking = true
		_play("attack", true)
	if attacking:
		velocity = Vector2.ZERO
	else:
		velocity = input * speed
		if input != Vector2.ZERO:
			facing = SpriteLoader.direction_from_vector(input)
			_play("walk")
		else:
			_play("idle")
	move_and_slide()


func _play(anim: String, restart := false) -> void:
	var name := "%s_%s" % [anim, facing]
	if name == _sprite.animation and _sprite.is_playing() and not restart:
		return
	_sprite.offset = _offsets[anim]
	_sprite.play(name)
	if restart:
		_sprite.frame = 0
