# Rise of Brannoch: Chronicles of Lyonesse

RPG de ação 2D top-down em pixel art, feito em **Godot 4.7**.

## Assets (não versionados)
A arte vem do pacote do apoiador Noru, cuja licença **proíbe redistribuir os arquivos**. Por isso ela não fica neste
repositório:

- `assets/noru/` — as 9 pastas do pacote, extraídas localmente (ignorada pelo git, com `.gdignore`).
- `generated/` — dados gerados a partir do mapa do Tiled (ignorada pelo git).

Para gerar o trecho do bosque usado na fatia jogável:

```
python tools/tmx_slice.py assets/noru/04_Mundo_e_Biomas/Mapa/Novo_Mapa_Novo_Estilo.tmx Bosque -3520 -15680 -1600 -13120 generated/bosque
```

(precisa de Python 3 com Pillow)

## Controles
WASD/setas andam, Shift corre, Espaço/J/clique ataca, R recomeça depois de morrer.

## Teste automático
```
godot --path . -- --autotest <pasta_para_screenshots>
```
