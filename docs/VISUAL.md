# Visual da Veyra: pesquisa e plano (27/12/2026)

Problema: ao bater o olho, a app parece confusa. Causas vistas nas fotos do PR 30: cartões todos do mesmo tamanho, blocos de cor sem imagem, tudo com o mesmo peso.

## O que a pesquisa diz
- Um ou dois elementos fortes por tela, e no máximo três níveis (principal, apoio, detalhe). (thisisglance.com)
- Espaço vazio agrupa e destaca melhor do que mais elementos. (ixdf.org)
- Tela cheia cansa, sobretudo no celular; o que não é essencial fica a um toque. (issuu, artigo de opinião)
- Tema escuro: fundo escuro não preto, superfícies mais claras para o que está à frente, cor de destaque só em pontos-chave, cores grandes pouco saturadas. (m2.material.io, developer.android.com)
- Texto com contraste de pelo menos 4,5:1. (Material, WCAG)
- Um toque de azul no cinza escuro costuma agradar: é o que a Veyra já usa. (toptal.com)

Fontes lidas só em resumo de busca. "Julgam em 50 ms" e "60 000 vezes mais rápido" aparecem sem fonte sólida: não usar. Falta ver Roblox, Instagram e Discord de perto.

## Decisões (aprovadas em 29/12/2026)
1. Início: um banner grande, depois filas com título; nada de duas grades iguais.
2. Post sem imagem vira cartão de texto baixo, não um bloco de cor.
3. Verde só na ação principal e no que está selecionado.
4. Cada seção com a sua forma: Início em filas, Comunidade em coluna, vídeo em tela cheia, perfil com capa.
5. Configurações na barra lateral (PC) e no topo do Perfil (celular).
6. Temas: Noite (atual), Escuro neutro, Claro; mais tarde os da paisagem.
7. Foto de guest: o mascote em versão simples.

## Ordem
Prévia, base visual (temas, configurações, guest), telas principais, telas que faltam, provedores de login escondidos até ativar, editor de imagens.

## Feito na 0.3.0
Temas Noite, Escuro e Claro (`tema.dart`, `prefs.dart`), configurações, pássaro de guest e ícones próprios (`icones.dart`), Início, Comunidade em mural, Vídeos, Post, Perfil com banner, Notificações, Busca, guardar posts.

- As cores vêm de `Cores`, que muda com o tema: nunca `const` com `Cores.x`. Ao trocar, `VeyraApp` redesenha tudo.
- Ícone novo: caminho de SVG com letras absolutas em `Ic`.
- Só entra na app o que funciona. Criar, Jogo, Loja, Avatar e Mensagens estão na prévia e esperam a sua parte.

## Ligar o login com Google, Discord ou GitHub
O código está pronto e os botões aparecem sozinhos quando a conta é ligada no Supabase.
1. Criar a aplicação no site da conta, com o endereço de volta `https://lzydscfeqzifxtvcpnmz.supabase.co/auth/v1/callback`.
2. Supabase, Authentication, Sign In / Providers: pôr o ID e o segredo lá. O segredo nunca vai para o código nem para o chat.
3. Authentication, URL Configuration, Redirect URLs: juntar `http://127.0.0.1:47820/entrar`.

## Editor de imagens (0.4.0)
- `desenho_nucleo.dart`: camadas, pincel, formas, selecao e historico, sem interface. Cada passo do historico so guarda a camada que mudou; toda edicao comeca por `marcar()` ou `comecar()`.
- `desenhos.dart`: os desenhos no aparelho (`desenhos/ID.json` e `.png`). `desenho.dart`: a tela. `criar.dart`: seccao Criar, novo desenho e lista.
- Guarda sozinho 3 s depois da ultima mudanca, ao sair e quando a app vai para tras. PNG: galeria no Android, janela de guardar no Windows.
- Tipo de desenho: `suave` falso = Pixel (até 256, pincel de quadradinhos); verdadeiro = Normal (até 1280, `_Traco` desenhado com caminhos e passado a pixels ao largar).

## 0.5.0

