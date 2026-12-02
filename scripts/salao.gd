extends Node2D
## Cena do salão do trono (ato 1, sem diálogo ainda): carrega o mapa do Tiled,
## posiciona a família real, Merlin, Sir Bors, os guardas e o Edwin nos pontos
## marcados, e o jogador anda pelo salão.

const MAP := "res://maps/salao_do_trono.tmx"
## ponto do mapa -> (pasta do personagem, direção em que fica virado)
const CAST := {
	"rei": ["res://assets/npcs/rei_artos", "south"],
	"rainha": ["res://assets/npcs/rainha_gwenna", "south"],
	"principe": ["res://assets/npcs/principe_elric", "south"],
	"princesa": ["res://assets/npcs/princesa_elaine", "south"],
	"merlin": ["res://assets/npcs/merlin", "south"],
	"sir_bors": ["res://assets/npcs/sir_bors", "south-east"],
	"guarda_1": ["res://assets/characters/viking_mulher", "north"],
	"guarda_2": ["res://assets/characters/mago", "north"],
}

var player: Player
var map := TmxMap.new()
var npcs := {}  ## ponto -> {"s": AnimatedSprite2D, "c": dados do personagem}
var dialogue := DialogueBox.new()
const ROTEIRO := "res://data/dialogos/prologo.json"


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	_setup_input()
	add_child(map)
	var dark := CanvasModulate.new()  # salão levemente escurecido; os fogos iluminam
	dark.color = Color(0.62, 0.6, 0.7)
	add_child(dark)
	map.load_map(MAP)
	for point in CAST:
		var c: Array = CAST[point]
		_spawn_npc(c[0], c[1], map.get_point(point), point)
	player = Player.new()
	player.position = map.get_point("jogador", map.size / 2)
	player.facing = "north"
	map.entities.add_child(player)
	for c in player.get_children():
		if c is Camera2D:
			_limit_camera(c)
	_setup_door()
	_spawn_guards()
	add_child(dialogue)
	_run_script(ROTEIRO)
	var hint := Label.new()
	hint.text = "Salão do trono  |  WASD/setas: andar  |  Tab: trocar herói  |  Enter/clique: avançar diálogo  |  O: abrir a porta (teste)"
	hint.add_theme_font_size_override("font_size", 8)
	hint.modulate = Color(1, 1, 1, 0.7)
	hint.position = Vector2(6, 4)
	var layer := CanvasLayer.new()
	layer.add_child(hint)
	add_child(layer)


## Porta de saída: 3 quadros (fechada, meio aberta, aberta) encaixados no arco do fundo.
const DOOR_TEX := "res://maps/porta_salao.png"
const DOOR_POS := Vector2(341, 495)  ## canto superior esquerdo do vão
const DOOR_SIZE := Vector2(87, 73)
var door: AnimatedSprite2D
var door_block: StaticBody2D
var door_open := false


func _setup_door() -> void:
	var strip: Texture2D = load(DOOR_TEX)
	var frames := SpriteFrames.new()
	frames.set_animation_loop("default", false)
	frames.set_animation_speed("default", 6)
	for i in 3:
		var at := AtlasTexture.new()
		at.atlas = strip
		at.region = Rect2(i * DOOR_SIZE.x, 0, DOOR_SIZE.x, DOOR_SIZE.y)
		frames.add_frame("default", at)
	door = AnimatedSprite2D.new()
	door.sprite_frames = frames
	door.centered = false
	door.position = DOOR_POS
	door.frame = 0
	map.ground.add_child(door)  # faz parte da parede: fica sob os personagens
	var arch := Sprite2D.new()  # pedras do arco: por cima de quem passa pela porta
	arch.texture = load("res://maps/arco_porta.png")
	arch.centered = false
	arch.position = Vector2(322, 466)
	arch.z_index = 5
	add_child(arch)
	_add_door_block()


