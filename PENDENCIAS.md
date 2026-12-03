# PendÃªncias â€” Rise of Brannoch: Chronicles of Lyonesse

Lista viva do que ficou para ajustar ou fazer depois. Atualizar sempre que algo for resolvido ou adiado.

## Arte â€” pÃ¡tio interno
- [ ] **Estandarte de parede do salÃ£o como objeto no PixelLab.** Hoje ele Ã© sÃ³ um recorte do fundo do salÃ£o (`maps/teste_quartel/estandarte_salao.png`), usado no quartel G6b. Importar no PixelLab (custo ~0,25 geraÃ§Ã£o) para reutilizar em outros lugares.
- [ ] **Refinar o piso do pÃ¡tio.** O calÃ§amento atual nÃ£o convence como paralelepÃ­pedo, e a cor das lajotas destoa dos prÃ©dios.
- [ ] **Tileset calÃ§amento â†” terra batida** para as estradas (ligar ao lower base `19a578e4-...`).
- [ ] **PrÃ©dios que faltam:** estÃ¡bulo (com a casinha do cavalariÃ§o), torre do Merlin e fachada do castelo com a escadaria.
- [ ] **Montar o pÃ¡tio completo** no Map Builder, exportar para o Godot e refazer colisÃ£o, saÃ­das e a camada de destruiÃ§Ã£o.
- [ ] **Fogo e fumaÃ§a animados** (~2 geraÃ§Ãµes) e **cavalos**.
- [ ] **BrasÃ£o do frontÃ£o:** o escudo pequeno ficou guardado (`escudo_salao.png`); o frontÃ£o do G6b ficou liso por enquanto.

## Personagens e animaÃ§Ãµes
- [ ] **AnimaÃ§Ãµes masculino Ã— feminino** diferentes em cada classe. JÃ¡ vistos: arqueiro, ataque sudoeste (faÃ­scas laranja); arqueira, ataque leste (arco estranho).
- [ ] **Arqueiros adiados:** corda do arco ausente nas poses-base, arqueiro sudeste puxando ao contrÃ¡rio, explosÃµes no S/SO. Plano de ~200 geraÃ§Ãµes (editar poses, recriar, refazer em skeleton-v3).
- [ ] **MovimentaÃ§Ã£o dos personagens:** revisar o que ficou pendente.

## Combate
- [ ] **ProjÃ©teis:** flecha (32Ã—32, 1 geraÃ§Ã£o) e magia bÃ¡sica (orbe + impacto, 1 geraÃ§Ã£o cada).
- [ ] **EquilÃ­brio por classe** (em "corpos" de ~56 px): viking curto/lento/dano altÃ­ssimo; arqueiro ~3 corpos/rÃ¡pido/dano mÃ©dio; mago ~2,5â€“2,75 corpos/mÃ©dio/dano alto. Valores em arquivo de dados.
- [ ] **RelÃ¢mpago do cÃ©u do mago:** habilidade futura.

## CÃ³digo e repositÃ³rio
- [ ] **Commitar** os arquivos do pÃ¡tio, `game.gd`, `mapa.gd`, as ferramentas e as referÃªncias (nada commitado desde a PR #9).
- [ ] **Commitar** arqueiro, arqueira, maga, viking_mulher e o Tab com 6 personagens.
- [ ] **Cena de teste** `scenes/teste_quarteis.tscn`: remover ou manter sÃ³ como ferramenta antes do commit.
