extends Node2D
## Cena de teste: fundo preto com uma grade discreta (para dar noção de
## movimento) e o personagem jogável no centro.

const GRID := 32
const AREA := 40  ## grade de AREA x AREA células em volta da origem

var player: Player


func _ready() -> void:
	_setup_input()
	player = Player.new()
	add_child(player)
	var hint := Label.new()
	hint.text = "WASD/setas: andar (combine para diagonais)   Espaço/J/clique: atacar   Tab: trocar personagem"
	hint.add_theme_font_size_override("font_size", 8)
	hint.modulate = Color(1, 1, 1, 0.6)
	var layer := CanvasLayer.new()
	hint.position = Vector2(6, 4)
	layer.add_child(hint)
	add_child(layer)
	if "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://tests/autotest.gd").new())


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
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", click)
