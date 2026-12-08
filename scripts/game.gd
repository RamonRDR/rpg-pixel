class_name Game
## Estado global do jogo: progresso da história e troca de mapas.

static var prologo_feito := false
static var batalha_patio_feita := false  ## luta do prólogo no pátio já vencida
static var patio_reconstruido := false  ## depois que a vila é reconstruída, a destruição some
static var spawn := ""  ## ponto do mapa de destino onde o jogador aparece
## Progressão do herói (GDD, Progressão): dura entre mapas; ainda sem salvamento em disco.
## Nome escolhido pelo jogador (ainda sem tela de criação; aparece no topo da ficha).
const NOME_MAX := 9  ## cabe centralizado no estandarte da ficha
static var nome_jogador := "Ramon"
static var level := 1
const SKILL_LEVEL := 2  ## nível em que o botão direito (habilidade) é liberado
static var skill_unlocked := false
const SKILL2_LEVEL := 5  ## nível da 2ª habilidade (tecla 1)
static var skill2_unlocked := false  ## o jogador já viu a janela de desbloqueio
static var dica_controles_vista := false
## Pontos de atributo e de habilidade: 1 de cada por nível a partir do nível 3 (GDD, Progressão).
const POINTS_FROM_LEVEL := 3
## Ganho por ponto de atributo.
const ATTR_GAIN := {"forca": 0.03, "destreza": 0.02, "vitalidade": 0.05, "velocidade": 0.02}
static var attrs := {"forca": 0, "destreza": 0, "vitalidade": 0, "velocidade": 0}
## Modificadores da habilidade: [ganho próprio, efeito colateral, atributo afetado pelo colateral].
const SKILL_MOD := {
	"dano": [0.10, -0.04, "alcance"],
	"alcance": [0.08, -0.03, "dano"],
	"recarga": [-0.08, 0.05, "custo"],
	"custo": [-0.08, 0.05, "recarga"],
}
const SKILL_MAX_RANK := 5  ## pontos no total por habilidade
static var skill_ranks := {}  ## classe -> {"dano", "alcance", "recarga", "custo"}


static func points_earned() -> int:
	return maxi(0, level - POINTS_FROM_LEVEL + 1)


static func attr_points() -> int:
	var spent := 0
	for k in attrs:
		spent += attrs[k]
	return points_earned() - spent


static func ranks_of(cls: String) -> Dictionary:
	if not skill_ranks.has(cls):
		skill_ranks[cls] = {"dano": 0, "alcance": 0, "recarga": 0, "custo": 0}
	return skill_ranks[cls]


static func skill_points() -> int:
	var spent := 0
	for c in skill_ranks:
		for k in skill_ranks[c]:
			spent += skill_ranks[c][k]
	return points_earned() - spent


## Multiplicador final de cada parâmetro da habilidade (1.0 = sem mudança).
static func skill_factor(cls: String, what: String) -> float:
	var r := ranks_of(cls)
	var f := 1.0
	for k in SKILL_MOD:
		var m: Array = SKILL_MOD[k]
		if k == what:
			f += m[0] * r[k]
		elif m[2] == what:
			f += m[1] * r[k]
	return maxf(f, 0.2)


static func attr_factor(a: String) -> float:
	return 1.0 + ATTR_GAIN[a] * attrs[a]
static var xp := 0
const MAX_LEVEL := 30
const LIFE_GROWTH := 1.17  ## vida = base × 1,17^(nível − 1)
const DAMAGE_GROWTH := 1.12  ## provisório, igual para todas as classes


## XP para passar do nível n ao n + 1: 10 × n^1,5 (nível 1→2 = 10; 10→11 = 316).
static func xp_to_next(n: int) -> int:
	return int(round(10.0 * pow(n, 1.5)))

const FADE := 0.6