- Foto de pessoa é sempre redonda; o que é jogo ou desenho é quadrado com cantos.
- Configurações: no celular só no Perfil (folha de baixo); no PC na barra lateral.
- Paleta do editor: `lib/paletas.dart`, 8 cores em 5 tons por paleta. "Minhas" e as usadas há pouco ficam no aparelho e servem em todos os desenhos.
- Assinatura do APK: segredo `VEYRA_ASSINATURA` no GitHub (texto de um `.pem` do editor). Sem ele, cada pacote obriga a desinstalar o anterior.
- Servidor: `servidor/0.5.0.sql`.
- Páginas oficiais (0.5.2): Discord, YouTube e TikTok no topo de `lib/config.dart`; aparecem em Ajuda, e o Discord também no menu do celular.

## 0.6.0: jogos
- Fluxo: o editor exporta "Para a Veyra" para `%LOCALAPPDATA%\Veyra\prontos`; a app lista-os em Criar, Jogos, Publicar. Também aceita `.zip` e `.motor`.
- `pacote.dart`: ler zip/pasta e fazer o `.motor` (mesmo formato de `empacotar.rs`), com tetos contra zips maliciosos. Não usa Flutter: testa-se com `dart`.
- `motor.dart`: conferir, descarregar (só aceita se a soma SHA-256 for a do nome), abrir e guardar o progresso por jogo. Windows: `motor/player.exe`. Android: `JogoActivity`, no processo `:jogo`.
- `jogos.dart` (dados), `jogo.dart` (página, cartões, modelos), `publicar.dart` (os seus jogos, rascunho, publicar).
- Motor na app: `MOTOR_RUNTIME_REF` em `.github/workflows/apk.yml`. Etiqueta `emulador` no PR: abre um jogo a sério num Android de teste.
- Servidor: `servidor/0.6.0.sql` e `servidor/0.6.0-b.sql`. O endereço dos arquivos está num só lugar, `Nuvem.pastaDosJogos`: mudar de armazenamento é mudar aí e em `_enviarArquivoJogo`.
- Convite: ainda não há site, por isso partilha-se um código de 8 letras, que a busca abre.

## 0.6.1
- Windows: o jogo é desenhado dentro da janela da app (`janela.dart` acha o HWND, o player recebe `--dentro`). A tela de carregamento (`carregar_jogo.dart`) fica por trás até ao primeiro quadro.
- Avisos na hora: `AoVivo`, em `nuvem.dart` (Supabase Realtime), com sondagem de 30 s por trás. Com a app fechada não chega nada: isso pede notificações do Android (Firebase), ainda por fazer.
- As listas renovam-se ao voltar à app, ao mudar de aba e a cada 45 s, só com a tela no topo.
- Folhas que sobem de baixo: usar `baseTapada`, senão a barra do Android tapa o fundo. Há um teste.
- Servidor: `servidor/0.6.1.sql`.

## 0.7.0, parte 1: línguas
- A app fala português, inglês e espanhol: a do aparelho, ou a escolhida em Configurações (`Prefs.lingua`). Todo texto passa por `tr('...')` (`lingua.dart`); as traduções estão em `lib/linguas/en.dart` e `es.dart`, e a chave é o texto em português. `lingua_test` falha se faltar uma, e `jogos_test` abre as telas todas nas duas línguas.
- Listas `const` guardam o texto em português e traduzem ao mostrar.
- O jogo recebe a língua da app (`--lingua`). Os textos dele vêm do `assets/linguas.json`, que o Dev preenche no editor (☰ → Línguas).

## 0.7.0, partes 2 e 3: rankings e nuvem
- `partida.dart`: a conversa com o jogo, por `entrada.json` e `saida.json` na pasta `canal/<conta>/<jogo>`. O jogo nunca toca na internet; o formato está em `rede.rs`, no motor. No Android, `Companhia` mantém a app acordada por trás do jogo.
- `rankings.dart`: seção da página do jogo, os 100 primeiros e a página do dono (limite, apagar, recomeçar). O nome e quem ganha vêm do jogo (`assets/rankings.json`) e entram ao publicar.
- Servidor: `0.7.0.sql`. Os pontos podem ser falsificados: um ranking nunca dá plumas.
- Capa pequena não se estica: `CapaGrande` mostra-a no tamanho dela, sobre ela própria desfocada.

