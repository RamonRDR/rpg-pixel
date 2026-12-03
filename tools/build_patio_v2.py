"""Pátio interno v2 (kit): piso em tiles de 60 px pintável no Tiled + construções
separadas do ChatGPT como objetos (y-sort), reaproveitando objetos, destruição,
colisão, pontos e saídas de tools/build_patio.py.

Saídas: maps/patio_kit/*.png, maps/piso_patio.tsx (com terreno pedra/grama para o
pincel de terreno do Tiled), maps/construcoes_patio.tsx e maps/patio_interno.tmx.
Uso: python tools/build_patio_v2.py
"""
import os
import sys
import xml.etree.ElementTree as ET

import numpy as np
from PIL import Image

sys.path.insert(0, "tools")
import build_patio as v1  # noqa: E402

KIT = "maps/patio_kit/"
T = 48  # tamanho do tile do piso (ver tools/build_piso_patio.py)
FLOOR = "referencias/patio/piso_chatgpt.png"
BUILD = "referencias/patio/construcoes_chatgpt.png"
OLD = "referencias/patio/patio_1440.png"  # fonte provisória: muralhas laterais e areia

TILE_BOXES = [(x, y, x + 228, y + 236) for y in (92, 408, 728) for x in (44, 328, 612, 896, 1180)]
# cantos (TL, TR, BR, BL): 1 = pedra, 2 = grama — para o terreno do Tiled
CORNERS = [(1, 1, 1, 1), (2, 2, 2, 2), (2, 2, 1, 1), (1, 1, 2, 2), (2, 1, 1, 2),
           (1, 2, 2, 1), (2, 2, 1, 2), (2, 2, 2, 1), (2, 1, 2, 2), (1, 2, 2, 2),
           (2, 1, 1, 1), (1, 2, 1, 1), (1, 1, 1, 2), (1, 1, 2, 1), None]

# construção: (caixa na folha, escala, centro x, base y)
PIECES = {
    "castelo": ((80, 8, 868, 348), 0.97, 720, 292),
    "escadaria": ((940, 88, 1348, 292), 0.85, 720, 452),
    "torre_merlin": ((900, 300, 1064, 684), 0.80, 1040, 464),
    "quartel": ((72, 404, 488, 640), 0.87, 260, 352),
    "casa_bors": ((548, 400, 848, 648), 0.88, 250, 617),
    "estabulo": ((1092, 448, 1408, 656), 0.94, 1252, 457),
    "portao": ((888, 716, 1372, 900), 1.0, 728, 1062),
    "muralha": ((80, 752, 580, 880), 1.0, None, None),
    "canto_muralha": ((640, 720, 808, 892), 1.0, None, None),
    "murinho": ((324, 972, 572, 1032), 0.70, None, None),
    "cerca": ((716, 964, 1096, 1028), 0.92, None, None),
}


def cut(sheet, box):
    a = np.array(Image.open(sheet).convert("RGB").crop(box)).astype(int)
    mag = (a[..., 0] > 150) & (a[..., 2] > 150) & (a[..., 1] < 140)
    im = Image.fromarray(np.dstack([a, (~mag) * 255]).astype(np.uint8))
    return im.crop(im.getbbox())


def scale(im, k):
    w, h = max(1, round(im.width * k)), max(1, round(im.height * k))
    s = np.array(im.resize((w, h), Image.BOX))
    s[..., 3] = np.where(s[..., 3] > 128, 255, 0)
    return Image.fromarray(s)