## Cria as ações de controle se ainda não existirem (permite abrir um mapa direto).
static func setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_SPACE, KEY_J], "switch_character": [KEY_TAB], "restart": [KEY_R],
		"potion_life": [KEY_Q], "potion_mana": [KEY_E], "run": [KEY_SHIFT], "skill": [KEY_K],
	}
	## Controle (Xbox / PlayStation usam os mesmos índices no Godot):
	## analógico esq./direcional = andar, X/Quadrado ou RT/R2 = atacar, Y/Triângulo ou LT/L2 = habilidade, L3 = correr,
	## LB/L1 = poção de vida, RB/R1 = poção de mana, Back/Share = trocar personagem, Start = recomeçar.
	var pad_buttons := {
		"move_up": [JOY_BUTTON_DPAD_UP], "move_down": [JOY_BUTTON_DPAD_DOWN],
		"move_left": [JOY_BUTTON_DPAD_LEFT], "move_right": [JOY_BUTTON_DPAD_RIGHT],
		"attack": [JOY_BUTTON_X], "skill": [JOY_BUTTON_Y], "run": [JOY_BUTTON_LEFT_STICK],
		"potion_life": [JOY_BUTTON_LEFT_SHOULDER], "potion_mana": [JOY_BUTTON_RIGHT_SHOULDER],
		"switch_character": [JOY_BUTTON_BACK], "restart": [JOY_BUTTON_START],
	}
	var pad_axes := {
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
		"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"attack": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "skill": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		for b in pad_buttons.get(action, []):
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			InputMap.action_add_event(action, jb)
		if pad_axes.has(action):
			var ja := InputEventJoypadMotion.new()
			ja.axis = pad_axes[action][0]
			ja.axis_value = pad_axes[action][1]
			InputMap.action_add_event(action, ja)
			InputMap.action_set_deadzone(action, 0.25)
	if not InputMap.has_action("attack_click"):
		InputMap.add_action("attack_click")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack_click", click)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("skill", right)


## Escurece a tela e troca de cena; "destino" = "res://cena.tscn#ponto".
static func travel(destino: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var parts := destino.split("#")
	spawn = parts[1] if parts.size() > 1 else ""
	var layer := CanvasLayer.new()
	layer.layer = 50
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.size = Vector2(640, 360)
	layer.add_child(fade)
	tree.root.add_child(layer)
	var t := tree.create_tween()
	t.tween_property(fade, "color:a", 1.0, FADE)
	await t.finished
	tree.change_scene_to_file(parts[0])
	await tree.process_frame
	await tree.process_frame
	var t2 := tree.create_tween()
	t2.tween_property(fade, "color:a", 0.0, FADE)
	await t2.finished
	layer.queue_free()


## Ações configuráveis das telas do personagem (padrão V e C). Criadas aqui para
## não depender do project.godot; o menu de configurações pode trocar a tecla.
static func garantir_teclas() -> void:
	for par in [["abrir_atributos", KEY_V], ["abrir_habilidades", KEY_C], ["abrir_mochila", KEY_I], ["abrir_mapa", KEY_M], ["habilidade_2", KEY_1]]:
		if InputMap.has_action(par[0]):
			continue
		InputMap.add_action(par[0])
		var ev := InputEventKey.new()
		ev.physical_keycode = par[1]
		InputMap.action_add_event(par[0], ev)


## Nome da tecla ligada à ação (ex.: "V"), para mostrar nos avisos.
static func tecla(acao: String) -> String:
	garantir_teclas()
	for ev in InputMap.action_get_events(acao):
		if ev is InputEventKey:
			var k: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
			return OS.get_keycode_string(k)
	return "?"


## Mochila (GDD, visão de loot): lista de {"id", "qtd"} na ordem dos espaços; moedas à parte.
const MOCHILA_ESPACOS := 24
static var mochila: Array = []
static var moedas := 0
static var explorado := {}  ## mapa (.tmx) -> Image da névoa (transparente = já explorado)
static var tem_mochila := false  ## ganha de Sir Bors ao vencer a batalha do pátio; só então há loot
static var abas_liberadas := 1  ## a mochila tem 5 abas de 24 espaços; só a 1ª vem liberada
static var _itens := {}


static func item(id: String) -> Dictionary:
	if _itens.is_empty():
		_itens = JSON.parse_string(FileAccess.get_file_as_string("res://data/itens.json"))
	return _itens.get(id, {})


## Guarda o item empilhando com os iguais; devolve false se a mochila estiver cheia.
static func guardar(id: String, qtd := 1) -> bool:
	for e in mochila:
		if e["id"] == id:
			e["qtd"] += qtd
			return true
	if mochila.size() >= MOCHILA_ESPACOS * abas_liberadas:
		return false
	mochila.append({"id": id, "qtd": qtd})
	return true


## Vende uma unidade do espaço i; devolve as moedas ganhas.
static func vender(i: int) -> int:
	if i < 0 or i >= mochila.size():
		return 0
	var e: Dictionary = mochila[i]
	var valor := int(item(e["id"]).get("valor", 0))
	moedas += valor
	e["qtd"] -= 1
	if e["qtd"] <= 0:
		mochila.remove_at(i)
	return valor