## 0.8.0: plumas
- Uma moeda só para quem usa. O servidor guarda de onde veio cada pluma (`privado.carteiras.tipo`): comprada, ganha, oferecida, gastar. A app só mostra o total e quanto se pode doar.
- `plumas.dart`: carteira, doar, quem doou, agradecimento, dar plumas (conta oficial) e a faixa que desce quando chegam plumas. Doar leva um `pedido` (UUID): repetir o mesmo não doa duas vezes.
- Regras no servidor: 10 a 1000 por doação, 1000 por dia, conta com 3 dias, 10% para a Veyra, não a si mesmo nem a quem bloqueou.
- Conta oficial: linha em `privado.oficiais`, posta à mão por SQL. Nomes como `veyra`, `admin` e `suporte` são reservados (o servidor recusa).
- Servidor: `servidor/0.8.0.sql`.

## 0.8.1: conversas, contas e perfil
- `conversas.dart`: só conversa quem se segue um ao outro, sem links (o servidor também confere). No PC a lista e a conversa ficam lado a lado (`Casca.conversas`); no celular, uma tela cada. As mensagens chegam por Realtime e o `id` nasce na app: reenviar não duplica.
- `contas.dart`: até 5 contas no aparelho, em `contas.json` (sessões, nunca senhas). Sair usa `scope=local` e tira só a conta de agora.
- `moderar.dart`: só a conta oficial vê. Remover, suspender 7 dias ou "está tudo bem"; quem decide é o servidor (`moderar`).
- Perfil: ID de 8 dígitos em letra pequena (toca e copia), destaque e até 3 jogos favoritos (`EscolherDestaques`), redes só com o logotipo.
- `marcas.dart`: logotipos reais das redes e do login, sem mudar cores nem formas. O G do Google fica sempre sobre branco.
- Servidor: `servidor/0.8.1.sql`.

## 0.8.2: criar, busca, editar perfil e menu fixo no PC
- `abrir` (pecas): no PC a tela abre no `Navigator` de dentro da `Casca`, ao lado do menu; no celular abre por cima de tudo. `inteira: true` só para o editor de imagens e Entrar. Trocar de seção fecha as telas abertas; se uma tiver algo por guardar (`canPop: false`), é ela que pergunta.
- `editar_perfil.dart`: nada muda antes de Guardar. Foto: galeria ou um desenho; a do começo não volta (`foto_nao_volta`, no servidor). Sem pássaros prontos, por decisão do usuário.
- Conta apagada: os comentários e as mensagens que mandou a outros passam para um perfil `apagada` com o nome `user` e 8 números novos. O gatilho está em `auth.users`; `perfis` já não tem chave para lá, e `tem_conta` recusa um perfil sem conta.
- Busca vazia: recentes (`Prefs.buscas`, só no aparelho), com gente jogando (`com_gente`), mais jogados.
- Servidor: `servidor/0.8.2.sql`.

## 0.9.0: editor de jogos no celular, passo 1
- Um só editor, duas telas: o núcleo é o `editor-ffi` do `motor-editor` (Rust puro), e o projeto é o mesmo do PC. `lib/nucleo/` é cópia feita por `ferramentas/nucleo.sh`: não editar à mão. Versão em `MOTOR_EDITOR_REF` (CI); o job `nucleo` compila para Linux (testes) e Android.
- `projetos.dart`: `projetos/<id>/jogo`, `info.json` e `capa.png`. `mesa.dart`: a cena aberta e as ações; tudo o que muda passa por `fazer`, para se desfazer de uma vez, e guarda-se sozinho. `editor.dart`: gestos e mapa. `editor_folhas.dart`: juntar, objetos, cena e ajustes. `novo_projeto.dart`: começar e continuar.
- Gestos: tocar escolhe; só o escolhido se arrasta (senão o dedo move o mapa); cantos grandes; dois dedos aproximam.
- O mapa é cinza e esconde o fundo do jogo (olho). Com o editor aberto a app toda fica no tema escuro (`Prefs.forcarTema`).
- Um jogador novo traz o joystick (e o botão Pular, numa cena de lado).
- Só no Android (`Projetos.ha`): no PC há o editor completo.
- A seguir: passo 2, blocos e Momentos (prévia no quadro "Veyra, visual novo"); passo 3, publicar daqui.

