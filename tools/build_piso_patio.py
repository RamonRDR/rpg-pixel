"""Tileset do piso do pátio a partir das folhas do ChatGPT já limpas pelo Unzoom
(pixel art de verdade). Lajotões e grama ampliados 2× (lajotão ≈ 24 px), tiles de 48 px.
Bordas de grama: formato tirado da folha de grama, preenchido com as texturas novas.

Saída: maps/patio_kit/piso.png + maps/piso_patio.tsx (terreno pedra/grama p/ o Tiled).
Uso: python tools/build_piso_patio.py
"""
import xml.etree.ElementTree as ET

import numpy as np
from PIL import Image

LAJ = "referencias/patio/piso_lajotoes_unzoom.png"
GRA = "referencias/patio/piso_grama_unzoom.png"
T = 48
COLS = 8
# janelas 24×24 (escala nativa) sobre o quadrado 8×8 de lajotões, alinhadas no rejunte
STONE_WIN = [(206, 15), (230, 15), (206, 38), (230, 50)]
GRASS_CELLS = [(10, 22), (81, 22), (152, 22), (222, 22), (292, 22),
               (10, 101), (81, 101), (152, 101), (222, 101), (292, 101),
               (10, 180), (81, 180), (152, 180), (222, 180), (292, 180)]
# cantos (TL, TR, BR, BL): 1 pedra, 2 grama — células 2..13 da folha de grama
CORNERS = {2: (2, 2, 1, 1), 3: (1, 1, 2, 2), 4: (2, 1, 1, 2), 5: (1, 2, 2, 1), 6: (2, 2, 1, 2),
           7: (2, 2, 2, 1), 8: (2, 1, 2, 2), 9: (1, 2, 2, 2), 10: (2, 1, 1, 1), 11: (1, 2, 1, 1),
           12: (1, 1, 1, 2), 13: (1, 1, 2, 1)}


def x2(a):
    return np.repeat(np.repeat(a, 2, 0), 2, 1)


def main():
    L = np.array(Image.open(LAJ).convert("RGB")).astype(int)
    G = np.array(Image.open(GRA).convert("RGB")).astype(int)
    stones = []
    for x, y in STONE_WIN:
        w = np.array(Image.fromarray(L[y:y + 24, x:x + 24].astype(np.uint8)))
        stones.append(x2(w))
    grass = x2(G[30:54, 92:116])  # miolo do quadrado de grama
    tiles = stones + [grass]
    names = ["pedra_a", "pedra_b", "pedra_c", "pedra_d", "grama"]
    for idx in range(2, 14):
        gx, gy = GRASS_CELLS[idx]
        cell = G[gy + 2:gy + 56, gx + 2:gx + 56]
        green = (cell[..., 1] > cell[..., 0] + 25) & (cell[..., 1] > cell[..., 2] + 25)
        m = np.array(Image.fromarray((green * 255).astype(np.uint8)).resize((T, T), Image.NEAREST)) > 128
        t = stones[idx % 4].copy()
        t[m] = grass[m]
        edge = (~m) & (np.roll(m, 2, 0) | np.roll(m, -2, 0) | np.roll(m, 2, 1) | np.roll(m, -2, 1))
        t[edge] = (t[edge] * 0.62).astype(int)  # sombra da grama sobre a pedra
        tiles.append(t)
        names.append("borda_%d" % idx)
    tiles.append(x2(L[110:134, 76:100]))  # calçada do caminho
    names.append("calcada")
    lisa = np.array(Image.fromarray(L[170:190, 31:50].astype(np.uint8)).resize((24, 24), Image.NEAREST))
    tiles.append(x2(lisa))
    names.append("pedra_lisa")
    rows = (len(tiles) + COLS - 1) // COLS
    sheet = Image.new("RGB", (T * COLS, T * rows), (0, 0, 0))
    for i, t in enumerate(tiles):
        sheet.paste(Image.fromarray(np.clip(t, 0, 255).astype(np.uint8)), ((i % COLS) * T, (i // COLS) * T))
    sheet.save("maps/patio_kit/piso.png")
    ts = ET.Element("tileset", version="1.10", tiledversion="1.12.2", name="piso_patio", tilewidth=str(T),
                    tileheight=str(T), tilecount=str(len(tiles)), columns=str(COLS))
    ET.SubElement(ts, "image", source="patio_kit/piso.png", width=str(T * COLS), height=str(T * rows))
    ws = ET.SubElement(ET.SubElement(ts, "wangsets"), "wangset", name="chao", type="corner", tile="0")
    ET.SubElement(ws, "wangcolor", name="pedra", color="#b08080", tile="0", probability="1")
    ET.SubElement(ws, "wangcolor", name="grama", color="#40c040", tile="4", probability="1")
    for i in range(4):
        ET.SubElement(ws, "wangtile", tileid=str(i), wangid="0,1,0,1,0,1,0,1")
    ET.SubElement(ws, "wangtile", tileid="4", wangid="0,2,0,2,0,2,0,2")
    for idx, (tl, tr, br, bl) in CORNERS.items():
        ET.SubElement(ws, "wangtile", tileid=str(idx + 3), wangid="0,%d,0,%d,0,%d,0,%d" % (tr, br, bl, tl))
    ET.indent(ts, " ")
    ET.ElementTree(ts).write("maps/piso_patio.tsx", encoding="UTF-8", xml_declaration=True)
    print("ok", len(tiles), names)


if __name__ == "__main__":
    main()
