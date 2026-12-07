extends Node2D
## Cena de teste: quartÃ©is D, G, H e K lado a lado no calÃ§amento, para comparar
## o tamanho com o personagem. Paredes colidem; dÃ¡ para andar na frente deles.

const DIR := "res://maps/teste_quartel/"
const SIZE := Vector2(1500, 900)


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	_setup_input()
	var chao: Texture2D = load(DIR + "chao_gpt.png")
	var tw := chao.get_width()
	var th := chao.get_height()
	for x in range(0, int(SIZE.x), tw):
		for y in range(0, int(SIZE.y), th):
			var s := Sprite2D.new()
			s.texture = chao
			s.centered = false
			s.position = Vector2(x, y)
			s.z_index = -10
			add_child(s)
	var ents := Node2D.new()
	ents.y_sort_enabled = true
	add_child(ents)
	var walls := StaticBody2D.new()
	add_child(walls)
	var base_y := 780.0
	var x := 40.0
	for k in ["CasaGPT", "Arquearia"]:
		var tex: Texture2D = load(DIR + "quartel_%s.png" % k)
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		sp.offset = Vector2(0, -tex.get_height())
		sp.position = Vector2(x, base_y)
		ents.add_child(sp)
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(tex.get_width(), tex.get_height() - 12)
		cs.shape = r
		cs.position = Vector2(x + r.size.x / 2, base_y - 12 - r.size.y / 2)
		walls.add_child(cs)
		var lb := Label.new()
		lb.text = ("Casa Bors " + k.right(1)) if k.begins_with("Bors") else (("EstÃ¡bulo " + k.right(1)) if k.begins_with("Est") else "Quartel " + k)
		lb.position = Vector2(x + tex.get_width() / 2.0 - 30, base_y + 20)
		lb.add_theme_font_override("font", preload("res://assets/fonts/PixelOperator-Bold.ttf"))
		lb.add_theme_font_size_override("font_size", 16)
		add_child(lb)
		var todas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "pecas.json"))
		for it in todas.get(k, []):  # peÃ§as separadas (brasÃ£o, estandartes, janelas)
			var ps := Sprite2D.new()
			ps.texture = load(DIR + it[0])
			ps.centered = false
			ps.position = Vector2(it[1], it[2] - tex.get_height())
			sp.add_child(ps)
		if k == "K":
			var e: Texture2D = load(DIR + "estandarte.png")
			for ex in [x + 4, x + tex.get_width() - 4 - e.get_width()]:
				var es := Sprite2D.new()
				es.texture = e
				es.centered = false
				es.offset = Vector2(0, -e.get_height())
				es.position = Vector2(ex, base_y + 4)
				ents.add_child(es)
		x += tex.get_width() + 40
	var player := Player.new()
	player.position = Vector2(120, 840)
	ents.add_child(player)
	for c in player.get_children():
		if c is Camera2D:
			c.limit_left = 0
			c.limit_top = 0
			c.limit_right = int(SIZE.x)
			c.limit_bottom = int(SIZE.y)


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
