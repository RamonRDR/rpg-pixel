extends Node2D
## Cena de teste: guardas de Lyonesse contra soldados de Brannoch, sem o jogador.
## Recomeça sozinha quando um dos lados acaba. R reinicia na hora.

const GUARDAS := 3
const SOLDADOS := 3
const VIDA := 60  ## vida reduzida para a luta acabar em menos de um minuto

var _info := Label.new()


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("3b4a3a"))
	var cam := Camera2D.new()
	add_child(cam)
	var ui := CanvasLayer.new()
	add_child(ui)
	_info.position = Vector2(6, 4)
	ui.add_child(_info)
	_spawn()


func _spawn() -> void:
	for i in GUARDAS:
		_add("guarda_lyonesse", Vector2(-90, -60 + i * 60))
	for i in SOLDADOS:
		_add("soldado_brannoch", Vector2(90, -60 + i * 60))


func _add(kind: String, pos: Vector2) -> void:
	var e := Enemy.create(kind, pos, null)
	e.life = VIDA
	add_child(e)


func _process(_delta: float) -> void:
	var g := get_tree().get_nodes_in_group("allies").size()
	var s := get_tree().get_nodes_in_group("enemies").size()
	_info.text = "Guardas: %d   Soldados: %d   (R reinicia)" % [g, s]
	if g == 0 or s == 0:
		set_process(false)
		await get_tree().create_timer(3.0).timeout
		get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		get_tree().reload_current_scene()
