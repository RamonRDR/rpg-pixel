---
name: pixellab
description: Como gerar e editar arte no PixelLab (conector MCP) para o Chronicles of Lyonesse — qual ferramenta usar, custos, limites, receitas que funcionaram, erros já cometidos e o link da documentação de cada ferramenta. Use antes de QUALQUER geração no PixelLab (prédios, objetos, personagens, animações, tiles, mapas).
---

# PixelLab — guia de trabalho

Documentação pública (sem login): https://www.pixellab.ai/docs
Docs da API: https://api.pixellab.ai/v1/docs · Página MCP: https://www.pixellab.ai/mcp · Discord: https://discord.gg/pBeyTBF8T7
Projeto PixelLab: `ab63dd44-ef97-4c65-94fe-14e5ac4a1a86`. Plano tier 2+ (canvas até 400×400 de área).

Na dúvida sobre uma ferramenta, abrir o link dela na tabela abaixo antes de gastar.

## Regras do projeto (sempre)
- Pedir autorização ao usuário antes de gerar, dizendo o custo em gerações.
- Nunca colocar chave do PixelLab no repositório nem no chat.
- Prédios do pátio usam a **paleta do quartel G6b** (ver memória `paleta-padrao-patio`): telhado `#183558`/`#2b4a70`, pedra `#898383`/`#7f7b7b`/`#c5bfba`, madeira `#704122`/`#3b3134`. Amostra: `referencias/patio/paleta_padrao_G6b.png`.
- Prédios: **de frente para a câmera**, só o prédio (sem chão, grama, pedras, feno, bandeiras). Bandeiras, brasões, feno etc. viram peças soltas depois.
- Porta precisa caber o personagem (~56 px de altura): porta de 70–85 px.
- Ao abrir a cena de teste (`scenes/teste_quarteis.tscn`), mostrar só o que está em avaliação (lista em `scripts/teste_quarteis.gd`). Shift = correr.

## Padrão oficial atual (documentos do Drive — prevalece sobre o que está abaixo)
- Grade 32×32; personagens em quadros 64×64, altura desenhada ~56 px. Grade 48 e fundo magenta = LEGADO.
- Cores: Paleta Mestra COL-MAP-003 (7 famílias × 5 tons, remapear por material). A paleta G6b abaixo é histórica.
- Entrega: COL-MAP-002 §5.7 — PNG RGBA com alfa real, um PNG por objeto, ZIP para lotes, sem sombra/luz/chão embutidos.
- Toda peça nova é conferida com o personagem de 64 px ao lado antes de aprovar, e depois dentro do jogo (não confiar no "pronto" da IA).

## Personagens e animação — técnicas que funcionam (aprendidas em 07/12/2026)
Decisão: jogo segue em pixel art. Equipamento visível = **personagem inteiro gerado de novo por set** (inicial/intermediário/final), não paperdoll.
1. **Referência antes**: gerar o visual no ChatGPT (estilo do jogo, poucos itens) e usar como imagem de referência no PixelLab.
2. **Limpar o prompt** que o ChatGPT escreve: tirar qualquer direção fixa ("facing south", "front view") e qualquer tamanho diferente do nosso. Direção fixa estraga as 8 rotações e faz a animação terminar virada.
3. **Ordem**: personagem + 8 rotações → corrida/caminhada com esqueleto (barato) → ataques/habilidades no modo custom. Conferir cada rotação (pontos soltos, arma trocando de mão) antes de animar.
4. **Escolher o melhor lado e espelhar** (o lado em que arma e escudo aparecem melhor; espelhar para o oposto).
5. **Poucos quadros = golpe rápido** (ataque 3–6 quadros; mais quadros = mais lento/suave).
6. **Ações simultâneas em duas etapas**: primeiro a pose (ex.: levantar escudo / erguer cajado), depois andar a partir dessa pose. Pedir as duas juntas faz o modelo delirar.
7. **Reaproveitar quadros**: quadro "errado" pode virar início de habilidade; quadros da caminhada podem virar dash; quadro de ataque pode virar "andar segurando o arco".
8. **Acabamento manual** (Aseprite/Python) para detalhes: ponta de espada, flecha, pixel solto.
9. **Efeitos** (projéteis, magias): sprite no ChatGPT/PixelLab + partículas e luz do Godot por cima.
10. **Custo**: personagem completo de qualidade ≈ 150 créditos. Planejar sets e inimigos pelo saldo do mês.
11. **Quando acertar, documentar aqui** (prompt, parâmetros, custo) para a próxima sessão repetir sem reaprender.

