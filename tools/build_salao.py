"""Monta o mapa do salão do trono para o Tiled a partir da Room do PixelLab.

Gera em maps/:
  salao_tiles.png / salao_tiles.tsx   tiles de 32 px recortados da Room
  salao_objetos.tsx                   coleção de imagens (objetos do salão)
  salao_do_trono.tmx                  mapa: piso/paredes, tapete, objetos,
                                      colisão e pontos de surgimento
  salao_do_trono_preview.png          prévia renderizada (para conferir)

Uso: python tools/build_salao.py
"""
import os
import xml.etree.ElementTree as ET

from PIL import Image

ROOM = "referencias/salao/room_teste/salao_room.png"
OBJ_DIR = "assets/objects/salao"
OUT = "maps"
T = 32
W, H = 15, 12  # largura ímpar: o tapete fica no centro

# --- tiles recortados da Room (x, y do canto superior esquerdo) ---
TILES = {
    "floor": (176, 176), "floor2": (176, 208),
    "wall_top": (48, 0), "wall_low": (48, 32),
    "win_top": (80, 0), "win_low": (80, 32),
    "tl_top": (0, 0), "tl_low": (0, 32),
    "left": (0, 208),
    "bottom": (48, 224), "bl": (0, 224), "door": (112, 224),
    "carpet_top": (112, 96), "carpet_mid": (112, 160), "carpet_end": (112, 192),
}

MIRROR = {"br": "bl", "right": "left", "tr_top": "tl_top", "tr_low": "tl_low"}

# --- objetos: nome -> (arquivo ou recorte da Room, bloqueia passagem) ---
CROPS = {"tablado_trono": (96, 58, 160, 100), "coluna": (44, 74, 68, 134), "braseiro": (22, 46, 44, 76)}
OBJECTS = ["tablado_trono", "coluna", "braseiro", "mesa_longa", "estatua_leao",
           "tapecaria_leao", "estandarte_pe", "vaso_planta", "candelabro_pe"]