## 0.9.1: cenas e mapa
- `editor_cenas.dart`: gerenciador (tocar no nome da cena, no topo). Miniaturas em `projetos/<id>/miniaturas/`. A primeira cena e a aberta não se apagam.
- O tamanho do mapa é `estado.camera.limites`, a partir de 0,0; máximo no celular `Mesa.mapaMax` (8000 × 4500), mas um maior do PC mantém-se. Mapa maior que a tela liga a câmera. Sem nada escolhido, as bordas puxam-se com o dedo.
- A cor do fundo é um retângulo que tapa tudo numa camada (a mesma regra do PC, em `camadas.dart`).
- Comandos do celular têm sempre `ancora` num canto; ao abrir um projeto antigo, `_prenderComandos` acerta-os.
- `folha()` já conta o teclado: não somar `viewInsets` lá dentro.

## 0.9.2: blocos e momentos no celular
- `momentos.dart`: `Roteiro` = os blocos de um objeto ou da cena (o mesmo ficheiro `.luau` do PC). Um "Quando" por momento; desmarcar põe `dorme: true` (fica guardado, não vai para o jogo). Tem o seu próprio desfazer. Cópias de um objeto partilham os blocos até se carregar em Separar.
- `editor_blocos.dart`: a mesa. Arrastar é segurar 170 ms e levar (rolar continua a funcionar). Não usa `DragTarget`: cada vão (`_Vao`) e cada encaixe (`_Encaixe`) regista-se, e ganha o mais perto do canto do bloco ou do dedo. Levar algo da mesa transforma a gaveta em lixo.
- `blocos_folhas.dart`: escolher valores, objetos, nomes e momentos. `frases.dart`: os pedaços de cada valor e `CoresDosBlocos` (os temas da entrega seguinte entram aqui).
- Os textos dos blocos vêm de `nucleo/blocos.dart` e traduzem-se com `tr`: bloco novo no PC pede linhas novas em `linguas/` (`lingua_test` confere).
- Modo simples e avançado: `Prefs.blocosTodos`. Lua só para ler, no avançado.

## 0.9.4: desenho calmo, temas dos blocos, sons e painéis que se puxam
- `caixas.dart`: as peças do editor. Três níveis de cinza (`Cx.fundo`, `Cx.linha`, `Cx.valor`); tudo o que se muda está numa caixa. `Secao` tem a forma de um bloco que abraça. Regra: cor forte só no mapa, nas imagens e nos blocos; menta só em Testar, escolhido, ligado e juntar; a cor do assunto só no ícone.
- As folhas do editor usam `folhaEd`; as da comunidade continuam com `folha`.
- `Puxavel`: painel com pega. O tamanho fica em `Prefs.paineis` (parte da tela); dois toques na pega voltam ao normal.
- `CoresDosBlocos` (`frases.dart`): formato e cores escolhidos em Opções do editor. Quem pinta por cima de um bloco usa `letra(cor)`, nunca branco fixo. Um tema novo entra em `temas` e em `categoria`.
- `sons.dart` e `assets/sons/` (feitos por `ferramentas/sons.py`): tocam no Android pelo canal `veyra/som` (SoundPool, volume do sistema). No Windows ainda não tocam.
- Mudar o tamanho leva a hitbox atrás (`corpoAcompanha`, em `hitbox.dart`), mesmo uma feita à mão. Por número, quem se move fica com a base no mesmo sítio; a puxar um canto, prende-se o oposto.

## 0.11: app arrumada e equipe

- Barra do celular: Início, Comunidade, Criar, Conversas e Perfil. Os vídeos são uma aba da Comunidade; tocar num abre `Videos`, a tela toda, a começar nele.
- `topo.dart`: nome, saldo, buscar e sino, sempre no mesmo canto. No perfil, `TopoPerfil` por cima da capa, com o menu.
- Cada coisa num só lugar: a conta e a carteira no menu, o tema e a privacidade em Configurações. `TituloCaixa` + `CaixaLinhas` para grupos de linhas; `Conta` para qualquer número por ver.
- Cargos em `cargos.dart` (só mostra). Quem pode o quê decide-se em `servidor/0.11.0.sql` (`privado.nivel`): esconder um botão na app é só conforto.
- A conta Veyra não conversa: manda avisos (`oficial.dart`), que aparecem uma vez, com a app à vista e nunca durante um jogo. A moderação escreve em recados que não se respondem, só se contestam uma vez.
- O que a equipe remove sai logo das listas (`Posts.tirar`) e o arquivo sai da nuvem (`Nuvem.apagarRemovidos`).
- `bemvindo.dart`: três passos, só para quem nunca aceitou nenhuma versão das regras.

