class_name Mob
extends Actor
## Mob simples: fica parado, persegue o jogador ao vê-lo, ataca de perto e
## volta para casa se o jogador fugir para longe.

enum State { IDLE, CHASE, RETURN }

@export var speed := 70.0
@export var aggro_radius := 200.0
@export var leash_radius := 420.0
@export var attack_cooldown := 1.3

var target: Player
var state := State.IDLE
var home := Vector2.ZERO
var _cooldown := 0.0
var _bar: ProgressBar


func configure(mob_id: String, stats: Dictionary) -> void:
	max_hp = stats.get("hp", 60)
	attack_damage = stats.get("damage", 8)
	speed = stats.get("speed", 70.0)
	attack_range = 40.0
	hit_frame = 5
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	setup_sprite(Assets.NORU + "02_Mobs/mobs/" + mob_id)
	add_feet_collider(10)
	add_to_group("mobs")
	home = position
	_build_bar()
	play("idle")


func _build_bar() -> void:
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.size = Vector2(32, 4)
	_bar.position = Vector2(-16, -86)
	_bar.max_value = max_hp
	_bar.value = max_hp
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.7)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.75, 0.12, 0.1)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.visible = false
	add_child(_bar)
	health_changed.connect(func(cur, _m): _bar.value = cur; _bar.visible = true)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_cooldown -= delta
	var to_player := Vector2.INF
	if target and not target.dead:
		to_player = target.global_position - global_position

	match state:
		State.IDLE:
			if to_player.length() < aggro_radius:
				state = State.CHASE
		State.CHASE:
			if to_player == Vector2.INF or position.distance_to(home) > leash_radius:
				state = State.RETURN
		State.RETURN:
			if position.distance_to(home) < 8:
				state = State.IDLE

	velocity = Vector2.ZERO
	if attacking:
		pass
	elif state == State.CHASE:
		facing = Assets.dir_from_vector(to_player)
		if to_player.length() <= attack_range * 0.85:
			if _cooldown <= 0:
				_cooldown = attack_cooldown
				start_attack()
			else:
				play("idle")
		else:
			velocity = to_player.normalized() * speed
			play("running")
	elif state == State.RETURN:
		var to_home := home - position
		facing = Assets.dir_from_vector(to_home)
		velocity = to_home.normalized() * speed
		play("running")
	else:
		play("idle")
	apply_knockback(delta)
	move_and_slide()


func _targets() -> Array:
	return [target] if target else []


func take_damage(amount: int, from_dir: Vector2) -> void:
	super(amount, from_dir)
	if not dead:
		state = State.CHASE  # apanhou: reage mesmo fora do raio


func die() -> void:
	super()
	sprite.pause()
	_bar.visible = false
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(1, 0.3, 0.3, 0), 0.8)
	tw.tween_callback(queue_free)