def build_tileset(room):
    names = list(TILES) + ["br", "right", "tr_top", "tr_low"]
    cols = 8
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * T, rows * T))
    for i, n in enumerate(names):
        if n in MIRROR:
            continue
        x, y = TILES[n]
        tile = room.crop((x, y, x + T, y + T))
        sheet.paste(tile, ((i % cols) * T, (i // cols) * T))
    # lado direito = espelho do esquerdo (no original há braseiro/estandarte por cima)
    for n, src in MIRROR.items():
        i = names.index(n)
        x, y = TILES[src]
        sheet.paste(room.crop((x, y, x + T, y + T)).transpose(Image.Transpose.FLIP_LEFT_RIGHT),
                    ((i % cols) * T, (i // cols) * T))
    sheet.save(os.path.join(OUT, "salao_tiles.png"))
    ts = ET.Element("tileset", version="1.10", name="salao_tiles", tilewidth=str(T), tileheight=str(T),
                    tilecount=str(len(names)), columns=str(cols))
    ET.SubElement(ts, "image", source="salao_tiles.png", width=str(cols * T), height=str(rows * T))
    ET.ElementTree(ts).write(os.path.join(OUT, "salao_tiles.tsx"), encoding="UTF-8", xml_declaration=True)
    return {n: i + 1 for i, n in enumerate(names)}  # gid (firstgid=1)


def build_objects(room):
    os.makedirs(os.path.join(OUT, "objetos"), exist_ok=True)
    ts = ET.Element("tileset", version="1.10", name="salao_objetos", tilewidth="128", tileheight="128",
                    tilecount=str(len(OBJECTS)), columns="0")
    ET.SubElement(ts, "grid", orientation="orthogonal", width="1", height="1")
    sizes = {}
    for i, n in enumerate(OBJECTS):
        if n in CROPS:
            im = room.crop(CROPS[n])
            if n != "tablado_trono":
                px = im.load()
                for yy in range(im.height):
                    for xx in range(im.width):
                        r, g_, b, a = px[xx, yy]
                        if r > 170 and g_ > 160 and b > 140 and abs(r - b) < 45:
                            px[xx, yy] = (0, 0, 0, 0)
                im = im.crop(im.getbbox())
        else:
            im = Image.open(os.path.join(OBJ_DIR, n + ".png")).convert("RGBA")
            im = im.crop(im.getbbox())
        path = os.path.join(OUT, "objetos", n + ".png")
        im.save(path)
        sizes[n] = im.size
        t = ET.SubElement(ts, "tile", id=str(i))
        ET.SubElement(t, "image", source="objetos/%s.png" % n, width=str(im.width), height=str(im.height))
    ET.ElementTree(ts).write(os.path.join(OUT, "salao_objetos.tsx"), encoding="UTF-8", xml_declaration=True)
    return sizes


def layout(g):
    """Grade de tiles do chão/paredes e a do tapete."""
    ground = [[g["floor"]] * W for _ in range(H)]
    for x in range(W):
        win = x in (3, 5, 9, 11)
        ground[0][x] = g["win_top"] if win else g["wall_top"]
        ground[1][x] = g["win_low"] if win else g["wall_low"]
        ground[H - 1][x] = g["bottom"]
    for y in range(2, H - 1):
        ground[y][0] = g["left"]
        ground[y][W - 1] = g["right"]
        for x in range(1, W - 1):
            if (x * 7 + y * 3) % 5 == 0:
                ground[y][x] = g["floor2"]
    ground[0][0], ground[1][0] = g["tl_top"], g["tl_low"]
    ground[0][W - 1], ground[1][W - 1] = g["tr_top"], g["tr_low"]
    ground[H - 1][0], ground[H - 1][W - 1] = g["bl"], g["br"]
    mid = W // 2
    ground[H - 1][mid] = g["door"]
    carpet = [[0] * W for _ in range(H)]
    carpet[3][mid] = g["carpet_top"]
    for y in range(4, H - 2):
        carpet[y][mid] = g["carpet_mid"]
    carpet[H - 2][mid] = g["carpet_end"]
    return ground, carpet


def placements():
    """(objeto, x_pés, y_pés, bloqueia). Coordenadas em px; y = base do objeto."""
    mid = W // 2 * T + T // 2
    p = [("tapecaria_leao", mid, 2 * T - 4, False), ("tablado_trono", mid, 3 * T + 8, True),
         ("estatua_leao", mid - 64, 3 * T + 4, True), ("estatua_leao", mid + 64, 3 * T + 4, True),
         ("candelabro_pe", mid - 100, 3 * T + 6, True), ("candelabro_pe", mid + 100, 3 * T + 6, True),
         ("estandarte_pe", 2 * T, 2 * T + 30, True), ("estandarte_pe", (W - 2) * T, 2 * T + 30, True),
         ("vaso_planta", T + 18, (H - 2) * T + 24, True), ("vaso_planta", (W - 1) * T - 18, (H - 2) * T + 24, True)]
    for row in (5, 7, 9):
        y = row * T + 20
        p += [("coluna", mid - 3 * T, y, True), ("coluna", mid + 3 * T, y, True),
              ("braseiro", mid - 2 * T, y + 4, True), ("braseiro", mid + 2 * T, y + 4, True)]
    for row in (5, 8):
        p += [("mesa_longa", 2 * T + 20, row * T + 30, True), ("mesa_longa", (W - 2) * T - 20, row * T + 30, True)]
    return p


def main():
    os.makedirs(OUT, exist_ok=True)
    room = Image.open(ROOM).convert("RGBA")
    g = build_tileset(room)
    sizes = build_objects(room)
    ground, carpet = layout(g)
    first_obj = len(g) + 1

    m = ET.Element("map", version="1.10", tiledversion="1.11.2", orientation="orthogonal",
                   renderorder="right-down", width=str(W), height=str(H), tilewidth=str(T),
                   tileheight=str(T), infinite="0", nextlayerid="6", nextobjectid="200")
    ET.SubElement(m, "tileset", firstgid="1", source="salao_tiles.tsx")
    ET.SubElement(m, "tileset", firstgid=str(first_obj), source="salao_objetos.tsx")
    for lid, (name, grid) in enumerate([("chao_paredes", ground), ("tapete", carpet)], 1):
        lay = ET.SubElement(m, "layer", id=str(lid), name=name, width=str(W), height=str(H))
        d = ET.SubElement(lay, "data", encoding="csv")
        d.text = "\n" + ",\n".join(",".join(str(v) for v in row) for row in grid) + "\n"

    objs = ET.SubElement(m, "objectgroup", id="3", name="objetos")
    col = ET.SubElement(m, "objectgroup", id="4", name="colisao", color="#ff3b3b")
    oid = 1
    for name, fx, fy, block in placements():
        w, h = sizes[name]
        ET.SubElement(objs, "object", id=str(oid), name=name, gid=str(first_obj + OBJECTS.index(name)),
                      x=str(fx - w // 2), y=str(fy), width=str(w), height=str(h))
        oid += 1
        if block:  # pé do objeto: faixa de baixo
            fh = min(18, h // 3)
            ET.SubElement(col, "object", id=str(oid), name=name, x=str(fx - w // 2 + 4), y=str(fy - fh),
                          width=str(max(8, w - 8)), height=str(fh))
            oid += 1
    for (x, y, w, h) in [(0, 0, W * T, 2 * T), (0, 0, T // 2, H * T), ((W * T) - T // 2, 0, T // 2, H * T),
                         (0, (H - 1) * T + 8, (W // 2) * T, T), ((W // 2 + 1) * T, (H - 1) * T + 8, (W // 2) * T, T)]:
        ET.SubElement(col, "object", id=str(oid), name="parede", x=str(x), y=str(y), width=str(w), height=str(h))
        oid += 1

    spawn = ET.SubElement(m, "objectgroup", id="5", name="pontos", color="#3bd1ff")
    mid = W // 2 * T + T // 2
    pts = [("rei", mid, 3 * T + 12), ("rainha", mid - 34, 4 * T + 6), ("principe", mid + 34, 4 * T + 6),
           ("princesa", mid + 72, 4 * T + 26), ("merlin", mid - 72, 4 * T + 26), ("sir_bors", mid - 40, 6 * T + 8),
           ("jogador", mid, 8 * T), ("guarda_1", mid - 30, 8 * T), ("guarda_2", mid + 30, 8 * T),
           ("edwin_entrada", mid, (H - 1) * T + 4)]
    for name, x, y in pts:
        o = ET.SubElement(spawn, "object", id=str(oid), name=name, x=str(x), y=str(y))
        ET.SubElement(o, "point")
        oid += 1
    ET.ElementTree(m).write(os.path.join(OUT, "salao_do_trono.tmx"), encoding="UTF-8", xml_declaration=True)

    # prévia
    tiles = Image.open(os.path.join(OUT, "salao_tiles.png")).convert("RGBA")
    tile_img = lambda gid: tiles.crop((((gid - 1) % 8) * T, ((gid - 1) // 8) * T, ((gid - 1) % 8) * T + T, ((gid - 1) // 8) * T + T))
    prev = Image.new("RGBA", (W * T, H * T), (0, 0, 0, 255))
    for grid in (ground, carpet):
        for y in range(H):
            for x in range(W):
                if grid[y][x]:
                    prev.alpha_composite(tile_img(grid[y][x]), (x * T, y * T))
    for name, fx, fy, _ in sorted(placements(), key=lambda p: p[2]):
        im = Image.open(os.path.join(OUT, "objetos", name + ".png")).convert("RGBA")
        prev.alpha_composite(im, (fx - im.width // 2, fy - im.height))
    prev.save(os.path.join(OUT, "salao_do_trono_preview.png"))
    print("ok:", W, "x", H, "tiles,", len(placements()), "objetos")


if __name__ == "__main__":
    main()
