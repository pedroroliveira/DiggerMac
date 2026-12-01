# Garimpo

Jogo arcade 2D para macOS no gênero "escavação" dos anos 80: você pilota uma pequena
escavadeira numa mina vista de frente, abre túneis, coleta esmeraldas, derruba sacos de ouro
sobre os monstros e usa as cerejas para virar o jogo.

O jogo é original: nome, personagens, arte em pixel, mapas, efeitos sonoros e música foram
criados para este projeto. Ele segue as mecânicas clássicas do gênero, mas não reproduz nenhum
jogo existente.

- Swift + SpriteKit + AppKit, janela nativa com uma `SKView`.
- Sem dependências externas e sem arquivos baixados: sprites, sons e música são gerados
  localmente a partir de dados no código; os mapas são arquivos de texto incluídos no app.
- Funciona offline.

## Requisitos

| Item | Versão |
| --- | --- |
| macOS | 13.0 ou superior (deployment target 13.0) |
| Xcode | 26.x (verificado com Xcode 26.4, Swift 6.3, SDK macOS 26.4) |
| Arquitetura | Intel x86_64 (verificado) e Apple Silicon (o binário de Release é universal) |

O projeto usa o modo de linguagem Swift 5 e assinatura local ("Sign to Run Locally"), então
não precisa de conta de desenvolvedor para compilar e rodar no próprio Mac.

## Abrir e executar no Xcode

1. Abra `Garimpo.xcodeproj`.
2. Selecione o scheme compartilhado **Garimpo** e o destino **My Mac**.
3. Execute com ⌘R. Os testes rodam com ⌘U.

## Linha de comando

```sh
# Build Debug para Intel
xcodebuild -project Garimpo.xcodeproj -scheme Garimpo -configuration Debug \
  -arch x86_64 -derivedDataPath build/DerivedData build

# Build Release (universal: x86_64 + arm64)
xcodebuild -project Garimpo.xcodeproj -scheme Garimpo -configuration Release \
  -derivedDataPath build/DerivedData build

# Testes de lógica (93 testes, sem abrir janela)
xcodebuild -project Garimpo.xcodeproj -scheme Garimpo \
  -destination 'platform=macOS,arch=x86_64' -derivedDataPath build/DerivedData test

# Executar
open build/DerivedData/Build/Products/Release/Garimpo.app

# Conferir as arquiteturas
lipo -info build/DerivedData/Build/Products/Release/Garimpo.app/Contents/MacOS/Garimpo
```

## Controles

| Tecla | Ação |
| --- | --- |
| Setas ou WASD | Mover (e cavar) nas quatro direções |
| Espaço ou F1 | Atirar para onde a escavadeira aponta |
| Enter | Iniciar / confirmar |
| P ou Esc | Pausar / continuar |
| Q (na pausa) | Voltar à tela inicial |
| R | Jogar de novo após o fim de jogo |
| M | Ligar / desligar todo o som |
| T | Ligar / desligar a música |
| + / − | Volume geral |
| ← → (tela inicial) | Trocar a página (controles, ranking, pontuação, criaturas) |

- O movimento é contínuo enquanto a tecla estiver pressionada: o jogo guarda o estado de cada
  tecla e não depende da repetição automática do teclado.
- Uma curva pedida no meio de uma célula é guardada e executada no próximo centro de célula;
  a direção oposta inverte na hora. Com duas teclas seguradas, vale a mais recente; se ela
  estiver bloqueada, a outra é usada.
- Ao perder o foco (trocar de app, minimizar), o jogo pausa sozinho e esquece as teclas.
- Em teclados Mac, F1 normalmente controla o brilho: use fn+F1 ou ative "usar F1, F2 etc. como
  teclas de função padrão" nos Ajustes do Sistema. Espaço sempre funciona.

## Como se joga

- **Objetivo:** a fase termina quando não resta nenhuma esmeralda **ou** quando todos os
  monstros previstos para a fase foram eliminados, incluindo os que ainda não entraram. Uma mina
  momentaneamente vazia não encerra a fase.
- **Espreitador** (roxo): só anda pelos túneis existentes e segue o caminho mais curto até
  você, com alguma variação.
- **Roedor** (vermelho): forma agressiva que cava o próprio caminho em linha reta até você.
  Os Espreitadores viram Roedores de tempos em tempos (ou quando ficam presos) e voltam ao normal
  depois de alguns segundos.
- Os monstros entram aos poucos pelos pontos `M` do mapa e nunca aparecem a menos de 3 células
  de você.
- **Sacos de ouro:** podem ser empurrados para os lados quando há espaço. Sem apoio, tremem por
  0,6 s e caem, esmagando quem estiver embaixo (inclusive você durante a caçada). Uma queda de
  2 células ou mais rompe o saco e deixa ouro, que fica 10 s no chão (pisca no final) e que os
  monstros também comem. Quedas de 1 célula só assentam o saco.
- **Tiro:** um projétil por vez, para a frente. A recarga só começa depois que o tiro some e fica
  mais lenta nas fases avançadas. O indicador "TIRO" no HUD mostra a carga.
