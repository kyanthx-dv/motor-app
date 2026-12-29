import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/abertura.dart';
import 'package:veyra/casca.dart';
import 'package:veyra/entrar.dart';
import 'package:veyra/main.dart';
import 'package:veyra/nuvem.dart';

import 'package:veyra/paisagem.dart';
import 'package:veyra/pecas.dart';
import 'package:veyra/posts.dart';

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

  Future<void> passar(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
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
      expect(find.text('Ainda não há nada por aqui'), findsOneWidget);
      expect(find.textContaining('@nia'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('posts, secoes e curtir ($nome)', (t) async {
      s.posts = exemplos();
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(), tam);
      expect(find.text('De quem você segue'), findsOneWidget);
      expect(find.text('Novidades'), findsOneWidget);
      await t.tap(find.text('Comunidade').first);
      await passar(t);
      expect(find.text('Novo post'), findsOneWidget);
      final p = Posts.i.lista.first;
      await t.tap(find.byIcon(Icons.favorite_border_rounded).hitTestable().first);
      await passar(t);
      expect(p.curti, isTrue);
      expect(p.curtidas, 205);
      expect(s.pedidos.where((x) => x.$1 == 'POST' && x.$2.contains('curtidas')), hasLength(1));
      await t.tap(find.text('Vídeos'));
      await passar(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('perfil ($nome)', (t) async {
      s.posts = exemplos();
      Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
      await tela(t, const Casca(aba: 2), tam);
      expect(find.text('Faço jogos de aventura.'), findsOneWidget);
      await t.tap(find.text('Editar perfil'));
      await passar(t);
      await t.enterText(find.byType(TextField).first, 'Kyan Novo');
      await t.tap(find.text('Guardar'));
      await passar(t);
      final x = s.pedidos.firstWhere((x) => x.$1 == 'PATCH' && x.$2.contains('perfis'));
      expect((x.$3! as Map)['nome'], 'Kyan Novo');
      expect(find.text('Sair da conta'), findsOneWidget);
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
      if (find.text('Ficou ótimo!').evaluate().isEmpty) {
        await t.tap(find.bySemanticsLabel(RegExp('Comentários')).first);
        await passar(t);
      }
      await t.tap(find.text('Responder'));
      await passar(t);
      expect(find.text('Respondendo a @zed'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Obrigado');
      await t.tap(find.text('Enviar'));
      await passar(t);
      final x = s.pedidos.lastWhere((x) => x.$1 == 'POST' && x.$2.contains('comentarios'));
      expect(x.$3, containsPair('pai', 'c1'));
      expect(find.text('Obrigado'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('visitante e convidado a entrar ao curtir', (t) async {
    s.posts = exemplos();
    await tela(t, const Casca(aba: 1), cel);
    await t.tap(find.byIcon(Icons.favorite_border_rounded).hitTestable().first);
    await passar(t);
    expect(find.text('Entre para curtir'), findsOneWidget);
    expect(s.pedidos.where((x) => x.$1 == 'POST'), isEmpty);
  });

  testWidgets('sem internet mostra o motivo e deixa tentar de novo', (t) async {
    s.semInternet = true;
    await tela(t, const Casca(), pc);
    expect(find.text('Sem internet.'), findsOneWidget);
    s.semInternet = false;
    s.posts = exemplos();
    await t.tap(find.text('Tentar de novo'));
    await passar(t);
    expect(find.text('Novidades'), findsOneWidget);
  });

  testWidgets('curtida recusada volta atras', (t) async {
    s.posts = exemplos();
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await tela(t, const Casca(aba: 1), cel);
    s.semInternet = true;
    final p = Posts.i.lista.first;
    await t.tap(find.byIcon(Icons.favorite_border_rounded).hitTestable().first);
    await passar(t);
    expect(p.curti, isFalse);
    expect(p.curtidas, 204);
  });

  testWidgets('abre com os posts guardados, mesmo sem internet', (t) async {
    s.semInternet = true;
    File('${pasta.path}/posts.json').writeAsStringSync(jsonEncode({'de': null, 'posts': exemplos(), 'curti': ['p1'], 'sigo': <String>[], 'fotos': <String, String?>{}}));
    await tela(t, const Casca(), pc);
    expect(find.text('Os gatos agora miam'), findsOneWidget);
    expect(Posts.i.lista.first.curti, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('os posts guardados de outra conta nao aparecem', (t) async {
    s.semInternet = true;
    File('${pasta.path}/posts.json').writeAsStringSync(jsonEncode({'de': Servidor.zed, 'posts': exemplos(), 'curti': <String>[], 'sigo': <String>[], 'fotos': <String, String?>{}}));
    await tela(t, const Casca(), pc);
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
    expect([curto(999), curto(1000), curto(1234), curto(12400), curto(2500000)], ['999', '1 mil', '1,2 mil', '12 mil', '2,5 mi']);
  });
}
