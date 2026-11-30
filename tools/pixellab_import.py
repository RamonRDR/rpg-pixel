"""Converte o ZIP exportado de um personagem do PixelLab para o formato que o jogo lê
(o mesmo dos pacotes Noru: <nome>.json + sheets/<anim>.png, uma linha por direção).

Uso:
  python tools/pixellab_import.py <pasta_do_zip_extraido> <pasta_destino> <nome>
"""
import glob
import json
import os
import sys

from PIL import Image

ORDER = ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]
# nome no PixelLab -> (nome no jogo, fps, loop)
ANIMS = {
    "breathing_idle": ("idle", 5, True),
    "walking": ("walking", 10, True),
    "attack": ("attack", 14, False),
}


def main():
    src, out, name = sys.argv[1:4]
    state = next(d for d in glob.glob(os.path.join(src, "*")) if os.path.isdir(d))
    os.makedirs(os.path.join(out, "sheets"), exist_ok=True)
    data = {"nome": name, "categoria": "personagens", "origem": "PixelLab",
            "ordem_direcoes": ORDER, "animacoes": {}}

    for folder in sorted(os.listdir(os.path.join(state, "animations"))):
        if folder not in ANIMS:
            print("ignorando animação", folder)
            continue
        anim, fps, _ = ANIMS[folder]
        dirs = [d for d in ORDER if os.path.isdir(os.path.join(state, "animations", folder, d))]
        frames = {d: sorted(glob.glob(os.path.join(state, "animations", folder, d, "*.png"))) for d in dirs}
        w, h = Image.open(frames[dirs[0]][0]).size
        cols = max(len(f) for f in frames.values())
        sheet = Image.new("RGBA", (w * cols, h * len(dirs)))
        bottom = 0
        for r, d in enumerate(dirs):
            for c, f in enumerate(frames[d]):
                im = Image.open(f).convert("RGBA")
                sheet.paste(im, (c * w, r * h))
                bbox = im.getbbox()
                if bbox:
                    bottom = max(bottom, bbox[3])
        sheet.save(os.path.join(out, "sheets", anim + ".png"))
        entry = {"sheet": "sheets/%s.png" % anim, "linhas": dirs,
                 "quadros_por_direcao": {d: len(frames[d]) for d in dirs},
                 "tamanho_quadro": [w, h], "fps": fps, "pivo_sugerido": [w // 2, bottom - 1]}
        data["animacoes"][anim] = entry
        if anim == "walking":  # corrida provisória: a mesma caminhada, mais rápida
            data["animacoes"]["running"] = dict(entry, fps=int(fps * 1.6))
        print(anim, dirs, entry["quadros_por_direcao"])

    with open(os.path.join(out, name + ".json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