- **Caçada (cerejas):** depois que todos os monstros da fase entraram, aparecem cerejas no ponto
  `C` (ou na primeira entrada). Pegá-las dá 1000 pontos e inicia a caçada: os monstros ficam
  azuis, fogem e podem ser capturados por contato. A barra "CACADA" mostra o tempo restante; nos
  2 segundos finais ela pisca, os monstros piscam e soa um aviso. Depois as cerejas podem voltar.

### Pontuação

Todos os valores ficam centralizados em `Garimpo/Core/GameConfig.swift` (`ScoreRules`).

| Evento | Pontos |
| --- | --- |
| Esmeralda | 25 |
| Sequência de 8 esmeraldas | +250 |
| Ouro | 500 |
| Monstro eliminado por tiro ou saco | 250 |
| Cerejas | 1000 |
| Monstros capturados na caçada | 200, 400, 800, 1600… (dobra a cada captura) |
| Vida extra | a cada 20.000 pontos (máximo de 9 vidas) |

**Regra da sequência de esmeraldas:** cada esmeralda coletada até 1,1 s depois da anterior
aumenta a sequência; se passar mais tempo, a contagem recomeça em 1, e perder uma vida a zera.
Ao chegar a 8, você ganha +250 além dos 25 da oitava esmeralda, e a contagem volta a zero (o
próximo bônus exige outras 8).

### Vidas e fases

- Você começa com 3 vidas no total, contando a que está em jogo. Cada morte consome exatamente
  uma vida, mesmo que dois perigos aconteçam no mesmo instante.
- **Depois de uma morte:** os sacos em movimento terminam de cair, os monstros vivos voltam para a
  fila de entrada e reentram após uma pausa de 2,5 s, e você reaparece no início da fase (ou na
  célula segura mais próxima se um saco estiver em cima). Pontos, túneis e itens coletados são
  mantidos.
- São 8 mapas artesanais. Depois do oitavo, os mapas se repetem com dificuldade crescente:
  mais monstros, mais simultâneos, entrada mais frequente, monstros mais rápidos e decididos,
  transformação mais frequente e duradoura, caçada mais curta e recarga mais lenta. A
  dificuldade para de subir na fase 16 (`LevelSettings.difficultyCap`).

## Formato dos mapas

Os mapas ficam em `Garimpo/Resources/Maps/*.txt` e são carregados em ordem alfabética. Cada
arquivo tem cabeçalho opcional e uma grade de exatamente **20 colunas × 11 linhas**:

```text
# comentário
name: Primeira Jazida
palette: 0
map:
.............+-----M
......B......|......
.EEE......B..|......
...
....+-----P--.......
```

| Símbolo | Significado |
| --- | --- |
| `.` | terra |
| `E` | esmeralda (dentro da terra) |
| `B` | saco de ouro (dentro da terra) |
| `-` | túnel horizontal |
| `\|` | túnel vertical |
| `+` | túnel de cruzamento (todas as direções) |
| `P` | início do jogador (cruzamento) |
| `M` | entrada de monstros (cruzamento), de 1 a 4 por mapa |
| `C` | local das cerejas (cruzamento, opcional; padrão = primeira entrada `M`) |

- `name:` (ou `nome:`) é o nome mostrado na abertura da fase; o padrão é o nome do arquivo.
- `palette:` (ou `paleta:`) de 0 a 3 escolhe as cores da terra.
- Dois túneis vizinhos só se ligam quando os dois aceitam aquela direção: `-` acima de `-` são
  corredores paralelos separados por uma parede fina.

**Validação ao carregar:** dimensões exatas; apenas símbolos conhecidos; exatamente um `P`; de 1 a
4 `M`, cada um ligado a algum túnel e a pelo menos 4 células do `P`; no máximo um `C`; pelo menos
uma esmeralda; nenhum saco diretamente acima de um túnel (ele cairia no início). Um mapa inválido
é ignorado, e o erro (arquivo, linha e motivo) aparece no console. Se nenhum mapa for válido, a
tela inicial avisa.

## Áudio e dados salvos

- Os efeitos (escavação, esmeralda em escala crescente na sequência, ouro, tiro, recarga, saco
  tremendo, queda, rompimento, monstros, morte, caçada, aviso, vida extra, fase concluída, fim de
  jogo) e as duas músicas (tema principal e tema da caçada) são sintetizados ao abrir o jogo,
  com `AVAudioEngine`.
- Se não houver saída de áudio ou o motor falhar, o jogo continua normalmente em silêncio. Para
  forçar esse caminho, defina `GARIMPO_DISABLE_AUDIO=1`.
- O ranking local (10 posições, com iniciais, pontos e fase) e as preferências (som, música e
  volume) ficam em `UserDefaults` (`garimpo.highScores.v1` e `garimpo.preferences.v1`). O
  tamanho da janela também é lembrado. Para apagar o ranking, use o menu **Garimpo → Apagar
  Ranking…**.
- A janela mantém a proporção 16:10 com escala inteira em pixels físicos sempre que cabe (faixas
  pretas ao redor) e tem atalhos de tamanho em **Janela → Tamanho 2×…5×** e tela cheia.

