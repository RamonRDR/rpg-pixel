"""Recorta um trecho de um grupo de camadas do mapa Tiled e gera dados para o Godot.

Saída (em uma pasta ignorada pelo git, pois é derivada dos assets do Noru):
  ground.png   camadas de chão "assadas" numa imagem só
  props/*.png  objetos grandes (árvores, casas...) para desenhar com y-sort
  slice.json   props, colisões, spawns de mobs e do jogador

Uso:
  python tools/tmx_slice.py <mapa.tmx> <grupo> <x0> <y0> <x1> <y1> <saida>
  (coordenadas em pixels do mapa)
"""
import json
import os
import sys
import xml.etree.ElementTree as ET

from PIL import Image

FLIP_H, FLIP_V, FLIP_D = 0x80000000, 0x40000000, 0x20000000
GID_MASK = 0x1FFFFFFF

# Camadas cujos tiles grandes viram props com y-sort; o resto vai para o chão.
PROP_LAYERS = {"Bosque_assets", "Bosque_arvores", "Construcao"}
COLLISION_LAYERS = {"Bosque_colisao"}


class Tileset:
    def __init__(self, firstgid, path):
        self.firstgid = firstgid
        self.dir = os.path.dirname(path)
        root = ET.parse(path).getroot()
        self.name = root.get("name")
        self.tw = int(root.get("tilewidth"))
        self.th = int(root.get("tileheight"))
        self.columns = int(root.get("columns") or 0)
        self.tilecount = int(root.get("tilecount") or 0)
        off = root.find("tileoffset")
        self.offset = (int(off.get("x")), int(off.get("y"))) if off is not None else (0, 0)
        img = root.find("image")
        self.atlas = os.path.normpath(os.path.join(self.dir, img.get("source"))) if img is not None else None
        self.images = {}  # id -> caminho (coleção de imagens)
        self.shapes = {}  # id -> [(x, y, w, h)] colisão por tile
        for t in root.findall("tile"):
            tid = int(t.get("id"))
            ti = t.find("image")
            if ti is not None:
                self.images[tid] = os.path.normpath(os.path.join(self.dir, ti.get("source")))
            og = t.find("objectgroup")
            if og is not None:
                rects = []
                for o in og.findall("object"):
                    if o.get("width") and o.get("height") and o.find("polygon") is None:
                        rects.append((float(o.get("x")), float(o.get("y")),
                                      float(o.get("width")), float(o.get("height"))))
                if rects:
                    self.shapes[tid] = rects
        self._cache = {}

    def image(self, tid):
        """Retorna (PIL.Image, caminho, região) do tile."""
        if tid in self._cache:
            return self._cache[tid]
        if self.atlas:
            src = _open(self.atlas)
            cols = self.columns or max(1, src.width // self.tw)
            x, y = (tid % cols) * self.tw, (tid // cols) * self.th
            region = (x, y, self.tw, self.th)
            res = (src.crop((x, y, x + self.tw, y + self.th)), self.atlas, region)
        else:
            path = self.images.get(tid)
            if path is None or not os.path.exists(path):
                res = (None, None, None)
            else:
                im = _open(path)
                res = (im, path, (0, 0, im.width, im.height))
        self._cache[tid] = res
        return res


_images = {}


def _open(path):
    if path not in _images:
        _images[path] = Image.open(path).convert("RGBA")
    return _images[path]


def apply_flips(im, gid):
    if gid & FLIP_D:
        im = im.transpose(Image.Transpose.TRANSPOSE)
    if gid & FLIP_H:
        im = im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    if gid & FLIP_V:
        im = im.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    return im


def layer_cells(layer):
    data = layer.find("data")
    if data is None or data.get("encoding") != "csv":
        return
    chunks = data.findall("chunk") or [data]
    for ch in chunks:
        cx, cy = int(ch.get("x", 0)), int(ch.get("y", 0))
        w = int(ch.get("width", layer.get("width")))
        vals = [int(v) for v in ch.text.replace("\n", "").split(",") if v.strip()]
        for i, gid in enumerate(vals):
            if gid:
                yield cx + i % w, cy + i // w, gid


def merge_rects(cells):
    """Funde células de colisão em retângulos (linhas, depois colunas)."""
    runs = {}
    for (x, y) in sorted(cells, key=lambda c: (c[1], c[0])):
        key = (y,)
        runs.setdefault(y, [])
        r = runs[y]
        if r and r[-1][0] + r[-1][1] == x:
            r[-1][1] += 1
        else:
            r.append([x, 1])
    rects = {}  # (x, w) -> lista de [y, h] abertos
    out = []
    for y in sorted(runs):
        for x, w in runs[y]:
            lst = rects.setdefault((x, w), [])
            if lst and lst[-1][0] + lst[-1][1] == y:
                lst[-1][1] += 1
            else:
                lst.append([y, 1])
    for (x, w), lst in rects.items():
        for y, h in lst:
            out.append((x, y, w, h))
    return out


def main():
    tmx, group_name, x0, y0, x1, y1, out = sys.argv[1:8]
    x0, y0, x1, y1 = (int(float(v)) for v in (x0, y0, x1, y1))
    os.makedirs(os.path.join(out, "props"), exist_ok=True)
    mapdir = os.path.dirname(os.path.abspath(tmx))
    root = ET.parse(tmx).getroot()
    tw, th = int(root.get("tilewidth")), int(root.get("tileheight"))

    tilesets = []
    for ts in root.findall("tileset"):
        tilesets.append(Tileset(int(ts.get("firstgid")), os.path.join(mapdir, ts.get("source"))))
    tilesets.sort(key=lambda t: t.firstgid)

    def find_ts(gid):
        g = gid & GID_MASK
        best = None
        for t in tilesets:
            if t.firstgid <= g:
                best = t
            else:
                break
        return best, g - best.firstgid

    group = next(g for g in root.iter("group") if g.get("name") == group_name)
    W, H = x1 - x0, y1 - y0
    ground = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    props, prop_files, collide_cells, prop_shapes = [], {}, set(), []
    stats = {}
    margin = 512  # inclui tiles grandes que começam fora mas aparecem dentro

    for layer in group.findall("layer"):
        if layer.get("visible") == "0":
            continue
        name = layer.get("name")
        ox, oy = float(layer.get("offsetx", 0)), float(layer.get("offsety", 0))
        is_prop_layer = name in PROP_LAYERS
        n = 0
        for cx, cy, gid in layer_cells(layer):
            px, py = cx * tw + ox, cy * th + oy
            if name in COLLISION_LAYERS:
                if x0 <= px < x1 and y0 <= py < y1:
                    collide_cells.add((cx, cy))
                continue
            if not (x0 - margin <= px < x1 + margin and y0 - margin <= py < y1 + margin):
                continue
            ts, tid = find_ts(gid)
            im, path, region = ts.image(tid)
            if im is None:
                continue
            im = apply_flips(im, gid)
            # Tiled ancora tiles na base-esquerda da célula
            dx = int(px + ts.offset[0] - x0)
            dy = int(py + th - im.height + ts.offset[1] - y0)
            big = im.width > tw or im.height > th
            if is_prop_layer and big:
                key = (path, region, gid & (FLIP_H | FLIP_V | FLIP_D))
                if key not in prop_files:
                    fn = "props/p%03d.png" % len(prop_files)
                    im.save(os.path.join(out, fn))
                    prop_files[key] = fn
                if dx + im.width < 0 or dy + im.height < 0 or dx > W or dy > H:
                    continue
                props.append({"file": prop_files[key], "x": dx, "y": dy,
                              "w": im.width, "h": im.height})
                for (sx, sy, sw, sh) in ts.shapes.get(tid, []):
                    if not gid & (FLIP_H | FLIP_V | FLIP_D):
                        prop_shapes.append([dx + sx, dy + sy, sw, sh])
            else:
                if dx >= W or dy >= H or dx + im.width <= 0 or dy + im.height <= 0:
                    continue
                ground.alpha_composite(im, (max(dx, 0), max(dy, 0)),
                                       (max(-dx, 0), max(-dy, 0)))
            n += 1
        stats[name] = n

    ground.save(os.path.join(out, "ground.png"))

    # Células do recorte sem chão (borda do bioma) também bloqueiam
    alpha = ground.getchannel("A")
    for gy in range(H // th):
        for gx in range(W // tw):
            if alpha.crop((gx * tw, gy * th, (gx + 1) * tw, (gy + 1) * th)).getextrema()[1] == 0:
                collide_cells.add((gx + x0 // tw, gy + y0 // th))

    rects = [[x * tw - x0, y * th - y0, w * tw, h * th] for x, y, w, h in merge_rects(collide_cells)]

    # Spawns de mobs (objetos com gid em Mobs_Unity/<grupo>) e centro de entrada
    spawns, points = [], {}
    for og in root.iter("objectgroup"):
        for o in og.findall("object"):
            x, y = float(o.get("x")), float(o.get("y"))
            if not (x0 <= x < x1 and y0 <= y < y1):
                continue
            nm = o.get("name") or ""
            if o.get("gid") and og.get("name") == group_name:
                spawns.append({"name": nm, "x": x + float(o.get("width", 0)) / 2 - x0, "y": y - y0})
            elif o.find("point") is not None:
                points[nm] = [x - x0, y - y0]

    with open(os.path.join(out, "slice.json"), "w", encoding="utf-8") as f:
        json.dump({"size": [W, H], "props": props, "collision": rects,
                   "prop_collision": prop_shapes, "spawns": spawns, "points": points},
                  f, ensure_ascii=False, indent=1)
    print("camadas:", stats)
    print("props:", len(props), "arquivos:", len(prop_files), "colisões:", len(rects),
          "colisões de props:", len(prop_shapes), "spawns:", len(spawns), "pontos:", list(points))


if __name__ == "__main__":
    main()
