extends Node
## Teste automático: godot --path . -- --autotest <pasta>
## Anda nas 8 direções e ataca, tirando um screenshot de cada uma.

var out := "user://"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		out = args[1]
	_run.call_deferred()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name))


func _run() -> void:
	var p: Player = get_parent().player
	await get_tree().create_timer(0.5).timeout
	var combos := {
		"south": ["move_down"], "south-east": ["move_down", "move_right"],
		"east": ["move_right"], "north-east": ["move_up", "move_right"],
		"north": ["move_up"], "north-west": ["move_up", "move_left"],
		"west": ["move_left"], "south-west": ["move_down", "move_left"],
	}
	var i := 0
	for dir in combos:
		for a in combos[dir]:
			Input.action_press(a)
		await get_tree().create_timer(0.35).timeout
		await _shot("%02d_walk_%s.png" % [i, dir])
		for a in combos[dir]:
			Input.action_release(a)
		print(dir, " -> facing ", p.facing, " pos ", p.position.round())
		i += 1
	Input.action_press("attack")
	await get_tree().physics_frame
	Input.action_release("attack")
	await get_tree().create_timer(0.25).timeout
	await _shot("99_attack.png")
	print("atacando=", p.attacking)
	get_tree().quit()
