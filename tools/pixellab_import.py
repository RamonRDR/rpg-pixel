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
# pasta no PixelLab -> (nome no jogo, fps, repete)
ANIMS = {
    "breathing_idle": ("idle", 5, True),
    "walking": ("walk", 10, True),
    "attack": ("attack", 14, False),
}


def main():
    src, out, name = sys.argv[1:4]
    state = next(d for d in glob.glob(os.path.join(src, "*")) if os.path.isdir(d))
    os.makedirs(os.path.join(out, "sheets"), exist_ok=True)
    data = {"name": name, "source": "PixelLab", "directions": ORDER, "animations": {}}

    for folder in sorted(os.listdir(os.path.join(state, "animations"))):
        if folder not in ANIMS:
            print("ignorando animação", folder)
            continue
        anim, fps, loop = ANIMS[folder]
        dirs = [d for d in ORDER if glob.glob(os.path.join(state, "animations", folder, d, "*.png"))]
        frames = {d: sorted(glob.glob(os.path.join(state, "animations", folder, d, "*.png"))) for d in dirs}
        # Direções refeitas em outro modo podem vir num quadro maior (ex.: 96x96)
        # com o personagem do mesmo tamanho: recorta pelo centro para o tamanho
        # das rotações do personagem, mantendo os pés alinhados.
        w, h = Image.open(glob.glob(os.path.join(state, "rotations", "*.png"))[0]).size
        cols = max(len(f) for f in frames.values())
        sheet = Image.new("RGBA", (w * cols, h * len(dirs)))
        bottom = 0
        for r, d in enumerate(dirs):
            for c, f in enumerate(frames[d]):
                im = Image.open(f).convert("RGBA")
                if im.size != (w, h):
                    ox, oy = (im.width - w) // 2, (im.height - h) // 2
                    im = im.crop((ox, oy, ox + w, oy + h))
                sheet.paste(im, (c * w, r * h))
                if im.getbbox():
                    bottom = max(bottom, im.getbbox()[3])
        sheet.save(os.path.join(out, "sheets", anim + ".png"))
        data["animations"][anim] = {
            "sheet": "sheets/%s.png" % anim, "rows": dirs,
            "frames": {d: len(frames[d]) for d in dirs},
            "frame_size": [w, h], "fps": fps, "loop": loop,
            "pivot": [w // 2, bottom - 1],  # pés, a partir do canto superior esquerdo
        }
        print(anim, {d: len(frames[d]) for d in dirs})

    with open(os.path.join(out, name + ".json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