## 0.12: Ninho (loja de enfeites)

- `visual.dart` desenha tudo: molduras, temas e efeitos. Um da casa é um id (`m_lua`); um feito no painel é uma receita (`forma`, `cores`, `quantos`…) que vai em `perfis.visual`, por isso não precisa de versão nova da app.
- `Foto` põe a moldura sozinha, em qualquer lugar (`Visuais` junta os pedidos do mesmo quadro). Até 28 pontos é só um anel; abaixo de 72 fica parada. Para mostrar sem moldura: `semMoldura`.
- Efeito: `cai`, `sobe`, `fundo` (cena que toma o lugar do fundo) ou `asas`; `segundos` 0 = sempre, senão toca ao abrir e dá lugar ao tema. Com menos animações, tudo fica parado.
- `ninho.dart`: loja e item. `cuidar_ninho.dart`: o Fundador cria, vende, limita e dá. O preço, o que falta de um pack e o que resta vêm do servidor (`servidor/0.12.0.sql`).
- Item novo da casa: uma linha em `privado.loja`, o desenho em `visual.dart` e o nome em `nomesDosItens`.

## 0.12.1: telas arrumadas

- Início: o topo fica preso; o jogo em destaque é `CartaoDestaque` (capa sem texto por cima, nome inteiro em baixo) e não se repete na lista. Com 8 jogos ou mais aparece "Mais jogados"; "Da Comunidade" mostra posts com imagem.
- `Moldada`: toda capa leva um fio à volta, para uma imagem escura não se perder no fundo.
- Página do jogo: nome, autor, jogar, ações, texto, novidades, ranking e comentários, por esta ordem. `BarraAoRolar` põe o nome no topo depois de a capa subir (também no perfil).
- Perfil no PC: uma coluna ao meio (até 1040), sem coluna lateral. O que só o dono vê (Guardados) é um botão, não uma caixa no perfil.
- Vídeos: no Android a capa é um quadro do próprio vídeo (`QuadroNuvem`, tirado no aparelho). No Windows fica o fundo com o sinal de tocar.

## 0.12.2: barra que segue o dedo

- `barra.dart`: cápsula solta, só com ícones (como o Instagram); encolhe ao rolar para baixo. Segurar ou puxar nela leva a marca atrás do dedo, com o nome num balão, e abre onde se larga. Cor sólida: nada de desfoque por trás, que pesa nos celulares fracos.
- `casca.dart`: no celular desliza-se entre as seções; a marca da barra anda com a tela (`_passo`). Uma fila que já rola para o lado ganha o gesto. Tocar na seção aberta volta ao topo.
- O corpo passa por trás da barra (`extendBody`): toda lista de uma seção soma `MediaQuery.paddingOf(context).bottom` no fim.
- Início sem posts. `FilaAmigos` são cartões: quem está jogando vem primeiro, com "Jogar também" (`jogando`, em `ver_conversas`, `servidor/0.12.4.sql`; quem esconde a presença não aparece).
- No PC: Criar é o botão principal, a marca desliza entre os itens e os amigos na app ficam sempre à vista.
- Nome de quem fez: sempre `NomeDe` ou `AutorLinha`, nunca um `Text('@...')`, para o selo aparecer. Vídeos: dois toques curtem.

## 0.12.3: subabas e nomes sem "@"

- `subabas.dart`: `Deslizavel` envolve o conteúdo de umas `Abas`. O dedo passa pelas subabas e, na última, a casca leva à seção seguinte. Usar em toda tela com `Abas`.
- Início: Para você, Em alta e Novos. Em "Para você": destaque, continuar, amigos, descobrir.
- Nomes de pessoas sem "@". Só um comentário que responde a alguém o leva, para se ver que é uma pessoa.
- Comentário: "Responder" à vista, o resto no "⋯".

## 0.12.4: categorias, hashtags, corações e presentes

