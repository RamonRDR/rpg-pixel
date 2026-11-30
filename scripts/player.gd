class_name Player
extends Actor
## Guerreiro controlado pelo jogador: 8 direções, corrida e ataque corpo a corpo.

## Guerreiro do PixelLab (assets próprios, versionados).
const CHAR_FOLDER := "res://assets/characters/guerreiro"
## O mapa e os mobs ainda são do Noru (escala maior); até eles serem refeitos
## em pixel art, o guerreiro é ampliado para ficar na mesma proporção.
const SPRITE_SCALE := 2.0

@export var walk_speed := 90.0
@export var run_speed := 150.0

var cam := Camera2D.new()


func _ready() -> void:
	max_hp = 100
	attack_damage = 25
	attack_range = 56.0
	hit_frame = 3
	collision_layer = 2
	collision_mask = 1 | 4
	setup_sprite(CHAR_FOLDER)
	sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	add_feet_collider(9)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	add_child(cam)
	play("idle")


func set_camera_limits(size: Vector2) -> void:
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(size.x)
	cam.limit_bottom = int(size.y)


func _physics_process(delta: float) -> void:
	if dead:
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("attack"):
		start_attack()
	if attacking:
		velocity = Vector2.ZERO
	else:
		var running := Input.is_action_pressed("run")
		velocity = input * (run_speed if running else walk_speed)
		if input != Vector2.ZERO:
			facing = Assets.dir_from_vector(input)
			play("running" if running else "walking")
		else:
			play("idle")
	apply_knockback(delta)
	move_and_slide()


func _targets() -> Array:
	return get_tree().get_nodes_in_group("mobs")


func die() -> void:
	super()
	facing = "south"
	if sprite.sprite_frames.has_animation("death_south"):
		play("death", true)
	else:  # sem animação de morte ainda: cai e escurece
		play("idle")
		sprite.pause()
		var tw := create_tween().set_parallel()
		tw.tween_property(sprite, "rotation_degrees", 90.0, 0.4)
		tw.tween_property(sprite, "modulate", Color(0.5, 0.3, 0.3), 0.4)
