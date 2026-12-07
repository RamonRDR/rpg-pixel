class_name Enemy
extends CharacterBody2D
## Inimigo com IA simples, dados em data/enemies.json:
## - "melee": persegue o jogador e ataca de perto;
## - "ranged": mantém distância, para, avisa (pisca) e arremessa o projétil.

const ENEMIES_FILE := "res://data/enemies.json"
const DIR := "res://assets/enemies/"

signal died(enemy: Enemy)

var kind := ""
var stats := {}
var life := 0
var facing := "south"
var target: Node2D

var _sprite := AnimatedSprite2D.new()
var _offsets := {}
var _anim := ""
var _state := "idle"  ## idle, chase, attack, dead
var _cooldown := 0.0
var _released := false
var _knockback := Vector2.ZERO
var _bar := TextureProgressBar.new()

static var _all_stats := {}


static func create(enemy_kind: String, pos: Vector2, player: Node2D) -> Enemy:
	if _all_stats.is_empty():
		_all_stats = JSON.parse_string(FileAccess.get_file_as_string(ENEMIES_FILE))
	var e := Enemy.new()
	e.kind = enemy_kind
	e.stats = _all_stats[enemy_kind]
	e.life = e.stats["life"]
	e.position = pos
	e.target = player
	return e


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	var c := SpriteLoader.load_character(DIR + kind)
	_sprite.sprite_frames = c["frames"]
	_offsets = c["offsets"]
	_sprite.animation_finished.connect(_on_animation_finished)
	_sprite.frame_changed.connect(_on_frame_changed)
	add_child(_sprite)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8
	shape.shape = circle
	shape.position = Vector2(0, -4)
	add_child(shape)

	# barrinha de vida acima da cabeça (aparece ao levar dano)
	_bar.texture_over = load("res://assets/ui/hud/vida_inimigo_moldura.png")
	_bar.texture_progress = load("res://assets/ui/hud/vida_inimigo_preench.png")
	_bar.texture_progress_offset = Vector2(1, 4)
	# moldura da HUD encurtada por 9-slice (as pontas douradas ficam inteiras)
	_bar.nine_patch_stretch = true
	_bar.stretch_margin_left = 10
	_bar.stretch_margin_right = 10
	_bar.size = Vector2(40, 18)
	_bar.position = Vector2(-20, -72)
	_bar.max_value = life
	_bar.value = life
	_bar.visible = false
	add_child(_bar)
	_play("idle", true)


func is_dead() -> bool:
	return _state == "dead"


func _physics_process(delta: float) -> void:
	if _state == "dead":
		return
	_cooldown -= delta
	velocity = Vector2.ZERO
	var to_target := Vector2.INF
	if target and not target.is_dead():
		to_target = target.global_position - global_position
	var dist := to_target.length()

	if _state == "attack":
		pass  # parado até a animação terminar
	elif dist <= stats["aggro"] or _state == "chase":
		if dist == INF:
			_state = "idle"
		else:
			_state = "chase"
			facing = SpriteLoader.direction_from_vector(to_target)
			var in_range: bool = dist <= stats["range"]
			if in_range and _cooldown <= 0.0:
				_start_attack()
			elif stats["behavior"] == "ranged" and dist < stats.get("keep_distance", 0):
				velocity = -to_target.normalized() * stats["speed"]  # recua para manter distância
				_play("walk")
			elif not in_range:
				velocity = to_target.normalized() * stats["speed"]
				_play("walk")
			else:
				_play("idle")
	else:
		_play("idle")

	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 600.0 * delta)
	move_and_slide()


func _start_attack() -> void:
	_state = "attack"
	_released = false
	_cooldown = stats["interval"]
	if stats.has("telegraph"):
		# aviso antes do disparo: pisca em branco e segura a pose
		_sprite.modulate = Color(2, 2, 2)
		_play("idle", true)
		await get_tree().create_timer(stats["telegraph"]).timeout
		if _state != "attack":
			return
		_sprite.modulate = Color.WHITE
	_play("attack", true)


func _on_frame_changed() -> void:
	if _state != "attack" or _anim != "attack" or _released:
		return
	if _sprite.frame >= int(stats.get("release_frame", 4)):
		_released = true
		_release()


func _release() -> void:
	if target == null or target.is_dead():
		return
	var dir := SpriteLoader.vector_from_direction(facing)
	if stats.has("projectile"):
		var p := Projectile.create(stats["projectile"], (Combat.body_center(target) - Combat.body_center(self)),
			stats["projectile_speed"], stats["range"] + 30.0, stats["damage"], "", "enemy")
		p.global_position = Combat.body_center(self) + dir * 10.0
		get_parent().add_child(p)
	else:
		var to_target := target.global_position - global_position
		if to_target.length() <= stats["range"] + 12.0:
			target.take_damage(stats["damage"], to_target.normalized())


func _on_animation_finished() -> void:
	if _state == "attack" and _anim == "attack":
		_state = "chase"
	elif _state == "dead":
		var tw := create_tween()
		tw.tween_interval(2.0)
		tw.tween_property(self, "modulate:a", 0.0, 0.6)
		tw.tween_callback(queue_free)


func take_damage(amount: int, from_dir: Vector2) -> void:
	if _state == "dead":
		return
	life = maxi(life - amount, 0)
	_bar.value = life
	_bar.visible = true
	Combat.flash(_sprite)
	Combat.damage_number(get_parent(), global_position, amount)
	_knockback = from_dir.normalized() * 120.0
	if _state == "idle":
		_state = "chase"  # apanhou de longe: vem atrás
	if life == 0:
		_die()


func _die() -> void:
	_state = "dead"
	_bar.visible = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	remove_from_group("enemies")
	if target and is_instance_valid(target) and target.has_method("gain_xp"):
		target.gain_xp(int(stats.get("xp", 0)), global_position)
	_play("death", true)
	died.emit(self)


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
