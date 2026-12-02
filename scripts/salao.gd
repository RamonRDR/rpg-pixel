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
	"edwin_entrada": ["res://assets/npcs/edwin", "north"],
}

var player: Player
var map := TmxMap.new()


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
		_spawn_npc(c[0], c[1], map.get_point(point))
	player = Player.new()
	player.position = map.get_point("jogador", map.size / 2)
	player.facing = "north"
	map.entities.add_child(player)
	var hint := Label.new()
	hint.text = "Salão do trono  |  WASD/setas: andar  |  Tab: trocar herói"
	hint.add_theme_font_size_override("font_size", 8)
	hint.modulate = Color(1, 1, 1, 0.7)
	hint.position = Vector2(6, 4)
	var layer := CanvasLayer.new()
	layer.add_child(hint)
	add_child(layer)


func _spawn_npc(folder: String, dir: String, pos: Vector2) -> void:
	var c := SpriteLoader.load_character(folder)
	var s := AnimatedSprite2D.new()
	s.sprite_frames = c["frames"]
	s.offset = c["offsets"]["idle"]
	s.position = pos
	s.play("idle_" + dir)
	s.frame = randi() % 3  # não respiram todos juntos
	map.entities.add_child(s)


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
