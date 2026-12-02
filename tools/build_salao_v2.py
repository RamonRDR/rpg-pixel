"""Salão do trono v2: fundo único (referência do ChatGPT convertida em pixel art
pelo PixelLab em 4 quartos, salão em 75% e trono reduzido) + colisão e pontos de surgimento para o Tiled.

Gera em maps/: salao_fundo.png e salao_do_trono.tmx (substitui a versão por tiles).
Coordenadas em px do fundo já ampliado (768×576). Ajuste fino: abrir no Tiled.

Uso: python tools/build_salao_v2.py
"""
import os
import xml.etree.ElementTree as ET

from PIL import Image

SRC = "referencias/salao/conversao/salao_75.png"  # 768×576, já na densidade dos personagens
OUT = "maps"
SCALE = 1
F = 768 / 1029  # coordenadas abaixo foram medidas no fundo antigo (1029×780)
T = 32

# (nome, x, y, largura, altura) — áreas que bloqueiam passagem
WALLS = [
    ("parede_fundo_esq", 0, 0, 380, 205), ("parede_fundo_dir", 650, 0, 379, 205),
    ("trono", 455, 60, 120, 150), ("tablado_frente_esq", 380, 205, 80, 25), ("tablado_frente_dir", 570, 205, 80, 25),
    ("parede_esq", 0, 205, 45, 575), ("parede_dir", 985, 205, 44, 575),
    ("parede_baixo_esq", 0, 640, 455, 140), ("parede_baixo_dir", 575, 640, 454, 140),
    ("mesas_esq_1", 45, 230, 115, 180), ("mesas_esq_2", 45, 425, 100, 190),
    ("mesas_dir_1", 870, 230, 115, 180), ("mesas_dir_2", 885, 425, 100, 190),
    ("leao_esq", 340, 150, 50, 50), ("leao_dir", 640, 150, 50, 50),
]
for i, y in enumerate((270, 420, 575)):
    WALLS += [("coluna_esq_%d" % i, 290, y, 45, 40), ("coluna_dir_%d" % i, 695, y, 45, 40),
              ("braseiro_esq_%d" % i, 338, y + 15, 30, 25), ("braseiro_dir_%d" % i, 662, y + 15, 30, 25)]

CX = 514
POINTS = [("rei", CX, 232), ("rainha", CX - 70, 262), ("principe", CX + 70, 262),
          ("merlin", CX - 100, 315), ("princesa", CX + 100, 315), ("sir_bors", CX - 120, 380),
          # recrutas no tapete (até 10: duas fileiras de 5); hoje usamos jogador + 2
          ("jogador", CX, 470), ("guarda_1", CX - 45, 470), ("guarda_2", CX + 45, 470),
          ("recruta_4", CX - 90, 470), ("recruta_5", CX + 90, 470),
          ("recruta_6", CX - 90, 530), ("recruta_7", CX - 45, 530), ("recruta_8", CX, 530),
          ("recruta_9", CX + 45, 530), ("recruta_10", CX + 90, 530),
          ("edwin_entrada", CX, 705)]


def main():
    os.makedirs(OUT, exist_ok=True)
    src = Image.open(SRC).convert("RGBA")
    bg = src.resize((src.width * SCALE, src.height * SCALE), Image.NEAREST)
    bg.save(os.path.join(OUT, "salao_fundo.png"))
    w, h = bg.size
    m = ET.Element("map", version="1.10", tiledversion="1.11.2", orientation="orthogonal",
                   renderorder="right-down", width=str((w + T - 1) // T), height=str((h + T - 1) // T),
                   tilewidth=str(T), tileheight=str(T), infinite="0", nextlayerid="4", nextobjectid="100")
    il = ET.SubElement(m, "imagelayer", id="1", name="fundo")
    ET.SubElement(il, "image", source="salao_fundo.png", width=str(w), height=str(h))
    col = ET.SubElement(m, "objectgroup", id="2", name="colisao", color="#ff3b3b", opacity="0.5")
    oid = 1
    for name, x, y, ww, hh in WALLS:
        ET.SubElement(col, "object", id=str(oid), name=name, x=str(round(x * F)), y=str(round(y * F)), width=str(round(ww * F)), height=str(round(hh * F)))
        oid += 1
    pts = ET.SubElement(m, "objectgroup", id="3", name="pontos", color="#3bd1ff")
    for name, x, y in POINTS:
        o = ET.SubElement(pts, "object", id=str(oid), name=name, x=str(round(x * F)), y=str(round(y * F)))
        ET.SubElement(o, "point")
        oid += 1
    ET.ElementTree(m).write(os.path.join(OUT, "salao_do_trono.tmx"), encoding="UTF-8", xml_declaration=True)
    print("ok:", w, "x", h)


if __name__ == "__main__":
    main()