def main():
    os.makedirs(KIT, exist_ok=True)
    import build_piso_patio
    build_piso_patio.main()

    built = {}
    for n, (box, k, _, _) in PIECES.items():
        im = scale(cut(BUILD, box), k)
        im.save(KIT + n + ".png")
        built[n] = im.size
    old = Image.open(OLD).convert("RGBA")
    extras = {"muralha_esq": old.crop((0, 0, 46, 1080)), "muralha_dir": old.crop((1394, 0, 1440, 1080)),
              "areia": old.crop((1050, 536, 1375, 712))}
    for n, im in extras.items():
        im.save(KIT + n + ".png")
        built[n] = im.size
    names = sorted(built)
    ts2 = ET.Element("tileset", version="1.10", tiledversion="1.12.2", name="construcoes_patio",
                     tilewidth="800", tileheight="1080", tilecount=str(len(names)), columns="0")
    ET.SubElement(ts2, "grid", orientation="orthogonal", width="1", height="1")
    for i, n in enumerate(names):
        t = ET.SubElement(ts2, "tile", id=str(i))
        ET.SubElement(t, "image", source="patio_kit/%s.png" % n, width=str(built[n][0]), height=str(built[n][1]))
    ET.indent(ts2, " ")
    ET.ElementTree(ts2).write("maps/construcoes_patio.tsx", encoding="UTF-8", xml_declaration=True)

    # ---- mapa
    obj_names = sorted(f[:-4] for f in os.listdir(v1.OBJ) if f.endswith(".png"))
    osz = {n: Image.open(v1.OBJ + n + ".png").size for n in obj_names}
    W, H = 30, 23
    m = ET.Element("map", version="1.10", tiledversion="1.12.2", orientation="orthogonal", renderorder="right-down",
                   width=str(W), height=str(H), tilewidth=str(T), tileheight=str(T), infinite="0",
                   nextlayerid="12", nextobjectid="1")
    ET.SubElement(m, "tileset", firstgid="1", source="piso_patio.tsx")
    g_build = 20
    ET.SubElement(m, "tileset", firstgid=str(g_build), source="construcoes_patio.tsx")
    g_obj = g_build + len(names)
    ET.SubElement(m, "tileset", firstgid=str(g_obj), source="objetos_patio.tsx")
    rnd = np.random.RandomState(7)
    grid = [[int(rnd.choice([1, 1, 2, 3, 4])) for _ in range(W)] for _ in range(H)]  # pedra variada
    top, bot, left, right = 2, 18, 0, W - 1  # faixa de grama junto às muralhas
    for x in range(left + 1, right):
        grid[top][x] = 6
        grid[bot][x] = 7
    for y in range(top + 1, bot):
        grid[y][left] = 8
        grid[y][right] = 9
    grid[top][left], grid[top][right], grid[bot][left], grid[bot][right] = 10, 11, 12, 13
    for y in range(10, 15):  # gramado do jardim do Sir Bors
        for x in range(1, 9):
            grid[y][x] = 5
    for y in range(16, 22):  # calçada até o portão
        for x in (14, 15):
            grid[y][x] = 18
    lay = ET.SubElement(m, "layer", id="1", name="chao", width=str(W), height=str(H))
    ET.SubElement(lay, "data", encoding="csv").text = "\n" + ",\n".join(",".join(map(str, r)) for r in grid) + "\n"
    oid = [1]

    def put(g, n, gid, w, h, x, y):
        ET.SubElement(g, "object", id=str(oid[0]), name=n, gid=str(gid), x=str(x), y=str(y), width=str(w), height=str(h))
        oid[0] += 1

    chao = ET.SubElement(m, "objectgroup", id="2", name="chao_obj")
    put(chao, "areia", g_build + names.index("areia"), *built["areia"], 1050, 712)
    for n, x, y in v1.GROUND:
        w, h = osz[n]; put(chao, n, g_obj + obj_names.index(n), w, h, x - w // 2, y)
    ob = ET.SubElement(m, "objectgroup", id="3", name="objetos")
    for n, (_, _, cx, by) in PIECES.items():
        if cx is not None:
            w, h = built[n]; put(ob, n, g_build + names.index(n), w, h, cx - w // 2, by)
    mw, mh = built["muralha"]
    for x in list(range(40, 560, mw - 4)) + list(range(890, 1400, mw - 4)):
        put(ob, "muralha", g_build + names.index("muralha"), mw, mh, x, 1062)
    for x in range(40, 1400, mw - 4):
        if x + mw < 340 or x > 1100:
            put(ob, "muralha", g_build + names.index("muralha"), mw, mh, x, 142)
    cw, ch = built["canto_muralha"]
    put(ob, "canto_muralha", g_build + names.index("canto_muralha"), cw, ch, 0, 1062)
    put(ob, "canto_muralha", g_build + names.index("canto_muralha"), cw, ch, 1440 - cw, 1062)
    for n, x in (("muralha_esq", 0), ("muralha_dir", 1394)):
        w, h = built[n]; put(ob, n, g_build + names.index(n), w, h, x, 1080)
    zw, zh = built["murinho"]
    put(ob, "murinho", g_build + names.index("murinho"), zw, zh, 60, 745)
    put(ob, "murinho", g_build + names.index("murinho"), zw, zh, 440 - zw, 745)
    fw, fh = built["cerca"]
    put(ob, "cerca", g_build + names.index("cerca"), fw, fh, 1040, 540)
    for n, x, y in v1.OBJECTS:
        w, h = osz[n]; put(ob, n, g_obj + obj_names.index(n), w, h, x - w // 2, y)
    de = ET.SubElement(m, "objectgroup", id="4", name="destruicao")
    for n, x, y in v1.DESTRUCTION:
        w, h = osz[n]; put(de, n, g_obj + obj_names.index(n), w, h, x - w // 2, y)
    col = ET.SubElement(m, "objectgroup", id="5", name="colisao", color="#ff3b3b", opacity="0.5")
    for x, y, w, h in v1.WALLS:
        ET.SubElement(col, "object", id=str(oid[0]), x=str(x), y=str(y), width=str(w), height=str(h)); oid[0] += 1
    for n, x, y in v1.OBJECTS + v1.DESTRUCTION:
        if n.startswith(("flecha", "arbusto", "feno")):
            continue
        bw = max(8, int(osz[n][0] * 0.6))
        ET.SubElement(col, "object", id=str(oid[0]), name="base_" + n, x=str(x - bw // 2), y=str(y - 8),
                      width=str(bw), height="8"); oid[0] += 1
    pts = ET.SubElement(m, "objectgroup", id="6", name="pontos", color="#3bd1ff")
    for n, x, y in v1.POINTS:
        o = ET.SubElement(pts, "object", id=str(oid[0]), name=n, x=str(x), y=str(y)); ET.SubElement(o, "point"); oid[0] += 1
    sx = ET.SubElement(m, "objectgroup", id="7", name="saidas", color="#3bff6b", opacity="0.5")
    for dest, scene, x, y, w, h in v1.EXITS:
        ET.SubElement(sx, "object", id=str(oid[0]), name=dest, type=scene, x=str(x), y=str(y),
                      width=str(w), height=str(h)); oid[0] += 1
    m.set("nextobjectid", str(oid[0]))
    ET.indent(m, " ")
    ET.ElementTree(m).write(v1.TMX, encoding="UTF-8", xml_declaration=True)
    print("ok", W * T, H * T)


if __name__ == "__main__":
    main()
