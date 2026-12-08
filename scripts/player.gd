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
signal resource_changed(current: int, maximum: int, kind: String)
signal xp_changed(xp: int, next: int, level: int)
signal leveled_up(level: int)

var facing := "south"
var attacking := false
var life := 100
var max_life := 100
## Recurso da classe (GDD): raiva (guerreiro), mana (mago), energia (arqueiro).
var resource := 0.0
var max_resource := 100
var resource_kind := "mana"
var _res_cfg := {}
var _combat_timer := 0.0
## Habilidade do botão direito (classes.json "skill"): giro, explosão ou disparo triplo.
var skill := {}  ## habilidade já com os modificadores aplicados
var skill_base := {}
var class_key := ""
signal stats_changed
var _skill_cd := 0.0
## Segunda habilidade (classes.json "skill2"), na tecla 1 a partir do nível 5.
var skill2 := {}
var _skill2_cd := 0.0
var _charging := false
var _charge := 0.0
var _spinning := false
var _pending := {}  ## habilidade a soltar no quadro do golpe: {"kind", "mult"}  ## segundos desde a última troca de golpes (raiva só esvazia fora de combate)
## Poções: Q = vida, E = recurso da classe. Recarga própria de cada uma (segundos restantes).
## Poções em 3 tamanhos: fração da vida/recurso máximo recuperada e recarga (s).
const POTION_SIZES := {
	"pequena": {"amount": 0.2, "cd": 3.0},
	"media": {"amount": 0.4, "cd": 5.0},
	"grande": {"amount": 0.7, "cd": 8.0},
}
const POTION_KIND := {"Q": "vida", "E": "recurso"}
var potion_size := {"Q": "media", "E": "media"}  ## tamanho equipado em cada atalho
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
	max_life = int(round(float(stats.get("life", 100)) * pow(Game.LIFE_GROWTH, Game.level - 1) * Game.attr_factor("vitalidade")))
	life = max_life
	health_changed.emit(life, max_life)
	_res_cfg = stats.get("resource", {"type": "mana", "max": 100, "start": 100, "regen": 0})
	resource_kind = _res_cfg["type"]
	max_resource = int(_res_cfg["max"])
	resource = float(_res_cfg["start"])
	_emit_resource()
	skill_base = stats.get("skill", {})
	refresh_skill()
	_skill_cd = 0.0
	skill2 = stats.get("skill2", {})
	_skill2_cd = 0.0
	_charging = false
	_since_last_shot = 99.0
	_play("idle", true)


func _class_of(character: String) -> Dictionary:
	for key in _classes:
		if key.begins_with("_"):
			continue
		if character in _classes[key]["characters"]:
			class_key = key
			return _classes[key]
	return {}


func is_dead() -> bool:
	return dead


func take_damage(amount: int, from_dir: Vector2, _attacker: Node = null) -> void:
	if dead or _invulnerable > 0.0:
		return
	life = maxi(life - amount, 0)
	gain_resource(_res_cfg.get("on_hurt", 0))
	_invulnerable = 0.8  # documento: 0,8 s invulnerável após levar dano
	_knockback = from_dir.normalized() * 140.0
	Combat.flash(_sprite)
	Combat.damage_number(get_parent(), global_position, amount, Color(1, 0.35, 0.35))
	health_changed.emit(life, max_life)
	if life == 0:
		_die()


func _die() -> void:
	dead = true
	Game.xp = 0  # GDD: ao morrer perde a XP acumulada do nível atual (não perde nível)
	xp_changed.emit(Game.xp, Game.xp_to_next(Game.level), Game.level)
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
	_combat_timer += delta
	var regen: float = _res_cfg.get("regen", 0)
	if regen > 0 or (regen < 0 and _combat_timer > _res_cfg.get("idle_delay", 4)):
		var before := int(resource)
		resource = clampf(resource + regen * delta, 0.0, max_resource)
		if int(resource) != before:
			_emit_resource()
	for k in potion_cd:
		potion_cd[k] = maxf(potion_cd[k] - delta, 0.0)
	_skill_cd = maxf(_skill_cd - delta, 0.0)
	_skill2_cd = maxf(_skill2_cd - delta, 0.0)
	_read_skill_input(delta)
	if Input.is_action_just_pressed("habilidade_2"):
		_cast_skill2()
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
		for l in get_tree().get_nodes_in_group("loot"):
			if l.perto_do_mouse(m) and l.coletar(self):
				return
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
	velocity = input * speed * Game.attr_factor("velocidade") * (2.5 if Input.is_action_pressed("run") else 1.0)  # Shift / L3 = correr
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
		velocity = to.normalized() * speed * Game.attr_factor("velocidade")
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


