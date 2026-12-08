extends Node2D
## Cena de teste: fundo preto com grade discreta, o personagem jogável e ondas
## de inimigos de Brannoch (soldados e lanceiros) para testar o combate.

const GRID := 32
const AREA := 40  ## grade de AREA x AREA células em volta da origem
const WAVE := ["soldado_brannoch", "soldado_brannoch", "lanceiro_brannoch"]
const SPAWN_RADIUS := 220.0

var player: Player
var entities := Node2D.new()  ## personagens, inimigos e projéteis, ordenados pela base (y)

var _info := Label.new()
var _dead_label := Label.new()
var _kills := 0
var _wave := 0


func _ready() -> void:
	_setup_input()
	if "--nivel5" in OS.get_cmdline_user_args():  # teste: começa no nível 5 com a habilidade liberada
		Game.level = 5
		Game.skill_unlocked = true
		Game.skill2_unlocked = true
	entities.y_sort_enabled = true
	add_child(entities)
	player = Player.new()
	entities.add_child(player)
	_build_hud()
	player.died.connect(func(): _dead_label.visible = true)
	var hud: Hud = load("res://scenes/hud.tscn").instantiate()
	add_child(hud)
	hud.bind(player)
	if "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://tests/autotest.gd").new())
	else:
		_spawn_skirmish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and player.is_dead():
		get_tree().reload_current_scene()
	# teste: 1/2/3 trocam o tamanho das poções (pequena/média/grande)
	if event is InputEventKey and event.pressed and not event.echo:
		var sizes := {KEY_1: "pequena", KEY_2: "media", KEY_3: "grande"}
		if sizes.has(event.keycode):
			for slot in ["Q", "E"]:
				player.set_potion_size(slot, sizes[event.keycode])


## Cria uma onda de inimigos em volta do jogador.
func _spawn_wave() -> void:
	_wave += 1
	for i in WAVE.size():
		var ang := TAU * i / WAVE.size() + randf() * 0.6
		spawn_enemy(WAVE[i], player.global_position + Vector2.RIGHT.rotated(ang) * SPAWN_RADIUS)
	_update_info()


## Começo da cena: 2 guardas de Lyonesse já lutando contra 3 soldados de Brannoch, à frente.
func _spawn_skirmish() -> void:
	_wave += 1
	var front := player.global_position + Vector2(170, 0)
	for o in [Vector2(-25, -20), Vector2(-25, 25)]:
		spawn_enemy("guarda_lyonesse", front + o)
	for o in [Vector2(25, -30), Vector2(25, 15), Vector2(70, 0)]:
		spawn_enemy("soldado_brannoch", front + o)
	_update_info()


func spawn_enemy(kind: String, pos: Vector2) -> Enemy:
	var e := Enemy.create(kind, pos, player)
	if e.team == "brannoch":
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


func _update_info() -> void:
	_info.text = "Onda %d   Abates %d" % [_wave, _kills]


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hint := Label.new()
	hint.text = "WASD: andar   clique: atacar   Espaço: mira auto   Q/E: poções   1/2/3: tamanho da poção   V: atributos   C: habilidades   Tab: trocar personagem"
	hint.add_theme_font_size_override("font_size", 8)
	hint.modulate = Color(1, 1, 1, 0.6)
	hint.position = Vector2(6, 16)
	layer.add_child(hint)
	for l in [_info]:
		l.add_theme_font_size_override("font_size", 10)
		l.add_theme_constant_override("outline_size", 3)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		layer.add_child(l)
	_info.position = Vector2(6, 2)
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
	Game.setup_input()