## O que aprendemos lendo a documentação (por que errávamos)
1. **Câmera/vista é controle FRACO** em todas as ferramentas ("weakly controls"). Texto "front view" não garante nada. O que garante perspectiva e forma é **init image** (rascunho). → /docs/options/camera, /docs/options/init-image
2. **Cor em hex no texto do prompt NÃO força cor.** Para cor existe **Target palette / Force colors** (passar uma imagem cujas cores viram a paleta obrigatória). → /docs/options/color
3. **Init image é "uma das melhores formas de melhorar o resultado"** (guia oficial). Rascunho grosseiro de blocos de cor já funciona. → /docs/getting-started
   - Na doc (Aseprite): força 0–300 = só cor; 300–400 = forma e cor grosseiras; 400–600 = variações; 600–900 = detalhes finos.
   - **Atenção: no MCP `create_image_pixflux` a escala é invertida e diferente**: `init_image_strength` = quanto é PRESERVADO; 500 quase não muda, 300 sutil, 150 (padrão) edição real, ~50 só composição. Para rascunho de blocos → começar em ~100–150.
4. **Negative description** existe no pixflux/bitforge (site/Aseprite) para tirar grama, chão etc. (no MCP não há campo; usar init image + recorte).
5. **Transparência só até 200×200 de área** (40.000 px). Acima disso o fundo vem cor lisa (às vezes transparente na prática) → recortar com flood fill.
6. **Proporção do canvas influencia** (pixflux): cenário ~16:9, personagem ~2:3. Torre alta → canvas alto e estreito.
7. **A descrição deve falar do que está no meio** da área (Create map / inpaint): o modelo vê a área inteira.
8. O modelo não conta bem: com nº par de portas tende a inventar portão central. Solução que funcionou: gerar e **recortar** a parte errada (pixels originais, emenda limpa).
9. Muitos elementos numa imagem só = cada um sai pequeno e errado. **Gerar cada prédio/parte separado** e juntar depois (ex.: estábulo + casinha).

## Tabela de ferramentas (doc ↔ MCP ↔ custo/limite)

### Criar imagem
| Ferramenta (doc) | Link | Ferramenta MCP | Custo / limite |
|---|---|---|---|
| Create M-XL image (pixflux) — modelo geral, melhor texto, imagens grandes, **init image + paleta forçada** | /docs/tools/create-image-flux | `create_image_pixflux` | 1 geração; até 400×400 de área |
| Create map object (basic / style match) — o que usamos nos prédios até agora | (MCP) | `create_map_object` | 1 geração; basic até 400×400; style-match até 192×192 com `background_image` |
| Create S-M image (bitforge) — estilo de imagem de referência | /docs/tools/style | só site/editor (no MCP, imagens pequenas transparentes: `create_image_pixen`, até 65.536 px) | pequeno: até 140×140 |
| Create S-XL image (Pro) — até 4 referências + style image + **paleta forçada** | /docs/tools/create-sl-image-pro | `create_image_pro` / `create_image_pro_flash` | 10 (≤256), 15 (≤341), 25 (≤512) |
| Create images from style references (Pro) | /docs/tools/consistent-style | `create_image_pro_from_style` | 10/15/25 conforme tamanho; 256 px = 1 referência |
| Image to image (depth) — copia a FORMA de uma imagem | /docs/tools/image-to-image-depth | — | até 180×180 |
| Pose to image | /docs/tools/pose-to-image | — | pequeno/médio |
| Image to pixel art | /docs/tools/image-to-pixel-art | `image_to_pixelart(_pro/_pro_flash)` | até 320×320 |

### Editar
| Edit image (texto: change/add/remove/replace) | /docs/tools/edit-image | `edit_image` | até 400×400, lados múltiplos de 4 |
| Edit image (Pro) — texto ou referência | /docs/tools/edit-image-pro | `edit_image_pro_flash` | 10/15/25 |
| Inpaint / Inpaint v3 (máscara) | /docs/tools/inpaint , /docs/tools/inpaint-v3 | `inpaint_image`, `inpaint_image_pro_flash` | v3: 10 até 256², 15 até 341², 25 acima |
| Remove background | /docs/tools/remove-background | `remove_background` | — |
| Reduce colors (forçar paleta, colar hex) | /docs/tools/reduce-colors | `reduce_colors` | até 512×512 |
| Resize / Unzoom | /docs/tools/resize , /docs/tools/unzoom-pixelart | `unzoom_image` | reduzir/ampliar pixel art foi REPROVADO pelo usuário |

### Personagens e animação
| Rotate / 8 direções (Pro) | /docs/tools/rotate , /docs/tools/create-8-rotations-pro | `create_character`, `expand_object_to_8_directions` | 8 dir Pro: 10/15/25 |
| Animate with text (New) | /docs/tools/animate-with-text-new | `animate_character`, `animate_object` | 1–8 conforme tamanho×frames |
| Animate with text (Pro) | /docs/tools/animate-with-text-pro | | 10/15/25 |
| Animate with skeleton | /docs/tools/animate-with-skeleton | `animate_with_skeleton_v3`, `estimate_skeleton` | |
| Edit animation (Pro) / Transfer outfit (Pro) | /docs/tools/edit-animation-pro , /docs/tools/transfer-outfit-pro | `edit_animation`, `transfer_outfit` | 10/15/25 |
| Guia: girar personagem | /docs/guides/rotating-a-character | | |