## Intervalo entre ataques básicos (destreza deixa mais rápido).
func attack_interval() -> float:
	return float(stats.get("interval", 1.0)) / Game.attr_factor("destreza")


## Recalcula a habilidade com os pontos de modificador da classe (tela de Habilidades).
func refresh_skill() -> void:
	skill = skill_base.duplicate()
	if skill.is_empty():
		return
	var dano := Game.skill_factor(class_key, "dano")
	skill["mult"] = float(skill_base["mult"]) * dano
	if skill_base.has("mult_max"):
		skill["mult_max"] = float(skill_base["mult_max"]) * dano
	var alcance := Game.skill_factor(class_key, "alcance")
	if skill_base.has("radius"):
		skill["radius"] = float(skill_base["radius"]) * alcance
	skill["range_mult"] = alcance
	skill["cooldown"] = float(skill_base.get("cooldown", 1.0)) * Game.skill_factor(class_key, "recarga")
	skill["cost"] = float(skill_base.get("cost", 0)) * Game.skill_factor(class_key, "custo")


## Atributos mudaram (tela de Atributos): vida máxima acompanha a vitalidade.
func refresh_stats() -> void:
	var old := max_life
	max_life = int(round(float(stats.get("life", 100)) * pow(Game.LIFE_GROWTH, Game.level - 1) * Game.attr_factor("vitalidade")))
	life = mini(life + maxi(max_life - old, 0), max_life)
	health_changed.emit(life, max_life)
	refresh_skill()
	stats_changed.emit()


## Dano do ataque básico no nível atual.
func damage() -> int:
	return int(round(float(stats.get("damage", 0)) * pow(Game.DAMAGE_GROWTH, Game.level - 1) * Game.attr_factor("forca")))


## XP de um inimigo derrotado; sobe de nível quantas vezes couber (vida enche, atributos crescem).
func gain_xp(amount: int, from_pos: Vector2) -> void:
	if amount <= 0 or Game.level >= Game.MAX_LEVEL:
		return
	Combat.damage_number(get_parent(), from_pos + Vector2(0, -16), amount, Color(0.55, 1, 0.55), "+%d XP")
	Game.xp += amount
	var leveled := false
	while Game.level < Game.MAX_LEVEL and Game.xp >= Game.xp_to_next(Game.level):
		Game.xp -= Game.xp_to_next(Game.level)
		Game.level += 1
		leveled = true
	if leveled:
		max_life = int(round(float(stats.get("life", 100)) * pow(Game.LIFE_GROWTH, Game.level - 1) * Game.attr_factor("vitalidade")))
		life = max_life
		health_changed.emit(life, max_life)
		_level_up_text()
		leveled_up.emit(Game.level)
	xp_changed.emit(Game.xp, Game.xp_to_next(Game.level), Game.level)


func _level_up_text() -> void:
	var l := Label.new()
	l.text = "Nível %d!" % Game.level
	l.add_theme_font_override("font", load("res://assets/fonts/PixelOperator-Bold.ttf"))
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	l.position = Vector2(-24, -86)
	l.z_index = 20
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", -110.0, 1.4)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.4).set_delay(0.6)
	tw.tween_callback(l.queue_free)


func can_use_skill() -> bool:
	return Game.skill_unlocked and not skill.is_empty() and _skill_cd <= 0.0 and resource >= float(skill.get("cost", 0))