- `etiquetas.dart`: `categorias` (uma por jogo, a mesma lista do servidor), `Pilulas`, `TextoComEtiquetas` (usar em todo texto escrito por alguém), `SugereEtiquetas`, `EtiquetaTela`. As hashtags saem do texto num gatilho do servidor, nunca do que a app manda.
- Comentários: coração e contagem; a foto do dono com um coração quando foi ele. Só o dono avisa a pessoa (`coracao`).
- Ninho: "Dar a um amigo" paga quem dá, pelo preço que o amigo pagaria.
- `jogo_aqui`: o mesmo jogo noutro aparelho avisa antes de abrir. Sem resposta em 2,5 s, abre na mesma.
- Servidor: `servidor/0.12.4.sql`.

## 0.12.5: mesa livre, sons novos e publicar do celular

- Mesa livre (`editor_blocos.dart`): um script por objeto, com todos os "Quando" soltos no mesmo espaço. O lugar de cada grupo é `mesa: [x, y]` no próprio bloco (`lugarDe`); sem ele, `_arrumar` dá um. Grupos por cima de outros afastam-se sozinhos. A câmera é `_cam` (zoom e onde fica o 0,0); tudo o que se mede no ecrã passa por `_caixaDe`, que já conta o zoom.
- Blocos sem "Quando": guardam-se num `comecar` com `dorme` e `solto` (`novoSolto`). O jogo não os vê e o PC mostra-os como um momento a dormir.
- Sons (`ferramentas/sons.py`): três jeitos e volume (`Prefs.somJeito`, `somVolume`). Baixos e sem agudo forte; a nota do encaixe sobe ao encaixar seguido.
- Publicar do editor: `publicarProjeto` exporta a partir da primeira cena e abre `Publicar(projeto:)`. O que se escreve fica em `Projeto.ficha` e o jogo em `Projeto.jogo`: a segunda vez é uma versão nova.
- Gastar plumas pergunta sempre com `folhaPagar` (item, para quem, custo, quanto sobra). O botão acorda ao fim de 0,7 s.
- Telas vazias: só a silhueta pequena do Vey (`Vazio`). A cores e grande, só na abertura e no login.
- Cargos: só o símbolo cheio, colado ao nome (`SimboloCheio`, `SimbolosDaPessoa`), nunca uma etiqueta com texto. Um toque diz o que é; nos seus, liga e desliga cada um (`mostrar_cargo`: o servidor só muda os que a pessoa tem).
- Um nome que não cabe encolhe (`_Caber`), não se corta.

## 0.12.6: tela do jogo, sons e escolher vários

- `editor_tela.dart` (botão Tela, no editor): os botões, textos e comandos por cima do jogo. Usa o `ModeloUi` e o `PintorUi` do PC sobre uma cópia, e só ao largar o dedo passa para o projeto (`Mesa.porUi`). A tela mostrada é a de um celular comprido (20:9), porque no jogo cada coisa fica presa ao seu canto (`ancoraPerto`).
- "Blocos deste botão" abre os blocos da cena já no momento dele (`abrirBlocos(antes:)`). Telas com nome são as `interfaces` do motor.
- `sons_do_jogo.dart` (Cena, ou no bloco de som): 16 sons prontos feitos por `ferramentas/sons_jogo.py` (nossos, livres) e WAV/OGG do aparelho. Ouvir passa pelo canal `veyra/som` (`ouvir`, `calar`).
- Escolher vários (`Mesa.varios`): segurar um objeto começa, tocar junta ou tira, um dedo no vazio faz um laço. Quem tem o pai escolhido não se move duas vezes.
- Cena passou para as fichas do mapa; a barra de baixo é Objetos, Tela, +, Blocos e Publicar.

## 0.12.7: modelos próprios

- No painel do objeto, "Modelo" guarda-o (`modelos/<nome>.json`, do núcleo); põe-se outra vez pelo +, em Meus modelos.
- Cada cópia tem `CopiaDe: {nome, base?}`. `base` é o modelo como era quando a cópia ficou para trás: assim "Atualizar o modelo e mais N" (`Mesa.atualizarModelo`) só respeita o que foi mudado à mão. Nome e lugar nunca mudam.
- Só mexe na cena aberta. O ficheiro do modelo não entra no Desfazer.
