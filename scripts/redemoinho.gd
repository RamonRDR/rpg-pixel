class_name Redemoinho
extends AnimatedSprite2D
## Redemoinho em volta do viking durante o giro de machado: efeito feito no PixelLab (VFX
## "Redemoinho do viking": anel de vento girando + poeira levantada), 11 quadros de 100×57
## a 16 fps, tocado uma vez. Fica atrás do personagem, com o ponto dos pés (48, 32) nos pés dele.

const FOLHA := "res://assets/effects/redemoinho/redemoinho.png"
const QUADRO := Vector2i(100, 57)
const TOTAL := 11
const COLUNAS := 4
const PES := Vector2(48, 32)

static var _frames: SpriteFrames


static func criar(alvo: Node2D, _raio: float) -> void:
	if _frames == null:
		_frames = SpriteFrames.new()
		_frames.set_animation_loop("default", false)
		_frames.set_animation_speed("default", 16)
		var tex: Texture2D = load(FOLHA)
		for i in TOTAL:
			var a := AtlasTexture.new()
			a.atlas = tex
			a.region = Rect2(Vector2((i % COLUNAS) * QUADRO.x, (i / COLUNAS) * QUADRO.y), QUADRO)
			_frames.add_frame("default", a)
	var r := Redemoinho.new()
	r.sprite_frames = _frames
	r.centered = false
	r.offset = -PES
	r.z_index = -1
	alvo.add_child(r)
	r.animation_finished.connect(r.queue_free)
	r.play("default")
