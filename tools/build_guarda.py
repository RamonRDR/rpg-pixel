"""Monta o Guarda Real (assets/npcs/guarda_real) no formato do SpriteLoader:
idle (8 direções), cerimonia e arco (leste/oeste, oeste espelhado = leste),
correr (sul, sudeste, sudoeste). Fontes em referencias/guardas/guarda_real/.

Uso: python tools/build_guarda.py
"""
import glob
import json
import os

from PIL import Image

SRC = "referencias/guardas/guarda_real/"
OUT = "assets/npcs/guarda_real/"
DIRS = ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]


def img(p):
    return Image.open(p).convert("RGBA")


def sheet(name, rows, fps, loop, data):
    """rows: {direção: [Image]} — todas as imagens do mesmo tamanho."""
    order = [d for d in DIRS if d in rows]
    w, h = rows[order[0]][0].size
    cols = max(len(v) for v in rows.values())
    s = Image.new("RGBA", (w * cols, h * len(order)))
    feet = 0
    for r, d in enumerate(order):
        for c, f in enumerate(rows[d]):
            s.paste(f, (c * w, r * h))
            bb = f.getbbox()
            if bb:
                feet = max(feet, bb[3])
    s.save(OUT + "sheets/%s.png" % name)
    data["animations"][name] = {
        "sheet": "sheets/%s.png" % name, "rows": order,
        "frames": {d: len(rows[d]) for d in order}, "frame_size": [w, h],
        "fps": fps, "loop": loop, "pivot": [w // 2, feet - 2]}


def main():
    os.makedirs(OUT + "sheets", exist_ok=True)
    data = {"name": "guarda_real", "source": "PixelLab", "directions": DIRS, "animations": {}}
    rot = SRC + "pixellab_8dir/Idle/rotations/"
    sheet("idle", {d: [img(rot + d + ".png")] for d in DIRS}, 1, True, data)
    cer = {"west": [img(SRC + "cerimonia/west_%d.png" % i) for i in range(5)]}
    cer["east"] = [f.transpose(Image.FLIP_LEFT_RIGHT) for f in cer["west"]]
    sheet("cerimonia", cer, 6, False, data)
    arco = {"west": [img(SRC + "cerim_skel_west_3.png")] + [img(SRC + "arco_west_%d.png" % i) for i in range(4)]}
    arco["east"] = [f.transpose(Image.FLIP_LEFT_RIGHT) for f in arco["west"]]
    sheet("arco", arco, 8, False, data)
    run = {}
    for d in ("south", "south-east", "south-west"):
        fs = sorted(glob.glob(SRC + "pixellab_8dir/*/animations/correr/%s/frame_*.png" % d))
        run[d] = [img(f) for f in fs]
    sheet("correr", run, 10, True, data)
    json.dump(data, open(OUT + "guarda_real.json", "w"), indent=1)
    print("ok")


if __name__ == "__main__":
    main()