### Mapas e tiles
| Create map (pixflux) | /docs/tools/create-map | `create_map` | até 400×400 |
| Extend map (v2) | /docs/tools/extend-map-v2 | `edit_map`, `inpaint_map` | até 180×180 |
| Create tileset (Wang, 2 terrenos) | /docs/tools/create-tileset | `create_topdown_tileset` | Standard 1; Pro 15/25 |
| Create tiles (Pro): variações, paths, tileset, **building kit** | /docs/tools/create-tiles-pro | `create_tiles_pro`, `create_building_kit`, `create_path_tiles` | 10 ou 15 |
| Create texture (16×16 sem emenda) | /docs/tools/create-texture | só editor | |
| Isometric tile | /docs/tools/create-isometric-tile | `create_isometric_tile` | |
| Guia: criar mapas com init image + inpaint | /docs/guides/map-tiles | | |

### Opções (o que cada parâmetro faz)
General /docs/options/general · Init image /docs/options/init-image · Inpainting /docs/options/inpainting · Guidance /docs/options/guidance · Character /docs/options/character · Colors /docs/options/color · Camera /docs/options/camera · Projection /docs/options/projection

## Receita APROVADA para prédios (03/12/2026, torre do Merlin J)
O pixflux com rascunho acertou forma/cor mas ficou chapado e FEIO, fora do estilo do quartel — reprovado. O que funciona:
1. `create_map_object` basic, view high top-down, detail high, **prompt CURTO** (uma frase, ~15 palavras). Prompts longos fazem o modelo ignorar metade.
2. Gerar 3 variações (3 gerações) e o usuário escolhe pelo formato/estilo.
3. Corrigir de graça em Python: apagar chão/grama (cores amareladas/verdes na base + contorno solto) e **trocar cada tom do telhado/pedra pelo tom equivalente da paleta G6b** (mapa exato cor→cor, sem granulado).
4. Se faltar/errar porta ou janela: inpaint só da área (pago).

## Receita alternativa (pixflux + rascunho) — só para formas, estilo NÃO bate
1. **Rascunho de graça** (Python/PIL) no tamanho final: blocos com a paleta G6b — silhueta, telhado, porta no tamanho certo, janelas — **de frente**. Mostrar ao usuário.
2. **Gerar com `create_image_pixflux`**: `init_image` = rascunho, `init_image_strength` ~100–150, `color_image` = `referencias/patio/paleta_padrao_G6b.png` (paleta forçada), `no_background=True`, `view="side"` ou `"high top-down"`, descrição curta e direta. 1 geração.
   - Teste 1 (03/12, torre): strength 150 + no_background=True → copiou demais o rascunho (pouco detalhe) e a remoção de fundo APAGOU a pedra cinza. Usar strength ~60–80, `no_background=False` com fundo de cor que não exista na paleta (ex.: magenta) no rascunho, e recortar o fundo depois.
   - Teste 2 (03/12, torre H): **FUNCIONOU** — rascunho com fundo magenta, `init_image_strength=70`, `color_image` = paleta G6b + magenta, `no_background=False`, `view="side"`, outline "single color black outline", shading "detailed shading", detail "highly detailed". Recorte: pixels r>200,b>200,g<80 → transparente. Script do rascunho: ver histórico (PIL, cilindros + cones + porta).
3. Se o fundo vier em cor lisa (>200×200), recortar por flood fill.
4. Partes erradas: recortar/emendar pixels originais ou inpaint só da área (máscara), nunca repintar tudo.
5. Testar na cena `teste_quarteis` só com o item novo; registrar o aprovado na memória `quartel-patio-aprovado`.

## Histórico do que já foi aprovado / reprovado
- Quartel oficial G6b (map object basic) + estandartes recortados do salão.
- Casa do Sir Bors A (fora da paleta, recolorir depois).
- Estábulo = objeto b7e29e13 com portão central recortado (`maps/teste_quartel/estabulo_G4.png`) + casinha do cavalariço 6bc48dbb, separados com espaço.
- Torre do Merlin: 7 tentativas com map object só por texto falharam (cor, ângulo, porta, grama). Próximo passo = receita acima.
- Reprovados: Pro Flash/edição que destoou do estilo, recolorir granulado, ampliar/reduzir pixel art, building kit.

## Receitas de animação v3 que funcionaram (08/12/2026)
- **Um texto por direção** (`direction_prompts`, as 8 chaves): diga para onde o personagem olha e para onde o golpe/flecha vai em palavras de tela ("down-left", "toward the viewer", "away from the viewer"). Resolveu flecha saindo para o lado errado e personagem virando para a câmera.
- Sempre terminar com "No sparks, no glow, no light effects" — mesmo assim às vezes vêm faíscas; limpar com `tools/limpa_efeitos.py` (apaga pixels soltos do corpo; `--corda` pinta a corda do arco de branco).
- Giro de 360°: gerar só a vista sul (12 quadros, 2 gerações) e usar em todas as direções.
- Ao refazer uma direção num grupo existente, o ZIP traz as duas versões (`north-<id>`); a nova é a que não aparece no `get_character` antigo.
