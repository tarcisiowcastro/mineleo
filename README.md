# MineLeo

Servidor [Luanti](https://www.luanti.org/) (antigo Minetest) — 100%
open-source e gratuito, servidor e cliente.

## Rodando na VPS

```bash
git clone -b claude/mine-server-g8rzdh https://github.com/tarcisiowcastro/mineleo.git
cd mineleo
cp minetest.example.conf minetest.conf
./scripts/install-mods.sh
docker compose up -d --build
docker compose logs -f
```

O servidor escuta na porta `30000/udp`. Libere no firewall se necessário:

```bash
ufw allow 30000/udp
```

Os diretórios `world/` e `mods/` são persistidos via volume no host.

**Versão:** Luanti **5.15** (pacotes `luanti-server` e `luanti-game-minetest`
do Debian testing "forky"; até 06/12/2026 era o 5.6.1 do bookworm). O mapa
salvo pelo 5.15 não abre mais no 5.6: para voltar de versão, restaure um
backup de `/root/mineleo-backups` de antes da troca. Jogadores precisam de
cliente recente (o app atual da loja serve).

## Cliente (celular/PC)

1. Baixe o app **Luanti** (gratuito):
   - Android: [Play Store](https://play.google.com/store/apps/details?id=net.minetest.minetest) ou [F-Droid](https://f-droid.org/packages/net.minetest.minetest/)
   - Windows/Linux/Mac: [luanti.org/downloads](https://www.luanti.org/downloads/)
2. Abra o app → **Join Game** (ou "Conectar a servidor").
3. Endereço: `143.95.219.182` — Porta: `30000`.

Diferente do Minecraft, o Luanti não tem lista pública de servidores
pré-carregada dentro do app — só entra quem tem o endereço configurado.

## Administração

Para virar admin, edite `minetest.conf`:

```
name = seu_nome_de_jogador
```

Reinicie o container; na primeira vez que logar com esse nome, defina a
senha pelo próprio jogo.

## Mods instalados

O servidor vem com mods de animais e barco, buscados via `scripts/install-mods.sh`:

- **[Animalia](https://content.luanti.org/packages/ElCeejo/animalia/)** (+ dependência
  **[Creatura](https://content.luanti.org/packages/ElCeejo/creatura/)**) — animais com
  comportamento (cavalo montável, lobo/gato/raposa domesticáveis, reprodução).
- **[Privileges Manager](https://content.luanti.org/packages/Impulse/priviledges_manager/)** —
  painel in-game (`/privman`) com toggle pra cada privilégio (`fly`, `fast`, `noclip`,
  `teleport`...) de qualquer jogador. Exige a priv `privs`, que só quem estiver
  configurado como admin (ver seção "Administração") tem por padrão.
- **[Unified Inventory](https://content.luanti.org/packages/RealBadAngel/unified_inventory/)** —
  substitui o inventário criativo padrão por um com busca por nome. A tela
  que abre primeiro é o **Catálogo** (`mods/catalogo`, ver abaixo).
- **`catalogo`** (mod próprio) — inventário criativo feito para o celular.
  É a primeira tela ao abrir o inventário (o ícone de "todos" no começo da
  barra de baixo volta para ele):
  - à direita, **categorias com nome em português** (Recentes, Construção,
    Cores, Natureza, Plantas, Móveis, Portas/janelas, Luzes, Casas, Castelo,
    Verão, Jogos, Veículos, Bichos, Ferramentas, Comida, Outros, Todos), em
    vez das 200+ páginas de antes;
  - à esquerda, **20 itens por página em quadros grandes** (5 × 4, quase o
    dobro do tamanho de antes), para tocar com o dedo, e setas para trocar
    de página. Embaixo fica só a barra rápida (8 espaços); o inventário
    inteiro continua na aba de craft;
  - **toque no item** para pegar. O botão do topo alterna entre "Pegar:
    pilha", "Pegar: 1" e "Ver receita". Sem modo criativo, tocar abre a
    receita;
  - **busca** em português ou inglês, sem precisar de acento (`tijolo`,
    `cama`, `carro`, `lampada`, `guarda-sol`...);
  - **Recentes** guarda os 32 últimos itens pegos por cada jogador;
  - lixeira ao lado do inventário;
  - **escrituras de casas e ovos/bichos não aparecem** no inventário: ficam só
    no painel de admin (`mineleo.esconder_admin = false` traz de volta);
  - **itens que só servem de ingrediente** (lingote, pau, papel, peças,
    corantes...) também somem, porque no criativo tudo já vem pronto. Ficam
    comida, combustível, munição, sementes, roupas e itens com uso próprio
    (sela, coleira de nome, ferramenta de conserto do avião, gemas de dragão...).
    `mineleo.esconder_ingredientes = false` traz de volta e
    `mineleo.ingredientes_manter = mod:item,mod:item2` mantém itens específicos.
  No celular (tela "lite" do Unified Inventory) as categorias viram uma lista
  suspensa. Ao iniciar, o log mostra `[catalogo] N itens; por categoria: ...`.
- **`mob_spawn_panel`** (mod próprio deste repo, não é de terceiros) — painel
  in-game (`/bichos` pros 18 animais da Animalia, `/monstros` pros monstros
  do Mobs Monster + dragões do Dmobs), invocando na frente do jogador. Exige
  a priv `give` (mesma exigida pelo `/spawnentity` nativo do Luanti), então
  só quem for admin usa por padrão.
- **[Crafting Guide Plus](https://content.luanti.org/packages/random_geek/cg_plus/)**
  (`cg_plus`) — no guia de crafting, clique num botão pra preencher a grade
  de crafting sozinho (1 unidade ou o máximo possível).
- **`tree_thinner`** (mod próprio deste repo, não é de terceiros) — remove
  ~60% dos troncos de árvore logo após o terreno ser gerado, deixando a
  floresta mais rala (só afeta terreno gerado depois que o mod entrou).
- **[Multidecor](https://content.luanti.org/packages/Andrey01/multidecor/)** —
  móveis estilo "casa de verdade" (cozinha, banheiro, quarto, sala): sofá,
  cama, banheira, vaso sanitário, armário, luminária, etc. Modpack com 3
  mods internos (`decor_api`, `craft_ingredients`, `modern`).
- **[Edit Skin](https://content.luanti.org/packages/Mr.%20Rar/edit_skin/)** —
  comando `/skin` abre uma tela pra montar a aparência do personagem.
- **[Automobiles Pack](https://content.luanti.org/packages/apercy/automobiles_pck/)** —
  carros dirigíveis (Beetle, Buggy, Coupe, DeLorean, Trans Am, moto, Vespa...).
  Fixado na release 0.68e via zip (não `git clone`), porque o HEAD atual do
  repo já exige Luanti 5.12+ e este servidor roda 5.6.1.
- **`river_flow`** (mod próprio deste repo, não é de terceiros) — ao abrir um
  túnel a partir do mar abaixo do nível do mar, enche a cavidade fechada com
  água do mar. Não mexe em rios nem em terreno aberto, e o alcance da água
  fica no padrão do jogo (rio = 2, mar = 8).
- **`painel_mineleo`** (mod próprio) — **o "faz tudo" do admin**. Abre pelo
  botão com ícone de livro na barra do inventário, por `/painel` ou pelo
  atalho (padrão: **segurar Agachar + E** meio segundo; não dispara montado
  ou em veículo). Menu de abas à esquerda:
  - **Construção**: trilhos, cavar túnel, ladeira, replicar, desfazer,
    **aplainar** (raio, altura e aterro) e os limites do aplainar, e o
    **modo de escavação** (altura e largura do corte da picareta).
  - **Água**: alcance do escoamento, ver água, contar/remover água, e se o
    mar enche túneis.
  - **Correnteza**: ver a correnteza aqui; liga/desliga, velocidades (rio,
    mar, água escorrendo), força em quem nada, bolhinhas, itens que boiam.
  - **Mundo**: dia fixo (e a hora dele), velocidade do tempo, lava, % de
    árvores, povoar vilas (e de quanto em quanto tempo), terreno plano, só
    picareta, limpar lava, WorldEdit.
  - **Clima**: forçar chuva, tempestade, neve, nevasca, granizo, neblina,
    tempestade de areia ou pólen (on/off/automático) e as opções do clima
    (céu, dano, partículas, sons, neve acumulando, gelo, poças, raios,
    temperatura).
  - **Casas e bichos**: catálogo de casas, recolher deed, **escrituras e ovos**
    (`/itens_admin`), invocar, pescar; distâncias do tesouro, espaço entre
    casas, alcance da pesca, coleira dos bichos.
  - **Noite perigosa**: monstros, quantidade, dano, sons, voz, avisos,
    ninguém morre, sem PvP.
  - **Jogadores**: encher a vida de todos; vida que volta sozinha, toque do
    celular, turbo, **montaria** (velocidade, pulo, monstros, NPCs).
  - **Itens**: vara de pesca, manipulador, garrafa, piso escorregadio,
    escrituras e ovos.
  - **Inventário**: **ordem e visibilidade dos ícones da barra** (setas ^ v e
    "ver"), tamanho dos ícones e dos quadros do catálogo, espaços da barra
    rápida, se abre no catálogo, o que fica escondido (escrituras/ovos,
    ingredientes e exceções, roupas de duas cores, formas do More Blocks).
  - **Atalhos**: gesto do painel e **4 atalhos** (gesto → ação: casas,
    bichos, turbo, dia fixo, desfazer, aplainar, pescar, encher vida...),
    tempo de segurar, tecla da mão 2, e como mudar os **botões da tela do
    celular** (isso é do aplicativo: nas versões recentes do Luanti, menu de
    pausa > configurações de toque/editar layout; o app 5.6 não permite).
  - **Servidor**: mensagem ao entrar, máximo de jogadores, criativo, dano,
    privilégios iniciais, distâncias; **Reiniciar agora / em 1 minuto /
    cancelar**.
  - **Avançado**: **todas as configurações de todos os mods** (lidas dos
    `settingtypes.txt`), com busca, descrição, padrão e valor (amarelo =
    mudada), e um campo para qualquer chave. `name`, `port`, `secure.*` e
    afins ficam bloqueados.
  Botões chamam os comandos por baixo (mesmos privilégios). **Configurar
  exige o privilégio `server`.** A mudança vale na hora e fica gravada em
  `world/painel.conf`; o `entrypoint.sh` junta esse arquivo ao
  `minetest.conf` a cada início (o painel vence), então **não precisa
  deploy**. O que tem `*` só vale depois de "Reiniciar" (aba Servidor; o
  Docker sobe o servidor de novo sozinho).
- **`agua_regional`** (mod próprio) — alcance de escoamento da água por área.
  Reconhece toda água registrada por qualquer mod (mar, rio e as águas dos
  planetas; a lista sai no log ao iniciar: `aguas reconhecidas`), cria
  variantes visualmente idênticas com alcance 1 a 8 e troca a água de uma
  área pela variante escolhida (priv `server`). `mar` = mar e águas dos
  planetas; `rio` = água de rio:
  - `/agua_alcance 8` — alcance 8 na seleção do WorldEdit (`//pos1`/`//pos2`),
    ou num raio de 16 em volta de você se não houver seleção.
  - `/agua_alcance 8 30 rio` — só água de rio, raio 30.
  - `/agua_alcance 5 sel mar` — só água do mar, na seleção do WorldEdit.
  - `/agua_alcance padrao` — volta a área ao padrão (rio 2, mar 8).
  - `/agua_info` — tipo, alcance e altura da superfície da água para onde
    você olha (até 20 blocos) ou onde você está.
  - `/agua_limpar <contar|remover|parar> [raio|sel] [ymin|auto] [ymax|auto] [mar|rio|todas] [nivel=Y]`
    — conta/remove água numa área (raio em volta de você ou `sel` para a
    seleção do WorldEdit). Alturas `auto`: na Terra, de `water_level+1` a 256;
    fora da Terra (acima de Y `water_level+1000`), 64 blocos abaixo e acima de
    você. Fora da Terra, `mar` exige `nivel=Y` (nível do mar do planeta; o
    painel detecta com "Detectar nível" em cima do oceano).
    - `mar` (padrão): água do mar e suas variantes, **só acima do nível do
      mar**. Desfaz as inundações do `river_flow` antigo sem tocar no mar (no
      mapa gerado essa água não existe naturalmente). Também apaga água de
      balde acima do nível do mar.
    - `rio`: água de rio e suas variantes em qualquer altura da faixa —
      **remove rios naturais** da área.
    - `todas`: os dois, cada um com sua regra.
    Ex.: `/agua_limpar remover 2000`, `/agua_limpar remover sel rio`,
    `/agua_limpar contar 300 -20 120 todas`,
    `/agua_limpar remover 200 auto auto mar nivel=5040` (num planeta). Roda em pedaços, sem travar o
    servidor; `/agua_limpar parar` interrompe. Faça backup antes.
  A água que escorre de uma fonte alterada herda o mesmo alcance. Não remova
  o mod depois de usar: os blocos alterados virariam "unknown node".
- **`correnteza`** (mod próprio) — **toda água corre e leva o que boia**
  (qualquer água de qualquer mod: mar, rio, variantes do `agua_regional`,
  águas dos planetas; lava não).
  - **De onde vem a corrente:** água escorrendo vai do bloco mais cheio para
    o mais vazio e cachoeira puxa para baixo; água parada num canal estreito
    (rio, canal cavado) corre pelo comprimento do canal — rio abaixo onde a
    superfície desce em degrau — e puxa para o meio, longe das margens; em
    água aberta (mar, lagos, rio muito largo) há uma deriva lenta, que muda de
    lugar para lugar e aos poucos com o tempo.
  - **O que é levado:** itens soltos, que agora **boiam** (pedra, terra,
    areia, minério e metal afundam e só rolam na água escorrendo); barcos e
    outros flutuantes (entidades com `boat`, `barco`, `ship`, `canoa`,
    `jangada`, `materassino`, `hidroplane`... no nome — a lista sai no log ao
    iniciar: `[correnteza] flutuantes`), sem atravessar margem; e quem está
    nadando (fora de barco ou montaria), sem impedir de nadar contra.
  - Bolhinhas na superfície, perto de cada jogador, mostram para onde a água
    corre. `/correnteza` diz o tipo, a velocidade e o rumo da corrente onde
    você está (qualquer jogador).
  - Painel, aba **Correnteza** (vale na hora): liga/desliga, velocidade dos
    rios (1,2 blocos/s), deriva do mar (0,4), água escorrendo (2), força em
    quem nada (1; 0 não empurra), bolhinhas, itens boiam, pesados afundam.
    `mineleo.correnteza_entidades` (no Avançado, vale ao reiniciar) acrescenta
    outras entidades que boiam.
- **Escrituras de casas** (`garrafa_tesouro`) — cada casa recebe uma placa
  pequena acima da entrada. Ela mostra proprietário e data de construção;
  o dono também pode autorizar moradores, recolher a construção para a
  escritura, girá-la ou movê-la. Novas casas não podem invadir a distância de
  segurança de outra casa já registrada. Um marcador amarelo flutua cinco
  blocos acima de cada casa para localizá-la e abrir o mesmo painel.
- **[Travelnet](https://content.luanti.org/packages/mt-mods/travelnet/)** (+
  dependência **[xcompat](https://content.luanti.org/packages/mt-mods/xcompat/)**) —
  portal entre dois pontos: crafta a caixa (vidro nas colunas laterais, aço +
  mese + aço no meio), clique direito pra nomear a estação e a rede, dá um
  soco pra atualizar a lista. Duas caixas com o mesmo nome de rede viram
  portal uma pra outra, nos dois sentidos.
- **`turbo_fly`** (mod próprio deste repo, não é de terceiros) — comando
  `/turbo` liga/desliga velocidade extra (x2.5) só pra quem usar o comando;
  não afeta ninguém que não digitar. Reseta sozinho a cada login.
- **[Mobs Monster](https://content.luanti.org/packages/TenPlus1/mobs_monster/)**
  (+ **[Mobs Redo](https://content.luanti.org/packages/TenPlus1/mobs/)**) —
  monstros clássicos com loot ao morrer (pedra, carvão, ferro, obsidiana,
  ouro, mese, diamante): stone monster, spider, mese monster, oerkki,
  dungeon master, tree monster, golem.
- **[Dmobs](https://content.luanti.org/packages/TenPlus1/dmobs/)** — 8 tipos
  de dragão (Minor, Fire, Lightning, Poison, Water, Ice, Great, Boss), soltam
  ovo de dragão. Não são fracos (bastante HP), mas como o dano tá desligado
  no servidor isso só significa luta mais longa, não risco de verdade.
- **[Visual Harm 1Ndicators](https://content.luanti.org/packages/Mantar/visual_harm_1ndicators/)** —
  barra de vida (verde→vermelho) acima de qualquer mob do Mobs Redo
  (monstros, dragões), automático, sem configurar nada.
- **[WorldEdit](https://content.luanti.org/packages/sfan5/worldedit/)** —
  ferramenta de terraformar em massa via comando `//`. Não tem um comando
  "flatten" pronto, mas dá pra achatar uma área inteira em duas passadas:
  1. Marca dois cantos da área, um bem embaixo e outro bem em cima (acima de
     qualquer morro): `//pos1` (no canto A, no fundo) e `//pos2` (no canto B,
     no alto), depois `//set air` — limpa tudo (morro, árvore) naquele volume.
  2. Marca de novo do fundo até a altura que você quer de chão:
     `//pos1`/`//pos2` nessa faixa mais baixa, depois `//set dirt_with_grass`
     (ou outro bloco) — preenche o chão sólido nessa altura.
  Exige a priv `worldedit`; se `//pos1` der "sem permissão", concede pelo
  `/privman`. **Cuidado com o tamanho**: 300x300 com bastante altura passa
  fácil de milhões de blocos num `//set` só, o que trava o servidor por um
  tempo — recomendo fazer em pedaços menores (tipo 100x100) em vez de tudo
  de uma vez.
- **[Steampunk Blimp](https://content.luanti.org/packages/apercy/steampunk_blimp/)**
  (+ **[AirUtils](https://content.luanti.org/packages/apercy/airutils/)**) —
  dirigível a vapor, carrega até 7 pessoas. Combustível (carvão/madeira) +
  água na caldeira; suba com `Espaço`, desça segurando `Shift`, acelera
  andando pra frente. Fixado na release 0.47 via zip (não `git clone`),
  porque o HEAD atual do repo já exige Luanti 5.9+ e este servidor roda
  5.6.1.
- **[WW1 Planes](https://content.luanti.org/packages/apercy/ww1_planes/)**
  (+ AirUtils) — dois aviões pilotáveis (Albatros D5, Sopwith F1 Camel).
  **`math_isfinite_polyfill`** (mod próprio deste repo) corrige um crash
  real do AirUtils (`math.isfinite` não existe no Lua do Minetest) que
  travava o servidor em loop toda vez que um avião existia no mundo.
- **[Discovery Maps](https://content.luanti.org/packages/TomCon/discovery_maps/)** —
  mapa em tela cheia com névoa de guerra (só mostra onde já foi explorado),
  marcadores e waypoints.
- **[Elevator](https://content.luanti.org/packages/shacknetisp/elevator/)** —
  elevador de verdade (sobe/desce visível, não é teleporte instantâneo).
- **[Advtrains](https://content.luanti.org/packages/orwell/advtrains/)** +
  **[Advtrains Freight Train](https://content.luanti.org/packages/advtrains_supplemental/advtrains_freight_train/)** —
  trilhos + 4 vagões de carga (dobro de espaço, mais lentos) e uma
  locomotiva a diesel. Só o essencial pra ter trem funcionando (trilho +
  vagão); os pacotes de sinalização/automação do Advtrains ficaram de fora
  por enquanto — dá pra adicionar depois se quiser.

- **[Working Villages](https://content.luanti.org/packages/theFox/working_villages/)** —
  NPCs que moram no mundo e trabalham sozinhos (fazenda, lenhador,
  construção), com rotina que muda ao longo do dia. Modpack com
  `working_villagers` (o mod em si, já traz `modutil` embutido como
  submodule) e `building_sign` (proteção de área + placas de construção,
  descrito pelo próprio autor como "inacabado").
  Depende só de `default` (parte do Minetest Game, já vem no pacote
  `minetest-server` da imagem base). Opcionais pra funcionalidade completa:
  `doors` e `beds` (também vêm no Minetest Game — não precisou instalar à
  parte) e **[Areas](https://github.com/minetest-mods/areas)** (`areas`,
  instalado à parte via `install-mods.sh`) — sem `areas`, o `building_sign`
  perde a parte de proteção de território, mas os NPCs de trabalho
  continuam funcionando normalmente.
  ⚠️ **Manutenção listada como "desconhecida"** na ContentDB e há reviews de
  crash (lenhador cortando árvore, placa de construção) e de bugs que
  pioram combinados com outros mods de mob — aqui já rodamos
  creatura/animalia/dmobs/mobs_monster. Testado num mundo local antes de
  subir pra VPS; se der problema em produção, `rm -rf mods/working_villages
  mods/areas` e remover as linhas correspondentes de `world.mt` reverte sem
  afetar os demais mods.
- **[Villages (mg_villages)](https://content.luanti.org/packages/Sokomine/mg_villages/)**
  (+ dependência **[handle_schematics](https://github.com/Sokomine/handle_schematics)**) —
  gera vilas de verdade (casas, ruas) no terreno, complementando o Working
  Villages (que só dá os NPCs que andam pelo mapa, sem construir nada).
  Comandos in-game: `/villages` lista as vilas já geradas nesta sessão,
  `/visit <número>` teleporta direto pra uma delas.
  ⚠️ **Só gera vila em terreno ainda não explorado** — o mod decide na hora
  em que o chunk é gerado pela primeira vez, então a área que já foi
  visitada/construída no mineleo não ganha vila retroativamente. Pra ver
  uma, é preciso ir (voar) pra fora da área já mapeada; dali em diante,
  qualquer terreno novo tem chance de ter uma.
- **`village_populate`** (mod próprio deste repo, não é de terceiros) — o
  mg_villages já calcula nome, cama e ocupação de cada morador de cada casa
  gerada, mas nunca materializa isso num NPC visível (ele exige um mod de
  integração "mob_world_interaction" que não existe compatível com os mobs
  que já rodamos aqui). Esse mod lê os mesmos dados e spawna um NPC do
  Working Villages em cada cama, com o nome/título do morador como nametag.
  Cada morador recebe uma rotina própria: de dia percorre uma área pequena da
  vila e recolhe recursos que encontrar no chão; à noite volta para perto de
  casa e descansa. A rotina não quebra blocos, não constrói e não mexe nas
  criações dos jogadores. Moradores antigos que estavam parados recebem a
  rotina assim que alguém entra perto da vila.
  Roda sozinho: uma passada ~30s depois do servidor subir (pega as vilas que
  já existiam antes desse mod) e depois a cada 5 minutos (pega vila nova
  conforme o mg_villages gera). Idempotente — não duplica morador numa vila
  já povoada, mesmo reiniciando o servidor. Comando manual pra forçar uma
  passada na hora: `/povoar_vilas` (priv `server`).
- **`cerebro_npc`** (mod próprio) — dá **vida própria** aos moradores, sem IA
  externa e sem internet (tudo roda no servidor). Substitui a rotina simples
  do `village_populate`:
  - cada morador tem nome, profissão (18), dois traços de personalidade (24),
    gostos, medos, sonhos e manias, e vontades que mudam com o tempo (fome,
    sono, vontade de conversar, ânimo). A cada ciclo ele dá nota para cada
    ação (dormir, comer, trabalhar, passear, conversar com outro morador,
    cumprimentar jogador, se abrigar de monstro, olhar o lago, festejar,
    descansar) e faz a melhor — por isso cada um se comporta diferente;
  - **lembra de cada jogador**: amizade (♥) e lembranças. Grande amigo ganha
    presentinho uma vez por dia;
  - **conversa**: clique com o botão direito (ou toque e segure no celular)
    para abrir um menu com botões; ou escreva no chat perto dele ou chamando
    pelo nome ("Joaquim, conta uma história"). Entende gíria e erro de
    digitação de criança. Moradores também conversam entre si e falam
    sozinhos quando alguém passa;
  - **missões** (construir/enfeitar perto da casa dele, levar recado a outro
    morador, explorar neve/deserto/caverna/montanha/água/floresta/longe),
    com recompensa e conquistas. `/missao` mostra a atual,
    `/missao desistir` cancela;
  - **jornal da vila** (`/jornal`) com o que aconteceu; **festas** com fogos
    de artifício (sozinhas ou com `/festa`, uma a cada 20 min por vila);
  - **guarda** (regra fixa): nenhum morador destrói construção nem corta
    árvore a menos de 15 blocos de construção. Vale para todas as
    profissões, inclusive as do Working Villages.
  As falas, nomes, missões e histórias ficam em `mods/cerebro_npc/dados/`
  (cerca de 3.000 textos) e podem ser editadas à vontade.
- **`mundo_vivo`** (mod próprio) — novidades para brincar, ligadas aos
  moradores do `cerebro_npc`:
  - **moedas** (aparecem no canto da tela; ficam no servidor, então o modo
    criativo não cria moedas): ganha com missões, perguntas do professor,
    tesouros, estrelas cadentes e presentes. `/moedas`, `/placar` (placar da
    família), `/dar_moedas nome N` (admin);
  - **professor**: professores, bibliotecários e contadores de histórias têm o
    botão "Me faça uma pergunta!" (ou `/quiz`). Contas geradas na hora e 260
    perguntas de animais, natureza, corpo, português, Brasil, ciências,
    inglês e curiosidades. O nível sobe com 3 acertos seguidos e desce com 2
    erros;
  - **lojas**: mercador, ferreiro, padeiro, cozinheiro e pescador vendem por
    moedas, incluindo itens que não existem no criativo: fogos de artifício,
    luneta de pirata (zoom) e mapa do tesouro;
  - **caça ao tesouro**: exploradores, pescadores, mercadores, contadores de
    histórias e moradores amigos dão mapas (um a cada 15 min). Segurando o
    mapa, a tela diz se está quente ou frio e para onde virar; perto do
    lugar aparece um baú dourado brilhando, às vezes com outro mapa dentro;
  - **estrelas cadentes** à noite: riscam o céu e caem perto de quem está ao
    ar livre; quem pega faz um pedido e ganha moedas;
  - **Natal** (15/12 a 06/01, horário de Brasília): Papai Noel na praça das
    vilas (presente por dia, conversa, história, pedido), neve caindo,
    moradores no clima, ceia no dia 24 à noite e, na virada, fogos e "Feliz
    Ano Novo". Desliga com `mundo_vivo.natal = false` no minetest.conf;
  - **lagos**: lago com praia, cais, barquinhos, vitórias-régias, ilhota e
    farol listrado com escada por dentro;
  - **navios piratas**: galeão ancorado com canhões que fazem BUM (só
    fumaça), cabine do capitão, porão com tesouro escondido, cesto da gávea
    e bandeira pirata. O **Capitão Barba-Ruiva** conta lendas, dá mapas e
    prepara um barco ao lado do galeão que **navega de verdade** (mod
    Plutonium's Ships: clique no timão, ponha mese no motor, tecla E liga o
    motor). `/navios` lista os navios;
  - **tudo aparece sozinho** (o mundo se constrói, uma obra por vez, a cada
    ~40 s):
    - um lago com farol perto de onde todo mundo nasce (`static_spawnpoint`
      ou o lugar onde os jogadores renascem);
    - cada vila visitada sem água por perto ganha um lago do lado de fora
      ("os moradores cavaram um lago");
    - galeões ancoram no mar a 50–95 passos de quem está explorando, já com
      capitão e barco amarrado do lado; um a cada 400 blocos, até 25 no
      mundo. Quem está perto recebe o aviso "Olhe para o leste!";
    - toda vila tem mercador, professor, explorador, contador de histórias e
      pescador (os primeiros moradores sem título ficam com essas
      profissões).
    Regra: a área é carregada inteira e conferida antes; o lago exige 15
    blocos de folga de qualquer construção e evita bosque; o navio só ocupa
    ar e água; nada é feito com gente dentro da área. Desliga com
    `mundo_vivo.automatico = false`; ajustes `mundo_vivo.distancia_navios` e
    `mundo_vivo.max_navios`.
  - comandos de admin para fazer na hora: `/lago [raio]` e `/navio_pirata`
    (olhando para o lugar), `/barco_pirata` (só o barco), `/ano_novo_teste`.
  Textos em `mods/mundo_vivo/dados/`.
- **[Plutonium's Ships](https://github.com/The-Fabulous-Plutonium/plutoniumships)**
  — transforma uma construção de até 150 blocos com timão e motor num barco
  (ou dirigível) que anda de verdade. Usado pelo barco pirata do `mundo_vivo`.
  Precisa do **[xdecor](https://codeberg.org/Wuzzy/xdecor-libre)** (móveis e
  enfeites; versão "libre" mantida pelo Wuzzy).
- **[Mobs Animal](https://codeberg.org/tenplus1/mobs_animal)** — animais de
  fazenda (vaca, ovelha, galinha, coelho, gato) usando o mesmo motor Mobs
  Redo do Mobs Monster/Dmobs já instalados aqui; spawna sozinho pelo mapa
  todo, sem precisar de vila.

- **[More Blocks](https://content.luanti.org/packages/Calinou/moreblocks/)** —
  blocos novos e serra circular, que corta blocos em rampas e degraus.
  O `entrypoint.sh` força `moreblocks.stairsplus_in_creative_inventory = false`:
  as ~50 formas de cada bloco (degrau, laje, microbloco...) **saem do
  inventário** (de 8069 para 2772 itens) e continuam existindo na **Serra
  Circular** (põe o bloco nela e escolhe a forma).
- **`/ladeira <quantidade> [largura]`** (no `trilho_cmd`, mod próprio deste
  repo) — constrói uma rampa com o bloco da mão, subindo na direção do olhar,
  sem sobrescrever o que já existe. Exige a priv `server`; `/desfazer` reverte.
- **`escavacao`** (mod próprio) — **modo de escavação**: ligado na aba
  Construção do painel, cada bloco quebrado com picareta abre de uma vez a
  **altura × largura** escolhidas (1 a 9 cada).
  - Na parede, a largura fica centrada no bloco batido e a altura sobe a
    partir do chão em que você pisa. No chão ou no teto o corte fica deitado.
  - Respeita áreas protegidas, gasta a picareta e entrega os itens. Não
    quebra baú com coisas dentro. `/desfazer` **não** volta esses blocos.
  - Um aviso no topo da tela mostra que está ligado. O tamanho fica salvo
    por jogador; o modo volta desligado a cada entrada.
  - Também por `/escavacao` (liga/desliga), `/escavacao 3 5` (altura e
    largura), `on`, `off`, ou num atalho do painel. Exige a priv `server`.
- **`/aplainar <raio> [altura]`** (no `trilho_cmd`) — deixa plano um quadrado
  em volta de você (raio 1 a 40, ou seja, até 81×81), na altura do bloco em
  que você está pisando. Também há o botão **"Aplainar aqui"** na aba
  Construção do painel. Exige a priv `server`.
  - Acima do seu pé, tira só terreno natural (terra, pedra, areia, árvore,
    folha, flor, neve, água) até `altura` blocos para cima (padrão 40,
    máximo 80).
  - Abaixo, tapa buracos até 24 blocos para baixo: a camada de cima com o
    mesmo chão em que você pisa (ou grama), depois 3 de terra e o resto de
    pedra.
  - **Nunca corta construção**: uma coluna com qualquer bloco que não seja
    natural (casa, baú, trilho, placa), protegida (`areas`) ou dentro da
    área de uma casa da garrafa do tesouro fica do jeito que estava.
  - `/desfazer` volta as 3 últimas aplainadas, bloco por bloco.
- **[Ambience](https://content.luanti.org/packages/TenPlus1/ambience/)** — sons
  de ambiente.
- **[Awards](https://content.luanti.org/packages/rubenwardy/awards/)** —
  conquistas.
- **[Hang Glider](https://content.luanti.org/packages/mt-mods/hangglider/)** —
  asa-delta.
- **[Bike](https://content.luanti.org/packages/Hume2/bike/)** — bicicleta
  montável.
- **[Super Duck](https://content.luanti.org/packages/apercy/hidroplane/)** (+
  **[Super Cub](https://content.luanti.org/packages/apercy/supercub/)**, que é
  dependência dele) — hidroavião e avião pilotáveis.
- **[Mobs NPC](https://content.luanti.org/packages/TenPlus1/mobs_npc/)** —
  NPCs simples e comerciante.
- **Mods de castelo** (`castle_masonry`, `castle_gates`, `castle_lighting`,
  `castle_shields`, `castle_storage`) — blocos e decoração medieval.

Pedidos da Aline (todos baixados por zip de uma release fixa do ContentDB, que
ainda aceita o Luanti 5.6.1):

- **Textura [Hand Painted Pack (drummyfish)](https://content.luanti.org/packages/drummyfish/drummyfish/)**
  (128px) — o servidor manda para todo mundo que entra, sem instalar nada no
  celular. O `install-mods.sh` guarda o pacote completo em
  `textures/pacote_drummyfish/` e o `entrypoint.sh` monta `textures/server/`
  a cada início, conforme o painel (aba **Servidor**): `mineleo.textura`
  liga/desliga a textura e `mineleo.textura_agua_original` escolhe a água do
  mar e do rio original (padrão) ou a do pacote. O `character.png` fica
  sempre de fora, para não brigar com as skins do Edit Skin. Na primeira
  entrada, cada aparelho baixa uns 11 MB uma vez só.
- **[Simple Streetlights](https://content.luanti.org/packages/mt-mods/simple_streetlights/)**
  (+ **[ilights](https://content.luanti.org/packages/mt-mods/ilights/)** e
  **[Unified Dyes](https://content.luanti.org/packages/mt-mods/unifieddyes/)**,
  fixado numa versão que ainda aceita 5.5+) — postes de rua.
- **[Over Door Windows](https://content.luanti.org/packages/TumeniNodes/over_door_windows/)**
  (`odw`, `lsw`, `dsw`) — janelinhas em cima da porta e janelas de lado.
- **[Lanterns](https://content.luanti.org/packages/gergelypolonkai/lanterns/)** — lanternas.
- **[Summer](https://content.luanti.org/packages/ulla/summer/)** — praia:
  guarda-sol, barquinhos e canoas, vidro colorido, pedras.
- **[MT Expansion](https://content.luanti.org/packages/GamingAssociation39/mt_expansion/)** —
  blocos e decoração a mais.
- **[Colored Concrete](https://content.luanti.org/packages/Niklp/colored_concrete/)** — concreto colorido.
- **[X Clay](https://content.luanti.org/packages/SaKeL/x_clay/)** — argila colorida.
- **[Herbs](https://content.luanti.org/packages/Clyde/herbs/)** — ervas e flores.
- **[Bench n Stuff](https://content.luanti.org/packages/TumeniNodes/bench_n_stuff/)** — bancos.
- ~~My Boardgames~~ (xadrez, damas, Uno...): **removido a pedido**. As peças
  que já estavam no mapa viram ar (`mods_removidos`, lista em
  `mods/mods_removidos/blocos_removidos.txt`). O
  [NodeCore Chess](https://content.luanti.org/packages/Kimapr/nc_chess/)
  pedido no começo só funciona no jogo NodeCore.
- **`terreno_plano`** (mod próprio) — o terreno **que ainda vai ser gerado**
  fica com grandes planícies, morros mais baixos e montanhas raras e mais
  baixas (só no mapgen v7, o padrão; em outro mapgen não faz nada e avisa no
  log). Rios, lagos, mar e cavernas continuam. Medido numa região montanhosa
  de 1280×1280 blocos: lugar plano de 9×9 para construir passou de 49% para
  75% da terra, terreno acima de 80 blocos de 4,2% para 0,1%, ponto mais alto
  de 233 para 115.
  - **O que já foi gerado não muda.** Para achar o terreno novo é preciso ir
    para longe do que já foi explorado; perto de onde vocês já estão, use o
    `/aplainar`.
  - Na divisa entre o mapa velho e o novo pode aparecer um degrau ou paredão.
  - Os valores ficam gravados no `map_meta.txt` do mundo, então só tirar o
    mod não desfaz. Para voltar ao padrão do Luanti, ponha
    `terreno_plano.ativo = false` no `minetest.conf` e reinicie.

- **[Regional Weather](https://content.luanti.org/packages/TestificateMods/regional_weather/)**
  (+ **[Climate API](https://content.luanti.org/packages/TestificateMods/climate_api/)**,
  `lighting_monoid` e `player_monoids`) — clima de verdade, diferente em
  cada região: chuva, tempestade, neve, granizo, neblina e tempestade de
  areia no deserto. Nas regiões frias **a neve vai empilhando camadas no
  chão e em cima das coisas**, e derrete quando esquenta; na chuva aparecem
  poças e a chuva apaga fogo. A neve não destrói plantações
  (`regional_weather_snow_griefing = false`, forçado pelo `entrypoint.sh`).
  Comandos: `/weather` mostra o clima onde você está; com a priv `weather`,
  `/set_weather <clima> on|off|auto` liga, desliga ou volta ao automático
  (ex.: `/set_weather regional_weather:snow_heavy on`) e `/set_heat`
  muda a temperatura. O clima **não tira vida** (`climate_api_damage =
  false`, forçado pelo `entrypoint.sh`; sem isso granizo e tempestade de
  areia machucavam).
- **`vida_comida`** (mod próprio) —
  - **A vida volta sozinha**: depois de 6 segundos sem levar dano, cura 1
    (meio coração) a cada 3 segundos até encher.
  - **Toque para usar**: no celular, um toque rápido apontando para o chão é
    "colocar", então comida, livros, enxadas etc. só funcionavam segurando o
    dedo. Agora o toque usa o item (comer, abrir, arar). Baú, porta,
    fornalha e outros blocos com ação continuam abrindo primeiro; segurando
    Agachar, volta o comportamento antigo (ex.: colocar uma maçã no chão).
  - Configurações: `mineleo.regen`, `mineleo.regen_intervalo`,
    `mineleo.regen_quantidade`, `mineleo.regen_espera`, `mineleo.toque_usa`.
- **`clima_mineleo`** (mod próprio) — o Climate API regravava o céu a cada
  ciclo em qualquer altura e brigava com o céu dos planetas e camadas (o
  céu sumia e voltava). Agora o clima só mexe no céu de quem está na Terra,
  até Y `water_level + mineleo.clima_y_max` (1000).
  `mineleo.clima_ceu = false` desliga o céu do clima em todo lugar.
- **Armaduras e escudos** — [3D Armor](https://content.luanti.org/packages/stu/3d_armor/)
  (madeira, cacto, aço, bronze, ouro, diamante, mithril, cristal, nether,
  **escudos**, suporte de armadura e o item da mão aparecendo no boneco),
  [Armor Expanded](https://content.luanti.org/packages/Crystalwarrior/armor_expanded/)
  (couro e tecido), [luvas](https://content.luanti.org/packages/BryanGruik15/3d_armor_gloves_redo/)
  e [botas especiais](https://content.luanti.org/packages/UbuntuJared/speed_boots/)
  (correr, pular mais). Tudo na categoria **Roupas/armadura** do catálogo;
  para vestir, os espaços de armadura da aba Inventário (veja I3 abaixo).
  O mod Clothing saiu em 06/12/2026 (roupa agora é pelo **Corpo**, Edit
  Skin): as roupas dele somem do inventário de quem entra e o tear vira ar
  (`mods_removidos`). `mods/roupas_mineleo` ficou na pasta, desativado.
- **Segunda mão** ([Offhand](https://content.luanti.org/packages/SFENCE/offhand/)
  + `controls`) — segure duas coisas: picareta numa mão, tocha na outra. O
  espaço **"Mão 2"** fica no catálogo, do lado da lixeira (arraste a tocha
  para lá), ou aperte **Z** (zoom) para trocar o item da mão com a mão 2
  (`offhand_key = zoom`, forçado pelo `entrypoint.sh`: o E já é correr e o
  atalho Shift+E do painel).
  Com ferramenta ou mão vazia, o botão direito (no celular: segurar o dedo)
  coloca o item da mão 2. Com
  [Wielded Light](https://content.luanti.org/packages/bell07/wielded_light/),
  tocha, lanterna e afins **iluminam em volta** na mão ou na mão 2.
- **`montaria`** (mod próprio) — **monte em qualquer bicho** (vaca, cavalo,
  porco, lobo, urso, dragão, morcego, monstros...) sem sela e sem domar:
  - mão vazia + botão direito no bicho (no celular: **segurar o dedo** nele)
    abre o **menu do bicho**. Se ele não tem dono, passa a ser seu e já
    começa te acompanhando. Menu: **Montar**, **Dar nome** (aparece em
    branco com fundo escuro em cima dele), **Ficar parado**, **Acompanhar** (segue você;
    se você voar, teleportar ou ele empacar num obstáculo, aparece do seu
    lado; com você voando alto sem chão embaixo, flutua junto), **Passear** (anda
    solto), **Personalizar** (11 cores por cima da pele dele, tamanho
    pequeno/normal/grande/gigante e brilho no escuro) e **Liberar** (deixa
    de ter dono; a aparência escolhida continua). Bicho de outro jogador só o
    dono (ou admin) mexe;
  - bicho com dono **não toma dano** (de jogador, monstro, queda, lava,
    explosão) e não some sozinho. Dono, nome e ordem ficam salvos;
  - ao montar a câmera vai para 3ª pessoa (só com servidor e cliente
    Luanti 5.12+: o servidor roda 5.15 desde 06/12/2026; o jogador precisa
    de cliente 5.12 ou mais novo);
  - anda para onde você olha (joystick/direcionais), pula com o pulo, corre
    segurando aux1 (E);
  - bicho que voa (dragão, morcego, coruja, pássaro): olhe para cima/baixo e
    ande para subir/descer; o pulo sobe. Bicho de água nada para cima e
    para baixo dentro da água;
  - **descer**: agachar (shift) ou botão direito de novo no bicho;
  - com item na mão o botão direito faz o de sempre (alimentar, domar,
    laço, rede...). NPCs (gente) não são montáveis.
  - Configurações: `mineleo.montaria`, `mineleo.montaria_velocidade` (1.5),
    `mineleo.montaria_pulo` (6.5), `mineleo.montaria_npc` (false),
    `mineleo.montaria_monstros` (true).

- **`cercas`** (mod próprio) — **bicho não passa por cima de cerca**, muro ou
  porteira fechada (nem andando, nem pulando). **Bicho com dono passa** e segue o
  dono. Também não vale para bicho que voa, NPC, nem montado.
  `mineleo.cercas_firmes = false` desliga (painel, aba Jogadores).
- **`montar_padrao`** (mod próprio) — vale para tudo que se monta ou senta
  (bicicleta, carros, aviões, bichos, cadeiras): câmera em 3ª pessoa ao
  subir; **segurar o clique (ou o dedo na tela) ~1 s desce** de qualquer
  coisa (usa a saída do próprio veículo quando existe). Tempo em
  `mineleo.descer_segurando`. `/assento subir|descer|zerar` ajusta a altura
  do assento; com a priv `server` grava para aquele tipo de veículo/bicho.
  A montaria usa o assento do autor do bicho quando ele define um
  (`driver_attach_at`) e, nos outros, senta perto do topo das costas.

⚠️ **Não instalado**: o
[Luxury Decor](https://content.luanti.org/packages/Andrey01/luxury_decor/)
foi abandonado pelo autor (o mesmo do Multidecor, que já está instalado).

- **[I3](https://github.com/minetest-mods/i3)** + **`i3_mineleo`** (mod
  próprio) — o I3 é a tela do inventário (feita para celular: receitas,
  ordenar, mochila, armadura). O Unified Inventory continua instalado só por
  baixo: catálogo, painel, teleportes, `ajustes_inventario`, WorldEdit,
  privilégios e roupas seguem iguais e aparecem na aba **Mais** (abrem numa
  janela, com "Voltar ao jogo" embaixo). A ordem e os ícones escondidos do
  painel (`mineleo.inv_ordem`, `mineleo.inv_ocultos`) valem para essa aba.
  Itens escondidos pelo catálogo também ficam fora da lista do I3.
  O I3 é fixado numa versão com o patch `scripts/patches/i3.patch` (deixa
  o `i3_mineleo` trocar a lista da direita e a largura da tela).
  - Aba **Inventário**: boneco ao vivo (toda mudança aparece nele), craft,
    lixeira, segunda mão, proteção/cura e:
    - **espaços de armadura** (capacete, peitoral, calças, botas, luvas,
      escudo): tocar abre à direita todas as peças daquela parte; tocar numa
      peça **veste de verdade** (com proteção). No criativo a peça vem de
      graça; sem criativo só as que estão na mochila (as outras ficam
      escuras). **Tirar** desveste; 18 cores por parte (só aparência);
    - **Corpo**: abre no painel da direita (com Voltar): modelo, pele,
      olhos, boca, cabelo, chapéu, blusa, calça, calçado, cada opção num
      boneco já vestido, e cores (Edit Skin);
    - **Capa**: cor, emblema e borda dourada; a capa balança andando,
      correndo e caindo. Se ficar fora do lugar nas costas, admin ajusta com
      `/capa_ajuste <altura> <distancia> [inverter]` (padrão `6.4 1.3`);
    - **Escudo** vestido aparece grande no braço esquerdo; ajuste com
      `/escudo_ajuste <x> <y> <z> [tamanho] [giro]` (padrão `-2.3 5 0 0.55 90`);
    - **Montarias** (como no WoW): escolha a terrestre e a voadora entre
      todos os bichos do servidor (aparece o bicho de verdade). **Nunca
      vem sozinha**, nem correndo nem voando: só pelo botão **Usar / Não
      usar**, pelos itens **Sela** e **Pena** ou por `/montaria terra|ar`. Some quando você desce; o jogador vai
      sentado. Montado, a câmera começa em 3ª pessoa e a tecla C troca para
      a 1ª;
    - **Animações**: sentar, deitar, acenar, danças (balanço, festa, robô,
      polichinelo) e **Michael Jackson** (moonwalk + giro). Andar, pular ou
      agachar sai.
  - Painel da direita = **Catálogo**: categorias, busca, recentes, tocar no
    item pega a pilha / 1 / mostra a receita. **Ajustes**: quantos itens por
    página (12 a 80; menos = quadros maiores). Sem rolagem: páginas.
  - A tela acompanha o tamanho da janela; no celular ocupa a tela toda.
  - **Layout editável pelo admin** (`/inventario_layout` ou Painel >
    Inventário > "Editar layout do inventário"): prévia do inventário de
    verdade; toque num bloco (boneco, craft, lixeira, armadura, proteção,
    segunda mão, botões, textos) e mude posição, tamanho, rótulo, ícone
    (item ou .png), cor, dica, se aparece e o **gatilho** do botão (abrir
    algo no painel, Corpo, chamar montaria, animação, comando de chat,
    página antiga, ir para aba, fechar). Novo bloco, duplicar, apagar,
    frente/trás. Aba Geral: nomes das abas, mostrar a aba Mais, onde o
    painel abre, itens por página, cores e letra. Vale para todos na hora,
    fica salvo no mundo (sem deploy). "Voltar tudo ao padrão" desfaz.

`castle_tapestries` ficou de fora porque depende do
`unifieddyes`, cuja versão mais nova exige 5.10+. Agora o `unifieddyes` está
fixado numa versão que aceita 5.5+, então dá para tentar instalar o
`castle_tapestries` (não testado).

⚠️ **Não instalado**: o mod `mg` (mapgen experimental do Nore) tem aviso do
próprio autor pra não usar em mundo já existente — como o nosso já tem muita
coisa construída, pular esse foi o mais seguro.

Pra baixar/atualizar os mods:

```bash
./scripts/install-mods.sh
docker compose up -d --build
```

Os mods são ativados automaticamente no mundo pelo `entrypoint.sh` (roda a cada
start do container) — não precisa editar `world.mt` na mão.

## Estrutura

- `Dockerfile` / `docker-compose.yml` — build e execução do servidor Luanti.
- `entrypoint.sh` — ativa os mods instalados no `world.mt` e sobe o `minetestserver`.
- `scripts/install-mods.sh` — clona/atualiza os mods de terceiros em `mods/`.
- `mods/mob_spawn_panel/`, `mods/tree_thinner/`, `mods/river_flow/`,
  `mods/agua_regional/`, `mods/correnteza/`, `mods/escavacao/`, `mods/painel_mineleo/`, `mods/turbo_fly/`,
  `mods/catalogo/`, `mods/terreno_plano/` — mods próprios (versionados no git, ao contrário dos
  demais em `mods/`, que são de terceiros e ignorados).
- `textures/pacote_drummyfish/` — pacote de textura completo (baixado pelo
  `install-mods.sh`); `textures/server/` — o que é enviado aos jogadores,
  montado pelo `entrypoint.sh` (os dois ignorados pelo git).
- `minetest.example.conf` — modelo de configuração.
- `kidlauncher/` — app Android que abre direto o cliente e trava o
  aparelho nele (kiosk mode).
- `world/`, `mods/` — dados do servidor (gerados/baixados automaticamente,
  ignorados pelo git).
