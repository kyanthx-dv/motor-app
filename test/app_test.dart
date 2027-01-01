import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/config.dart';
import 'package:veyra/abertura.dart';
import 'package:veyra/barra.dart';
import 'package:veyra/casca.dart';
import 'package:veyra/entrar.dart';
import 'package:veyra/main.dart';
import 'package:veyra/nuvem.dart';

import 'package:veyra/paisagem.dart';
import 'package:veyra/pecas.dart';
import 'package:veyra/perfil.dart';
import 'package:veyra/post.dart';
import 'package:veyra/posts.dart';
import 'package:veyra/prefs.dart';
import 'package:veyra/privacidade.dart';
import 'package:veyra/regras.dart';
import 'package:veyra/subabas.dart';
import 'package:veyra/tema.dart';
import 'package:veyra/ver_imagem.dart';
import 'package:veyra/video.dart';
import 'package:veyra/ninho.dart';
import 'package:veyra/cargos.dart';
import 'package:veyra/cuidar_ninho.dart';
import 'package:veyra/visual.dart';
import 'package:veyra/bemvindo.dart';
import 'package:veyra/cartoes.dart';
import 'package:veyra/equipe.dart';
import 'package:veyra/inicio.dart';
import 'package:veyra/moderar.dart';
import 'package:veyra/oficial.dart';

import 'servidor.dart';

const pc = Size(1440, 900), cel = Size(390, 844);