func _add_door_block() -> void:
	door_block = StaticBody2D.new()  # porta fechada bloqueia o vão
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(DOOR_SIZE.x, 12)
	cs.shape = r
	cs.position = DOOR_POS + Vector2(DOOR_SIZE.x / 2, DOOR_SIZE.y - 30)
	door_block.add_child(cs)
	add_child(door_block)


func close_door() -> void:
	if not door_open:
		return
	door_open = false
	door.play_backwards("default")
	_add_door_block()


## Abertura da cena: a porta abre, o arauto Edwin entra correndo pelo tapete
## até diante do rei, e a porta se fecha atrás dele.
const HERALD_PATH := [Vector2(384, 566), Vector2(400, 440), Vector2(400, 300), Vector2(384, 282)]
const HERALD_SPEED := 85.0


func _herald_entrance() -> void:
	var c := SpriteLoader.load_character("res://assets/npcs/edwin")
	var h := AnimatedSprite2D.new()
	h.sprite_frames = c["frames"]
	h.position = HERALD_PATH[0]
	h.visible = false
	map.entities.add_child(h)
	npcs["edwin"] = {"s": h, "c": c}
	await _cam_to(396, 0.9)  # a câmera desce até a porta
	open_door()
	await door.animation_finished
	h.visible = true
	_cam_follow = h  # e sobe junto com o Edwin
	h.offset = c["offsets"]["walk"]
	h.speed_scale = 1.6  # passinhos rápidos: "correndinho"
	for i in range(1, HERALD_PATH.size()):
		var to: Vector2 = HERALD_PATH[i]
		h.play("walk_" + SpriteLoader.direction_from_vector(to - h.position))
		var t := create_tween()
		t.tween_property(h, "position", to, h.position.distance_to(to) / HERALD_SPEED)
		if i == 2:
			close_door()  # já passou da porta
		await t.finished
	h.speed_scale = 1.0
	h.offset = c["offsets"]["idle"]
	h.play("idle_north")
	_cam_follow = null
	await _cam_to(268, 0.6)


## Abre a porta (no futuro, chamado quando a cerimônia terminar).
func open_door() -> void:
	if door_open:
		return
	door_open = true
	door.play("default")
	if is_instance_valid(door_block):
		door_block.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_O:
		open_door()


var _cam_follow: Node2D = null  ## durante a cena, a câmera acompanha este personagem


func _cam_to(y: float, dur: float) -> void:
	var t := create_tween()
	t.tween_property(_scene_cam, "position:y", clampf(y, 180, 396), dur).set_trans(Tween.TRANS_SINE)
	await t.finished


func _physics_process(_delta: float) -> void:
	if _scene_cam and is_instance_valid(_cam_follow):
		var y := clampf(_cam_follow.position.y - 20, 180, 396)
		_scene_cam.position.y = lerpf(_scene_cam.position.y, y, 0.12)
	# saída: chegar à porta pergunta se quer sair do castelo
	if player.is_physics_processing() and not _asking 			and player.position.y > DOOR_POS.y + DOOR_SIZE.y - 46 			and player.position.x > DOOR_POS.x and player.position.x < DOOR_POS.x + DOOR_SIZE.x:
		_ask_exit()


var _asking := false


func _ask_exit() -> void:
	_asking = true
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	var r := await dialogue.ask("", "", "Deseja sair do Salão do Trono e ir para o Pátio Interno?", ["Sim", "Não"])
	if r == 0:
		open_door()
		var fade := ColorRect.new()
		fade.color = Color(0, 0, 0, 0)
		fade.size = Vector2(640, 360)
		var l := CanvasLayer.new()
		l.layer = 20
		l.add_child(fade)
		add_child(l)
		var t := create_tween()
		t.tween_property(fade, "color:a", 1.0, 0.8)
		await t.finished
		var msg := Label.new()
		msg.text = "Pátio interno: em construção"
		msg.add_theme_font_override("font", DialogueBox.FONT)
		msg.add_theme_font_size_override("font_size", 16)
		msg.position = Vector2(220, 170)
		l.add_child(msg)
		return
	player.position.y = DOOR_POS.y + DOOR_SIZE.y - 60  # volta um passo para dentro
	player.set_physics_process(true)
	await get_tree().create_timer(0.3).timeout
	_asking = false


