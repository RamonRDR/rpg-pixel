"""Prepara a folha de referência gerada no ChatGPT para o PixelLab.

A folha esperada tem fundo magenta (#FF00FF), 4 vistas pequenas no topo
(frente, costas, perfil direito, perfil esquerdo) e a frente ampliada embaixo.

Gera, na pasta da referência:
  sprite64_south.png   frente (da figura ampliada) em 64x64, pés na base
  vistas64/<dir>.png   south, north, east, west (das vistas pequenas) em 64x64

Uso:
  python tools/prepare_reference.py <imagem> <pasta_destino> [altura_personagem=56]
"""
import os
import sys

from PIL import Image

CANVAS = 64
VIEW_NAMES = ["south", "north", "east", "west"]  # ordem das vistas na folha


def is_background(p):
    r, g, b = p[:3]
    return r > 180 and b > 180 and g < 110


def remove_background(img):
    img = img.convert("RGBA")
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            if is_background(px[x, y]):
                px[x, y] = (0, 0, 0, 0)
    return img


def fix_fringe(img):
    """Pixels roxos da mistura do magenta com o contorno viram contorno escuro."""
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a and r > g + 40 and b > g + 40 and abs(r - b) < 90:
                px[x, y] = (20, 14, 18, 255) if r < 150 else (0, 0, 0, 0)


def to_sprite(fig, height):
    fig = fig.crop(fig.split()[3].getbbox())
    small = fig.resize((max(1, round(fig.width * height / fig.height)), height), Image.NEAREST)
    small.putalpha(small.split()[3].point(lambda v: 255 if v > 127 else 0))
    fix_fringe(small)
    out = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    out.alpha_composite(small, ((CANVAS - small.width) // 2, CANVAS - 2 - small.height))
    return out


def column_segments(img, min_width=20):
    alpha = img.split()[3].load()
    cols = [any(alpha[x, y] for y in range(img.height)) for x in range(img.width)]
    segs, x = [], 0
    while x < img.width:
        if cols[x]:
            start = x
            while x < img.width and cols[x]:
                x += 1
            if x - start > min_width:
                segs.append((start, x))
        x += 1
    return segs


def main():
    src, out = sys.argv[1:3]
    height = int(sys.argv[3]) if len(sys.argv) > 3 else 56
    os.makedirs(os.path.join(out, "vistas64"), exist_ok=True)
    img = Image.open(src).convert("RGB")
    w, h = img.size

    big = remove_background(img.crop((0, int(h * 0.28), w, h)))
    to_sprite(big, height).save(os.path.join(out, "sprite64_south.png"))

    top = remove_background(img.crop((0, 0, w, int(h * 0.27))))
    segs = column_segments(top)
    if len(segs) != 4:
        sys.exit("Esperava 4 vistas no topo, encontrei %d: %s" % (len(segs), segs))
    for name, (a, b) in zip(VIEW_NAMES, segs):
        to_sprite(top.crop((a, 0, b, top.height)), height).save(os.path.join(out, "vistas64", name + ".png"))
    print("ok:", out)


if __name__ == "__main__":
    main()
