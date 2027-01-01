import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/avisos.dart';
import 'package:veyra/busca.dart';
import 'package:veyra/carregar_jogo.dart';
import 'package:veyra/casca.dart';
import 'package:veyra/etiquetas.dart';
import 'package:veyra/jogo.dart';
import 'package:veyra/jogos.dart';
import 'package:veyra/config.dart';
import 'package:veyra/conversas.dart';
import 'package:veyra/moderar.dart';
import 'package:veyra/bemvindo.dart';
import 'package:veyra/equipe.dart';
import 'package:veyra/oficial.dart';
import 'package:veyra/video.dart';
import 'package:veyra/ninho.dart';
import 'package:veyra/cuidar_ninho.dart';
import 'package:veyra/visual.dart';
import 'package:veyra/editar_perfil.dart';
import 'package:veyra/prefs.dart';
import 'package:veyra/criar.dart';
import 'package:veyra/desenho.dart';
import 'package:veyra/desenho_nucleo.dart';
import 'package:veyra/entrar.dart';
import 'package:veyra/lingua.dart';
import 'package:veyra/linguas/en.dart';
import 'package:veyra/linguas/es.dart';
import 'package:veyra/main.dart';
import 'package:veyra/motor.dart';
import 'package:veyra/nuvem.dart';
import 'package:veyra/plumas.dart';
import 'package:veyra/pacote.dart';
import 'package:veyra/partida.dart';
import 'package:veyra/rankings.dart';
import 'package:veyra/pecas.dart';
import 'package:veyra/novo_post.dart';
import 'package:veyra/perfil.dart';
import 'package:veyra/post.dart';
import 'package:veyra/posts.dart';
import 'package:veyra/privacidade.dart';
import 'package:veyra/publicar.dart';
import 'package:veyra/regras.dart';

import 'servidor.dart';

const pc = Size(1440, 900), cel = Size(390, 844);
const id1 = 'aaaaaaaa-0000-0000-0000-000000000001', id2 = 'aaaaaaaa-0000-0000-0000-000000000002', id3 = 'aaaaaaaa-0000-0000-0000-000000000003';

