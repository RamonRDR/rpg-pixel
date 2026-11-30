extends Node2D
## Monta a fatia jogável a partir de generated/bosque (gerado por tools/tmx_slice.py):
## chão, props com y-sort, colisões, mobs e o guerreiro.

const SLICE := "res://generated/bosque/"

## Atributos provisórios até a tabela de balanceamento do documento de design.
const MOB_STATS := {
	"grave_road_scavenger": {"hp": 60, "damage": 8, "speed": 72.0},
	"lantern_vagrant": {"hp": 80, "damage": 10, "speed": 60.0},
	"ruin_acolyte": {"hp": 70, "damage": 12, "speed": 65.0},
	"cairn_wretch": {"hp": 90, "damage": 12, "speed": 55.0},
}

var player: Player
var hud: Hud


func _ready() -> void:
	_setup_input()
	RenderingServer.set_default_clear_color(Color(0.07, 0.09, 0.06))
	var data: Dictionary = Assets.json(SLICE + "slice.json")
	var size := Vector2(data["size"][0], data["size"][1])

	var ground := Sprite2D.new()
	ground.texture = Assets.texture(SLICE + "ground.png")
	ground.centered = false
	ground.z_index = -10
	add_child(ground)

	# Tudo que fica "em pé" (props, jogador, mobs) é ordenado pela base.
	var ysort := Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)

	for p in data["props"]:
		var s := Sprite2D.new()
		s.texture = Assets.texture(SLICE + p["file"])
		s.centered = false
		s.offset = Vector2(0, -p["h"])
		s.position = Vector2(p["x"], p["y"] + p["h"])
		ysort.add_child(s)

	var walls := StaticBody2D.new()
	walls.collision_layer = 1
	add_child(walls)
	for r in data["collision"] + data["prop_collision"]:
		_add_rect(walls, Rect2(r[0], r[1], r[2], r[3]))
	# bordas do recorte
	_add_rect(walls, Rect2(-32, -32, size.x + 64, 32))
	_add_rect(walls, Rect2(-32, size.y, size.x + 64, 32))
	_add_rect(walls, Rect2(-32, 0, 32, size.y))
	_add_rect(walls, Rect2(size.x, 0, 32, size.y))

	player = Player.new()
	var start: Array = data["points"].get("centro_entrada", [size.x / 2, size.y / 2])
	player.position = Vector2(start[0], start[1] + 300)
	ysort.add_child(player)
	player.set_camera_limits(size)

	for sp in data["spawns"]:
		var id := _mob_id(sp["name"])
		if id == "":
			continue
		var mob := Mob.new()
		mob.position = Vector2(sp["x"], sp["y"])
		mob.target = player
		ysort.add_child(mob)
		mob.configure(id, MOB_STATS[id])

	hud = Hud.new()
	add_child(hud)
	hud.bind(player)

	if "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://tests/autotest.gd").new())


func _mob_id(spawn_name: String) -> String:
	for id in MOB_STATS:
		if spawn_name.contains(id):
			return id
	return ""


func _add_rect(body: StaticBody2D, r: Rect2) -> void:
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.get_center()
	body.add_child(cs)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and player.dead:
		get_tree().reload_current_scene()


func _setup_input() -> void:
	var map := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"run": [KEY_SHIFT], "attack": [KEY_SPACE, KEY_J], "restart": [KEY_R],
	}
	for action in map:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	if not InputMap.action_get_events("attack").any(func(e): return e is InputEventMouseButton):
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", mb)