void main() {
  late Servidor s;
  late Directory pasta;

  setUp(() {
    s = Servidor()..ligar();
    pasta = Directory.systemTemp.createTempSync('veyra');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => pasta.path);
    Posts.i.limpar();
    Posts.i.fotos.clear();
  });
  tearDown(() async => Nuvem.i.sair());

  Future<void> tela(WidgetTester t, Widget w, Size tam) async {
    t.view.physicalSize = tam;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(VeyraApp(inicio: w));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  // A barra do celular so tem icones: acha-se pelo nome que o leitor de tela diz.
  Finder daBarra(String nome) => find.descendant(of: find.byType(BarraFlutuante), matching: find.byWidgetPredicate((w) => w is Toque && w.nome == nome));

  Future<void> passar(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// A sessao guarda-se num arquivo de verdade: da tempo ao disco.
  Future<void> aSerio(WidgetTester t) async {
    for (var i = 0; i < 25; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  List<Map<String, dynamic>> exemplos() => [
        Servidor.post('p1', Servidor.nia, 'nia', 'Os gatos agora miam', texto: 'Usei o bloco de som.', curtidas: 204, comentarios: 1),
        Servidor.post('p2', Servidor.zed, 'zed', 'Plataformas que se mexem', video: true, m: '${Nuvem.pastaPublica}z/v.mp4', curtidas: 12),
        Servidor.post('p3', Servidor.eu, 'kyan', 'Guarda-Noturno: a primeira noite', curtidas: 3),
      ];

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('sem nada publicado, nada e inventado ($nome)', (t) async {
      await tela(t, const Casca(), tam);
      expect(find.text('Ainda não há jogos por aqui'), findsOneWidget);
      expect(find.textContaining('@nia'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('posts, secoes e curtir ($nome)', (t) async {
      s.posts = exemplos();
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(), tam);
      expect(find.text('Boa noite, kyan').evaluate().length + find.text('Bom dia, kyan').evaluate().length + find.text('Boa tarde, kyan').evaluate().length, 1);
      expect(find.text('Os gatos agora miam'), findsNothing); // no Inicio so ha jogos
      await t.tap(tam == pc ? find.text('Comunidade').first : daBarra('Comunidade'));
      await passar(t);
      expect(find.bySemanticsLabel('Publicar').hitTestable(), findsOneWidget);
      final p = Posts.i.lista.first;
      await t.tap(find.bySemanticsLabel(RegExp('^Curtir, 204')).hitTestable().first);
      await passar(t);
      expect(p.curti, isTrue);
      expect(p.curtidas, 205);
      expect(s.pedidos.where((x) => x.$1 == 'POST' && x.$2.contains('curtidas')), hasLength(1));
      await t.tap(find.text('Vídeos').hitTestable().first);
      await passar(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('perfil ($nome)', (t) async {
      s.posts = exemplos();
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(aba: Casca.perfil), tam);
      expect(find.text('Faço jogos de aventura.'), findsOneWidget);
      await t.tap(find.text('Editar perfil'));
      await passar(t);
      await t.enterText(find.byType(TextField).first, 'Kyan Novo');
      await t.tap(find.text('Guardar'));
      await passar(t);
      final x = s.pedidos.firstWhere((x) => x.$1 == 'PATCH' && x.$2.contains('perfis'));
      expect((x.$3! as Map)['nome'], 'Kyan Novo');
      expect((x.$3! as Map).containsKey('banner'), isTrue);
      expect(t.takeException(), isNull);
    });

    testWidgets('comentar e responder ($nome)', (t) async {
      s.posts = exemplos();
      s.comentarios = [
        {'id': 'c1', 'pai': null, 'texto': 'Ficou ótimo!', 'criado_em': DateTime.now().toIso8601String(), 'perfis': {'usuario': 'zed'}},
      ];
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(aba: 1), tam);
      await t.tap(find.text('Os gatos agora miam').hitTestable().first);
      await passar(t);
      await t.ensureVisible(find.text('Responder'));
      await t.tap(find.text('Responder'));
      await passar(t);
      expect(find.text('Respondendo a zed'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Obrigado');
      await t.tap(find.bySemanticsLabel('Enviar comentário'));
      await passar(t);
      final x = s.pedidos.lastWhere((x) => x.$1 == 'POST' && x.$2.contains('comentarios'));
      expect(x.$3, containsPair('pai', 'c1'));
      expect(find.text('Obrigado'), findsOneWidget);
      expect(find.text('Autor'), findsNothing); // o post e da nia: so ela leva a etiqueta
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('apagar comentario: quem o escreveu e o dono do post', (t) async {
    s.posts = exemplos();
    s.comentarios = [
      {'id': 'c1', 'pai': null, 'autor': Servidor.zed, 'texto': 'Ficou ótimo!', 'criado_em': DateTime.now().toIso8601String(), 'perfis': {'usuario': 'zed'}},
      {'id': 'c2', 'pai': 'c1', 'autor': Servidor.eu, 'texto': 'Também acho', 'criado_em': DateTime.now().toIso8601String(), 'perfis': {'usuario': 'kyan'}},
    ];
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    // O post e da nia: so apago o meu.
    await tela(t, PostTela(Post(s.posts[0])), cel);
    final pontos = find.byWidgetPredicate((w) => w is Toque && (w.nome ?? '').startsWith('Mais opções do comentário'));
    await t.tap(pontos.first); // do zed
    await passar(t);
    expect(find.text('Apagar'), findsNothing);
    expect(find.text('Denunciar'), findsOneWidget);
    // O post e meu: apago os dois.
    await t.pumpWidget(const SizedBox());
    await tela(t, PostTela(Post(s.posts[2]), key: UniqueKey()), cel);
    await t.tap(pontos.first);
    await passar(t);
    await t.tap(find.text('Apagar').first);
    await passar(t);
    expect(find.textContaining('As respostas a ele (1)'), findsOneWidget);
    await t.tap(find.text('Apagar').last);
    await passar(t);
    expect(s.pedidos.where((x) => x.$1 == 'DELETE').single.$2, contains('id=eq.c1'));
    expect(find.text('Ficou ótimo!'), findsNothing);
    expect(find.text('Também acho'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('curtir um comentario, e o coracao do criador', (t) async {
    s.posts = exemplos();
    s.comentarios = [
      {'id': 'c1', 'pai': null, 'autor': Servidor.zed, 'texto': 'Ficou ótimo!', 'criado_em': DateTime.now().toIso8601String(), 'perfis': {'usuario': 'zed'}},
    ];
    s.rpc['curtidas_dos_comentarios'] = {'c1': {'n': 4, 'eu': false, 'dono': true}};
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, PostTela(Post(s.posts[0])), cel);
    expect(find.byTooltip('nia curtiu'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Curtir o comentário de zed, 4'));
    await passar(t);
    expect(find.bySemanticsLabel('Descurtir o comentário de zed, 5'), findsOneWidget);
    expect(s.pedidos.lastWhere((x) => x.$1 == 'POST' && x.$2.contains('/curtidas')).$3, {'usuario': Servidor.eu, 'alvo_tipo': 'comentario', 'alvo_id': 'c1', 'tipo': 'curtida'});
    expect(t.takeException(), isNull);
    s.rpc.clear();
  });

  testWidgets('a barra do Android nao tapa o fundo das folhas', (t) async {
    t.view.padding = const FakeViewPadding(top: 30, bottom: 48);
    t.view.viewPadding = const FakeViewPadding(top: 30, bottom: 48);
    s.posts = [Servidor.post('p2', Servidor.zed, 'zed', 'Vídeo', video: true, m: '${Nuvem.pastaPublica}z/v.mp4')];
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await t.runAsync(Posts.i.carregar);
    await tela(t, const Videos(), cel);
    await t.tap(find.bySemanticsLabel(RegExp('comentário', caseSensitive: false)).hitTestable().first);
    await passar(t);
    expect(t.getBottomLeft(find.bySemanticsLabel('Enviar comentário')).dy, lessThanOrEqualTo(cel.height - 48));
    // Uma folha comum.
    await t.pumpWidget(const SizedBox());
    await tela(t, Builder(builder: (c) => TextButton(onPressed: () => folha<void>(c, 'Folha', (_) => const SizedBox(key: ValueKey('fundo'), height: 900)), child: const Text('abrir'))), cel);
    await t.tap(find.text('abrir'));
    await passar(t);
    await t.drag(find.byKey(const ValueKey('fundo')), const Offset(0, -900));
    await passar(t);
    expect(t.getBottomLeft(find.byKey(const ValueKey('fundo'))).dy, lessThanOrEqualTo(cel.height - 48));
    expect(t.takeException(), isNull);
  });

  testWidgets('as listas renovam-se sozinhas, mas nao a meio da leitura', (t) async {
    s.posts = exemplos();
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Casca(aba: 1), cel);
    int pedidos() => s.pedidos.where((x) => x.$2.contains('publicacoes_feed')).length;
    final antes = pedidos();
    Posts.i.lidoEm = DateTime.now().subtract(const Duration(minutes: 5));
    await t.pump(const Duration(seconds: 46));
    await passar(t);
    expect(pedidos(), greaterThan(antes));
    expect(t.takeException(), isNull);
  });

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('trocar o tema muda tudo e fica guardado ($nome)', (t) async {
      s.posts = exemplos();
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      addTearDown(() => Prefs.i.mudar(() => Prefs.i.tema = Tema.noite));
      await tela(t, const Casca(aba: Casca.config), tam);
      await t.runAsync(() async {
        await t.tap(find.text('Claro'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await passar(t);
      expect(Cores.fundo, Paleta.de[Tema.claro]!.fundo);
      final fundo = t.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor ?? Theme.of(t.element(find.byType(Casca))).scaffoldBackgroundColor;
      expect(fundo, Cores.fundo);
      expect(jsonDecode(File('${pasta.path}/preferencias.json').readAsStringSync()), containsPair('tema', 'claro'));
      expect(find.text(tam == pc ? 'Menos animações' : 'Letra, animações e paisagem'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('letra muito grande cabe em todas as secoes ($nome)', (t) async {
      s.posts = exemplos();
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      Prefs.i.letra = 1.3;
      addTearDown(() => Prefs.i.letra = 1);
      for (var a = 0; a < 6; a++) {
        await tela(t, Casca(key: ValueKey(a), aba: a), tam);
        expect(t.takeException(), isNull, reason: 'secao $a');
      }
    });
  }

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('as regras tapam tudo ate aceitar ($nome)', (t) async {
      s.aceitou = false;
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(), tam);
      expect(find.byType(Regras), findsOneWidget);
      await t.tap(find.text('Aceitar e continuar'), warnIfMissed: false);
      await passar(t);
      expect(find.byType(Regras), findsOneWidget);
      await t.tap(find.byType(CheckboxListTile));
      await passar(t);
      // Guardar a sessao escreve num arquivo de verdade.
      await t.runAsync(() async {
        await t.tap(find.text('Aceitar e continuar'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await passar(t);
      expect(find.byType(Regras), findsNothing);
      expect(s.pedidos.lastWhere((x) => x.$1 == 'POST' && x.$2.contains('aceites')).$3, {'usuario': Servidor.eu, 'versao': versaoRegras});
      expect(t.takeException(), isNull);
    });

    testWidgets('denunciar um post e bloquear a pessoa ($nome)', (t) async {
      s.posts = exemplos();
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(aba: 1), tam);
      await t.tap(find.text('Os gatos agora miam').hitTestable().first);
      await passar(t);
      await t.tap(find.byTooltip('Mais opções').hitTestable());
      await passar(t);
      await t.tap(find.text('Denunciar post'));
      await passar(t);
      await t.ensureVisible(find.text('Enviar'));
      await t.tap(find.text('Enviar'));
      await passar(t);
      expect(find.text('Escolha um motivo.'), findsOneWidget);
      await t.ensureVisible(find.text('Copiou o meu trabalho'));
      await t.tap(find.text('Copiou o meu trabalho'));
      await t.ensureVisible(find.text('Enviar'));
      await t.tap(find.text('Enviar'));
      await passar(t);
      final x = s.pedidos.lastWhere((x) => x.$1 == 'POST' && x.$2.contains('denuncias')).$3! as Map;
      expect([x['alvo_tipo'], x['alvo_id'], x['motivo']], ['post', 'p1', 'direitos']);
      await t.tap(find.byTooltip('Mais opções').hitTestable());
      await passar(t);
      await t.tap(find.text('Bloquear nia'));
      await passar(t);
      await t.tap(find.text('Bloquear'));
      await passar(t);
      expect(s.pedidos.lastWhere((x) => x.$1 == 'POST' && x.$2.contains('bloqueios')).$3, {'usuario': Servidor.eu, 'bloqueado': Servidor.nia});
      expect(t.takeException(), isNull);
    });

    testWidgets('apagar a conta pede nome e senha e leva os arquivos ($nome)', (t) async {
      s.arquivos.addAll(['1.png', '2.png']);
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const SeusDados(), tam);
      expect(find.text('kyan@exemplo.cv'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Apagar a minha conta'), 200, scrollable: find.byType(Scrollable).first);
      await t.ensureVisible(find.text('Apagar a minha conta'));
      await passar(t);
      await t.tap(find.text('Apagar a minha conta'));
      await passar(t);
      await t.tap(find.text('Apagar para sempre'));
      await passar(t);
      expect(find.text('O nome não é igual ao da conta.'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(0), 'kyan');
      await t.enterText(find.byType(TextField).at(1), 'segredo123');
      await t.runAsync(() async {
        await t.tap(find.text('Apagar para sempre'));
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await passar(t);
      final feitos = [for (final x in s.pedidos) if (x.$1 != 'GET') x.$2.split('?').first];
      expect(feitos.where((x) => x == '/storage/v1/object/midia'), hasLength(2));
      expect(feitos.last, '/rest/v1/rpc/apagar_conta');
      expect(Nuvem.i.logado, isFalse);
      expect(find.byType(Entrar), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('perfil dos outros, bloqueado e com redes ($nome)', (t) async {
      s.posts = exemplos();
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const PerfilTela('kyan'), tam);
      expect(find.byTooltip('YouTube'), findsOneWidget);
      expect(find.text('ID 48172093'), findsOneWidget);
      await t.ensureVisible(find.text('Sobre'));
      await passar(t);
      await t.tap(find.text('Sobre'));
      await passar(t);
      expect(find.text('kyan.dev'), findsOneWidget);
      expect(find.text('11/2026'), findsOneWidget);
      // Os numeros abrem a lista de pessoas.
      await tela(t, const PerfilTela('nia', key: ValueKey('nia0')), tam);
      await t.tap(find.byWidgetPredicate((w) => w is Toque && (w.nome?.endsWith('seguindo') ?? false)));
      await passar(t);
      expect(find.text('Quem nia segue'), findsOneWidget);
      expect(find.byType(LinhaPessoa), findsNWidgets(Servidor.pessoas.length));
      Navigator.of(t.element(find.text('Quem nia segue'))).pop();
      await passar(t);
      expect(t.takeException(), isNull);
      s.bloqueados = [Servidor.pessoas.first];
      await tela(t, const PerfilTela('nia', key: ValueKey('nia')), tam);
      expect(find.text('Você bloqueou esta pessoa'), findsOneWidget);
      expect(find.text('Desbloquear'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('deslizar a tela e puxar pela barra mudam de secao; um puxao curto volta', (t) async {
    s.posts = exemplos();
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Casca(), cel);
    int aqui() => t.widget<BarraFlutuante>(find.byType(BarraFlutuante)).atual;
    Future<void> assenta() async {
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> puxar(double dx) async {
      await t.dragFrom(Offset(dx < 0 ? 300 : 90, 30), Offset(dx, 0));
      await assenta();
    }

    int sub() => t.widget<Deslizavel>(find.byType(Deslizavel).hitTestable().first).atual;
    await puxar(-40); // pouco: volta
    expect((aqui(), sub()), (0, 0));
    await puxar(-240); // primeiro as subabas do Inicio
    expect((aqui(), sub()), (0, 1));
    await puxar(-240);
    expect((aqui(), sub()), (0, 2));
    await puxar(-240); // acabaram: a seccao seguinte
    expect(aqui(), 1);
    expect(find.text('Os gatos agora miam').hitTestable(), findsWidgets);
    await puxar(240); // na primeira da Comunidade volta-se ao Inicio, onde se estava
    expect((aqui(), sub()), (0, 2));
    // Segurar na barra: o nome aparece, segue o dedo e abre onde se larga.
    final g = await t.startGesture(t.getCenter(daBarra('Início')));
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Início'), findsOneWidget);
    await g.moveTo(t.getCenter(daBarra('Comunidade')));
    await t.pump(const Duration(milliseconds: 60));
    await g.moveTo(t.getCenter(daBarra('Conversas')));
    await t.pump(const Duration(milliseconds: 60));
    expect(find.descendant(of: find.byType(BarraFlutuante), matching: find.text('Conversas')), findsOneWidget);
    expect(aqui(), 0);
    await g.up();
    await assenta();
    expect(aqui(), 3);
    await t.tap(daBarra('Perfil'));
    await assenta();
    expect(aqui(), 4);
    expect(t.takeException(), isNull);
  });

  testWidgets('a barra encolhe ao rolar, e tocar na secao aberta volta ao topo', (t) async {
    s.posts = [for (var i = 0; i < 8; i++) for (final p in exemplos()) {...p, 'id': '${p['id']}$i'}];
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Casca(aba: 1), cel);
    final barra = t.widget<BarraFlutuante>(find.byType(BarraFlutuante));
    await t.drag(find.byType(ListView).hitTestable().first, const Offset(0, -500));
    await passar(t);
    expect(barra.encolhida.value, isTrue);
    await t.tap(daBarra('Comunidade'));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(barra.encolhida.value, isFalse);
    expect(Scrollable.of(t.element(find.byType(Mural))).position.pixels, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('os amigos no Inicio: quem joga vem primeiro', (t) async {
    s.conversas = [
      {'id': Servidor.nia, 'usuario': 'nia', 'texto': 'Oi', 'em': DateTime.now().toIso8601String(), 'na_app': false, 'novas': 0},
      {'id': Servidor.zed, 'usuario': 'zed', 'texto': null, 'na_app': true, 'novas': 0, 'jogando': {'id': 'x', 'titulo': 'Vila dos gatos'}},
    ];
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Casca(), cel);
    expect(find.text('Jogar também'), findsOneWidget);
    expect(find.text('Conversar'), findsOneWidget);
    expect(t.getTopLeft(find.text('Jogar também')).dx, lessThan(t.getTopLeft(find.text('Conversar')).dx));
    expect(t.takeException(), isNull);
  });

  testWidgets('o menu do perfil no celular leva a tudo, e as configuracoes tem tela propria', (t) async {
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    for (final a in [0, 1, Casca.conversas, Casca.criar]) {
      await tela(t, Casca(key: ValueKey(a), aba: a), cel);
      expect(find.byTooltip('Menu'), findsNothing, reason: 'secao $a');
    }
    for (final (nome, abre) in [('Jogos', 'Publicar um jogo'), ('Guardados', 'Nada guardado'), ('Desenhos', 'Meus desenhos'), ('Ajuda e Discord', 'Pedir ajuda'), ('Configurações', 'E-mail e senha')]) {
      await t.pumpWidget(const SizedBox());
      await tela(t, const Casca(aba: Casca.perfil), cel);
      await t.tap(find.byTooltip('Menu'));
      await passar(t);
      expect(find.text('Trocar de conta'), findsOneWidget);
      expect(find.text('Painel da equipe'), findsNothing); // so aparece a quem e da equipe
      await t.tap(find.text(nome).hitTestable().last);
      await passar(t);
      expect(find.byTooltip('Fechar o menu'), findsNothing, reason: nome);
      expect(find.byTooltip('Voltar'), findsOneWidget, reason: nome); // tela inteira, com fundo e voltar
      expect(find.text(abre), findsWidgets, reason: nome);
      expect(t.takeException(), isNull, reason: nome);
    }
  });

  testWidgets('sem conta, o menu convida a entrar', (t) async {
    await tela(t, const Casca(aba: Casca.perfil), cel);
    await t.tap(find.byTooltip('Menu'));
    await passar(t);
    expect(find.text('Sair da conta'), findsNothing);
    await t.tap(find.text('Entrar ou criar conta').last);
    await passar(t);
    expect(find.byType(Entrar), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a ajuda mostra as paginas oficiais da Veyra', (t) async {
    for (final (tam, n) in [(cel, 'cel'), (pc, 'pc')]) {
      await tela(t, Config(key: ValueKey(n), parte: 4), tam);
      for (final x in ['Discord', 'YouTube', 'TikTok']) {
        expect(find.text(x), findsOneWidget, reason: '$x $n');
      }
      expect(t.takeException(), isNull);
    }
  });

  test('o nome na rede aceita @ e o endereco da propria rede, e mais nada', () {
    expect(nomeNaRede('youtube', '@kyan'), 'kyan');
    expect(nomeNaRede('youtube', 'https://www.youtube.com/@kyan?si=abc'), 'kyan');
    expect(nomeNaRede('tiktok', 'tiktok.com/@kyan.dev'), 'kyan.dev');
    expect(nomeNaRede('instagram', 'https://instagram.com/kyan/'), 'kyan');
    expect(nomeNaRede('youtube', 'https://golpe.site/@kyan'), isNull);
    expect(nomeNaRede('youtube', 'https://www.youtube.com/channel/UC1'), isNull);
    expect(nomeNaRede('x', 'dois nomes'), isNull);
  });

  test('a bio nao aceita links, mas aceita pontos', () {
    for (final x in ['vai em site.com', 'https://a', 'WWW.x', 'discord.gg/abc']) {
      expect(temLink(x), isTrue, reason: x);
    }
    for (final x in ['Faço jogos. Gosto de gatos', 'versão 2.5D', 'fim...', 'Dr.Comédia']) {
      expect(temLink(x), isFalse, reason: x);
    }
  });

  testWidgets('a imagem aberta: dois toques aproximam, puxar para baixo fecha', (t) async {
    s.posts = exemplos();
    await tela(t, Builder(builder: (c) => Center(child: TextButton(onPressed: () => verImagem(c, '${Nuvem.pastaPublica}x.png', nome: 'Meu desenho', texto: 'kyan'), child: const Text('abre')))), cel);
    await t.tap(find.text('abre'));
    await passar(t);
    expect(find.text('Meu desenho'), findsOneWidget);
    double zoom() => t.widget<InteractiveViewer>(find.byType(InteractiveViewer)).transformationController!.value.getMaxScaleOnAxis();
    final meio = t.getCenter(find.byType(InteractiveViewer));
    Future<void> dois() async {
      await t.tapAt(meio);
      await t.pump(const Duration(milliseconds: 80));
      await t.tapAt(meio);
      await passar(t);
    }
    await dois();
    expect(zoom(), closeTo(2.5, 0.01));
    await t.dragFrom(meio, const Offset(0, 200));
    await passar(t);
    expect(find.byType(VerImagem), findsOneWidget, reason: 'de perto, puxar so move');
    await dois();
    expect(zoom(), closeTo(1, 0.01));
    await t.dragFrom(meio, const Offset(0, 200));
    await passar(t);
    expect(find.byType(VerImagem), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('o ? explica so a quem toca nele', (t) async {
    await tela(t, const Material(child: Duvida('Nome', 'So 2 vezes.')), cel);
    expect(find.text('So 2 vezes.'), findsNothing);
    await t.tap(find.byType(Duvida));
    await passar(t);
    expect(find.text('So 2 vezes.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('guardar um post e ver em Guardados', (t) async {
    s.posts = exemplos();
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Casca(aba: 1), cel);
    await t.tap(find.text('Os gatos agora miam').hitTestable().first);
    await passar(t);
    await t.tap(find.text('Guardar'));
    await passar(t);
    expect(find.text('Guardado'), findsOneWidget);
    final x = s.pedidos.lastWhere((x) => x.$1 == 'POST' && x.$2.contains('curtidas'));
    expect((x.$3! as Map)['tipo'], 'favorito');
    expect(t.takeException(), isNull);
  });

  testWidgets('so aparecem as contas ligadas no servidor', (t) async {
    s.contas = {'google': true, 'discord': false, 'facebook': true};
    await tela(t, const Entrar(), cel);
    expect(find.byTooltip('Entrar com Google'), findsOneWidget);
    expect(find.byTooltip('Entrar com Discord'), findsNothing);
    s.contas = const {};
    await tela(t, const Entrar(key: ValueKey(2)), cel);
    expect(find.byTooltip('Entrar com Google'), findsNothing);
  });

  test('entrar por outra conta: o codigo volta ao aparelho e e trocado', () async {
    HttpOverrides.global = null;
    late Uri pedida;
    final entrou = await Nuvem.i.entrarCom('google', (u) async {
      pedida = u;
      unawaited(() async {
        final c = HttpClient();
        // Um pedido perdido do navegador nao conta.
        await (await (await c.getUrl(Uri.parse('http://127.0.0.1:${Nuvem.portaVolta}/favicon.ico'))).close()).drain<void>();
        await (await (await c.getUrl(Uri.parse('${Nuvem.volta}?code=abc'))).close()).drain<void>();
        c.close();
      }());
      return true;
    });
    expect(entrou, isTrue);
    expect(Nuvem.i.usuario, 'kyan');
    expect(pedida.queryParameters['code_challenge_method'], 's256');
    final troca = s.pedidos.firstWhere((x) => x.$2.contains('grant_type=pkce')).$3! as Map;
    expect(troca['auth_code'], 'abc');
    expect((troca['code_verifier'] as String).length, greaterThanOrEqualTo(43));
  });

  test('desistir no navegador nao entra', () async {
    HttpOverrides.global = null;
    await expectLater(
        Nuvem.i.entrarCom('github', (u) async {
          unawaited(() async {
            final c = HttpClient();
            await (await (await c.getUrl(Uri.parse('${Nuvem.volta}?error=access_denied'))).close()).drain<void>();
            c.close();
          }());
          return true;
        }),
        throwsA(isA<ErroNuvem>()));
    expect(Nuvem.i.logado, isFalse);
  });

  test('o mural guarda a forma da imagem e nao aceita exageros', () {
    double p(Object? extras) => Post({...Servidor.post('x', Servidor.zed, 'zed', 'T'), 'extras': extras}).proporcao;
    expect(p({'w': 100, 'h': 100}), 1);
    expect(p({'w': 9000, 'h': 10}), 1.6);
    expect(p({'w': 0, 'h': 10}), inInclusiveRange(0.7, 1.6));
    expect(p('estranho'), inInclusiveRange(0.7, 1.6));
  });

  testWidgets('visitante e convidado a entrar ao curtir', (t) async {
    s.posts = exemplos();
    await tela(t, const Casca(aba: 1), cel);
    await t.tap(find.bySemanticsLabel(RegExp('^Curtir, 204')).hitTestable().first);
    await passar(t);
    expect(find.text('Entre para curtir'), findsOneWidget);
    expect(s.pedidos.where((x) => x.$1 == 'POST'), isEmpty);
  });

  testWidgets('sem internet mostra o motivo e deixa tentar de novo', (t) async {
    s.semInternet = true;
    await tela(t, const Casca(aba: 1), pc);
    expect(find.text('Sem internet.'), findsOneWidget);
    s.semInternet = false;
    s.posts = exemplos();
    await t.tap(find.text('Tentar de novo'));
    await passar(t);
    expect(find.text('Os gatos agora miam'), findsOneWidget);
  });

  testWidgets('curtida recusada volta atras', (t) async {
    s.posts = exemplos();
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Casca(aba: 1), cel);
    s.semInternet = true;
    final p = Posts.i.lista.first;
    await t.tap(find.bySemanticsLabel(RegExp('^Curtir, 204')).hitTestable().first);
    await passar(t);
    expect(p.curti, isFalse);
    expect(p.curtidas, 204);
  });

  testWidgets('abre com os posts guardados, mesmo sem internet', (t) async {
    s.semInternet = true;
    File('${pasta.path}/posts.json').writeAsStringSync(jsonEncode({'de': null, 'posts': exemplos(), 'curti': ['p1'], 'sigo': <String>[], 'fotos': <String, String?>{}}));
    await tela(t, const Casca(aba: 1), pc);
    expect(find.text('Os gatos agora miam'), findsOneWidget);
    expect(Posts.i.lista.first.curti, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('os posts guardados de outra conta nao aparecem', (t) async {
    s.semInternet = true;
    File('${pasta.path}/posts.json').writeAsStringSync(jsonEncode({'de': Servidor.zed, 'posts': exemplos(), 'curti': <String>[], 'sigo': <String>[], 'fotos': <String, String?>{}}));
    await tela(t, const Casca(aba: 1), pc);
    expect(find.text('Os gatos agora miam'), findsNothing);
    expect(find.text('Sem internet.'), findsOneWidget);
  });

  test('sessao vencida nao faz a abertura esperar pela rede', () async {
    File('${pasta.path}/sessao.json').writeAsStringSync(jsonEncode({'t': 'a', 'r': 'b', 'e': DateTime(2020).toIso8601String(), 'id': Servidor.eu, 'u': 'kyan'}));
    final lento = Completer<(int, String)>();
    Nuvem.i.pedir = (_, caminho, ___, ____) async => caminho.startsWith('/auth/') ? await lento.future : (200, '[]');
    await Nuvem.i.carregar().timeout(const Duration(seconds: 2));
    expect(Nuvem.i.logado, isTrue);
    lento.complete((200, jsonEncode({'access_token': 'a', 'refresh_token': 'b', 'expires_in': 3600, 'user': {'id': Servidor.eu}})));
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  testWidgets('senha errada fica na tela; certa entra', (t) async {
    s.login = (400, {'error_description': 'Invalid login credentials'});
    await tela(t, const Entrar(), cel);
    await t.enterText(find.byType(TextField).at(0), 'a@b.cv');
    await t.enterText(find.byType(TextField).at(1), 'errada123');
    await t.ensureVisible(find.text('Entrar').last);
    await t.runAsync(() async {
      await t.tap(find.widgetWithText(Botao, 'Entrar'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await passar(t);
    expect(find.text('E-mail ou senha incorretos.'), findsOneWidget);
    s.login = null;
    await t.runAsync(() async {
      await t.tap(find.widgetWithText(Botao, 'Entrar'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await passar(t);
    expect(find.byType(Casca), findsOneWidget);
    expect(Nuvem.i.usuario, 'kyan');
    expect(t.takeException(), isNull);
    await t.runAsync(Nuvem.i.sair); // para o relogio que conta os avisos
  });

  testWidgets('criar conta pede a idade e manda o nome', (t) async {
    await tela(t, const Entrar(criar: true), cel);
    expect(t.takeException(), isNull);
    for (final (i, x) in ['kyan', 'a@b.cv', 'segredo123'].indexed) {
      await t.enterText(find.byType(TextField).at(i), x);
    }
    await t.ensureVisible(find.widgetWithText(Botao, 'Criar conta'));
    await t.tap(find.widgetWithText(Botao, 'Criar conta'));
    await passar(t);
    expect(find.text('Confirme que você tem 13 anos ou mais.'), findsOneWidget);
    expect(s.pedidos.where((x) => x.$1 == 'POST'), isEmpty);
    await t.ensureVisible(find.byType(CheckboxListTile));
    await t.tap(find.byType(CheckboxListTile));
    await passar(t);
    await t.ensureVisible(find.widgetWithText(Botao, 'Criar conta'));
    await t.tap(find.widgetWithText(Botao, 'Criar conta'));
    await passar(t);
    // @kyan ja existe no servidor de mentira.
    expect(find.text('Esse nome de usuário já existe.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('conta por confirmar pede o codigo, diz se esta errado e entra', (t) async {
    s.login = (400, {'code': 400, 'error_code': 'email_not_confirmed', 'msg': 'Email not confirmed'});
    await tela(t, const Entrar(), cel);
    await t.enterText(find.byType(TextField).at(0), 'a@b.cv');
    await t.enterText(find.byType(TextField).at(1), 'segredo123');
    await t.tap(find.widgetWithText(Botao, 'Entrar'));
    await passar(t);
    expect(find.text('Confirme o seu e-mail'), findsOneWidget);
    await t.tap(find.text('Confirmar'));
    await passar(t);
    expect(find.text('Escreva os números do código.'), findsOneWidget);
    await t.enterText(find.byType(TextField), '000000');
    await t.tap(find.text('Confirmar'));
    await passar(t);
    expect(find.textContaining('Código errado'), findsOneWidget);
    await t.tap(find.text('Não chegou? Mandar outro'));
    await passar(t);
    expect(find.textContaining('Enviamos outro'), findsOneWidget);
    await t.enterText(find.byType(TextField), '123456');
    await t.runAsync(() async {
      await t.tap(find.text('Confirmar'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await passar(t);
    expect(find.byType(Casca), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.runAsync(Nuvem.i.sair);
  });

  testWidgets('a abertura termina sozinha no login', (t) async {
    await tela(t, Abertura(preparar: () async {}), cel);
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(Entrar), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('um endereco de fora nao vira imagem do post', () {
    final p = Post(Servidor.post('x', Servidor.zed, 'zed', 'T', m: 'https://outro.site/x.png'));
    expect(p.midia, isNull);
  });

  test('a hora escolhe a paisagem', () {
    Hora h(int x) => Hora.agora(DateTime(2026, 1, 1, x));
    expect([h(3), h(6), h(12), h(18), h(22)], [Hora.noite, Hora.amanhecer, Hora.dia, Hora.entardecer, Hora.noite]);
  });

  test('numeros curtos', () {
    expect([for (final n in [999, 1000, 1234, 1999, 12400, 999999, 1000000, 2500000]) curto(n)], ['999', '1K', '1,2K', '1,9K', '12K', '999K', '1M', '2,5M']);
  });
  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('o que a equipe remove sai logo das listas, e o arquivo sai da nuvem ($nome)', (t) async {
      s.posts = exemplos();
      s.porApagar = ['z/v.mp4'];
      s.denuncias = [{'id': 'd1', 'alvo_tipo': 'post', 'alvo_id': 'p2', 'motivo': 'spam', 'texto': '', 'copia': {'titulo': 'x'}, 'estado': 'aberta', 'criado_em': DateTime.now().toIso8601String(), 'dono_nome': 'zed', 'antes': 0}];
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await t.runAsync(Posts.i.carregar);
      expect(Posts.i.lista.any((p) => p.id == 'p2'), isTrue);
      await tela(t, const Moderacao(), tam);
      s.semInternetPara = 'publicacoes_feed'; // a leitura seguinte falha: mesmo assim o post sai
      await t.tap(find.text('Remover'));
      await passar(t);
      await t.tap(find.text('Remover').last);
      await passar(t);
      expect(Posts.i.lista.any((p) => p.id == 'p2'), isFalse);
      expect(s.pedidos.where((x) => x.$1 == 'DELETE').map((x) => x.$2), contains('/storage/v1/object/midia/z/v.mp4'));
      expect(t.takeException(), isNull);
    });

    testWidgets('videos na Comunidade: tocar comeca nesse, e um apagado sai ($nome)', (t) async {
      s.posts = [for (var i = 0; i < 3; i++) Servidor.post('v$i', Servidor.zed, 'zed', 'Vídeo $i', video: true, m: '${Nuvem.pastaPublica}z/v$i.mp4')];
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(aba: 1), tam);
      await t.tap(find.text('Vídeos'));
      await passar(t);
      await t.tap(find.text('Vídeo 1').hitTestable().first);
      await passar(t);
      expect(find.byType(Videos), findsOneWidget);
      expect(find.text('Vídeo 1').hitTestable(), findsWidgets);
      expect(find.text('Vídeo 0').hitTestable(), findsNothing);
      await t.runAsync(() => Posts.i.tirar('v1'));
      await passar(t);
      expect(find.text('Vídeo 1').hitTestable(), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('um aviso oficial aparece uma vez, e o botao leva ao lugar ($nome)', (t) async {
      s.avisos = [{'id': 'a1', 'titulo': 'Saiu a versão nova', 'texto': 'Venha ver.', 'botoes': [{'t': 'Ver já', 'a': 'comunidade'}, {'t': 'Mau', 'a': 'apagar'}], 'em': DateTime.now().toIso8601String()}];
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(), tam);
      await aSerio(t);
      Nuvem.i.avisosNovos.value = 1;
      await passar(t);
      expect(find.text('Saiu a versão nova'), findsOneWidget);
      expect(find.text('Mau'), findsNothing); // um botao que a app nao conhece nao aparece
      await t.tap(find.text('Ver já'));
      await passar(t);
      expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/vi_aviso')).$3, {'id_': 'a1', 'resposta_': 'Ver já'});
      expect(find.text('Para você'), findsOneWidget);
      Nuvem.i.avisosNovos.value = 2;
      await passar(t);
      expect(find.text('Saiu a versão nova'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('com outra tela por cima, o aviso espera ($nome)', (t) async {
      s.avisos = [{'id': 'a1', 'titulo': 'Saiu a versão nova', 'texto': '', 'botoes': [{'t': 'Ok', 'a': 'fechar'}], 'em': DateTime.now().toIso8601String()}];
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(), tam);
      await aSerio(t);
      abrirPerfil(t.element(find.byType(Inicio)), 'nia');
      await passar(t);
      Nuvem.i.avisosNovos.value = 1;
      await passar(t);
      expect(find.text('Saiu a versão nova'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('conta nova: regras e depois tres passos, que se podem pular ($nome)', (t) async {
      s.aceitou = false;
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(), tam);
      await t.tap(find.byType(Checkbox));
      await passar(t);
      await t.runAsync(() async {
        await t.tap(find.text('Aceitar e continuar'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await passar(t);
      expect(find.text('Jogue o que outras pessoas criaram').hitTestable(), findsOneWidget);
      await t.tap(find.text('Continuar'));
      await passar(t);
      expect(find.text('Faça um jogo sem escrever código').hitTestable(), findsOneWidget);
      await t.tap(find.text('Pular'));
      await passar(t);
      expect(find.byType(BemVindo), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('quem ja ca estava so volta a aceitar as regras ($nome)', (t) async {
      s
        ..aceitou = false
        ..antiga = true;
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(), tam);
      await t.tap(find.byType(Checkbox));
      await passar(t);
      await t.runAsync(() async {
        await t.tap(find.text('Aceitar e continuar'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await passar(t);
      expect(find.byType(BemVindo), findsNothing);
      expect(find.byType(Regras), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('a ficha: suspender pede dias e motivo, e o moderador nao bane ($nome)', (t) async {
      s.gente = [{'id': Servidor.zed, 'usuario': 'zed', 'numero': 30918264, 'criado_em': '2026-11-02T10:00:00Z', 'cargos': const <String>[], 'nivel': 0, 'exato': true, 'avisos': 1, 'suspensoes': 0}];
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      Nuvem.i.nivel = 1;
      await tela(t, const PessoasTela(texto: 'zed'), tam);
      expect(find.text('Banir'), findsNothing);
      expect(find.text('1 dia ou 7 dias'), findsOneWidget);
      await t.tap(find.text('Suspender'));
      await passar(t);
      expect(find.text('30 dias'), findsNothing);
      await t.tap(find.text('7 dias'));
      await passar(t);
      await t.tap(find.text('Spam ou propaganda'));
      await passar(t);
      await t.ensureVisible(find.text('Suspender').last);
      await passar(t);
      await t.tap(find.text('Suspender').last);
      await passar(t);
      expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/agir')).$3, {'quem_': Servidor.zed, 'acao_': 'suspender', 'dias_': 7, 'motivo_': 'spam', 'texto_': ''});
      expect(t.takeException(), isNull);
    });

    testWidgets('aviso novo: conta as pessoas, junta botao e envia ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      Nuvem.i.nivel = 2;
      await tela(t, const NovoAviso(), tam);
      expect(find.text('Enviar a 14 pessoas'), findsOneWidget);
      await t.tap(find.text('Enviar a 14 pessoas')); // sem titulo nao vai
      await passar(t);
      expect(s.pedidos.where((x) => x.$2.endsWith('rpc/mandar_aviso')), isEmpty);
      await t.enterText(find.byType(TextField).first, 'Saiu a 0.11');
      await passar(t);
      await t.tap(find.text('Enviar a 14 pessoas'));
      await passar(t);
      final x = s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/mandar_aviso')).$3! as Map;
      expect((x['titulo_'], x['grupo_'], jsonEncode(x['botoes_'])), ('Saiu a 0.11', 'testador', '[{"t":"Entendi","a":"fechar"}]'));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('a fila de amigos: quem escreveu vem primeiro, e toca-se para conversar', (t) async {
    s.conversas = [
      {'id': 'a', 'usuario': 'davi', 'em': DateTime.now().toIso8601String(), 'novas': 0},
      {'id': 'b', 'usuario': 'luma', 'em': null, 'novas': 0, 'na_app': true},
      {'id': Servidor.nia, 'usuario': 'nia', 'texto': 'Oi', 'em': DateTime.now().toIso8601String(), 'novas': 2},
      {'id': 'c', 'usuario': 'gil', 'texto': 'Oi', 'em': DateTime.now().toIso8601String(), 'novas': 1, 'amigos': false},
    ];
    s.abertas = {Servidor.nia: {'mensagens': const <Object>[], 'amigos': true, 'sao_amigos': true, 'na_app': false, 'vista': null}};
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Casca(), cel);
    expect([for (final c in Nuvem.i.amigos.value) c.usuario], ['nia', 'luma', 'davi']);
    await t.tap(find.text('nia'));
    await passar(t);
    expect(find.text('Agora vocês são amigos'), findsOneWidget);
    await t.tap(find.text('Dizer olá'));
    await passar(t);
    expect((s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/mandar')).$3! as Map)['texto_'], 'Olá!');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('mensagem da moderacao: nao se responde, contesta-se uma vez', (t) async {
    s.recados = [{'id': 'r1', 'tipo': 'removido', 'sobre': 'post', 'motivo': 'spam', 'texto': '', 'trecho': 'Compre já', 'em': DateTime.now().toIso8601String()}];
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const RecadosTela(), cel);
    expect(find.text('A equipe removeu um post seu'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await t.tap(find.text('Contestar'));
    await passar(t);
    await t.enterText(find.byType(TextField), 'Foi engano, o jogo é meu.');
    await t.tap(find.text('Enviar'));
    await passar(t);
    expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/contestar')).$3, {'id_': 'r1', 'texto_': 'Foi engano, o jogo é meu.'});
    expect(t.takeException(), isNull);
  });

  testWidgets('o painel so aparece a equipe, e o perfil mostra os cargos', (t) async {
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    Nuvem.i.moderador.value = 2;
    await tela(t, const Casca(aba: Casca.perfil), cel);
    await t.tap(find.byTooltip('Menu'));
    await passar(t);
    expect(find.text('Painel da equipe'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await tela(t, const PerfilTela('nia'), cel);
    // No perfil so os simbolos; um toque diz o que sao.
    expect(find.text('ADM'), findsNothing);
    await t.tap(find.byType(SimbolosDaPessoa));
    await passar(t);
    expect(find.text('ADM'), findsOneWidget);
    expect(find.text('Moderador'), findsNothing);
    await t.tap(find.text('Ver todos os cargos'));
    await passar(t);
    expect(find.text('Cargos da Veyra'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('Ninho: comprar pergunta, cobra o que se viu e poe logo no perfil ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Ninho(), tam);
      await t.tap(find.text('Molduras'));
      await passar(t);
      await t.tap(find.text('Blocos'));
      await passar(t);
      await t.tap(find.text('Comprar por 300'));
      await passar(t);
      expect(s.pedidos.where((x) => x.$2.endsWith('rpc/comprar')), isEmpty);
      await t.ensureVisible(find.text('Comprar'));
      await t.tap(find.text('Comprar'));
      await passar(t);
      expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/comprar')).$3, {'item_': 'm_blocos', 'preco_': 300});
      expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/usar_item')).$3, {'tipo_': 'moldura', 'item_': 'm_blocos'});
      expect(Nuvem.i.plumas.value, 1774);
      expect(Visuais.i.de('kyan')?.moldura, 'm_blocos');
      expect(find.text('Tirar do perfil'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('Ninho: sem plumas nao se compra, e um pack veste tudo ($nome)', (t) async {
      s.total = 100;
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      Nuvem.i.plumas.value = 100;
      final l = [for (final x in s.loja) Item(x)];
      await tela(t, ItemTela(l.first, outros: l, uso: Visual.nenhum), tam);
      expect(find.text('Faltam 933 plumas.'), findsOneWidget);
      Nuvem.i.plumas.value = 2000;
      await passar(t);
      await t.ensureVisible(find.text('Comprar por 1 033'));
      await t.tap(find.text('Comprar por 1 033'));
      await passar(t);
      await t.ensureVisible(find.text('Comprar'));
      await t.tap(find.text('Comprar'));
      await passar(t);
      expect(s.visual, {'moldura': 'm_lua', 'tema': 't_galaxia', 'efeito': 'e_estrelas'});
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('perfil com tema, moldura e cada efeito ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      for (final e in <Object>[...EfeitoPerfil.daCasa.keys, {'id': 'x', 'modo': 'sobe', 'forma': 'coracao', 'cores': ['#FF7BAC', 'mau'], 'quantos': 9999}, {'modo': 7}, 'nao_existe']) {
        s.visuais = {'nia': {'moldura': 'm_lua', 'tema': 't_doce', 'efeito': e}};
        await tela(t, PerfilTela('nia', key: UniqueKey()), tam);
        expect(find.byType(ComMoldura), findsWidgets, reason: '$e');
        await t.pump(const Duration(seconds: 9));
        expect(t.takeException(), isNull, reason: '$e');
      }
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('o Fundador cria um item limitado, com previa ($nome)', (t) async {
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      Nuvem.i.nivel = 3;
      await tela(t, const CriarItem('efeito', itens: []), tam);
      await t.enterText(find.byType(TextField).first, 'Neve de janeiro');
      await t.ensureVisible(find.text('Floco'));
      await t.tap(find.text('Floco'));
      await passar(t);
      await t.dragUntilVisible(find.text('Vazio: sem limite'), find.byType(ListView).last, const Offset(0, -200));
      await t.enterText(find.byType(TextField).last, '50');
      await passar(t);
      await t.tap(find.text('Criar'));
      await passar(t);
      final x = s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/criar_item')).$3! as Map;
      expect((x['nome_'], x['limite_'], x['a_venda_'], (x['dados_'] as Map)['forma']), ('Neve de janeiro', 50, true, 'floco'));
      expect(x['id_'], matches(RegExp(r'^x_[a-z]{12}$')));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a moldura aparece em qualquer foto da pessoa, com um pedido so', (t) async {
    s
      ..posts = exemplos()
      ..visuais = {'nia': {'moldura': 'm_blocos'}, 'zed': {'moldura': {'id': 'x', 'anel': '#FF0000', 'forma': 'estrela', 'cores': ['#FFFFFF'], 'quantos': 6}}};
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, Column(children: const [Foto('nia', null, tamanho: 20), Foto('nia', null, tamanho: 52), Foto('zed', null, tamanho: 80), Foto('kyan', null)]), cel);
    expect(find.byType(ComMoldura), findsNWidgets(3));
    expect(s.pedidos.where((x) => x.$2.contains('visual')), hasLength(1));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('cada efeito de nome cabe, mexe e diz o nome inteiro a quem ouve', (t) async {
    for (final e in <Object>[...NomeEnfeitado.daCasa.keys, {'modo': 'zzz', 'cores': 3}]) {
      await tela(t, Center(child: SizedBox(width: 120, child: NomeDe('nome_bem_comprido_demais', prova: true, efeito: e, fonte: 'f_pixel', mexe: true, estilo: const TextStyle(fontSize: 26)))), cel);
      await t.pump(const Duration(seconds: 1));
      expect(find.bySemanticsLabel('nome_bem_comprido_demais'), findsOneWidget, reason: '$e');
      expect(t.takeException(), isNull, reason: '$e');
    }
    for (final f in fontesDoNome.keys) {
      expect(File('assets/fontes/nomes/${fontesDoNome[f]!.$1.substring(4)}.ttf').existsSync(), isTrue, reason: f);
      expect(nomesDosItens, contains(f));
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('o selo aparece ao lado do nome, e cada um escolhe o que mostra', (t) async {
    s
      ..visuais = {'nia': const {}, 'zed': const {}}
      ..verificados = {'nia'};
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const PerfilTela('nia'), cel);
    expect(find.byType(SimbolosDaPessoa), findsOneWidget);
    expect(find.text('Verificado'), findsNothing); // no perfil e so o simbolo
    await t.pumpWidget(const SizedBox());
    await tela(t, const Config(parte: 2), cel);
    expect(find.text('Verificado'), findsOneWidget);
    expect(find.text('Nas conversas o cargo da equipe aparece sempre'), findsOneWidget);
    await t.ensureVisible(find.text('Verificado'));
    await t.tap(find.text('Verificado'));
    await passar(t);
    expect(s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/mostrar_cargo')).$3, {'cargo_': 'verificado', 'mostrar_': false});
    expect(t.takeException(), isNull);
  });

  test('cores e receitas estranhas nao passam', () {
    expect(corDe('#12345G'), isNull);
    expect(corDe('red'), isNull);
    expect(EfeitoPerfil.de({'modo': 'x', 'segundos': 900, 'veloz': double.nan})!.segundos, 20);
    expect(TemaPerfil.de({'baixo': '#000000'}), isNull);
    expect(MolduraFeita.de({'quantos': -5})!.quantos, 3);
  });
}
