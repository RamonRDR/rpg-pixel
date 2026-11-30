class_name Hud
extends CanvasLayer
## Quadro do personagem (arte do Noru) com retrato e barra de vida.

const HUD_DIR := Assets.NORU + "06_Interface_HUD/jogo_hud/"
const PORTRAIT := "res://assets/characters/guerreiro/sheets/idle.png"  ## 1º quadro, virado para o sul
const SCALE := 0.5            ## a arte do HUD foi feita para 1920x1080; a tela base é 960x540
const HP_POS := Vector2(160, 61)  ## posição do preenchimento dentro de character_hud.png

var _fill: TextureRect
var _fill_width := 0.0
var _label: Label
var _dead_label: Label


func _ready() -> void:
	var root := Control.new()
	root.scale = Vector2(SCALE, SCALE)
	root.position = Vector2(8, 8)
	add_child(root)

	var frame := TextureRect.new()
	frame.texture = Assets.texture(HUD_DIR + "character_hud.png")
	root.add_child(frame)

	var portrait := TextureRect.new()
	# cabeça e ombros do 1º quadro (48x48); recortado em textura própria
	# para a máscara redonda usar as coordenadas do recorte
	var img := Assets.texture(PORTRAIT).get_image().get_region(Rect2i(14, 4, 20, 20))
	portrait.texture = ImageTexture.create_from_image(img)
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.position = Vector2(26, 26)
	portrait.size = Vector2(124, 124)
	portrait.material = _circle_mask()
	root.add_child(portrait)


	_fill = TextureRect.new()
	_fill.texture = Assets.texture(HUD_DIR + "hp_fill.png")
	_fill.position = HP_POS
	_fill.stretch_mode = TextureRect.STRETCH_TILE
	_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fill_width = _fill.texture.get_width()
	_fill.size = _fill.texture.get_size()
	root.add_child(_fill)

	_label = Label.new()
	_label.position = HP_POS + Vector2(0, 2)
	_label.size = Vector2(_fill_width, 24)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	root.add_child(_label)

	_dead_label = Label.new()
	_dead_label.text = "Você morreu\nR para recomeçar"
	_dead_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dead_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_dead_label.add_theme_font_size_override("font_size", 24)
	_dead_label.add_theme_constant_override("outline_size", 8)
	_dead_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_dead_label.visible = false
	add_child(_dead_label)


func bind(player: Actor) -> void:
	player.health_changed.connect(_on_health)
	player.died.connect(func(): _dead_label.visible = true)
	_on_health(player.hp, player.max_hp)


func _on_health(current: int, maximum: int) -> void:
	var ratio := float(current) / float(maximum)
	var tw := create_tween()
	tw.tween_property(_fill, "size:x", _fill_width * ratio, 0.2)
	_label.text = "%d / %d" % [current, maximum]


func _circle_mask() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	COLOR = texture(TEXTURE, UV);
	COLOR.a *= step(length(UV - vec2(0.5)), 0.5);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m
