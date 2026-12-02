"""Caixa de diálogo azul de Lyonesse: recorta as peças do modelo do ChatGPT
(referencias/ui/caixa_dialogo_modelos.png) e gera texturas "esticáveis" (9-slice)
em assets/ui/. O miolo de cada peça vira azul liso para poder esticar.

Uso: python tools/build_ui_dialogo.py
"""
import numpy as np
from PIL import Image

SRC = "referencias/ui/caixa_dialogo_modelos.png"
K = 0.27  # escala modelo -> pixels do jogo (borda de pedra ~10 px)
NAVY = None

# peça: (caixa no modelo, retângulo do miolo a pintar de azul liso)
PIECES = {
    "dialogo_moldura": ((737, 415, 1441, 710), (770, 446, 1410, 679)),
    "dialogo_texto": ((768, 448, 1243, 675), (775, 456, 1236, 667)),
    "dialogo_retrato": ((1256, 453, 1409, 609), (1271, 467, 1394, 594)),
    "dialogo_nome": ((1256, 621, 1409, 671), (1266, 630, 1399, 662)),
}


def main():
    im = np.array(Image.open(SRC).convert("RGB")).astype(int)
    navy = np.median(im[500:520, 800:850].reshape(-1, 3), axis=0).astype(int)  # azul do miolo
    for name, ((x0, y0, x1, y1), (ix0, iy0, ix1, iy1)) in PIECES.items():
        a = im[y0:y1, x0:x1].copy()
        a[iy0 - y0:iy1 - y0, ix0 - x0:ix1 - x0] = navy
        mag = (a[..., 0] > 170) & (a[..., 2] > 170) & (a[..., 1] < 120)
        rgba = np.dstack([a, (~mag) * 255]).astype(np.uint8)
        w, h = round((x1 - x0) * K), round((y1 - y0) * K)
        s = np.array(Image.fromarray(rgba).resize((w, h), Image.BOX))
        s[..., 3] = np.where(s[..., 3] > 128, 255, 0)
        Image.fromarray(s).save("assets/ui/%s.png" % name)
        print(name, (w, h))
    # setinha "continuar"
    a = im[627:657, 1196:1222]
    mag = ~((a[..., 0] > 180) & (a[..., 1] > 130) & (a[..., 2] < 110))
    rgba = np.dstack([a, (~mag) * 255]).astype(np.uint8)
    s = np.array(Image.fromarray(rgba).resize((8, 9), Image.BOX))
    s[..., 3] = np.where(s[..., 3] > 100, 255, 0)
    Image.fromarray(s).save("assets/ui/dialogo_seta.png")


if __name__ == "__main__":
    main()
