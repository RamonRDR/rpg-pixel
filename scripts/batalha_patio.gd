extends Node
## Luta do prólogo no pátio: guardas de Lyonesse já lutando contra soldados de
## Brannoch quando o herói chega; depois 3 ondas entram pelo portão da cidade.
## Ao vencer, Sir Bors avisa que o pátio está seguro e a luta não se repete.

## Focos de luta já em andamento: [posição, nº de guardas, nº de soldados].
const FOCOS := [
	[Vector2(1300, 1620), 2, 2],
	[Vector2(1820, 1620), 2, 2],
	[Vector2(1552, 1900), 1, 3],
]
const PORTAO := Vector2(1552, 2170)  ## onde as ondas entram (logo dentro do portão)
const ONDAS := [
	["soldado_brannoch", "soldado_brannoch", "soldado_brannoch"],
	["soldado_brannoch", "soldado_brannoch", "lanceiro_brannoch", "lanceiro_brannoch"],
	["soldado_brannoch", "soldado_brannoch", "soldado_brannoch", "lanceiro_brannoch", "lanceiro_brannoch", "lanceiro_brannoch"],
]
const PAUSA := 3.0  ## segundos entre o fim de uma onda e a próxima
const BORS := ["Sir Bors", "res://assets/portraits/sir_bors.png"]

var mapa: Node  ## cena do mapa (mapa.gd): player, map.entities, dialogue
var _onda := 0
var _vivos := 0
var _info := Label.new()


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_info.add_theme_font_size_override("font_size", 10)
	_info.add_theme_constant_override("outline_size", 3)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.position = Vector2(6, 2)
	layer.add_child(_info)
	for f in FOCOS:
		for i in f[1]:
			_add("guarda_lyonesse", f[0] + Vector2(-22, -24 + i * 30))
		for i in f[2]:
			_add("soldado_brannoch", f[0] + Vector2(22 + (i / 2) * 30, -30 + (i % 2) * 40))
	_atualiza()


func _add(kind: String, pos: Vector2) -> void:
	var e := Enemy.create(kind, pos, mapa.player)
	if e.team == "brannoch":
		_vivos += 1
		e.died.connect(_on_died)
	mapa.map.entities.add_child(e)


func _on_died(_e) -> void:
	_vivos -= 1
	_atualiza()
	if _vivos > 0:
		return
	if _onda < ONDAS.size():
		await get_tree().create_timer(PAUSA).timeout
		_proxima_onda()
	else:
		_vitoria()


func _proxima_onda() -> void:
	var lista: Array = ONDAS[_onda]
	_onda += 1
	for i in lista.size():
		_add(lista[i], PORTAO + Vector2((i - (lista.size() - 1) / 2.0) * 34, randf_range(-8, 8)))
	_atualiza()


func _atualiza() -> void:
	_info.text = "Defenda o pátio!   Onda %d/%d   Inimigos: %d" % [_onda, ONDAS.size(), _vivos]


func _vitoria() -> void:
	Game.batalha_patio_feita = true
	_info.text = "Pátio seguro"
	await get_tree().create_timer(1.0).timeout
	await mapa.dialogue.say(BORS[0], BORS[1], "O pátio é nosso! Bom trabalho. Mas isto foi só a vanguarda...")
	await mapa.dialogue.say(BORS[0], BORS[1], "Reforcem os portões. Precisamos descobrir por que Brannoch nos traiu.")
	mapa.dialogue.close()
	_info.visible = false
