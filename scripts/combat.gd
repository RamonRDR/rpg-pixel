class_name Combat
## Utilidades de combate compartilhadas por jogador e inimigos.

const BODY_HEIGHT := 26.0  ## centro do corpo acima dos pés, para acertos e números


## Número de dano que sobe e some.
static func damage_number(parent: Node, pos: Vector2, amount: int, color := Color(1, 0.9, 0.3), fmt := "%d") -> void:
	var l := Label.new()
	l.text = fmt % amount
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.position = pos + Vector2(-8, -BODY_HEIGHT - 22)
	l.z_index = 20
	parent.add_child(l)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 18, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.2)
	tw.chain().tween_callback(l.queue_free)


## Pisca em vermelho ao levar dano.
static func flash(sprite: CanvasItem) -> void:
	sprite.modulate = Color(1.0, 0.35, 0.35)
	sprite.create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.25)


## Centro do corpo de um personagem (a origem dele fica nos pés).
static func body_center(node: Node2D) -> Vector2:
	return node.global_position + Vector2(0, -BODY_HEIGHT)
