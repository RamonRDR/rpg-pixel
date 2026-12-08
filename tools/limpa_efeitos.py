"""Limpeza de folhas de animação geradas no PixelLab.

1. Remove "efeitos soltos" (faíscas, brilhos, flechas voando): em cada quadro,
   mantém só o que está ligado ao corpo do personagem (o maior bloco de pixels
   e o que encosta nele, com folga de FOLGA px) e apaga o resto.
2. Opcional (--corda): pinta de branco os pixels cinza da corda do arco.

Uso:
  python tools/limpa_efeitos.py <pasta_do_personagem> <animacao> [--corda] [--dirs east,north]
  (sem --dirs, todas as direções)
"""
import json
import os
import sys
from collections import deque

from PIL import Image

FOLGA = 2
BRANCO = (244, 240, 232, 255)


def componentes(px, w, h):
    vistos = [[False] * w for _ in range(h)]
    comps = []
    for y in range(h):
        for x in range(w):
            if vistos[y][x] or px[x, y][3] == 0:
                continue
            fila = deque([(x, y)])
            vistos[y][x] = True
            comp = []
            while fila:
                cx, cy = fila.popleft()
                comp.append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and not vistos[ny][nx] and px[nx, ny][3] > 0:
                            vistos[ny][nx] = True
                            fila.append((nx, ny))
            comps.append(comp)
    return comps


def limpa_quadro(im):
    w, h = im.size
    px = im.load()
    comps = componentes(px, w, h)
    if len(comps) <= 1:
        return 0
    comps.sort(key=len, reverse=True)
    perto = set()
    for x, y in comps[0]:
        for dx in range(-FOLGA, FOLGA + 1):
            for dy in range(-FOLGA, FOLGA + 1):
                perto.add((x + dx, y + dy))
    apagados = 0
    for comp in comps[1:]:
        if not any(p in perto for p in comp):
            for x, y in comp:
                px[x, y] = (0, 0, 0, 0)
            apagados += len(comp)
    return apagados


def corda_branca(im):
    """Cinza sem saturação (corda/flecha) vira branco. Não mexe em pele, couro, cabelo."""
    px = im.load()
    n = 0
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            mx, mn = max(r, g, b), min(r, g, b)
            if mx >= 95 and mx <= 235 and (mx - mn) <= 22:
                px[x, y] = BRANCO
                n += 1
    return n


def main():
    pasta, anim = sys.argv[1], sys.argv[2]
    corda = "--corda" in sys.argv
    dirs = None
    if "--dirs" in sys.argv:
        dirs = sys.argv[sys.argv.index("--dirs") + 1].split(",")
    nome = os.path.basename(os.path.normpath(pasta))
    data = json.load(open(os.path.join(pasta, nome + ".json"), encoding="utf-8"))
    a = data["animations"][anim]
    caminho = os.path.join(pasta, a["sheet"])
    sheet = Image.open(caminho).convert("RGBA")
    w, h = a["frame_size"]
    total = cor = 0
    for r, d in enumerate(a["rows"]):
        if dirs and d not in dirs:
            continue
        for c in range(a["frames"][d]):
            box = (c * w, r * h, c * w + w, r * h + h)
            q = sheet.crop(box)
            total += limpa_quadro(q)
            if corda:
                cor += corda_branca(q)
            sheet.paste(q, box)
    sheet.save(caminho)
    print(f"{nome}/{anim}: {total} px de efeito apagados, {cor} px de corda pintados")


if __name__ == "__main__":
    main()
