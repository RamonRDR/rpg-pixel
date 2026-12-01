# Rise of Brannoch: Chronicles of Lyonesse

RPG de ação 2D top-down em pixel art, feito em **Godot 4.7**.

O documento de design (história, classes, zonas, progressão e roadmap) fica no Google Drive, na pasta "Pixel Game".

## Como rodar
1. Instale o [Godot 4.7](https://godotengine.org/) (versão padrão, não a .NET).
2. Abra esta pasta no Godot e aperte F5, ou rode:
   ```
   godot --path .
   ```

## Controles
- **WASD / setas:** andar. Combine duas teclas para as diagonais (8 direções).
- **Espaço, J ou clique:** atacar.
- **Tab:** trocar de personagem (viking, viking mulher, mago, maga, arqueiro, arqueira).
- **Segurar o ataque:** ataca sem parar, na cadência da classe.
- **R:** recomeçar depois de cair.

## Combate (cena de teste)
Ondas de soldados e lanceiros de Brannoch aparecem em volta do jogador. Os números das classes e dos inimigos
ficam em `data/classes.json` e `data/enemies.json` (alcance, cadência, dano, vida), fáceis de ajustar.

## Estrutura
```
scenes/        cenas do Godot
scripts/       código do jogo
assets/        arte do jogo: characters/ (heróis), enemies/ (inimigos), effects/ (efeitos e projéteis)
data/          números de equilíbrio (classes e inimigos)
tools/         ferramentas de arte (PixelLab)
tests/         teste automático
```

## Fluxo de arte
Toda a arte é própria, gerada no [PixelLab](https://www.pixellab.ai/) a partir de referências aprovadas.

- Personagens: 64×64 px, 8 direções (idle, andar, ataque).
- `tools/pixellab.py`: cliente da API do PixelLab. A chave vem da configuração local
  (variável `PIXELLAB_API_KEY` ou o MCP `pixellab` do Claude Code) e **nunca** é versionada.
- `tools/pixellab_import.py`: converte o ZIP exportado do PixelLab para o formato do jogo:
  ```
  python tools/pixellab_import.py <zip_extraido> assets/characters/<nome> <nome>
  ```
- A pasta `referencias/` (imagens de referência e exportações brutas) fica só local e está no `.gitignore`.

## Teste automático
```
godot --path . -- --autotest <pasta_para_screenshots>
```
Anda nas 8 direções e ataca com o viking, troca para o mago e testa andar e atacar, salvando screenshots.