void main() {
  late Servidor s;
  late Directory pasta;
  final abertos = <(String, String)>[];

  setUp(() {
    s = Servidor()..ligar();
    pasta = Directory.systemTemp.createTempSync('veyra');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => pasta.path);
    Posts.i.limpar();
    abertos.clear();
    Motor.abrirNoTeste = (_, nome, id) async => abertos.add((nome, id));
    Motor.conferirNoTeste = (_) async => Conferido({'ok': true, 'orientacao': 'vertical', 'tapa': true, 'imagem_pesada': {'arquivo': 'assets/fundo.png', 'largura': 4096, 'altura': 2048}});
    s.jogos = [
      Servidor.jogo(id1, Servidor.nia, 'nia', 'Vila dos gatos', texto: 'Ache os gatos perdidos.\nHá doze.', curtidas: 12, jogadas: 40),
      Servidor.jogo(id2, Servidor.zed, 'zed', 'Labirinto', texto: 'Um labirinto com chaves.', codigo: 'BBBB2222', modelo: true, usos: 74, horas: 90),
      Servidor.jogo(id3, Servidor.eu, 'kyan', 'Segredo', m: '${Nuvem.pastaPublica}x.png', codigo: 'CCCC3333', publico: false, base: id2, baseTitulo: 'Labirinto', baseAutor: 'zed'),
    ];
  });
  tearDown(() async => Nuvem.i.sair());

  Future<void> passar(WidgetTester t, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tela(WidgetTester t, Widget w, Size tam) async {
    t.view.physicalSize = tam;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(VeyraApp(inicio: w));
    await passar(t, 14);
  }

  void baixado() {
    Directory('${pasta.path}/jogos').createSync();
    File('${pasta.path}/jogos/${'a' * 64}.motor').writeAsBytesSync([1]);
  }

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('inicio: so jogos publicos, e jogar entra em Continuar ($nome)', (t) async {
      baixado();
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(), tam);
      expect(find.byType(tam == pc ? CartaoJogo : CartaoDestaque), findsOneWidget); // o do topo nao se repete em baixo
      expect(find.text('Segredo'), findsNothing);
      expect(find.text('Continuar jogando'), findsNothing);
      await t.tap(find.text('Jogar'));
      await passar(t);
      expect(abertos, [('Vila dos gatos', id1)]);
      expect(find.text('Continuar jogando'), findsOneWidget);
      expect(s.pedidos.where((x) => x.$2.endsWith('rpc/joguei')).single.$3, {'id_': id1});
      expect(File('${pasta.path}/jogados.json').existsSync(), isTrue);
      expect(t.takeException(), isNull);
    });

    testWidgets('pagina do jogo: curtir, credito do modelo e opcoes ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.zed, 'zed');
      await tela(t, JogoTela(Jogo(s.jogos[2])), tam);
      expect(find.text('Labirinto, de zed'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Curtir, 0'));
      await passar(t);
      expect(s.pedidos.where((x) => x.$1 == 'POST' && x.$2.contains('curtidas')).last.$3, containsPair('alvo_tipo', 'jogo'));
      await t.tap(find.byTooltip('Mais opções'));
      await passar(t);
      expect(find.text('CCCC3333'), findsOneWidget);
      expect(find.text('Denunciar'), findsOneWidget);
      expect(find.text('Apagar o jogo'), findsNothing); // nao e meu
      await t.tap(find.text('Apagar dados salvos'));
      await passar(t);
      expect(find.textContaining('ainda não salvou nada'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('apagar dados salvos pede confirmacao ($nome)', (t) async {
      final save = File('${pasta.path}/progresso/$id1/$id1.save.json')..createSync(recursive: true);
      await tela(t, JogoTela(Jogo(s.jogos[0])), tam);
      for (final (botao, fica) in [('Cancelar', true), ('Apagar', false)]) {
        await t.tap(find.byTooltip('Mais opções'));
        await passar(t);
        await t.tap(find.text('Apagar dados salvos'));
        await passar(t);
        expect(find.text('Apagar os dados salvos?'), findsOneWidget);
        await t.tap(find.text(botao));
        await passar(t);
        expect(save.existsSync(), fica);
      }
      expect(t.takeException(), isNull);
    });

    testWidgets('a licenca tem de ser marcada para publicar ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, Publicar(jogo: Jogo(s.jogos[2])), tam);
      if (tam == cel) {
        await t.tap(find.text('Continuar'));
        await passar(t);
      }
      final botao = find.widgetWithText(Botao, 'Publicar mudanças');
      expect(t.widget<Botao>(botao).aoTocar, isNull);
      await t.tap(find.textContaining('Fui eu que fiz este jogo'));
      await passar(t, 3);
      await t.tap(botao);
      await passar(t);
      final p = s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/publicar_jogo')).$3! as Map;
      expect((p['id_'], p['titulo_'], p['publico_'], p['base_'], p['arquivo_']), (id3, 'Segredo', false, id2, s.jogos[2]['arquivo']));
      expect(s.envios, isEmpty); // o arquivo e o mesmo
      expect(t.takeException(), isNull);
    });

    testWidgets('um rascunho abre conferido e avisa do que pesa ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      final a = {'cena.json': Uint8List.fromList(utf8.encode('{}'))};
      await t.runAsync(() => Rascunho.guardar(nome: 'Gruta', descricao: 'Fuja.', publico: true, modelo: false, arquivo: ArquivoJogo('gruta.zip', fazerPacote(a), a), capa: File('assets/voo.png')));
      await tela(t, const MeusJogos(), tam);
      expect(find.text('Por terminar'), findsOneWidget);
      expect(find.text('Só com o código'), findsOneWidget);
      await t.tap(find.text('Gruta'));
      await passar(t);
      expect(find.text('gruta.zip'), findsOneWidget);
      if (tam == cel) {
        await t.tap(find.text('Continuar'));
        await passar(t);
      }
      expect(find.text('Uma imagem é grande demais'), findsOneWidget);
      expect(find.textContaining('fundo.png tem 4096 × 2048'), findsOneWidget);
      expect(find.text('Os botões podem tapar algo'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('o codigo abre um jogo que nao aparece na busca ($nome)', (t) async {
      await tela(t, const Busca(), tam);
      await t.enterText(find.byType(TextField), 'segredo');
      await passar(t);
      expect(find.byType(LinhaJogo), findsNothing);
      await t.enterText(find.byType(TextField), 'cccc3333');
      await passar(t);
      expect(find.byType(LinhaJogo), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('notificacoes abrem sem conta e tem abas ($nome)', (t) async {
      await tela(t, const Avisos(), tam);
      expect(find.text('Entre para ver o que há de novo'), findsOneWidget);
      s.notificacoes = [
        for (final (i, (tipo, alvo)) in const [('curtida', 'jogo'), ('comentario', 'post'), ('seguir', null)].indexed)
          {'id': 'n$i', 'tipo': tipo, 'alvo_tipo': alvo, 'alvo_id': alvo == null ? null : id1, 'lida': true, 'criado_em': DateTime.now().toIso8601String(), 'perfis': {'usuario': 'nia', 'nome': null}},
      ];
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, Avisos(key: UniqueKey()), tam);
      expect(find.textContaining('curtiu o seu jogo', findRichText: true), findsOneWidget);
      await t.ensureVisible(find.text('Seguidores'));
      await passar(t, 2);
      await t.tap(find.text('Seguidores'));
      await passar(t);
      expect(find.textContaining('curtiu o seu jogo', findRichText: true), findsNothing);
      expect(find.textContaining('começou a seguir você', findRichText: true), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('jogos e letra grande cabem ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      t.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      for (final w in [const Casca(), JogoTela(Jogo(s.jogos[1])), const MeusJogos(), Publicar(jogo: Jogo(s.jogos[2])), const ListaJogos(modelos: true), const ListaJogos(modelos: false)]) {
        await tela(t, KeyedSubtree(key: UniqueKey(), child: w), tam);
        expect(t.takeException(), isNull, reason: '$w');
      }
    });
  }

  testWidgets('tirar do ar e escrever o que ha de novo', (t) async {
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, JogoTela(Jogo(s.jogos[2])), cel);
    await t.tap(find.byTooltip('Mais opções'));
    await passar(t);
    await t.tap(find.text('Tirar do ar'));
    await passar(t);
    s.jogos[2]['no_ar'] = false;
    await t.tap(find.text('Tirar do ar').last);
    await passar(t);
    expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/mudar_jogo')).$3, {'id_': id3, 'no_ar_': false, 'novidades_': null});
    expect(find.text('Fora do ar. Só você consegue abrir.'), findsOneWidget);
    expect(s.pedidos.where((x) => x.$2.endsWith('rpc/visitei')), isEmpty); // o dono nao conta
    expect(t.takeException(), isNull);
  });

  testWidgets('os jogos exportados pelo editor aparecem para escolher', (t) async {
    final a = {'cena.json': Uint8List.fromList(utf8.encode('{}'))};
    File('${pasta.path}/prontos/Gruta.motor')
      ..createSync(recursive: true)
      ..writeAsBytesSync(fazerPacote(a));
    Prontos.pastaNoTeste = Directory('${pasta.path}/prontos');
    addTearDown(() => Prontos.pastaNoTeste = null);
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Publicar(), pc);
    await t.tap(find.text('Escolher o jogo'));
    await passar(t);
    await t.tap(find.text('Gruta'));
    await passar(t);
    expect(find.text('Gruta.motor'), findsOneWidget);
    expect(find.text('O jogo abre'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('pagina do jogo: a barra com o nome aparece ao rolar', (t) async {
    Nuvem.i.entrarNoTeste(Servidor.zed, 'zed');
    s.jogos[2] = {...s.jogos[2], 'descricao': 'Linha\n' * 60};
    await tela(t, JogoTela(Jogo(s.jogos[2])), cel);
    final nome = s.jogos[2]['titulo'] as String;
    expect(find.text(nome), findsOneWidget);
    await t.ensureVisible(find.text('Mostrar mais'));
    await t.tap(find.text('Mostrar mais'));
    await passar(t);
    expect(find.text('Mostrar menos'), findsOneWidget);
    await t.drag(find.byType(ListView).first, const Offset(0, -420));
    await passar(t);
    expect(find.byType(BarraAoRolar), findsOneWidget);
    expect(find.descendant(of: find.byType(AnimatedSwitcher), matching: find.text(nome)), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('o mesmo jogo noutro aparelho: avisa antes, e so abre se a pessoa quiser', (t) async {
    baixado();
    s.rpc['jogo_aqui'] = true;
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, JogoTela(Jogo(s.jogos.first)), cel);
    await t.tap(find.text('Jogar'));
    await passar(t);
    expect(find.text('Já está aberto noutro aparelho'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await passar(t);
    expect(abertos, isEmpty);
    await t.tap(find.text('Jogar'));
    await passar(t);
    await t.tap(find.text('Jogar aqui'));
    await passar(t);
    expect(abertos, hasLength(1));
    expect((s.pedidos.lastWhere((x) => x.$2.endsWith('rpc/jogo_aqui')).$3! as Map)['forcar_'], isTrue);
    expect(t.takeException(), isNull);
    s.rpc.clear();
  });

  testWidgets('categorias no Inicio e hashtags na descricao', (t) async {
    s.jogos[0] = {...s.jogos[0], 'categoria': 'terror', 'descricao': 'Cuidado com os #Lobos'};
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Casca(), cel);
    await t.tap(find.text('Em alta'));
    await passar(t);
    expect(find.byType(LinhaJogo).hitTestable(), findsNWidgets(2));
    await t.tap(find.text('Terror'));
    await passar(t);
    expect(find.byType(LinhaJogo).hitTestable(), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await tela(t, const EtiquetaTela('lobos'), cel);
    expect(find.text('#lobos'), findsOneWidget);
    expect(s.pedidos.where((x) => x.$2.contains('etiquetas=cs.')), hasLength(2));
    expect(t.takeException(), isNull);
  });

  testWidgets('com um so jogo o Inicio nao fica vazio', (t) async {
    s.jogos = [s.jogos.first];
    await tela(t, const Casca(), cel);
    expect(find.byType(CartaoDestaque), findsOneWidget);
    expect(find.text('Descubra'), findsNothing);
    expect(find.text('O próximo pode ser o seu'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('tela de carregamento: percentagem, cancelar e erro ($nome)', (t) async {
      final chega = Completer<File>();
      late void Function(double) andar;
      var abriu = false;
      Widget w(Completer<File> c) => CarregarJogo(nome: 'Gruta', capa: const ColoredBox(color: Colors.teal), megas: '4,2 MB', obter: (a) { andar = a; return c.future; }, abrir: (_, __) async => abriu = true);
      await tela(t, Builder(builder: (c) => TextButton(onPressed: () => abrir<void>(c, w(chega)), child: const Text('ir'))), tam);
      await t.tap(find.text('ir'));
      await passar(t);
      expect(find.text('Carregando'), findsOneWidget);
      andar(0.4);
      await passar(t, 3);
      expect(find.text('Carregando 40% de 4,2 MB'), findsOneWidget);
      await t.tap(find.byTooltip('Cancelar'));
      await passar(t);
      expect(find.byType(CarregarJogo), findsNothing);
      chega.complete(File('x'));
      await passar(t);
      expect(abriu, isFalse); // cancelado: o jogo nao salta para a frente
      expect(t.takeException(), isNull);
    });
  }

  for (final lg in ['en', 'es']) {
    for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
      testWidgets('nada fica em portugues, e tudo cabe ($lg, $nome)', (t) async {
        Prefs.i.lingua = lg;
        porLingua(lg, lg);
        addTearDown(() {
          Prefs.i.lingua = 'pt';
          porLingua('pt', 'pt');
        });
        s.posts = [Servidor.post('p1', Servidor.nia, 'nia', 'Zzz', texto: 'Zzz', curtidas: 2, comentarios: 1)];
        s.comentarios = [
          {'id': 'c1', 'pai': null, 'autor': Servidor.eu, 'texto': 'Zzz', 'criado_em': DateTime.now().toIso8601String(), 'perfis': {'usuario': 'kyan'}},
        ];
        s.aoVivo = {for (final i in [id2, id3]) i: {'jogando': 2, 'rankings': [Servidor.ranking('Zzz', [(Servidor.nia, 'nia', 5)], eu: (9, 1))]}};
        s.conversas = [{'id': Servidor.nia, 'usuario': 'nia', 'avatar': null, 'texto': '', 'jogo': true, 'em': DateTime.now().toIso8601String(), 'minha': true, 'na_app': true, 'novas': 0}, {'id': Servidor.zed, 'usuario': 'zed', 'em': null, 'novas': 0}];
        s.abertas = {Servidor.nia: {'mensagens': [Servidor.msg('a', 'Zzz', minha: true)], 'amigos': false, 'na_app': true, 'vista': DateTime.now().toUtc().toIso8601String()}};
        s.denuncias = [{'id': 'd', 'alvo_tipo': 'conversa', 'motivo': 'golpe', 'texto': 'Zzz', 'copia': {'mensagens': [{'dono': true, 'texto': 'Zzz'}]}, 'estado': 'aberta', 'criado_em': DateTime.now().toIso8601String(), 'dono_nome': 'zed', 'antes': 2}];
        Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
        s
          ..avisos = [{'id': 'v', 'titulo': 'Zzz', 'texto': 'Zzz', 'botoes': [{'t': 'Zzz', 'a': 'discord'}], 'em': DateTime.now().toIso8601String(), 'visto': true}]
          ..recados = [for (final x in ['mensagem', 'aviso', 'removido', 'suspenso', 'banido', 'livre']) {'id': x, 'tipo': x, 'sobre': 'post', 'motivo': 'golpe', 'texto': '', 'trecho': 'Zzz', 'ate': x == 'suspenso' ? DateTime.now().toIso8601String() : null, 'em': DateTime.now().toIso8601String(), 'lido': true, 'contestado': x == 'removido'}]
          ..registro = [for (final (a, d) in [('remover', 'post spam'), ('suspender', '7 spam'), ('suspender', 'jogo spam'), ('fechou', 'post spam'), ('conversa', ''), ('mensagem', ''), ('aviso', 'spam'), ('livrar', ''), ('banir', 'spam'), ('pediu_banir', 'spam'), ('deu_cargo', 'testador'), ('tirou_cargo', 'adm'), ('avisou', 'todos 9: Zzz')]) {'id': 1, 'por': 'nia', 'acao': a, 'sobre': 'zed', 'detalhe': d, 'em': DateTime.now().toIso8601String()}]
          ..gente = [{'id': Servidor.zed, 'usuario': 'zed', 'numero': 30918264, 'criado_em': '2026-11-02T10:00:00Z', 'cargos': ['moderador'], 'nivel': 1, 'exato': true, 'avisos': 1, 'suspensoes': 0, 'suspenso_ate': DateTime.now().add(const Duration(days: 2)).toIso8601String(), 'pedido': {'por': 'nia', 'meu': false}}]
          ..mandados = [{'id': 'v', 'titulo': 'Zzz', 'grupo': 'todos', 'em': DateTime.now().toIso8601String(), 'por': 'nia', 'vistos': 3, 'respostas': {'Zzz': 2}}];
        Nuvem.i
          ..nivel = 3
          ..porBanir = 1
          ..moderador.value = 3;
        final mapa = lg == 'en' ? en : es;
        final telas = <Widget>[
          for (var a = 0; a < 7; a++) Casca(aba: a),
          for (var a = 0; a < 6; a++) Config(parte: a),
          const Config(), const Busca(), const Avisos(), const MeusJogos(), const Regras(aceitar: true), const SeusDados(), const Entrar(), const Entrar(criar: true), const NovoDesenho(), const NovoPost(), const PerfilTela('nia'), //
          const ConversasTela(), const ConversaTela(Servidor.nia, 'nia'), const Moderacao(), const PainelEquipe(), for (final t in tiposDeItem.keys) if (t != 'fonte') CriarItem(t, itens: [for (final x in s.loja) Item(x)]), const CuidarNinho(), const Ninho(), const Ninho(meus: true), ItemTela(Item(s.loja.first), outros: [for (final x in s.loja) Item(x)], uso: Visual.nenhum), ItemTela(Item(s.loja.last), outros: const [], uso: Visual.nenhum), const RegistroTela(), const PessoasTela(texto: 'zed'), const CargosTela(), const AvisosMandados(), const NovoAviso(), const AvisosDaVeyra(), const RecadosTela(), const BemVindo(), const BemVindo(passo: 1), const BemVindo(passo: 2), const Videos(), const EscolherDestaques(null, []), const EditarPerfil({'usuario': 'kyan', 'nome': 'Zzz'}), const Busca(), const CarteiraTela(), const AgradecimentoTela(Agradecimento('', 'ouro', 'plumas')), const DarPlumas(), JogoTela(Jogo(s.jogos[1])), Publicar(jogo: Jogo(s.jogos[2])), const Publicar(), CuidarRankings(Jogo(s.jogos[2])), const ListaJogos(modelos: true), PostTela(Post(s.posts.first)), Textos('x', privacidade), EditorDesenho(Documento('Zzz', 16, 16), 'z'),
        ];
        final restos = <String>{};
        for (final w in telas) {
          await t.pumpWidget(const SizedBox());
          await tela(t, w, tam);
          expect(t.takeException(), isNull, reason: '$w');
          for (final x in t.widgetList<Text>(find.byType(Text, skipOffstage: false))) {
            final v = x.data;
            if (v != null && mapa.containsKey(v) && mapa[v] != v && !mapa.containsValue(v)) restos.add('$w: $v');
          }
        }
        expect(restos, isEmpty);
      });
    }
  }

  // O jogo de mentira: le a entrada e escreve a saida, como o motor.
  Map<String, dynamic> entrada(Partida p) => jsonDecode(File('${p.pasta.path}/entrada.json').readAsStringSync()) as Map<String, dynamic>;
  void saida(Partida p, int vez, Map nuvem, [Map pontos = const {}]) => File('${p.pasta.path}/saida.json').writeAsStringSync(jsonEncode({'vez': vez, 'nuvem': nuvem, 'pontos': pontos}));
  Iterable<Object?> mandados() => s.pedidos.where((x) => x.$2.endsWith('rpc/do_jogo')).map((x) => x.$3);

  test('partida: a nuvem entra, o que mudou sai uma vez, e sem internet espera', () async {
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    s.nuvem = {'nivel': 4};
    s.aoVivo = {id1: {'jogando': 1, 'rankings': [Servidor.ranking('Recorde', [(Servidor.nia, 'nia', 90)])]}};
    var p = await Partida.preparar(id1);
    expect(p.pasta.path, contains('${Servidor.eu}/$id1'));
    expect(entrada(p), allOf(containsPair('nome', 'kyan'), containsPair('internet', true), containsPair('nuvem', {'nivel': 4})));
    p.comecar();
    saida(p, 1, {'nivel': 5, 'x': null}, {'Recorde': 70});
    await p.acabar();
    expect(mandados().single, {'id_': id1, 'nuvem_': {'nivel': 5, 'x': null}, 'pontos_': {'Recorde': 70}});
    expect(entrada(p), allOf(containsPair('enviado', 1), containsPair('nuvem', {'nivel': 5})));
    for (var i = 0; i < 40 && entrada(p)['foto'] == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final foto = File('${p.pasta.path}/fotos/${entrada(p)['foto']}');
    expect(foto.readAsBytesSync().take(4), [0x89, 0x50, 0x4e, 0x47]);

    // Sem internet: abre com o que tinha, e o que o jogo mudar vai da proxima vez.
    s.semInternet = true;
    p = await Partida.preparar(id1);
    expect(entrada(p), allOf(containsPair('internet', false), containsPair('nuvem', {'nivel': 5})));
    p.comecar();
    saida(p, 2, {'nivel': 6});
    await p.acabar();
    expect(entrada(p)['enviado'], 1);
    s.semInternet = false;
    p = await Partida.preparar(id1);
    expect(entrada(p)['enviado'], 2);
    expect((mandados().last! as Map)['nuvem_'], {'nivel': 6});

    // Recusado pelo servidor: nao fica a insistir. Um arquivo estragado ou enorme nao vai.
    s.recusa = true;
    p.comecar();
    saida(p, 3, {'nivel': 7});
    await p.acabar();
    expect(entrada(p)['enviado'], 3);
    final n = mandados().length;
    p = await Partida.preparar(id1);
    File('${p.pasta.path}/saida.json').writeAsStringSync('{"vez": 9, "nuvem": {"a": "${'x' * 200000}"}}');
    p.comecar();
    await p.acabar();
    expect(mandados().length, n);
    expect(await Partida.temNuvem(id1), isTrue);
    await Partida.apagar(id1);
    expect(await Partida.temNuvem(id1), isFalse);
    expect(s.pedidos.any((x) => x.$2.endsWith('rpc/apagar_nuvem')), isTrue);
  });

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('rankings na pagina do jogo, e o dono cuida deles ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      final muitos = [for (var i = 0; i < 8; i++) (i.isEven ? Servidor.nia : Servidor.zed, 'pessoa$i', 2000 - i * 100.5)];
      s.aoVivo = {id3: {'jogando': 12, 'rankings': [Servidor.ranking('Recorde', muitos, eu: (27, 612)), Servidor.ranking('Tempo', [(Servidor.eu, 'kyan', 8.25)], maior: false, eu: (1, 8.25))]}};
      await tela(t, JogoTela(Jogo(s.jogos[2])), tam);
      expect(find.text('12 jogando agora'), findsOneWidget);
      expect(find.text('pessoa4'), findsOneWidget);
      expect(find.text('pessoa5'), findsNothing);
      expect(find.text('27'), findsOneWidget);
      expect(find.text('1 899,5'), findsOneWidget);
      await t.ensureVisible(find.text('Tempo'));
      await t.tap(find.text('Tempo'));
      await passar(t);
      expect(find.text('Você'), findsOneWidget);
      expect(find.text('8,25'), findsOneWidget);

      await tela(t, CuidarRankings(Jogo(s.jogos[2])), tam);
      await t.enterText(find.byKey(const ValueKey('limite')), '1850');
      await t.tap(find.text('Guardar'));
      await passar(t);
      expect(find.textContaining('Há 2 nesse caso'), findsOneWidget);
      await t.tap(find.text('Apagar'));
      await passar(t);
      expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/limite_do_ranking')).$3, {'id_': 'r-Recorde', 'limite_': 1850});
      await t.tap(find.byTooltip('Apagar o resultado de pessoa0'));
      await passar(t);
      await t.tap(find.text('Apagar'));
      await passar(t);
      expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/apagar_pontos')).$3, {'id_': 'r-Recorde', 'usuario_': Servidor.nia});
      expect(t.takeException(), isNull);
    });
  }

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('doar a um jogo, com o agradecimento de quem o fez ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      s.aoVivo = {id1: {'jogando': 0, 'rankings': const <Object>[], 'doadores': Servidor.quemDoou([(Servidor.zed, 'zed', 90), (Servidor.eu, 'kyan', 10)])}};
      s.doadores = Servidor.quemDoou([(Servidor.zed, 'zed', 90), (Servidor.eu, 'kyan', 10)]);
      final j = Jogo(s.jogos.firstWhere((x) => x['autor'] != Servidor.eu && x['publico'] == true));
      s.aoVivo[j.id] = s.aoVivo[id1]!;
      await tela(t, JogoTela(j), tam);
      expect(find.text('90'), findsOneWidget); // a flutuar na capa
      await t.tap(find.text('90'));
      await passar(t);
      expect(find.text('2 pessoas, 100 plumas'), findsOneWidget);
      await t.tap(find.byType(Botao).last);
      await passar(t);
      expect(find.text('Taxa da Veyra, 10%'), findsOneWidget);
      expect(find.text('45'), findsOneWidget);
      await t.tap(find.text('Outro'));
      await passar(t);
      await t.enterText(find.byKey(const ValueKey('quanto')), '500');
      await passar(t);
      expect(find.text('Você pode doar até 185.'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('quanto')), '55');
      await passar(t);
      await t.ensureVisible(find.text('Doar 55 plumas'));
      s.agradecimento = null;
      await t.tap(find.text('Doar 55 plumas'));
      await passar(t);
      expect(find.text('Você não pode doar a esta pessoa.'), findsOneWidget);
      s.agradecimento = {'texto': 'Valeu!', 'cor': 'azul', 'efeito': 'confetes'};
      await t.tap(find.text('Doar 55 plumas'));
      await passar(t);
      expect(find.text('Valeu!'), findsOneWidget);
      expect(find.text('Você doou 55 plumas'), findsOneWidget);
      final p = [for (final x in s.pedidos) if (x.$2.endsWith('rpc/doar')) x.$3! as Map];
      expect(p, hasLength(2));
      expect(p.first, allOf(containsPair('jogo_', j.id), containsPair('pessoa_', null), containsPair('quanto_', 55)));
      expect(p.first['pedido_'], p.last['pedido_']); // tentar de novo e o mesmo pedido
      await t.tap(find.text('Continuar'));
      await passar(t);
      expect(find.text('Valeu!'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('carteira, sem plumas e conta oficial ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      s.carteira = {
        ...s.carteira, 'total': 120, 'doar': 90,
        'movimentos': [
          {'motivo': 'recebeu', 'quanto': 45, 'texto': '', 'em': DateTime.now().toIso8601String(), 'nome': 'nia', 'avatar': null, 'jogo_titulo': 'Guarda-Noturno'},
          {'motivo': 'doou', 'quanto': -20, 'texto': '', 'em': DateTime.now().toIso8601String(), 'nome': null, 'avatar': null, 'jogo_titulo': null},
        ],
      };
      await tela(t, const CarteiraTela(), tam);
      expect(find.text('120'), findsOneWidget);
      expect(find.textContaining('Você pode doar 90.'), findsOneWidget);
      expect(find.text('nia doou ao seu jogo'), findsOneWidget);
      expect(find.text('+45'), findsOneWidget);
      expect(find.text('Você doou a Alguém'), findsOneWidget);
      expect(find.text('Dar plumas'), findsNothing);
      s.carteira = {...s.carteira, 'oficial': true, 'total': 0, 'doar': 0, 'taxas': 12};
      await tela(t, CarteiraTela(key: UniqueKey()), tam);
      expect(find.text('Sem limite'), findsOneWidget);
      await t.tap(find.text('Dar plumas'));
      await passar(t);
      await t.enterText(find.byKey(const ValueKey('quem')), ' @Nia');
      await t.enterText(find.byKey(const ValueKey('quantas')), '200');
      await t.tap(find.byType(Botao).last);
      await passar(t);
      await t.tap(find.text('Dar'));
      await passar(t);
      expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/dar_plumas')).$3, allOf(containsPair('usuario_', 'nia'), containsPair('quanto_', 200)));
      expect(t.takeException(), isNull);
    });

    testWidgets('o agradecimento e a faixa de aviso ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, Builder(builder: (c) => TextButton(onPressed: () => abrir<void>(c, const AgradecimentoTela(Agradecimento('', 'ouro', 'plumas'))), child: const Text('ir'))), tam);
      await t.tap(find.text('ir'));
      await passar(t);
      await t.enterText(find.byType(TextField), 'vai a site.com');
      await t.tap(find.text('Guardar'));
      await passar(t);
      expect(find.text('O agradecimento não pode ter links.'), findsOneWidget);
      await t.pump(const Duration(seconds: 5)); // o aviso sai da frente
      await passar(t);
      await t.enterText(find.byType(TextField), 'Muito obrigado!');
      await t.ensureVisible(find.text('Corações'));
      await passar(t, 3);
      await t.tap(find.text('Corações'));
      await passar(t);
      await t.tap(find.text('Guardar'));
      await passar(t);
      expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/por_agradecimento')).$3, {'texto_': 'Muito obrigado!', 'cor_': 'ouro', 'efeito_': 'coracoes'});

      await tela(t, const FaixaDeAviso(child: Scaffold(body: Text('fundo'))), tam);
      addTearDown(() => Nuvem.i.chegou.value = null);
      Nuvem.i.chegou.value = {'tipo': 'doacao', 'alvo_tipo': 'jogo', 'quanto': 50, 'perfis': {'usuario': 'nia'}};
      await passar(t);
      expect(find.text('nia doou 50 plumas').first, findsOneWidget);
      await t.pump(const Duration(seconds: 6));
      await passar(t);
      expect(t.takeException(), isNull);
    });
  }

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('conversas: abrir, mandar, falhar e tentar de novo ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      s.conversas = [
        {'id': Servidor.nia, 'usuario': 'nia', 'avatar': null, 'texto': 'Consegui!', 'jogo': false, 'em': DateTime.now().toIso8601String(), 'minha': false, 'na_app': true, 'novas': 2},
        {'id': Servidor.zed, 'usuario': 'zed', 'avatar': null, 'texto': null, 'em': null, 'novas': 0},
      ];
      s.abertas = {
        Servidor.nia: {
          'mensagens': [Servidor.msg('a', 'Oi! Já saiu?', min: 60 * 24 * 3), Servidor.msg('b', '', minha: true, min: 9, jogo: {'codigo': 'ABCD2345', 'titulo': 'Vila dos gatos', 'capa': null, 'autor': 'nia'}), Servidor.msg('c', 'Consegui!', min: 2)],
          'amigos': true, 'na_app': true, 'silenciada': false, 'vista': null,
        }
      };
      await tela(t, const ConversasTela(), tam);
      expect(find.text('Agora vocês são amigos'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      await t.tap(find.text('nia').first);
      await passar(t);
      expect(find.text('Oi! Já saiu?'), findsOneWidget);
      expect(find.text('Vila dos gatos'), findsOneWidget);
      expect(find.text('Hoje'), findsOneWidget);
      expect(find.text('Na app agora'), findsOneWidget);
      final campo = find.descendant(of: find.byType(PainelConversa), matching: find.byType(TextField));
      await t.enterText(campo, 'vai a golpe.com');
      await t.tap(find.bySemanticsLabel('Enviar'));
      await passar(t);
      expect(s.pedidos.where((x) => x.$2.endsWith('rpc/mandar')), isEmpty);
      expect(find.text('As mensagens não podem ter links.'), findsOneWidget);
      s.naoManda = 'Calma! São muitas mensagens seguidas. Espere um pouco.';
      await t.enterText(campo, 'Boa!');
      await t.tap(find.bySemanticsLabel('Enviar'));
      await passar(t);
      expect(find.text('Não foi. Tentar de novo'), findsOneWidget);
      s.naoManda = null;
      await t.tap(find.text('Não foi. Tentar de novo'));
      await passar(t);
      expect(find.text('Não foi. Tentar de novo'), findsNothing);
      expect(find.text('Boa!'), findsOneWidget);
      final p = [for (final x in s.pedidos) if (x.$2.endsWith('rpc/mandar')) x.$3! as Map];
      expect(p, hasLength(2));
      expect(p.first['id_'], p.last['id_']);
      expect(p.first['para_'], Servidor.nia);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      expect(Nuvem.i.conversaAberta, isNull);
    });

    testWidgets('quem nao se segue nao conversa ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      s.abertas = {Servidor.zed: {'mensagens': const <Object>[], 'amigos': false, 'na_app': false, 'vista': null}};
      await tela(t, const ConversaTela(Servidor.zed, 'zed'), tam);
      expect(find.text('Para conversar, vocês têm de se seguir um ao outro.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('moderar: remover pede confirmacao ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      s.denuncias = [
        {'id': 'd1', 'alvo_tipo': 'comentario', 'motivo': 'odio', 'texto': 'Me ofendeu', 'copia': {'dono': Servidor.zed, 'texto': 'Que lixo'}, 'estado': 'aberta', 'criado_em': DateTime.now().toIso8601String(), 'dono_nome': 'zed', 'antes': 1},
        {'id': 'd2', 'alvo_tipo': 'ajuda', 'motivo': 'contestar', 'texto': 'Foi engano', 'copia': null, 'estado': 'aberta', 'criado_em': DateTime.now().toIso8601String(), 'autor': 'nia', 'antes': 0},
      ];
      await tela(t, const Moderacao(), tam);
      expect(find.text('Que lixo'), findsOneWidget);
      expect(find.text('Já teve 1 caso antes.'), findsOneWidget);
      expect(find.text('Foi engano'), findsOneWidget);
      await t.tap(find.text('Remover'));
      await passar(t);
      expect(s.pedidos.where((x) => x.$2.endsWith('rpc/moderar')), isEmpty);
      await t.tap(find.text('Remover').last);
      await passar(t);
      expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/moderar')).$3, {'id_': 'd1', 'acao_': 'remover'});
      expect(t.takeException(), isNull);
    });

    testWidgets('perfil: destaque, joga muito e escolher ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const PerfilTela('nia'), tam);
      expect(find.text('Em destaque'), findsOneWidget);
      expect(find.text('Vila dos gatos'), findsWidgets);
      expect(find.byTooltip('Mandar mensagem'), findsOneWidget);
      expect(find.text('ID 27730514'), findsOneWidget);
      expect(t.takeException(), isNull);
      await tela(t, EscolherDestaques(null, [Jogo(s.jogos[1])]), tam);
      await t.tap(find.text('Guardar'));
      await passar(t);
      expect(s.pedidos.lastWhere((x) => x.$1 == 'PATCH').$3, {'destaque': null, 'favoritos': [id2]});
      await t.pumpWidget(const SizedBox());
    });
  }

  test('trocar de conta: cada uma guarda a sua sessao, sair so tira a de agora', () async {
    Map<String, Object> de(String id, String u) => {'access_token': 't-$u', 'refresh_token': 'r-$u', 'expires_in': 3600, 'user': {'id': id, 'user_metadata': {'usuario': u}}};
    final n = Nuvem.i;
    n.contas = [];
    s.login = (200, de(Servidor.eu, 'kyan'));
    await n.entrar('a@b.cv', 'umasenha9');
    s.login = (200, de(Servidor.nia, 'nia'));
    await n.entrar('c@d.cv', 'umasenha9');
    expect(n.usuario, 'nia');
    expect([for (final c in n.contas) c.usuario], ['kyan', 'nia']);
    final f = File('${pasta.path}/contas.json').readAsStringSync();
    expect(f, isNot(contains('umasenha9')));
    await n.trocarPara(n.contas.first);
    expect((n.usuario, n.usuarioId, n.contas.length), ('kyan', Servidor.eu, 2));
    // A sessao da outra acabou: fica-se na de agora, e ela sai da lista.
    n.contas.last.expira = DateTime.now().subtract(const Duration(hours: 2));
    s.login = (400, {'error_code': 'refresh_token_not_found', 'msg': 'Invalid Refresh Token'});
    await expectLater(n.trocarPara(n.contas.last), throwsA(isA<ErroNuvem>()));
    expect((n.usuario, n.logado, n.contas.length), ('kyan', true, 1));
    // Senha errada noutra conta nao mexe nesta.
    s.login = (400, {'msg': 'Invalid login credentials'});
    await expectLater(n.entrar('c@d.cv', 'errada999'), throwsA(isA<ErroNuvem>()));
    expect(n.usuario, 'kyan');
    s.login = null;
    await n.sair();
    expect((n.logado, n.contas.length), (false, 0));
    expect(s.pedidos.where((x) => x.$2.contains('/logout')).every((x) => x.$2.endsWith('scope=local')), isTrue);
  });

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('editar perfil: redes, capa e sair sem guardar ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(aba: Casca.perfil), tam);
      await t.tap(find.text('Editar perfil'));
      await passar(t);
      // No PC o menu fica ao lado; no celular a tela ocupa tudo.
      expect(find.text('Comunidade').hitTestable(), tam == pc ? findsOneWidget : findsNothing);
      expect(find.textContaining('ássaro'), findsNothing);
      await t.ensureVisible(find.byTooltip('Juntar Twitch'));
      await passar(t);
      await t.tap(find.byTooltip('Juntar Twitch'));
      await passar(t);
      await t.enterText(find.byType(TextField).last, 'https://www.twitch.tv/kyan');
      await passar(t);
      await t.tap(find.byTooltip('Voltar').hitTestable().last);
      await passar(t);
      expect(find.text('Sair sem guardar?'), findsOneWidget);
      await t.tap(find.text('Cancelar'));
      await passar(t);
      if (tam == pc) {
        await t.tap(find.text('Início').hitTestable().first);
        await passar(t);
        expect(find.text('Sair sem guardar?'), findsOneWidget);
        await t.tap(find.text('Cancelar'));
        await passar(t);
      }
      expect(s.pedidos.where((x) => x.$1 == 'PATCH'), isEmpty);
      await t.tap(find.text('Guardar'));
      await passar(t);
      final m = s.pedidos.singleWhere((x) => x.$1 == 'PATCH').$3! as Map;
      expect((m['redes'] as Map)['twitch'], 'kyan');
      expect(find.byType(EditarPerfil), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('busca vazia: recentes, com gente e mais jogados ($nome)', (t) async {
      s.agora = {id1: 3};
      Prefs.i.buscas = ['lobo'];
      await tela(t, const Busca(), tam);
      expect(find.text('3 jogando agora'), findsOneWidget);
      expect(find.text('Mais jogados'), findsOneWidget);
      await t.tap(find.text('lobo'));
      await t.pump(const Duration(milliseconds: 400));
      await passar(t);
      expect(t.widget<TextField>(find.byType(TextField)).controller!.text, 'lobo');
      expect(t.takeException(), isNull);
      Prefs.i.buscas = [];
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('no PC as telas abrem ao lado do menu, e trocar de secao fecha-as', (t) async {
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Casca(aba: Casca.criar), pc);
    await t.tap(find.text('Ver tudo').first);
    await passar(t);
    expect(find.text('Publicar um jogo'), findsOneWidget);
    expect(find.text('Comunidade').hitTestable(), findsOneWidget);
    await t.tap(find.text('Início').hitTestable().first);
    await passar(t);
    expect(find.text('Publicar um jogo'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('conta apagada: nem perfil nem conversa deixam escrever', (t) async {
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    s.abertas = {Servidor.zed: {'mensagens': [Servidor.msg('a', 'Olá')], 'amigos': false, 'apagada': true, 'na_app': false, 'vista': null}};
    await tela(t, const ConversaTela(Servidor.zed, 'user00112233'), cel);
    expect(find.text('Esta conta foi apagada.'), findsOneWidget);
    expect(find.text('Olá'), findsOneWidget);
    expect(find.text('Seguir'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  test('nomes que se fazem passar pela Veyra', () async {
    for (final n in ['veyra', '_veyra_loja', 'admin1', 'suporte']) {
      await expectLater(Nuvem.i.criarConta('a@b.cv', 'umasenha9', n), throwsA(isA<ErroNuvem>()));
    }
    expect(s.pedidos, isEmpty);
    expect(novoId(), matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });

  test('pontos com espacos nos milhares', () {
    for (final (n, x) in [(0, '0'), (612, '612'), (1840, '1 840'), (-1234567.5, '-1 234 567,5'), (8.25, '8,25')]) {
      expect(pontosBonitos(n), x);
    }
  });

  test('publicar envia o arquivo com o nome da soma, e um limite cheio explica-se', () async {
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    final a = {'cena.json': Uint8List.fromList(utf8.encode('{}'))}, j = ArquivoJogo('x', fazerPacote(a), a);
    Future<String> vai() => Nuvem.i.publicarJogo(arquivo: j, nome: 'X', descricao: '', capa: null, capaAtual: '${Nuvem.pastaPublica}x.png', orientacao: 'horizontal', publico: true, modelo: false);
    await vai();
    expect(s.envios.single.$1, '/storage/v1/object/jogos/${Servidor.eu}/${j.soma}.motor');
    s.respostaDoEnvio = 409; // ja la estava: e o mesmo conteudo
    await vai();
    s.respostaDoEnvio = 403;
    await expectLater(vai(), throwsA(isA<ErroNuvem>().having((e) => e.msg, 'msg', contains('limite de espaço'))));
  });

  test('enderecos estranhos vindos do servidor nao passam', () async {
    for (final x in ['../../x.motor', '${Servidor.eu}/../${'a' * 64}.motor', '${Servidor.eu}/${'a' * 64}.exe']) {
      await expectLater(Nuvem.i.descarregarJogo(x, (_) {}), throwsA(isA<ErroNuvem>()));
    }
    await expectLater(Motor.pastaDoProgresso('../../../x'), throwsA(isA<ErroNuvem>()));
  });

  test('nomes de pasta que o Windows aceita', () {
    expect(nomeDePasta('Pão: a <volta>?'), 'Pão a volta');
    expect(nomeDePasta('con'), 'Jogo con');
    expect(nomeDePasta('...'), 'Jogo');
    expect(nomeDePasta(r'..\..\x'), isNot(contains(r'\')));
  });
}
