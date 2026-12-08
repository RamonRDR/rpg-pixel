class_name Enemy
extends CharacterBody2D
## Combatente com IA simples (inimigos de Brannoch e guardas aliados de Lyonesse),
## dados em data/enemies.json ("team": brannoch ou lyonesse):
## - procura o adversário vivo mais próximo (Brannoch: jogador e aliados; Lyonesse: inimigos);
## - aliados sem adversário por perto acompanham o jogador;
## - NPC contra NPC causa só NPC_VS_NPC do dano, para a luta durar até o jogador chegar;
## - "melee": persegue o alvo e ataca de perto;
## - "ranged": mantém distância, para, avisa (pisca) e arremessa o projétil.

const ENEMIES_FILE := "res://data/enemies.json"
const DIR := "res://assets/enemies/"

signal died(enemy: Enemy)

const NPC_VS_NPC := 0.4
const RETARGET := 0.4  ## segundos entre buscas de alvo
const FOLLOW_DIST := 70.0  ## aliado volta para perto do jogador além desta distância
## Troca o vermelho da roupa por azul (guarda de Lyonesse feito a partir do soldado de Brannoch).
const RECOLOR_SHADER := """
shader_type canvas_item;
void fragment() {
	vec4 c = COLOR;  // já vem com a textura e o modulate (pisca ao levar dano)
	if (c.r > c.g * 1.6 && c.r > c.b * 1.6) {
		c.rgb = vec3(c.b * 0.9, c.g * 1.1, c.r * 1.05);
	}
	COLOR = c;
}
"""

var kind := ""
var stats := {}
var life := 0
var facing := "south"
var target: Node2D
var team := "brannoch"
var player: Node2D  ## o herói (para os aliados seguirem e para dar XP)
var _retarget := 0.0
var _hit_by_player := false

var _sprite := AnimatedSprite2D.new()
var _offsets := {}
var _anim := ""
var _state := "idle"  ## idle, chase, attack, hurt, block, dead
var _atk_anim := "attack"  ## golpe sorteado para o ataque atual (attack ou attack2)
var _cooldown := 0.0
var _released := false
var _knockback := Vector2.ZERO
## Batalha do pátio: Brannoch sem alvo marcha até "destino"; guarda de Lyonesse sem inimigo
## por perto vai para o "posto" (cinturão em volta do castelo) em vez de seguir o herói.
var destino := Vector2.INF
var posto := Vector2.INF
var _stun := 0.0  ## atordoado (ex.: jogado longe pelo giro do viking): não anda nem ataca
var _bar := LifeBar.new()

static var _all_stats := {}


static func create(enemy_kind: String, pos: Vector2, player: Node2D) -> Enemy:
	if _all_stats.is_empty():
		_all_stats = JSON.parse_string(FileAccess.get_file_as_string(ENEMIES_FILE))
	var e := Enemy.new()
	e.kind = enemy_kind
	e.stats = _all_stats[enemy_kind]
	e.life = e.stats["life"]
	e.position = pos
	e.player = player
	e.team = e.stats.get("team", "brannoch")
	return e


func _ready() -> void:
	add_to_group("enemies" if team == "brannoch" else "allies")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	var c := SpriteLoader.load_character(DIR + stats.get("sprite", kind))
	if stats.get("recolor", false):
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = RECOLOR_SHADER
		_sprite.material = m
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
	_bar.max_value = life
	_bar.value = life
	_bar._trail = life
	_bar.color = Color("c8323c") if team == "brannoch" else Color("3c8ce6")
	_bar.position = Vector2(0, -64)
	add_child(_bar)
	_play("idle", true)


func is_dead() -> bool:
	return _state == "dead"


func _physics_process(delta: float) -> void:
	if _state == "dead":
		return
	_cooldown -= delta
	velocity = Vector2.ZERO
	if _stun > 0.0:
		_stun -= delta
		velocity = _knockback
		_knockback = _knockback.move_toward(Vector2.ZERO, 600.0 * delta)
		move_and_slide()
		return
	_retarget -= delta
	if _retarget <= 0.0 or target == null or not is_instance_valid(target) or target.is_dead():
		_retarget = RETARGET
		if _state != "attack":
			target = _nearest_foe()
	var to_target := Vector2.INF
	if target and is_instance_valid(target) and not target.is_dead():
		to_target = target.global_position - global_position
	var dist := to_target.length()
	if team == "lyonesse" and dist > stats["aggro"] and not _state in ["attack", "hurt", "block"]:
		if posto != Vector2.INF:
			_ir_para(posto, "south")
		else:
			_follow_player()
		return
	if team == "brannoch" and destino != Vector2.INF and dist > stats["aggro"] and not _state in ["attack", "hurt", "block"]:
		_ir_para(destino, facing)
		return

	if _state in ["attack", "hurt", "block"]:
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


