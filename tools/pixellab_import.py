"""Converte o ZIP exportado de um personagem do PixelLab para o formato do jogo:
<destino>/<nome>.json + sheets/<anim>.png (uma linha por direção, um quadro por coluna).

Uso:
  python tools/pixellab_import.py <pasta_do_zip_extraido> <pasta_destino> <nome>
"""
import glob
import json
import os
import sys

from PIL import Image

ORDER = ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]

# animação do jogo -> pastas do PixelLab em ordem de preferência, fps, repete.
# A primeira pasta que existir é usada (ex.: o ataque novo em skeleton-v3 tem
# prioridade sobre o ataque antigo).
ANIMS = {
    "idle": (["breathing_idle"], 5, True),
    "walk": (["walking", "andar"], 10, True),
    "attack": (["attack_skel", "attack", "golpe_cima"], 12, False),
    "attack2": (["estocada_v2", "estocada"], 12, False),
    "block": (["defesa_escudo_v2"], 12, False),
    "hurt": (["dano"], 12, False),
    "spin": (["giro"], 20, False),  # giro de 360° (só vista sul; serve para todas as direções)
    "sacar": (["sacar"], 14, False),
    "atirar": (["atirar"], 16, False),
    "death": (["death", "falling_backward", "falling_back_death", "morte"], 10, False),
}


_OVR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "import_overrides.json")
OVERRIDES = json.load(open(_OVR, encoding="utf-8")) if os.path.exists(_OVR) else {}


def feet_y(state):
    """Linha dos pés nas rotações (base do personagem parado)."""
    bottom = 0
    for f in glob.glob(os.path.join(state, "rotations", "*.png")):
        box = Image.open(f).convert("RGBA").getbbox()
        if box:
            bottom = max(bottom, box[3])
    return bottom


def main():
    src, out, name = sys.argv[1:4]
    state = next(d for d in glob.glob(os.path.join(src, "*")) if os.path.isdir(d))
    anim_root = os.path.join(state, "animations")
    available = set(os.listdir(anim_root))
    os.makedirs(os.path.join(out, "sheets"), exist_ok=True)
    rot_w, rot_h = Image.open(glob.glob(os.path.join(state, "rotations", "*.png"))[0]).size
    rot_feet = feet_y(state)
    data = {"name": name, "source": "PixelLab", "directions": ORDER, "animations": {}}

    for anim, (folders, fps, loop) in ANIMS.items():
        # "use_folder": usa outra animação no lugar desta (ex.: a rainha "desliza"
        # usando o idle como andar, porque o vestido some na caminhada gerada).
        forced = OVERRIDES.get(name, {}).get(anim, {}).get("use_folder")
        if forced:
            folders = [forced]
        folder = next((f for f in folders if f in available), None)
        if folder is None and anim == "idle":
            # sem idle gerado: um quadro parado por direção, tirado das rotações
            dirs = [d for d in ORDER if os.path.exists(os.path.join(state, "rotations", d + ".png"))]
            frames = {d: [os.path.join(state, "rotations", d + ".png")] for d in dirs}
            folder = "rotations"
        elif folder is None:
            continue
        else:
            dirs = [d for d in ORDER if glob.glob(os.path.join(anim_root, folder, d, "*.png"))]
            frames = {d: sorted(glob.glob(os.path.join(anim_root, folder, d, "*.png")))
                      for d in dirs}
        # Espelhos: direções que saíram erradas no PixelLab usam outra direção
        # invertida na horizontal (ver tools/import_overrides.json).
        mirror = OVERRIDES.get(name, {}).get(anim, {}).get("mirror", {})
        flipped = set()
        for target, source in mirror.items():
            if source in frames:
                frames[target] = frames[source]
                flipped.add(target)
                if target not in dirs:
                    dirs = [d for d in ORDER if d in frames]
        # Alguns modos (skeleton-v3) geram moldura maior (ex.: 96x96) com o personagem
        # do mesmo tamanho, centralizado. Usamos a maior moldura da animação, para não
        # cortar o machado erguido, e centralizamos as menores nela.
        sizes = [Image.open(f).size for fs in frames.values() for f in fs]
        w, h = max(s[0] for s in sizes), max(s[1] for s in sizes)
        cols = max(len(f) for f in frames.values())
        sheet = Image.new("RGBA", (w * cols, h * len(dirs)))
        for r, d in enumerate(dirs):
            for c, f in enumerate(frames[d]):
                im = Image.open(f).convert("RGBA")
                if d in flipped:
                    im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                ox, oy = (w - im.width) // 2, (h - im.height) // 2
                sheet.paste(im, (c * w + ox, r * h + oy))
        sheet.save(os.path.join(out, "sheets", anim + ".png"))
        pivot_y = rot_feet + (h - rot_h) // 2 - 1
        data["animations"][anim] = {
            "sheet": "sheets/%s.png" % anim, "rows": dirs,
            "frames": {d: len(frames[d]) for d in dirs},
            "frame_size": [w, h], "fps": fps, "loop": loop,
            "pivot": [w // 2, pivot_y],  # pés, a partir do canto superior esquerdo
            "source_folder": folder,
        }
        print(anim, "<-", folder, (w, h), {d: len(frames[d]) for d in dirs})

    with open(os.path.join(out, name + ".json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
