extends Node2D
## Cena genérica de mapa (pátio, cidade, interiores): carrega o .tmx, põe o jogador
## no ponto de chegada, limita a câmera ao mapa e pergunta antes de cada saída
## (camada "saidas" do Tiled: nome = destino, classe = "res://cena.tscn#ponto").

@export var map_path := "res://maps/patio_interno.tmx"
@export var place := "Pátio Interno"  ## nome usado na pergunta de saída
@export var batalha_prologo := false  ## pátio: luta contra Brannoch logo após o prólogo

var map := TmxMap.new()
var player: Player
var dialogue := DialogueBox.new()
var _asking := false
var _armed := false  ## só vigia as saídas depois que o jogador sai de todas elas


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	Game.setup_input()
	add_child(map)
	map.load_map(map_path)
	map.set_group_visible("destruicao", not Game.patio_reconstruido)
	player = Player.new()
	player.position = map.get_point(Game.spawn if Game.spawn != "" else "jogador", map.size / 2)
	player.facing = "south"
	map.entities.add_child(player)
	for c in player.get_children():
		if c is Camera2D:
			c.limit_left = 0
			c.limit_top = 0
			c.limit_right = int(map.size.x)
			c.limit_bottom = int(map.size.y)
	add_child(dialogue)
	if "--batalha" in OS.get_cmdline_user_args():  # teste: abre o pátio direto na luta
		Game.prologo_feito = true
	if "--nivel5" in OS.get_cmdline_user_args():  # teste: nível 5 com as duas habilidades
		Game.level = 5
		Game.skill_unlocked = true
		Game.skill2_unlocked = true
	if batalha_prologo and Game.prologo_feito and not Game.batalha_patio_feita:
		var b: Node = load("res://scripts/batalha_patio.gd").new()
		b.mapa = self
		add_child(b)
	var hud: Hud = load("res://scenes/hud.tscn").instantiate()
	add_child(hud)
	hud.bind(player)
	var mini := Minimapa.new()
	mini.mapa = self
	add_child(mini)
	if batalha_prologo and Game.prologo_feito and not Game.dica_controles_vista:
		Game.dica_controles_vista = true
		hud.show_hint("WASD para andar   ·   botão esquerdo do mouse para atacar")


func _physics_process(_delta: float) -> void:
	if _asking:
		return
	var inside: Dictionary = {}
	for e in map.exits:
		if e["rect"].has_point(player.position):
			inside = e
	if inside.is_empty():
		_armed = true
	elif _armed:
		_ask_exit(inside)


func _ask_exit(e: Dictionary) -> void:
	_asking = true
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	var r := await dialogue.ask("", "", "Deseja sair do %s e ir para %s?" % [place, _com_artigo(e["destino"])], ["Sim", "Não"])
	if r == 0 and e["cena"] != "":
		Game.travel(e["cena"])
		return
	if r == 0:
		await dialogue.say("", "", "%s: em construção." % e["destino"], 1.2)
		dialogue.close()
	_armed = false
	player.position.y += 18 if e["rect"].position.y < map.size.y / 2 else -18
	player.set_physics_process(true)
	_asking = false


## "o Salão do Trono", "a Torre do Merlin", "a Cidade de Lyonesse", "o Quartel..."
func _com_artigo(nome: String) -> String:
	var fem := ["Torre", "Cidade", "Casa", "Floresta", "Taverna", "Vila"]
	return ("a " if nome.split(" ")[0] in fem else "o ") + nome
