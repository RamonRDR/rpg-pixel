"""Recorta os objetos do pátio das folhas do ChatGPT (fundo magenta) e reduz para a
escala dos personagens. Saída: maps/patio_obj/<nome>.png

Uso: python tools/build_patio_objetos.py
"""
import numpy as np
from PIL import Image

OBJ = "referencias/patio/objetos_chatgpt.png"
DES = "referencias/patio/destruicao_chatgpt.png"
OUT = "maps/patio_obj/"
# nome: (folha, caixa, ("h"|"w", tamanho final em px))
PIECES = {
    "pinheiro": (OBJ, (100, 10, 290, 335), ("h", 104)),
    "arvore": (OBJ, (355, 40, 615, 325), ("h", 90)),
    "arbusto": (OBJ, (690, 140, 875, 305), ("h", 34)),
    "canteiro": (OBJ, (970, 135, 1305, 285), ("w", 112)),
    "poco": (OBJ, (1410, 40, 1640, 325), ("h", 66)),
    "barril": (OBJ, (30, 430, 145, 570), ("h", 22)),
    "barris": (OBJ, (200, 385, 360, 570), ("h", 30)),
    "caixote": (OBJ, (405, 440, 535, 570), ("h", 20)),
    "caixotes": (OBJ, (575, 375, 785, 570), ("h", 34)),
    "feno": (OBJ, (815, 410, 1045, 560), ("h", 22)),
    "carroca": (OBJ, (1070, 355, 1375, 565), ("h", 42)),
    "boneco": (OBJ, (1410, 375, 1545, 565), ("h", 46)),
    "alvo": (OBJ, (1590, 385, 1745, 570), ("h", 40)),
    "suporte_armas": (OBJ, (40, 630, 330, 855), ("h", 44)),
    "braseiro": (OBJ, (410, 695, 550, 830), ("h", 24)),
    "tocha": (OBJ, (615, 695, 695, 810), ("h", 20)),
    "estandarte": (OBJ, (755, 590, 890, 880), ("h", 68)),
    "portao_fechado": (OBJ, (1040, 695, 1180, 815), ("w", 64)),
    "portao_aberto": (OBJ, (1360, 695, 1745, 815), ("w", 90)),
    "carroca_quebrada": (DES, (50, 30, 600, 352), ("w", 104)),
    "escombros": (DES, (680, 60, 1100, 330), ("w", 74)),
    "tabuas": (DES, (1175, 100, 1560, 330), ("w", 66)),
    "lenha": (DES, (1625, 105, 1960, 320), ("w", 56)),
    "fuligem": (DES, (1240, 440, 1670, 600), ("w", 84)),
}
ARROWS = [(196, 452, 316, 600), (476, 452, 600, 600), (768, 452, 888, 600)]


def cut(sheet, box):
    a = np.array(Image.open(sheet).convert("RGB").crop(box)).astype(int)
    mag = (a[..., 0] > 150) & (a[..., 2] > 150) & (a[..., 1] < 140)
    im = Image.fromarray(np.dstack([a, (~mag) * 255]).astype(np.uint8))
    return im.crop(im.getbbox())


def shrink(im, size):
    k = size[1] / (im.height if size[0] == "h" else im.width)
    w, h = max(1, round(im.width * k)), max(1, round(im.height * k))
    s = np.array(im.resize((w, h), Image.BOX))
    s[..., 3] = np.where(s[..., 3] > 120, 255, 0)
    return Image.fromarray(s)


def main():
    for name, (sheet, box, size) in PIECES.items():
        shrink(cut(sheet, box), size).save(OUT + name + ".png")
    for i, box in enumerate(ARROWS):  # flecha cravada: só a metade de trás (haste + penas)
        im = cut(DES, box)
        im = im.crop((im.width // 2 - 2, 0, im.width, im.height // 2 + 6))
        shrink(im, ("h", 12)).save(OUT + "flecha_%d.png" % i)
    print("ok")


if __name__ == "__main__":
    main()
