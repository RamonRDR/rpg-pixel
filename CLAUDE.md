# RPG Pixel — regras do projeto

RPG 2D top-down em pixel art: matar monstros, ganhar XP, subir de nível.
Stack: **Phaser 4 + TypeScript + Vite**. Deploy automático no GitHub Pages a cada merge na `main`.

## Comandos
- `npm run dev` — servidor local
- `npm run build` — checa tipos (tsc) e gera `dist/`. Precisa passar antes de abrir PR.

## Estrutura
- `src/scenes/` — cenas do Phaser (Boot = carrega texturas, Game = mundo, UI = HUD)
- `src/entities/` — Player, Monster
- `src/data/` — balanceamento (stats, XP, tipos de monstro). Mudanças de números ficam aqui.
- `public/assets/{characters,monsters,tiles,items,ui,audio}/` — sprites (PNG) e sons.

## Convenções
- Textos do jogo e mensagens de commit/PR em **português**.
- Sprites: pixel art, tamanho base 16px por tile, `pixelArt: true` (sem suavização).
- Enquanto um sprite não existe, o BootScene gera um placeholder com a mesma `key`.
  Ao adicionar o PNG, carregue com essa mesma `key` e remova o placeholder.
- Sprites gerados no PixelLab: guardar o PNG final em `public/assets/...`. Nunca commitar
  o token da API (fica como segredo do ambiente, nunca no código).

## Fluxo
- Nunca commitar direto na `main` (protegida por ruleset). Sempre branch + PR com squash merge.
- Testar no navegador (Playwright) antes de abrir o PR: o jogo carrega sem erros no console.

## PixelLab (geração de sprites)
- MCP hospedado em `.mcp.json`. O token real é injetado pelo proxy do ambiente na nuvem;
  `proxy-injected` é só um placeholder. Nunca coloque o token verdadeiro aqui.
- REST: `https://api.pixellab.ai/v2` (docs: https://api.pixellab.ai/v2/llms.txt).
- Plano grátis: 40 gerações e depois 5/dia. Pergunte antes de gastar gerações.