## Atalhos de depuração (somente no build Debug)

| Tecla (em jogo) | Ação |
| --- | --- |
| 1 a 8 | Carregar o mapa 1–8 |
| N | Próxima fase |
| B | Iniciar a caçada |
| G | Mostrar/ocultar o inspetor da grade (células cavadas, passagens, reservas de sacos, alvos dos monstros, entradas) |
| K | Perder uma vida |
| I | Mostrar FPS e contagem de nós |
| 1 a 9 (tela inicial) | Começar direto na fase escolhida |

### Verificação automática (Debug)

```sh
GARIMPO_AUTOPILOT=/tmp/garimpo-run \
  build/DerivedData/Build/Products/Debug/Garimpo.app/Contents/MacOS/Garimpo
```

O app percorre sozinho, em cerca de 50 s:

- tela inicial;
- partida com um bot;
- inspetor da grade;
- caçada;
- perda de foco simulada e retomada;
- mapa 7;
- três mortes até o fim de jogo;
- iniciais e ranking;
- reinício;
- volta ao menu;
- redimensionamento da janela.

Ao final, grava capturas PNG e um `report.txt` com as verificações, os eventos de jogo e as
métricas de quadro e de CPU. Essa execução usa preferências e ranking separados, com o som
desligado (`GARIMPO_AUTOPILOT_SOUND=1` liga o som).

## Arquitetura

```text
Garimpo/
  App/        AppDelegate (janela, menus, foco), GameContainerView (escala inteira), Autopilot (Debug)
  Scenes/     GameCoordinator (troca de cenas e serviços), TitleScene, GameScene (+Rendering, +Events, +Overlays)
  Input/      KeyboardInput (códigos de tecla, GameView que recebe o teclado)
  Core/       regras puras, sem SpriteKit (também compiladas nos testes)
    GridTypes, Terrain, GridMover      grade lógica, terreno, movimento alinhado à grade
    GridGeometry                       conversão única grade ↔ coordenadas SpriteKit
    GameConfig                         pontuação, tempos, limites e dificuldade por fase
    LevelMap                           leitura e validação dos mapas
    GameSimulation (+Player/Bag/Monster/ProjectileSystem), MonsterAI
    ScoreKeeper, Entities, GameEvent, RandomSource
    InputState, GameSession            teclas seguradas, passo fixo, pausa e foco
    Persistence                        ranking e preferências
  Render/     PixelCanvas/PixelArt, SpriteArt (arte), PixelFont, TextureLibrary, TerrainRenderer,
              HUDNode, Panels, Effects, GridInspectorNode (Debug)
  Audio/      Synth, SoundBank (efeitos), Music (trilhas), AudioManager
  Resources/  Maps/*.txt, Assets.xcassets (ícone)
GarimpoTests/  testes de lógica (movimento, sacos, pontuação, monstros, tiro, caçada, fases,
               pausa e foco, mapas, persistência, áudio sintetizado, escala da janela)
```

- **Fonte da verdade:** `GameSimulation` guarda terreno, ocupação e colisões numa grade
  lógica de 20×11 células de 16 px, com posições em inteiros (1 px = 16 unidades). O SpriteKit
  só espelha esse estado.
- **Passo fixo:** a simulação roda em passos de 1/60 s, independentes da taxa de quadros
  (`GameSession`). Pausar congela tudo junto: monstros, sacos, ouro, recarga, caçada e efeitos.
- **Ordem determinística:** dentro de cada passo a ordem é fixa: sacos (de baixo para cima),
  jogador, tiro, monstros, projétil, coletas, contatos, ouro, cerejas e caçada, e fim de fase.
  Com a mesma semente, o resultado é o mesmo.
- **Túneis sincronizados:** o `TerrainRenderer` desenha cada célula cavada como um quadrado de
  14×14 px e cada passagem aberta como a ponte de 2 px entre dois quadrados. Enquanto algo
  atravessa uma célula, um carimbo segue a posição dele. A única diferença visual possível: se a
  escavadeira inverte no meio de uma célula que estava cavando, o restante daquela célula aparece
  de uma vez.

## Limitações conhecidas

- O desempenho foi medido neste iMac Intel (i7-10700K) com GPU dedicada AMD Radeon Pro 5500 XT:
  60 FPS, com cerca de 1,4 ms de CPU por quadro no build Debug. Não houve um Mac com apenas GPU
  integrada para medir. A carga gráfica é pequena (cerca de 100 sprites e uma textura de
  320×176 atualizada só enquanto algo cava), e o app permite troca automática de GPU.
- Apenas a fatia x86_64 do binário universal foi executada; a fatia arm64 não foi testada em
  hardware Apple Silicon.
- O áudio foi verificado por testes (os sons gerados não são mudos nem saturam), e o motor de
  áudio iniciou no app. As execuções automáticas rodaram sem som, então o resultado não foi
  ouvido.
- Monstros podem se sobrepor nos túneis. Isso é intencional, para evitar impasses em corredores
  de uma célula.
- A assinatura é local (ad hoc). Para distribuir para outros Macs seria preciso assinar com um
  Developer ID e notarizar.
