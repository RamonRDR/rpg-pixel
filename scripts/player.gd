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
const QUICK_SHOT := 0.3  ## duração da pausa para atirar enquanto anda (s)

@export var speed := 80.0

signal health_changed(current: int, maximum: int)
signal died
signal mana_changed(current: int, maximum: int)

var facing := "south"
var attacking := false
var life := 100
var max_life := 100
var mana := 100
var max_mana := 100
## Poções: Q = vida, E = mana. Recarga própria de cada uma (segundos restantes).
const POTION := {"Q": {"heal": 30, "mana": 0, "cd": 8.0}, "E": {"heal": 0, "mana": 40, "cd": 8.0}}
var potion_cd := {"Q": 0.0, "E": 0.0}
var dead := false
var target: Enemy = null  ## alvo travado (clique ou mira automática)
var aim_point = null  ## ponto clicado no chão (Vector2) ou null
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
	target = null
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
	for k in potion_cd:
		potion_cd[k] = maxf(potion_cd[k] - delta, 0.0)
	if Input.is_action_just_pressed("potion_life"):
		use_potion("Q")
	if Input.is_action_just_pressed("potion_mana"):
		use_potion("E")
	if Input.is_action_just_pressed("switch_character"):
		next_character()
	if target and (not is_instance_valid(target) or target.is_dead()):
		target = null
	_read_aim_input()

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var moving := input != Vector2.ZERO
	if attacking:
		velocity = Vector2.ZERO
	elif target:
		_act_on_target(input, moving)
	else:
		_free_move(input, moving)
	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 700.0 * delta)
	move_and_slide()


## Mira: clique no inimigo trava o alvo; clique no chão atira naquela direção;
## Espaço/J miram no inimigo mais próximo dentro do alcance (ou atacam para a frente).
func _read_aim_input() -> void:
	if Input.is_action_just_pressed("attack_click"):
		var m := get_global_mouse_position()
		var e := _enemy_at(m)
		if e:
			target = e
			aim_point = null
		else:
			target = null
			aim_point = m
			_try_attack()
	elif Input.is_action_pressed("attack") and not target:
		target = _nearest_enemy_in_range()
		if not target:
			aim_point = null
			_try_attack()


func _free_move(input: Vector2, moving: bool) -> void:
	velocity = input * speed * (2.5 if Input.is_action_pressed("run") else 1.0)  # Shift / L3 = correr
	if moving:
		facing = SpriteLoader.direction_from_vector(input)
		_play("walk")
	else:
		_play("idle")


## Com alvo travado: anda até ele se estiver longe; no alcance, ataca na cadência
## da classe. Classes à distância continuam atirando enquanto o jogador anda.
func _act_on_target(input: Vector2, moving: bool) -> void:
	var to: Vector2 = target.global_position - global_position
	var in_range := to.length() <= float(stats.get("range", 40.0))
	var ranged := stats.has("projectile")
	if moving:
		_free_move(input, moving)
		if ranged and in_range and _cooldown <= 0.0:
			# tiro em movimento: pausa curta, vira para o alvo e faz o gesto acelerado
			velocity = Vector2.ZERO
			facing = SpriteLoader.direction_from_vector(to)
			_start_attack(true)
		return
	if not in_range:
		velocity = to.normalized() * speed
		facing = SpriteLoader.direction_from_vector(to)
		_play("walk")
		return
	velocity = Vector2.ZERO
	facing = SpriteLoader.direction_from_vector(to)
	if _cooldown <= 0.0:
		_start_attack()
	else:
		_play("idle")


func _try_attack() -> void:
	if attacking or _cooldown > 0.0:
		return
	if aim_point != null:
		facing = SpriteLoader.direction_from_vector(aim_point - global_position)
	_start_attack()


func _enemy_at(point: Vector2) -> Enemy:
	var best: Enemy = null
	var best_d := 22.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var d := Combat.body_center(e).distance_to(point)
		if d < best_d:
			best_d = d
			best = e
	return best


func _nearest_enemy_in_range() -> Enemy:
	var best: Enemy = null
	var best_d := float(stats.get("range", 40.0)) + 8.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var d := global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func use_potion(slot: String) -> void:
	if potion_cd[slot] > 0.0:
		return
	var p: Dictionary = POTION[slot]
	potion_cd[slot] = p["cd"]
	if p["heal"] > 0:
		life = mini(life + p["heal"], max_life)
		Combat.damage_number(get_parent(), global_position, p["heal"], Color(0.4, 1, 0.45))
		health_changed.emit(life, max_life)
	if p["mana"] > 0:
		mana = mini(mana + p["mana"], max_mana)
		Combat.damage_number(get_parent(), global_position, p["mana"], Color(0.45, 0.65, 1))
		mana_changed.emit(mana, max_mana)


## Quanto falta da recarga de uma poção (1 = acabou de usar, 0 = pronta).
func potion_fraction(slot: String) -> float:
	return clampf(potion_cd[slot] / float(POTION[slot]["cd"]), 0.0, 1.0)


## Quanto falta da recarga do ataque (1 = acabou de atacar, 0 = pronto); usado pela HUD.
func cooldown_fraction() -> float:
	return clampf(_cooldown / float(stats.get("interval", 1.0)), 0.0, 1.0)


## quick = tiro durante o movimento: sem "sacar" e com o gesto acelerado para
## caber em QUICK_SHOT segundos, para a pausa ser curta.
func _start_attack(quick := false) -> void:
	attacking = true
	_released = false
	_cooldown = stats.get("interval", 1.0)
	# Arqueiro: "sacar" (pega a flecha da aljava) só no primeiro tiro ou após uma pausa.
	if not quick and stats.has("draw") and _since_last_shot > stats.get("draw_reset", 1.5):
		_play(stats["draw"], true)
	else:
		var anim: String = stats.get("attack", "attack")
		_play(anim, true)
		if quick:
			var name := "%s_%s" % [anim, facing]
			var dur := _sprite.sprite_frames.get_frame_count(name) / _sprite.sprite_frames.get_animation_speed(name)
			_sprite.speed_scale = maxf(1.0, dur / QUICK_SHOT)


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


## Direção exata do disparo: centro do alvo travado, ponto clicado ou, sem mira,
## a direção para onde o personagem está virado.
func _aim_direction(from: Vector2) -> Vector2:
	if target and is_instance_valid(target) and not target.is_dead():
		return (Combat.body_center(target) - from).normalized()
	if aim_point != null:
		var d: Vector2 = aim_point - from
		if d.length() > 4.0:
			return d.normalized()
	return SpriteLoader.vector_from_direction(facing)


## Momento do golpe/disparo: rastro do machado ou projétil saindo da mão.
func _release() -> void:
	_since_last_shot = 0.0
	var hand := global_position + Vector2(0, -HAND_HEIGHT)
	var dir := _aim_direction(hand)
	var world := get_parent()
	if stats.has("trail"):
		Effects.spawn(world, stats["trail"], hand + dir * 18.0, dir.angle())
		_melee_hit(dir)
	if stats.has("projectile"):
		var p := Projectile.create(stats["projectile"], dir, stats.get("projectile_speed", 300.0),
			stats.get("range", 150.0), int(stats.get("damage", 0)), stats.get("impact", ""), "player")
		p.global_position = hand + dir * 14.0
		world.add_child(p)
	aim_point = null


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
	_sprite.speed_scale = 1.0
	_sprite.play(name)
	_anim = anim
	if restart:
		_sprite.frame = 0
