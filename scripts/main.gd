extends Node2D
## Cena de teste: fundo preto com grade discreta, o personagem jogável e ondas
## de inimigos de Brannoch (soldados e lanceiros) para testar o combate.

const GRID := 32
const AREA := 40  ## grade de AREA x AREA células em volta da origem
const WAVE := ["soldado_brannoch", "soldado_brannoch", "lanceiro_brannoch"]
const SPAWN_RADIUS := 220.0

var player: Player
var entities := Node2D.new()  ## personagens, inimigos e projéteis, ordenados pela base (y)

var _life_label := Label.new()
var _info := Label.new()
var _dead_label := Label.new()
var _kills := 0
var _wave := 0


func _ready() -> void:
	_setup_input()
	entities.y_sort_enabled = true
	add_child(entities)
	player = Player.new()
	entities.add_child(player)
	_build_hud()
	player.health_changed.connect(_on_health)
	player.died.connect(func(): _dead_label.visible = true)
	_on_health(player.life, player.max_life)
	if "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://tests/autotest.gd").new())
	else:
		_spawn_wave()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and player.is_dead():
		get_tree().reload_current_scene()


## Cria uma onda de inimigos em volta do jogador.
func _spawn_wave() -> void:
	_wave += 1
	for i in WAVE.size():
		var ang := TAU * i / WAVE.size() + randf() * 0.6
		spawn_enemy(WAVE[i], player.global_position + Vector2.RIGHT.rotated(ang) * SPAWN_RADIUS)
	_update_info()


func spawn_enemy(kind: String, pos: Vector2) -> Enemy:
	var e := Enemy.create(kind, pos, player)
	e.died.connect(_on_enemy_died)
	entities.add_child(e)
	return e


func _on_enemy_died(_e: Enemy) -> void:
	_kills += 1
	_update_info()
	if get_tree().get_nodes_in_group("enemies").is_empty() and not player.is_dead():
		get_tree().create_timer(2.5).timeout.connect(func():
			if not player.is_dead() and get_tree().get_nodes_in_group("enemies").is_empty():
				_spawn_wave())


func _on_health(current: int, maximum: int) -> void:
	_life_label.text = "Vida %d / %d" % [current, maximum]


func _update_info() -> void:
	_info.text = "Onda %d   Abates %d" % [_wave, _kills]


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hint := Label.new()
	hint.text = "WASD/setas: andar   clique: atacar alvo/chão   Espaço/J: mira automática   Tab: trocar personagem (6)"
	hint.add_theme_font_size_override("font_size", 8)
	hint.modulate = Color(1, 1, 1, 0.6)
	hint.position = Vector2(6, 344)
	layer.add_child(hint)
	for l in [_life_label, _info]:
		l.add_theme_font_size_override("font_size", 10)
		l.add_theme_constant_override("outline_size", 3)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		layer.add_child(l)
	_life_label.position = Vector2(6, 4)
	_life_label.add_theme_color_override("font_color", Color(1, 0.45, 0.45))
	_info.position = Vector2(6, 18)
	_dead_label.text = "Você caiu\nR para recomeçar"
	_dead_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dead_label.add_theme_font_size_override("font_size", 16)
	_dead_label.add_theme_constant_override("outline_size", 4)
	_dead_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_dead_label.size = Vector2(640, 60)
	_dead_label.position = Vector2(0, 140)
	_dead_label.visible = false
	layer.add_child(_dead_label)


func _draw() -> void:
	var half := AREA * GRID / 2
	var color := Color(1, 1, 1, 0.06)
	for i in AREA + 1:
		var p := -half + i * GRID
		draw_line(Vector2(p, -half), Vector2(p, half), color)
		draw_line(Vector2(-half, p), Vector2(half, p), color)


func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_SPACE, KEY_J], "switch_character": [KEY_TAB], "restart": [KEY_R],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	# clique: mira no inimigo clicado (ou atira na direção do chão clicado)
	if not InputMap.has_action("attack_click"):
		InputMap.add_action("attack_click")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack_click", click)
