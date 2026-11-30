class_name Player
extends Actor
## Guerreiro controlado pelo jogador: 8 direções, corrida e ataque corpo a corpo.

const CHAR_FOLDER := Assets.NORU + "01_Personagens/personagens/guerreiro_veterano"

@export var walk_speed := 90.0
@export var run_speed := 150.0

var cam := Camera2D.new()


func _ready() -> void:
	max_hp = 100
	attack_damage = 25
	attack_range = 56.0
	hit_frame = 2
	collision_layer = 2
	collision_mask = 1 | 4
	setup_sprite(CHAR_FOLDER)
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
	play("death", true)
