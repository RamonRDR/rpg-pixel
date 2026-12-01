extends Node
## Teste automático: godot --path . -- --autotest <pasta>
## 1) anda nas 8 direções; 2) cada classe ataca um soldado e causa dano;
## 3) o soldado bate no jogador de perto; 4) o lanceiro acerta de longe.
## Salva screenshots e imprime os resultados.

var out := "user://"
var main: Node


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		out = args[1]
	main = get_parent()
	_run.call_deferred()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name))


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	await get_tree().physics_frame


func _select(idx: int) -> void:
	var p: Player = main.player
	while p.character_index != idx:
		p.next_character()


func _run() -> void:
	var p: Player = main.player
	await _wait(0.5)
	var combos := {
		"south": ["move_down"], "south-east": ["move_down", "move_right"],
		"east": ["move_right"], "north-east": ["move_up", "move_right"],
		"north": ["move_up"], "north-west": ["move_up", "move_left"],
		"west": ["move_left"], "south-west": ["move_down", "move_left"],
	}
	var ok_dirs := 0
	for dir in combos:
		for a in combos[dir]:
			Input.action_press(a)
		await _wait(0.25)
		for a in combos[dir]:
			Input.action_release(a)
		ok_dirs += int(p.facing == dir)
	print("direcoes corretas: ", ok_dirs, "/8")

	# cada classe ataca um soldado à frente (leste), na distância do seu alcance
	for idx in [0, 2, 4]:
		await _clear_enemies()
		_select(idx)
		p.life = p.max_life
		var dist: float = minf(p.stats["range"] - 6.0, 120.0)
		var e: Enemy = main.spawn_enemy("soldado_brannoch", p.global_position + Vector2(dist, 0))
		e.stats = e.stats.duplicate()
		e.stats["aggro"] = 0.0  # fica parado para o teste de dano
		await _wait(0.2)
		p.facing = "east"
		var before := e.life
		Input.action_press("attack")
		await _wait(2.6)
		Input.action_release("attack")
		await _shot("combate_%s.png" % Player.CHARACTERS[idx].get_file())
		print(Player.CHARACTERS[idx].get_file(), ": vida do soldado ", before, " -> ", e.life if is_instance_valid(e) else 0,
			"  morto=", (not is_instance_valid(e)) or e.is_dead())
		await _wait(0.5)

	# mira: arqueiro acerta inimigo num ângulo "entre" as 8 direções (25°)
	await _clear_enemies()
	_select(4)
	var odd: Enemy = main.spawn_enemy("soldado_brannoch", p.global_position + Vector2(120, 0).rotated(deg_to_rad(25)))
	odd.stats = odd.stats.duplicate()
	odd.stats["aggro"] = 0.0
	await _wait(0.2)
	Input.action_press("attack")
	await _wait(1.6)
	Input.action_release("attack")
	print("mira 25 graus (arqueiro): vida ", 300, " -> ", odd.life if is_instance_valid(odd) else 0)

	# alvo travado fora do alcance: o mago anda até ele e ataca
	await _clear_enemies()
	_select(2)
	var far: Enemy = main.spawn_enemy("soldado_brannoch", p.global_position + Vector2(-280, 60))
	far.stats = far.stats.duplicate()
	far.stats["aggro"] = 0.0
	await _wait(0.2)
	var start := p.global_position
	p.target = far
	await _wait(4.0)
	print("andar ate o alvo (mago): andou ", int(start.distance_to(p.global_position)), " px, vida ", 300, " -> ",
		far.life if is_instance_valid(far) else 0)

	# atirar andando: arqueiro com alvo travado continua atirando enquanto anda
	await _clear_enemies()
	_select(4)
	var mov: Enemy = main.spawn_enemy("soldado_brannoch", p.global_position + Vector2(100, 0))
	mov.stats = mov.stats.duplicate()
	mov.stats["aggro"] = 0.0
	await _wait(0.2)
	p.target = mov
	Input.action_press("move_down")
	var shots := 0
	for i in 120:
		await get_tree().physics_frame
		for n in main.entities.get_children():
			if n is Projectile and n.team == "player" and not n.has_meta("contado"):
				n.set_meta("contado", true)
				shots += 1
	Input.action_release("move_down")
	await _shot("atirar_andando.png")
	print("atirar andando (arqueiro, 2 s): tiros ", shots, ", vida ", 300, " -> ", mov.life if is_instance_valid(mov) else 0)

	# soldado ataca o jogador de perto
	await _clear_enemies()
	_select(0)
	p.life = p.max_life
	main.spawn_enemy("soldado_brannoch", p.global_position + Vector2(60, 0))
	await _wait(3.0)
	await _shot("soldado_ataca.png")
	print("jogador apos soldado: ", p.life, "/", p.max_life)

	# lanceiro acerta de longe
	await _clear_enemies()
	p.life = p.max_life
	p.global_position += Vector2(0, 200)
	main.spawn_enemy("lanceiro_brannoch", p.global_position + Vector2(140, 0))
	var saw_spear := false
	for i in 300:
		await get_tree().physics_frame
		for n in main.entities.get_children():
			if n is Projectile and n.team == "enemy":
				saw_spear = true
		if i == 150:
			await _shot("lanceiro_ataca.png")
	print("lanca vista=", saw_spear, "  jogador apos lanceiro: ", p.life, "/", p.max_life)
	get_tree().quit()