## Recarga da habilidade para a HUD (1 = acabou de usar; 1 também se faltar recurso).
func skill_fraction() -> float:
	if skill.is_empty():
		return 1.0
	if _skill_cd > 0.0:
		return clampf(_skill_cd / float(skill.get("cooldown", 1.0)), 0.0, 1.0)
	return 0.0 if resource >= float(skill.get("cost", 0)) else 1.0


## Botão direito: guerreiro e arqueiro soltam na hora; o mago carrega enquanto segura.
func _read_skill_input(delta: float) -> void:
	if _charging:
		_charge = minf(_charge + delta, float(skill.get("charge", 1.0)))
		_sprite.modulate = Color.WHITE.lerp(Color(0.6, 0.8, 1.6), _charge / float(skill.get("charge", 1.0)))
		if not Input.is_action_pressed("skill"):
			_charging = false
			_sprite.modulate = Color.WHITE
			var t := _charge / float(skill.get("charge", 1.0))
			_cast_skill(lerpf(float(skill["mult"]), float(skill.get("mult_max", skill["mult"])), t))
		return
	if not Input.is_action_just_pressed("skill") or attacking or not can_use_skill():
		return
	var m := get_global_mouse_position()
	aim_point = m if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else null
	if skill.has("charge"):
		_charging = true
		_charge = 0.0
	else:
		_cast_skill(float(skill["mult"]))


func _cast_skill(mult: float) -> void:
	if not can_use_skill():
		return
	resource -= float(skill.get("cost", 0))
	_emit_resource()
	_skill_cd = float(skill.get("cooldown", 1.0))
	_pending = {"kind": skill["kind"], "mult": mult}
	if aim_point != null:
		facing = SpriteLoader.direction_from_vector(aim_point - global_position)
	elif target and is_instance_valid(target):
		facing = SpriteLoader.direction_from_vector(target.global_position - global_position)
	attacking = true
	_released = false
	_play(stats.get("attack", "attack"), true)  # habilidade sem "sacar": puxa e solta direto


func can_use_skill2() -> bool:
	return Game.skill2_unlocked and not skill2.is_empty() and not attacking and _skill2_cd <= 0.0 		and resource >= float(skill2.get("cost", 0))


func skill2_fraction() -> float:
	if skill2.is_empty():
		return 1.0
	if _skill2_cd > 0.0:
		return clampf(_skill2_cd / float(skill2.get("cooldown", 1.0)), 0.0, 1.0)
	return 0.0 if resource >= float(skill2.get("cost", 0)) else 1.0


## Tecla 1: machadinha na direção do mouse; meteoro e chuva de flechas caem no ponto clicado
## (limitado ao alcance da habilidade).
func _cast_skill2(alvo := Vector2.INF) -> void:
	if not can_use_skill2():
		return
	resource -= float(skill2.get("cost", 0))
	_emit_resource()
	_skill2_cd = float(skill2.get("cooldown", 1.0))
	var m := get_global_mouse_position() if alvo == Vector2.INF else alvo
	var alc := float(skill2.get("range", 200))
	var ponto := global_position + (m - global_position).limit_length(alc)
	aim_point = m
	_pending = {"kind": skill2["kind"], "mult": float(skill2["mult"]), "ponto": ponto,
		"alvo": _alvo_perto(m, alc)}
	facing = SpriteLoader.direction_from_vector(m - global_position)
	attacking = true
	_released = false
	_play(stats.get("attack", "attack"), true)


## Inimigo vivo mais perto do ponto mirado (até 56 px dele e dentro do alcance): a habilidade trava nele.
func _alvo_perto(ponto: Vector2, alc: float) -> Node2D:
	var melhor: Node2D = null
	var dist := 56.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_dead() or e.global_position.distance_to(global_position) > alc + 40.0:
			continue
		var d: float = e.global_position.distance_to(ponto)
		if d < dist:
			dist = d
			melhor = e
	return melhor