## Adversário vivo mais próximo dentro de 1,5× o raio de visão.
func _nearest_foe() -> Node2D:
	var foes: Array = []
	if team == "brannoch":
		foes = get_tree().get_nodes_in_group("allies")
		if player and is_instance_valid(player):
			foes = foes + [player]
	else:
		foes = get_tree().get_nodes_in_group("enemies")
	var best: Node2D = null
	var best_d: float = stats["aggro"] * 1.5
	for f in foes:
		if f == self or f.is_dead():
			continue
		var d := global_position.distance_to(f.global_position)
		if d < best_d:
			best_d = d
			best = f
	return best


## Aliado sem luta: acompanha o jogador de perto.
## Anda até um ponto; ao chegar fica parado olhando para "olhar".
func _ir_para(ponto: Vector2, olhar: String) -> void:
	_state = "idle"
	var to := ponto - global_position
	if to.length() > 6.0:
		velocity = to.normalized() * stats["speed"]
		facing = SpriteLoader.direction_from_vector(to)
		_play("walk")
	else:
		facing = olhar
		_play("idle")
	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 600.0 * delta_time())
	move_and_slide()


func _follow_player() -> void:
	_state = "idle"
	if player and is_instance_valid(player) and not player.is_dead():
		var to: Vector2 = player.global_position - global_position
		if to.length() > FOLLOW_DIST:
			velocity = to.normalized() * stats["speed"] * 1.3
			facing = SpriteLoader.direction_from_vector(to)
			_play("walk")
		else:
			_play("idle")
	else:
		_play("idle")
	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 600.0 * delta_time())
	move_and_slide()


func delta_time() -> float:
	return get_physics_process_delta_time()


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
	# sorteia entre os golpes que o personagem tem (ex.: golpe de cima e estocada)
	_atk_anim = "attack2" if _offsets.has("attack2") and randf() < 0.5 else "attack"
	_play(_atk_anim, true)


func _on_frame_changed() -> void:
	if _state != "attack" or _anim != _atk_anim or _released:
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
			stats["projectile_speed"], stats["range"] + 30.0, stats["damage"], "", "enemy" if team == "brannoch" else "player")
		p.source = self
		p.global_position = Combat.body_center(self) + dir * 10.0
		get_parent().add_child(p)
	else:
		var to_target := target.global_position - global_position
		if to_target.length() <= stats["range"] + 12.0:
			target.take_damage(stats["damage"], to_target.normalized(), self)


func _on_animation_finished() -> void:
	if _state == "attack" and _anim == _atk_anim:
		_state = "chase"
	elif _state in ["hurt", "block"]:
		_state = "chase"
	elif _state == "dead":
		var tw := create_tween()
		tw.tween_interval(2.0)
		tw.tween_property(self, "modulate:a", 0.0, 0.6)
		tw.tween_callback(queue_free)


## Joga o inimigo para longe (força = velocidade inicial; ~260 ≈ 55 px) e o deixa atordoado.
func shove(dir: Vector2, force: float, stun: float) -> void:
	if _state == "dead" or force <= 0.0:
		return
	_knockback = dir.normalized() * force
	_stun = maxf(_stun, stun)


## attacker = null: veio do jogador (golpe, flecha, magia). NPC contra NPC: dano reduzido.
func take_damage(amount: int, from_dir: Vector2, attacker: Node = null) -> void:
	if _state == "dead":
		return
	if attacker is Enemy:
		amount = maxi(1, int(round(amount * NPC_VS_NPC)))
	# defesa com escudo: golpe vindo da frente, fora do ataque, com a chance do personagem
	var blocked := false
	if _offsets.has("block") and _state != "attack" and _state != "block" 			and from_dir.dot(SpriteLoader.vector_from_direction(facing)) < -0.3 			and randf() < float(stats.get("block_chance", 0.0)):
		blocked = true
		amount = maxi(1, int(round(amount * 0.5)))
	else:
		_hit_by_player = true
		if team == "brannoch" and player and is_instance_valid(player):
			target = player  # apanhou do jogador (mesmo de longe): vai atrás dele por um tempo
			_retarget = 2.0
	life = maxi(life - amount, 0)
	_bar.set_value(life)
	Combat.flash(_sprite)
	Combat.damage_number(get_parent(), global_position, amount)
	_knockback = from_dir.normalized() * (40.0 if blocked else 120.0)
	if life == 0:
		_die()
		return
	if blocked:
		_state = "block"
		_play("block", true)
	elif _state != "attack" and _offsets.has("hurt"):
		_state = "hurt"  # recua com o golpe (não interrompe o próprio ataque)
		_play("hurt", true)
	elif _state == "idle":
		_state = "chase"  # apanhou de longe: vem atrás


func _die() -> void:
	_state = "dead"
	_bar.visible = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	remove_from_group("enemies")
	remove_from_group("allies")
	# XP só se o jogador participou (causou dano)
	if _hit_by_player and player and is_instance_valid(player) and player.has_method("gain_xp"):
		player.gain_xp(int(stats.get("xp", 0)), global_position)
		if stats.has("loot"):
			Loot.soltar(get_parent(), global_position, stats["loot"])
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
