"""Pátio interno: fundo convertido (1440×1080) + objetos, destruição do ataque,
colisão, pontos e saídas, em maps/patio_interno.tmx (abrir no Tiled para ajustar).

Camadas: fundo (imagem), chao (fuligem: sob todos), objetos (y-sort),
destruicao (estado do ataque, liga/desliga no jogo), colisao, pontos, saidas.
Uso: python tools/build_patio.py
"""
import os
import shutil
import xml.etree.ElementTree as ET

from PIL import Image

OBJ = "maps/patio_obj/"
TMX = "maps/patio_interno.tmx"

WALLS = [  # (x, y, w, h)
    (0, 0, 1440, 140), (0, 0, 42, 1080), (1398, 0, 42, 1080),
    (0, 882, 658, 198), (798, 882, 642, 198),
    (465, 0, 510, 285), (548, 285, 58, 160), (834, 285, 58, 160),  # castelo e guarda-corpos
    (80, 150, 360, 192),  # quartel
    (120, 395, 255, 212),  # casa do Sir Bors
    (60, 505, 20, 235), (420, 505, 20, 235), (60, 715, 166, 25), (270, 715, 170, 25),  # muro do jardim
    (95, 628, 115, 58), (285, 628, 115, 58),  # canteiros
    (975, 150, 128, 302), (1105, 255, 290, 196),  # torre do Merlin, estábulo
    (1040, 522, 345, 14), (1040, 522, 12, 210), (1373, 522, 12, 210),  # cerca do treino
    (1040, 708, 125, 26), (1250, 708, 135, 26),
]
# (peça, x, y do pé) — y é a base do objeto (Tiled)
OBJECTS = [
    ("pinheiro", 60, 470), ("pinheiro", 470, 340), ("pinheiro", 945, 330), ("arvore", 480, 760),
    ("arvore", 960, 790), ("pinheiro", 1380, 500), ("arbusto", 450, 350), ("arbusto", 990, 330),
    ("arbusto", 86, 700), ("arbusto", 412, 700),
    ("canteiro", 96, 690), ("canteiro", 286, 690),
    ("poco", 560, 640), ("poco", 880, 640),
    ("estandarte", 540, 460), ("estandarte", 900, 460),
    ("feno", 1150, 470), ("feno", 1330, 470), ("carroca", 1240, 500),
    ("barris", 470, 520), ("barril", 500, 515), ("caixotes", 60, 380), ("caixote", 90, 395),
    ("boneco", 1110, 620), ("boneco", 1180, 640), ("boneco", 1250, 620),
    ("alvo", 1330, 600), ("suporte_armas", 1300, 690),
    ("portao_aberto", 1162, 735),
    ("barris", 1080, 860), ("caixotes", 1340, 860), ("caixote", 1310, 868),
]
DESTRUCTION = [
    ("carroca_quebrada", 620, 790), ("escombros", 360, 860), ("tabuas", 820, 850),
    ("lenha", 760, 800), ("escombros", 960, 880), ("tabuas", 260, 800), ("lenha", 1010, 610),
    ("flecha_0", 650, 760), ("flecha_1", 890, 850), ("flecha_2", 300, 845), ("flecha_0", 1090, 856),
    ("flecha_1", 1338, 846),
]
GROUND = [("fuligem", 600, 805), ("fuligem", 740, 812), ("fuligem", 1000, 620)]
POINTS = [("jogador", 720, 470), ("do_salao", 720, 330), ("da_cidade", 728, 860)]
EXITS = [  # (destino, cena, x, y, w, h)
    ("Salão do Trono", "res://scenes/salao.tscn#do_patio", 672, 282, 96, 16),
    ("Cidade de Lyonesse", "", 660, 866, 136, 14),
    ("Quartel da Infantaria", "", 168, 342, 44, 10),
    ("Quartel da Infantaria", "", 314, 342, 44, 10),
    ("Casa do Sir Bors", "", 186, 607, 40, 10),
    ("Torre do Merlin", "", 1030, 452, 40, 10),
]


def main():
    shutil.copy("referencias/patio/patio_1440_piso.png", "maps/patio_fundo.png")
    names = sorted(f[:-4] for f in os.listdir(OBJ) if f.endswith(".png"))
    sizes = {n: Image.open(OBJ + n + ".png").size for n in names}
    ts = ET.Element("tileset", version="1.10", tiledversion="1.12.2", name="objetos_patio",
                    tilewidth="120", tileheight="110", tilecount=str(len(names)), columns="0")
    ET.SubElement(ts, "grid", orientation="orthogonal", width="1", height="1")
    for i, n in enumerate(names):
        t = ET.SubElement(ts, "tile", id=str(i))
        ET.SubElement(t, "image", source="patio_obj/%s.png" % n, width=str(sizes[n][0]), height=str(sizes[n][1]))
    ET.indent(ts, " ")
    ET.ElementTree(ts).write("maps/objetos_patio.tsx", encoding="UTF-8", xml_declaration=True)

    m = ET.Element("map", version="1.10", tiledversion="1.12.2", orientation="orthogonal", renderorder="right-down",
                   width="45", height="34", tilewidth="32", tileheight="32", infinite="0", nextlayerid="9", nextobjectid="1")
    ET.SubElement(m, "tileset", firstgid="1", source="objetos_patio.tsx")
    il = ET.SubElement(m, "imagelayer", id="1", name="fundo")
    ET.SubElement(il, "image", source="patio_fundo.png", width="1440", height="1080")
    oid = [1]

    def group(lid, name, items, **kw):
        g = ET.SubElement(m, "objectgroup", id=str(lid), name=name, **kw)
        for n, x, y in items:
            w, h = sizes[n]
            ET.SubElement(g, "object", id=str(oid[0]), name=n, gid=str(names.index(n) + 1),
                          x=str(x - w // 2), y=str(y), width=str(w), height=str(h))
            oid[0] += 1
    group(2, "chao", GROUND)
    group(3, "objetos", OBJECTS)
    group(4, "destruicao", DESTRUCTION)
    col = ET.SubElement(m, "objectgroup", id="5", name="colisao", color="#ff3b3b", opacity="0.5")
    for x, y, w, h in WALLS:
        ET.SubElement(col, "object", id=str(oid[0]), x=str(x), y=str(y), width=str(w), height=str(h)); oid[0] += 1
    for n, x, y in OBJECTS + DESTRUCTION:  # base dos objetos
        if n.startswith(("flecha", "arbusto", "feno")):
            continue
        w, _ = sizes[n]
        bw = max(8, int(w * 0.6))
        ET.SubElement(col, "object", id=str(oid[0]), name="base_" + n, x=str(x - bw // 2), y=str(y - 8),
                      width=str(bw), height="8"); oid[0] += 1
    pts = ET.SubElement(m, "objectgroup", id="6", name="pontos", color="#3bd1ff")
    for n, x, y in POINTS:
        o = ET.SubElement(pts, "object", id=str(oid[0]), name=n, x=str(x), y=str(y)); ET.SubElement(o, "point"); oid[0] += 1
    sx = ET.SubElement(m, "objectgroup", id="7", name="saidas", color="#3bff6b", opacity="0.5")
    for dest, scene, x, y, w, h in EXITS:
        ET.SubElement(sx, "object", id=str(oid[0]), name=dest, type=scene, x=str(x), y=str(y), width=str(w), height=str(h)); oid[0] += 1
    m.set("nextobjectid", str(oid[0]))
    ET.indent(m, " ")
    ET.ElementTree(m).write(TMX, encoding="UTF-8", xml_declaration=True)
    print("ok")


if __name__ == "__main__":
    main()
