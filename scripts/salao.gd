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
	_setup_door()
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
var _exit_msg: Label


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
	open_door()
	await door.animation_finished
	h.visible = true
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


func _physics_process(_delta: float) -> void:
	# saída: atravessar o vão da porta aberta
	if door_open and player.position.y > DOOR_POS.y + DOOR_SIZE.y - 18 \
			and player.position.x > DOOR_POS.x and player.position.x < DOOR_POS.x + DOOR_SIZE.x:
		if _exit_msg == null:
			_exit_msg = Label.new()
			_exit_msg.text = "Saindo do salão... (próxima cena: pátio interno)"
			_exit_msg.add_theme_font_size_override("font_size", 10)
			_exit_msg.position = Vector2(180, 170)
			var l := CanvasLayer.new()
			l.add_child(_exit_msg)
			add_child(l)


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
			await dialogue.say(w[0], w[1], step["texto"])
		elif step.has("entrada_arauto"):
			dialogue.close()
			await _herald_entrance()
		elif step.has("andar"):
			dialogue.close()
			await _walk(step["andar"], Vector2(step["para"][0], step["para"][1]))
		elif step.has("virar"):
			_face(step["virar"], step["dir"])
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
		_scene_cam.position = Vector2(384, 240)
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


func _walk(npc: String, to: Vector2, speed := 45.0) -> void:
	var n: Dictionary = npcs[npc]
	var s: AnimatedSprite2D = n["s"]
	s.offset = n["c"]["offsets"]["walk"]
	s.play("walk_" + SpriteLoader.direction_from_vector(to - s.position))
	var t := create_tween()
	t.tween_property(s, "position", to, s.position.distance_to(to) / speed)
	await t.finished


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