## Limita a câmera ao tamanho do mapa: nunca mostra a borda preta.
func _limit_camera(cam: Camera2D) -> void:
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(map.size.x)
	cam.limit_bottom = int(map.size.y)


## Executa o roteiro de uma cena (falas, andar, virar, porta). O jogador fica parado.
func _run_script(path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var who: Dictionary = data["falantes"]
	await get_tree().process_frame
	_set_player_control(false)
	for step in data["passos"]:
		if step.has("esperar"):
			await get_tree().create_timer(float(step["esperar"])).timeout
		elif step.has("fala"):
			var w: Array = who[step["fala"]]
			await dialogue.say(w[0], w[1], step["texto"], float(step.get("auto", 0.0)))
		elif step.has("entrada_arauto"):
			dialogue.close()
			await _herald_entrance()
		elif step.has("andar"):
			dialogue.close()
			var to := Vector2(step["para"][0], step["para"][1])
			var spd := float(step.get("velocidade", 45.0))
			var end_dir := str(step.get("dir", ""))
			if step.get("junto", false):  # "junto": anda enquanto a cena continua
				_walk(step["andar"], to, spd, end_dir)
			else:
				await _walk(step["andar"], to, spd, end_dir)
		elif step.has("virar"):
			_face(step["virar"], step["dir"])
		elif step.has("guardas"):
			if step["guardas"] == "sair":
				dialogue.close()
				await _guards_exit_scene()
			else:
				_guards_do(step["guardas"])
		elif step.has("abrir_porta"):
			dialogue.close()
			open_door()
	dialogue.close()
	_set_player_control(true)


var _scene_cam: Camera2D
var _player_cam: Camera2D


## Durante a cena, o jogador fica parado e a câmera mostra o trono e o tapete.
func _set_player_control(on: bool) -> void:
	player.set_physics_process(on)
	if not on:
		player.velocity = Vector2.ZERO
		_player_cam = get_viewport().get_camera_2d()
		_scene_cam = Camera2D.new()
		_scene_cam.position = Vector2(384, 268)
		_limit_camera(_scene_cam)
		add_child(_scene_cam)
		_scene_cam.make_current()
	elif _scene_cam:
		if _player_cam:
			_player_cam.make_current()
		_scene_cam.queue_free()


func _face(npc: String, dir: String) -> void:
	var n: Dictionary = npcs[npc]
	n["s"].offset = n["c"]["offsets"]["idle"]
	n["s"].play("idle_" + dir)


func _walk(npc: String, to: Vector2, speed := 45.0, end_dir := "") -> void:
	var n: Dictionary = npcs[npc]
	var s: AnimatedSprite2D = n["s"]
	s.offset = n["c"]["offsets"]["walk"]
	s.speed_scale = clampf(speed / 45.0, 1.0, 1.8)
	s.play("walk_" + SpriteLoader.direction_from_vector(to - s.position))
	var t := create_tween()
	t.tween_property(s, "position", to, s.position.distance_to(to) / speed)
	await t.finished
	s.speed_scale = 1.0
	if end_dir != "":
		_face(npc, end_dir)


## Guarda de honra: duas fileiras viradas para o tapete.
const GUARD := "res://assets/npcs/guarda_real"
const GUARD_ROWS := [252, 282, 312, 342, 372, 402, 432, 462]
const GUARD_X := {"east": 318, "west": 450}  ## fileira da esquerda olha para leste
## Na ordem do Sir Bors, as 3 fileiras de baixo saem com ele; as 3 de cima formam
## uma linha de proteção diante do trono, na altura dos braseiros de cima.
const EXIT_ROWS := [342, 372, 402, 432, 462]
const TOP_ROWS := [252, 282, 312]  ## formam a linha diante do trono; as de baixo ficam no lugar
const LINE_Y := 256.0
const LINE_X := [300, 334, 368, 400, 434, 468]
var guards := []


func _spawn_guards() -> void:
	var c := SpriteLoader.load_character(GUARD)
	for dir in GUARD_X:
		for y in GUARD_ROWS:
			var s := AnimatedSprite2D.new()
			s.sprite_frames = c["frames"]
			s.offset = c["offsets"]["idle"]
			s.position = Vector2(GUARD_X[dir], y)
			s.play("idle_" + dir)
			map.entities.add_child(s)
			guards.append({"s": s, "c": c, "dir": dir})


## Ações da guarda no roteiro: cerimonia, arco, baixar, sair. Não bloqueiam a cena.
func _guards_do(what: String) -> void:
	for i in guards.size():
		var g: Dictionary = guards[i]
		var s: AnimatedSprite2D = g["s"]
		match what:
			"cerimonia":
				_guard_play(g, "cerimonia", false)
			"arco":
				_guard_play(g, "arco", false)
			"baixar":
				_guard_lower(g)
			"proteger":
				_guard_to_line(g)


## Sir Bors, chefe da guarda, entra no corredor pela frente dos guardas e desce pelo
## meio dos recrutas; os guardas entram atrás dele em coluna dupla, fileira por fileira.
## A câmera acompanha a tropa até a porta e depois volta ao trono.
const BORS_SPEED := 95.0
const AISLE_TOP := 240.0


func _guards_exit_scene() -> void:
	var b: Dictionary = npcs["sir_bors"]
	var bs: AnimatedSprite2D = b["s"]
	bs.offset = b["c"]["offsets"]["walk"]
	bs.speed_scale = 1.6
	_cam_follow = bs
	var start := bs.position
	var bors_path: Array = [Vector2(start.x, AISLE_TOP), Vector2(384, AISLE_TOP), Vector2(384, 540), Vector2(384, 600)]
	_run_path(bs, b["c"], bors_path, "walk")
	var to_aisle: float = start.distance_to(bors_path[0]) + bors_path[0].distance_to(bors_path[1])
	var last: Dictionary
	var last_delay := -1.0
	for g in _exit_guards():
		var delay: float = _guard_slot_delay(g, to_aisle)
		if delay > last_delay:
			last_delay = delay
			last = g
	for g in _exit_guards():
		if g != last:
			_guard_exit(g, _guard_slot_delay(g, to_aisle))
	await get_tree().create_timer(maxf(0.0, last_delay - 0.2)).timeout
	_cam_follow = last["s"]
	await _guard_exit(last, 0.2)
	_cam_follow = null
	await get_tree().create_timer(0.3).timeout
	await _cam_to(268, 1.0)


## Cada fileira ocupa uma vaga atrás do Sir Bors, espaçada como as fileiras (30 px):
## o guarda sai do lugar na hora exata em que a vaga dele passa pela sua altura.
const COLUMN_GAP := 30.0


func _guard_slot_delay(g: Dictionary, to_aisle: float) -> float:
	var s: AnimatedSprite2D = g["s"]
	var row := EXIT_ROWS.find(int(s.position.y))
	var slot_time := (to_aisle + (s.position.y - AISLE_TOP) + COLUMN_GAP * (row + 1)) / BORS_SPEED
	var side_step := absf(s.position.x - (374.0 if g["dir"] == "east" else 394.0)) / BORS_SPEED
	return maxf(0.0, slot_time - side_step)


func _exit_guards() -> Array:
	return guards.filter(func(g): return int(g["s"].position.y) in EXIT_ROWS)


## Guarda das fileiras de cima: termina de pegar o escudo e vai para a linha diante do trono.
func _guard_to_line(g: Dictionary) -> void:
	var s: AnimatedSprite2D = g["s"]
	var y := int(s.position.y)
	if not y in TOP_ROWS:
		return
	var top := TOP_ROWS
	var slot: int = top.find(y) if g["dir"] == "east" else 3 + (2 - top.find(y))
	var to := Vector2(LINE_X[slot], LINE_Y)
	await get_tree().create_timer(0.1).timeout
	while s.is_playing() and (s.animation.begins_with("arco") or s.animation.begins_with("cerimonia")):
		await s.animation_finished
	s.offset = g["c"]["offsets"]["correr"]
	var d := SpriteLoader.direction_from_vector(to - s.position)
	d = {"east": "south-east", "west": "south-west", "north": "south", "north-east": "south-east", "north-west": "south-west"}.get(d, d)
	s.play("correr_" + d)
	var t := create_tween()
	t.tween_property(s, "position", to, s.position.distance_to(to) / 70.0)
	await t.finished
	s.offset = g["c"]["offsets"]["idle"]
	s.play("idle_south")  # de frente para a sala, espada na mão


func _run_path(s: AnimatedSprite2D, c: Dictionary, path: Array, anim: String) -> void:
	for to: Vector2 in path:
		s.play("%s_%s" % [anim, SpriteLoader.direction_from_vector(to - s.position)])
		var t := create_tween()
		t.tween_property(s, "position", to, s.position.distance_to(to) / 95.0)
		await t.finished
	s.visible = false


func _guard_play(g: Dictionary, anim: String, backwards: bool) -> void:
	var s: AnimatedSprite2D = g["s"]
	s.offset = g["c"]["offsets"][anim]
	if backwards:
		s.play_backwards("%s_%s" % [anim, g["dir"]])
	else:
		s.play("%s_%s" % [anim, g["dir"]])


func _guard_lower(g: Dictionary) -> void:
	var s: AnimatedSprite2D = g["s"]
	_guard_play(g, "arco", true)  # baixa a espada
	await s.animation_finished
	_guard_play(g, "cerimonia", true)  # pega o escudo
	await s.animation_finished
	s.offset = g["c"]["offsets"]["idle"]
	if int(s.position.y) in TOP_ROWS or int(s.position.y) in EXIT_ROWS:
		s.play("idle_south")  # já se vira para a porta
	else:
		_guard_play(g, "cerimonia", false)  # fileiras de baixo voltam à guarda de honra


func _guard_exit(g: Dictionary, delay: float) -> void:
	var s: AnimatedSprite2D = g["s"]
	await get_tree().create_timer(delay).timeout
	while s.is_playing() and (s.animation.begins_with("arco") or s.animation.begins_with("cerimonia")):
		await s.animation_finished  # termina de baixar a espada e pegar o escudo
	var col_x := 374.0 if g["dir"] == "east" else 394.0  # coluna dupla no tapete
	var path := [Vector2(col_x, s.position.y + COLUMN_GAP * 0.25), Vector2(col_x, 610)]
	s.offset = g["c"]["offsets"]["correr"]
	for to: Vector2 in path:
		var d := SpriteLoader.direction_from_vector(to - s.position)
		d = {"east": "south-east", "west": "south-west"}.get(d, d)
		if not d in ["south", "south-east", "south-west"]:
			d = "south"
		s.play("correr_" + d)
		var t := create_tween()
		t.tween_property(s, "position", to, s.position.distance_to(to) / BORS_SPEED)
		await t.finished
	s.visible = false


func _spawn_npc(folder: String, dir: String, pos: Vector2, key := "") -> void:
	var c := SpriteLoader.load_character(folder)
	var s := AnimatedSprite2D.new()
	s.sprite_frames = c["frames"]
	s.offset = c["offsets"]["idle"]
	s.position = pos
	s.play("idle_" + dir)
	s.frame = randi() % 3  # não respiram todos juntos
	map.entities.add_child(s)
	if key != "":
		npcs[key] = {"s": s, "c": c}


func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_SPACE, KEY_J], "switch_character": [KEY_TAB],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	if not InputMap.has_action("attack_click"):
		InputMap.add_action("attack_click")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack_click", click)
