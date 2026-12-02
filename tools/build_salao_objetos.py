"""Salão do trono: troca o fundo pelo limpo (sem colunas/fogos) e coloca as peças
recortadas (PixelLab remove_background) como objetos do Tiled, ordenados pelo pé.

Mexe só no tileset de objetos, na camada "objetos" e nos retângulos "base_*" da
camada "colisao"; o resto do .tmx (ajustes feitos à mão no Tiled) fica intacto.

Uso: python tools/build_salao_objetos.py
"""
import os, shutil
import xml.etree.ElementTree as ET
from PIL import Image

TMX = "maps/salao_do_trono.tmx"
PECAS = "referencias/salao/pecas"
OUT = "maps/objetos"
# peça -> (arquivo, espelhar)
TILES = {
    "trono": ("trono", False),
    "coluna": ("coluna", False), "coluna_e": ("coluna", True),
    "braseiro": ("braseiro", False),
    "candelabro_mesa": ("candelabro_mesa", False),
    "candelabro_pe": ("candelabro_pe", False), "candelabro_pe_e": ("candelabro_pe", True),
    "tocha_frente": ("tocha_frente", False),
    "tocha_diag": ("tocha_diag", False), "tocha_diag_e": ("tocha_diag", True),
    "tocha_lado": ("tocha_lado", False), "tocha_lado_e": ("tocha_lado", True),
}
# (peça, x, y do canto superior esquerdo) — achados por busca no fundo antigo
PLACES = [
    ("trono", 363, 79),
    ("tocha_frente", 207, 45), ("tocha_frente", 552, 45), ("tocha_diag", 65, 77), ("tocha_diag_e", 690, 77), ("tocha_lado", 19, 140), ("tocha_lado_e", 733, 140), ("tocha_lado", 2, 263), ("tocha_lado_e", 750, 263), ("tocha_frente", 94, 521), ("tocha_frente", 665, 520),
    ("coluna", 215, 145), ("coluna", 213, 259), ("coluna", 213, 374), ("coluna_e", 519, 145), ("coluna_e", 521, 260), ("coluna_e", 523, 374),
    ("braseiro", 243, 200), ("braseiro", 242, 315), ("braseiro", 242, 426),
    ("braseiro", 488, 200), ("braseiro", 490, 315), ("braseiro", 490, 426),
    ("candelabro_mesa", 62, 185), ("candelabro_mesa", 43, 340),
    ("candelabro_mesa", 671, 185), ("candelabro_mesa", 690, 341),
    ("candelabro_pe", 290, 65), ("candelabro_pe_e", 444, 65),
]
# base com colisão: peça -> (margem lateral, altura) a partir do pé
BASES = {"trono": (4, 14), "coluna": (6, 14), "coluna_e": (6, 14), "braseiro": (10, 8),
         "candelabro_pe": (10, 6), "candelabro_pe_e": (10, 6)}


def main():
    shutil.copy("referencias/salao/conversao/salao_sem_trono_75.png", "maps/salao_fundo.png")
    for f in os.listdir(OUT):
        if f.endswith((".png", ".import", ".json")):
            os.remove(os.path.join(OUT, f))
    sizes, offs = {}, {}
    for name, (src, flip) in TILES.items():
        im = Image.open(os.path.join(PECAS, src + ".png")).convert("RGBA")
        if flip:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        bb = im.getbbox()  # corta as bordas transparentes; o pé fica na base real
        offs[name] = bb[:2]
        im = im.crop(bb)
        im.save(os.path.join(OUT, name + ".png"))
        sizes[name] = im.size
    names = list(TILES)
    ts = ET.Element("tileset", version="1.10", tiledversion="1.12.2", name="objetos_salao",
                    tilewidth=str(max(w for w, h in sizes.values())), tileheight=str(max(h for w, h in sizes.values())),
                    tilecount=str(len(names)), columns="0")
    ET.SubElement(ts, "grid", orientation="orthogonal", width="1", height="1")
    for i, n in enumerate(names):
        t = ET.SubElement(ts, "tile", id=str(i))
        ET.SubElement(t, "image", source="objetos/%s.png" % n, width=str(sizes[n][0]), height=str(sizes[n][1]))
    ET.indent(ts, " ")
    ET.ElementTree(ts).write("maps/objetos_salao.tsx", encoding="UTF-8", xml_declaration=True)

    tree = ET.parse(TMX)
    m = tree.getroot()
    nid = int(m.get("nextobjectid"))
    col = [g for g in m.findall("objectgroup") if g.get("name") == "colisao"][0]
    for o in list(col):
        if o.get("name", "").startswith("base_"):
            col.remove(o)
    og = [g for g in m.findall("objectgroup") if g.get("name") == "objetos"][0]
    for o in list(og):
        og.remove(o)
    for n, x, y in PLACES:
        w, h = sizes[n]
        x, y = x + offs[n][0], y + offs[n][1]
        ET.SubElement(og, "object", id=str(nid), name=n, gid=str(names.index(n) + 1),
                      x=str(x), y=str(y + h), width=str(w), height=str(h))
        nid += 1
        if n in BASES:
            mg, bh = BASES[n]
            ET.SubElement(col, "object", id=str(nid), name="base_" + n, x=str(x + mg), y=str(y + h - bh),
                          width=str(w - 2 * mg), height=str(bh))
            nid += 1
    m.set("nextobjectid", str(nid))
    ET.indent(tree, " ")
    tree.write(TMX, encoding="UTF-8", xml_declaration=True)
    print("ok:", len(PLACES), "peças")