## Mantém o efeito em cima do alvo durante `dur` segundos; devolve onde o alvo terminou.
func _seguir(efeito: Node2D, alvo, pt: Vector2, dur: float, desvio := Vector2.ZERO) -> Vector2:
	var t := 0.0
	while t < dur:
		await get_tree().process_frame
		t += get_process_delta_time()
		if alvo != null and is_instance_valid(alvo) and not alvo.is_dead():
			pt = alvo.global_position
		if is_instance_valid(efeito):
			efeito.global_position = pt + desvio
	return pt


func _dano_em_area(centro: Vector2, raio: float, dmg: int) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_dead() and e.global_position.distance_to(centro) <= raio:
			e.take_damage(dmg, (e.global_position - centro).normalized())
			gain_resource(_res_cfg.get("on_hit", 0))


func use_potion(slot: String) -> void:
	if potion_cd[slot] > 0.0:
		return
	var p: Dictionary = POTION_SIZES[potion_size[slot]]
	potion_cd[slot] = p["cd"]
	if POTION_KIND[slot] == "vida":
		var heal := int(round(max_life * p["amount"]))
		life = mini(life + heal, max_life)
		Combat.damage_number(get_parent(), global_position, heal, Color(0.4, 1, 0.45), "+%d")
		health_changed.emit(life, max_life)
	else:
		var gain := int(round(max_resource * p["amount"]))
		resource = minf(resource + gain, max_resource)
		Combat.damage_number(get_parent(), global_position, gain, Color(0.45, 0.65, 1), "+%d")
		_emit_resource()


## Troca o tamanho da poção de um atalho (só se ela não estiver recarregando).
func set_potion_size(slot: String, size: String) -> void:
	if potion_cd[slot] <= 0.0:
		potion_size[slot] = size


## Ganho de recurso em combate (raiva ao causar/receber dano). Zera o tempo fora de combate.
func gain_resource(amount: float) -> void:
	_combat_timer = 0.0
	if amount == 0:
		return
	resource = clampf(resource + amount, 0.0, max_resource)
	_emit_resource()


func _emit_resource() -> void:
	resource_changed.emit(int(resource), max_resource, resource_kind)


## Quanto falta da recarga de uma poção (1 = acabou de usar, 0 = pronta).
func potion_fraction(slot: String) -> float:
	return clampf(potion_cd[slot] / float(POTION_SIZES[potion_size[slot]]["cd"]), 0.0, 1.0)


## Quanto falta da recarga do ataque (1 = acabou de atacar, 0 = pronto); usado pela HUD.
func cooldown_fraction() -> float:
	return clampf(_cooldown / attack_interval(), 0.0, 1.0)


## quick = tiro durante o movimento: sem "sacar" e com o gesto acelerado para
## caber em QUICK_SHOT segundos, para a pausa ser curta.
func _start_attack(quick := false) -> void:
	attacking = true
	_released = false
	_cooldown = attack_interval()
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
	if _spinning:
		return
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
	if not _pending.is_empty():
		var pend := _pending
		_pending = {}
		_release_skill(pend, hand, dir, world)
		aim_point = null
		return
	if stats.has("trail"):
		Effects.spawn(world, stats["trail"], hand + dir * 18.0, dir.angle())
		_melee_hit(dir)
	if stats.has("projectile"):
		var p := Projectile.create(stats["projectile"], dir, stats.get("projectile_speed", 300.0),
			stats.get("range", 150.0), damage(), stats.get("impact", ""), "player")
		p.global_position = hand + dir * 14.0
		world.add_child(p)
	aim_point = null


