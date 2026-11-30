extends Node
## Teste automático da fatia: rode com
##   godot --path . -- --autotest <pasta_de_saida>
## Tira screenshots, anda, apanha, ataca e confere vida dos dois lados.

var world: Node
var out := "user://"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		out = args[1]
	world = get_parent()
	_run.call_deferred()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name))


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _run() -> void:
	var p: Player = world.player
	await _wait(1.0)
	await _shot("01_inicio.png")

	# Anda em várias direções
	for action in ["move_up", "move_right", "move_down", "move_left"]:
		Input.action_press(action)
		await _wait(0.4)
		Input.action_release(action)
	print("andou: ", p.position, " facing ", p.facing)

	var mobs := get_tree().get_nodes_in_group("mobs")
	print("mobs: ", mobs.size(), " ", mobs.map(func(m): return m.sprite.sprite_frames.get_animation_names().size()))
	var mob: Mob = mobs[0]
	p.position = mob.position + Vector2(0, 30)
	await _wait(2.5)
	await _shot("02_combate.png")
	print("vida do jogador depois de apanhar: ", p.hp)

	var hp_before := mob.hp
	for i in 8:
		if not is_instance_valid(mob) or mob.dead:
			break
		p.facing = Assets.dir_from_vector(mob.position - p.position)
		Input.action_press("attack")
		await get_tree().physics_frame
		Input.action_release("attack")
		await _wait(0.6)
	print("mob: vida ", hp_before, " -> ", mob.hp if is_instance_valid(mob) else 0,
		" morto=", (not is_instance_valid(mob)) or mob.dead)
	await _shot("03_depois.png")

	p.take_damage(999, Vector2.UP)
	await _wait(1.5)
	await _shot("04_morte.png")
	print("jogador morto=", p.dead)
	get_tree().quit()