if __name__ == "__main__":
    main()


# --- fogo animado: quadros do PixelLab (animate_image) em referencias/salao/fogo/<peça>_<i>.png
# O suporte (linhas a partir de CORTE) é copiado do quadro original: só a chama se mexe.
FOGO = {"braseiro": 24, "candelabro_mesa": 18, "candelabro_pe": 17, "tocha_frente": 13, "tocha_diag": 13, "tocha_lado": 13}


def build_fogo():
    for name, (src, flip) in TILES.items():
        if src not in FOGO:
            continue
        base = Image.open(os.path.join(PECAS, src + ".png")).convert("RGBA")
        bb = base.getbbox()
        f0 = Image.open("referencias/salao/fogo/%s_0.png" % src).convert("RGBA")
        frames = []
        for i in range(1, 9):
            f = Image.open("referencias/salao/fogo/%s_%d.png" % (src, i)).convert("RGBA")
            cut = FOGO[src]
            f.paste(f0.crop((0, cut, f0.width, f0.height)), (0, cut))
            if flip:
                f = f.transpose(Image.FLIP_LEFT_RIGHT)
            frames.append(f)
        w, h = frames[0].size
        strip = Image.new("RGBA", (w * len(frames), h))
        for i, f in enumerate(frames):
            strip.paste(f, (i * w, 0))
        strip.save(os.path.join(OUT, name + "_fogo.png"))


def build_sombras():
    """Sombra das colunas no chão (camada "sombras", desenhada no chão, sob os personagens).
    Sai da base para o lado oposto ao braseiro: esquerda nas colunas da esquerda."""
    from PIL import ImageDraw
    w, h = 34, 22
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i, a in enumerate((60, 95, 125)):  # borda mais clara, miolo mais escuro
        d.polygon([(w - 1 - i, i), (w - 1 - i, h - 1 - i), (8 + i, h - 1 - i), (i, h - 8)], fill=(20, 12, 30, a))
    im.save(os.path.join(OUT, "sombra_coluna.png"))
    im.transpose(Image.FLIP_LEFT_RIGHT).save(os.path.join(OUT, "sombra_coluna_e.png"))
    ts = ET.parse("maps/objetos_salao.tsx")
    root = ts.getroot()
    n0 = int(root.get("tilecount"))
    for i, n in enumerate(("sombra_coluna", "sombra_coluna_e")):
        t = ET.SubElement(root, "tile", id=str(n0 + i))
        ET.SubElement(t, "image", source="objetos/%s.png" % n, width=str(w), height=str(h))
    root.set("tilecount", str(n0 + 2))
    ET.indent(ts, " ")
    ts.write("maps/objetos_salao.tsx", encoding="UTF-8", xml_declaration=True)
    tree = ET.parse(TMX)
    m = tree.getroot()
    nid = int(m.get("nextobjectid"))
    gs = [g for g in m.findall("objectgroup") if g.get("name") == "sombras"]
    if gs:
        sg = gs[0]
        for o in list(sg):
            sg.remove(o)
    else:
        sg = ET.Element("objectgroup", id=m.get("nextlayerid"), name="sombras")
        m.set("nextlayerid", str(int(m.get("nextlayerid")) + 1))
        m.insert(list(m).index([g for g in m.findall("objectgroup") if g.get("name") == "colisao"][0]), sg)
    for n, x, y in PLACES:
        if not n.startswith("coluna"):
            continue
        cw, ch = 34, 106
        bottom = y + ch
        if n == "coluna":
            gid, sx = n0 + 1, x - w + 10
        else:
            gid, sx = n0 + 2, x + cw - 10
        ET.SubElement(sg, "object", id=str(nid), name="sombra_" + n, gid=str(gid),
                      x=str(sx), y=str(bottom + 4), width=str(w), height=str(h))
        nid += 1
    m.set("nextobjectid", str(nid))
    ET.indent(tree, " ")
    tree.write(TMX, encoding="UTF-8", xml_declaration=True)


if __name__ == "__main__":
    build_fogo()
    build_sombras()
