extends Node
## Luta do prólogo no pátio. Quando o herói sai do castelo, Brannoch já invadiu:
## - focos de luta no corredor entre o portão e o castelo (guardas x soldados);
## - grupos entram pelo portão da frente e marcham direto para o castelo;
## - cada guarda de Lyonesse que fica sem inimigo por perto assume um posto no
##   cinturão em volta da escada do castelo, e a defesa vai se formando.
## A XP dos invasores é aumentada para o herói terminar a luta por volta do nível 5.
## Ao vencer, Sir Bors avisa que o pátio está seguro e a luta não se repete.

const CASTELO := Vector2(1552, 1340)  ## pé da escada do castelo (destino da marcha)
const PORTAO := Vector2(1552, 2170)  ## logo dentro do portão da cidade
## Focos de luta já em andamento: [posição, nº de guardas, nº de soldados, nº de lanceiros].
const FOCOS := [
	[Vector2(1552, 1560), 2, 2, 0],
	[Vector2(1440, 1760), 2, 2, 1],
	[Vector2(1670, 1760), 2, 2, 1],
	[Vector2(1552, 1960), 1, 3, 0],
]
## Grupos que entram pelo portão, um depois do outro.
const ONDAS := [
	["soldado_brannoch", "soldado_brannoch", "soldado_brannoch"],
	["soldado_brannoch", "soldado_brannoch", "lanceiro_brannoch", "lanceiro_brannoch"],
	["soldado_brannoch", "soldado_brannoch", "soldado_brannoch", "lanceiro_brannoch", "lanceiro_brannoch"],
	["soldado_brannoch", "soldado_brannoch", "soldado_brannoch", "soldado_brannoch", "lanceiro_brannoch"],
	["soldado_brannoch", "soldado_brannoch", "soldado_brannoch", "lanceiro_brannoch", "lanceiro_brannoch", "lanceiro_brannoch"],
]
const XP_MULT := 2.0  ## total ~230 de XP possível; nível 5 pede 170
const PAUSA := 3.0  ## segundos entre o fim de um grupo e a entrada do próximo
const POSTOS := 12  ## vagas no cinturão em volta do castelo
const BORS := ["Sir Bors", "res://assets/portraits/sir_bors.png"]

var mapa: Node  ## cena do mapa (mapa.gd): player, map.entities, dialogue
var _onda := 0
var _entrando := false  ## um grupo ainda está passando pelo portão
var _vivos := 0
var _guardas: Array[Enemy] = []
var _postos_livres: Array[Vector2] = []
var _info := Label.new()


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_info.add_theme_font_override("font", load("res://assets/fonts/PixelOperator-Bold.ttf"))
	_info.add_theme_font_size_override("font_size", 16)
	_info.add_theme_constant_override("outline_size", 3)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.position = Vector2(6, 2)
	layer.add_child(_info)
	# cinturão: semicírculo na frente da escada, do centro para as pontas
	var ordem: Array[Vector2] = []
	for i in POSTOS:
		var a := deg_to_rad(15.0 + 150.0 * i / (POSTOS - 1))
		ordem.append(CASTELO + Vector2(cos(a) * 150.0, sin(a) * 80.0).round())
	ordem.sort_custom(func(p, q): return absf(p.x - CASTELO.x) < absf(q.x - CASTELO.x))
	_postos_livres = ordem
	for f in FOCOS:
		for i in f[1]:
			_add("guarda_lyonesse", f[0] + Vector2(-24, -20 + i * 32))
		for i in f[2] + f[3]:
			_add("soldado_brannoch" if i < f[2] else "lanceiro_brannoch", f[0] + Vector2(26 + (i / 2) * 30, -28 + (i % 2) * 40))
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	t.timeout.connect(_ocupa_postos)
	add_child(t)
	_atualiza()
	await get_tree().create_timer(6.0).timeout
	_proxima_onda()


func _add(kind: String, pos: Vector2) -> Enemy:
	var e := Enemy.create(kind, pos, mapa.player)
	if e.team == "brannoch":
		e.stats = e.stats.duplicate()
		e.stats["xp"] = int(round(float(e.stats.get("xp", 0)) * XP_MULT))
		e.destino = CASTELO
		_vivos += 1
		e.died.connect(_on_died)
	else:
		_guardas.append(e)
		e.died.connect(func(g): _libera_posto(g))
	mapa.map.entities.add_child(e)
	return e


## Guarda sem inimigo por perto vai para a próxima vaga do cinturão.
func _ocupa_postos() -> void:
	for g in _guardas:
		if not is_instance_valid(g) or g.is_dead() or g.posto != Vector2.INF or _postos_livres.is_empty():
			continue
		var livre: bool = g.target == null or not is_instance_valid(g.target) or g.target.is_dead() \
				or g.global_position.distance_to(g.target.global_position) > float(g.stats["aggro"])
		if livre:
			g.posto = _postos_livres.pop_front()


func _libera_posto(g: Enemy) -> void:
	if g.posto != Vector2.INF:
		_postos_livres.push_front(g.posto)


func _on_died(_e) -> void:
	_vivos -= 1
	_atualiza()
	if _vivos > 0 or _entrando:
		return
	if _onda < ONDAS.size():
		await get_tree().create_timer(PAUSA).timeout
		_proxima_onda()
	else:
		_vitoria()


func _proxima_onda() -> void:
	if _onda >= ONDAS.size():
		return
	var lista: Array = ONDAS[_onda]
	_onda += 1
	_entrando = true
	# entram em fila pelo portão, um a cada 0,6 s
	for i in lista.size():
		_add(lista[i], PORTAO + Vector2(randf_range(-40, 40), randf_range(-6, 6)))
		_atualiza()
		await get_tree().create_timer(0.6).timeout
	_entrando = false


func _atualiza() -> void:
	_info.text = "Defenda o pátio!   Grupo %d/%d   Inimigos: %d" % [_onda, ONDAS.size(), _vivos]


func _vitoria() -> void:
	Game.batalha_patio_feita = true
	_info.text = "Pátio seguro"
	await get_tree().create_timer(1.0).timeout
	await mapa.dialogue.say(BORS[0], BORS[1], "O pátio é nosso! Bom trabalho. Mas isto foi só a vanguarda...")
	await mapa.dialogue.say(BORS[0], BORS[1], "Reforcem os portões. Precisamos descobrir por que Brannoch nos traiu.")
	await mapa.dialogue.say(BORS[0], BORS[1], "E leve esta mochila. Recolha o que os invasores deixaram: vai precisar.")
	mapa.dialogue.close()
	Game.tem_mochila = true
	await JanelaAviso.mostrar_mochila(mapa).fechada
	_info.visible = false
