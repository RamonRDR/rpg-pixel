class_name Game
## Estado global do jogo: progresso da história e troca de mapas.

static var prologo_feito := false
static var patio_reconstruido := false  ## depois que a vila é reconstruída, a destruição some
static var spawn := ""  ## ponto do mapa de destino onde o jogador aparece

const FADE := 0.6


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