func _release_skill(pend: Dictionary, hand: Vector2, dir: Vector2, world: Node) -> void:
	var dmg := int(round(damage() * float(pend["mult"])))
	match pend["kind"]:
		"spin":
			_spin(dmg, world)
		"blast":
			var p := Projectile.create(stats["projectile"], dir, stats.get("projectile_speed", 300.0),
				stats.get("range", 150.0) * float(skill.get("range_mult", 1.0)), dmg, stats.get("impact", ""), "player")
			p.area = float(skill.get("radius", 40))
			p.scale = Vector2.ONE * 2.0
			p.global_position = hand + dir * 14.0
			world.add_child(p)
		"machadinha":
			var mc := Machadinha.new()
			mc.dono = self
			mc.direcao = dir
			mc.alcance = float(skill2.get("range", 200))
			mc.alvo = pend.get("alvo")
			mc.dano = dmg
			world.add_child(mc)
			mc.global_position = hand + dir * 10.0
		"meteoro":
			var pt: Vector2 = pend["ponto"]
			var ef := EfeitoFolha.tocar(world, "res://assets/effects/meteoro/meteoro", pt, 18.0, 1)
			pt = await _seguir(ef, pend.get("alvo"), pt, 0.42)  # o meteoro toca o chão no 8º quadro
			_dano_em_area(pt, float(skill2.get("radius", 48)), dmg)
		"chuva":
			var pc: Vector2 = pend["ponto"]
			var ec := EfeitoFolha.tocar(world, "res://assets/effects/chuva_flechas/chuva_flechas", pc + Vector2(-20, 0), 24.0, 1)
			for t in [0.55, 0.2, 0.2]:
				pc = await _seguir(ec, pend.get("alvo"), pc, t, Vector2(-20, 0))
				_dano_em_area(pc, float(skill2.get("radius", 52)), dmg)
		"triple":
			var spread := deg_to_rad(float(skill.get("spread", 15)))
			for a in [-spread, 0.0, spread]:
				var d := dir.rotated(a)
				var p := Projectile.create(stats["projectile"], d, stats.get("projectile_speed", 300.0),
					stats.get("range", 150.0) * float(skill.get("range_mult", 1.0)), dmg, stats.get("impact", ""), "player")
				p.global_position = hand + d * 14.0
				world.add_child(p)


## Giro improvisado: o personagem vira pelas 8 direções com o rastro do machado em volta
## e acerta todos os inimigos dentro do raio.
func _spin(dmg: int, world: Node) -> void:
	attacking = true
	_spinning = true
	var dirs := ["south", "south-west", "west", "north-west", "north", "north-east", "east", "south-east"]
	var start := dirs.find(facing)
	var hand := Vector2(0, -HAND_HEIGHT)
	Redemoinho.criar(self, float(skill.get("radius", 56)))
	if _offsets.has("spin"):
		# giro do PixelLab: uma volta inteira vista de frente, serve para qualquer direção
		facing = "south"
		_play("spin", true)
		var dur := _sprite.sprite_frames.get_frame_count("spin_south") / _sprite.sprite_frames.get_animation_speed("spin_south")
		await get_tree().create_timer(dur * 0.45).timeout  # o golpe acerta no meio da volta
	else:
		# sem animação própria: troca as 8 direções rapidamente
		for i in 8:
			var f: String = dirs[(start + i) % 8]
			facing = f
			_play("idle", true)
			var v := SpriteLoader.vector_from_direction(f)
			Effects.spawn(world, stats.get("trail", "rastro_machado"), global_position + hand + v * 22.0, v.angle())
			await get_tree().create_timer(0.045).timeout
	var radius := float(skill.get("radius", 56))
	for e in get_tree().get_nodes_in_group("enemies"):
		var to: Vector2 = e.global_position - global_position
		if not e.is_dead() and to.length() <= radius:
			e.take_damage(dmg, to.normalized())
			e.shove(to if to.length() > 1.0 else Vector2.RIGHT.rotated(randf() * TAU), float(skill.get("push", 0)), float(skill.get("stun", 0)))
			gain_resource(_res_cfg.get("on_hit", 0))
	if _anim == "spin" and _sprite.is_playing():
		await _sprite.animation_finished
	facing = dirs[start]
	_spinning = false
	attacking = false
	_play("idle", true)


## Golpe corpo a corpo: acerta inimigos dentro do alcance e à frente (arco de ~120°).
func _melee_hit(dir: Vector2) -> void:
	var reach: float = stats.get("range", 40.0) + 12.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var to: Vector2 = e.global_position - global_position
		if to.length() <= reach and (to.length() < 6.0 or dir.angle_to(to) > -1.05 and dir.angle_to(to) < 1.05):
			e.take_damage(damage(), to.normalized())
			gain_resource(_res_cfg.get("on_hit", 0))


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
