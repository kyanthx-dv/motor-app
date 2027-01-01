import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/casca.dart';
import 'package:veyra/criar.dart';
import 'package:veyra/desenho.dart';
import 'package:veyra/desenho_nucleo.dart';
import 'package:veyra/desenhos.dart';
import 'package:veyra/main.dart';
import 'package:veyra/nuvem.dart';
import 'package:veyra/prefs.dart';

import 'servidor.dart';

const pc = Size(1440, 900), cel = Size(390, 844);

void main() {
  late Directory pasta;

  setUp(() {
    Servidor().ligar();
    pasta = Directory.systemTemp.createTempSync('veyra');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => pasta.path);
    Desenhos.i.esquecer();
  });
  tearDown(() async => Nuvem.i.sair());

  Future<void> passar(WidgetTester t, [int n = 8]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
      await t.pump(const Duration(milliseconds: 80));
    }
  }

  Future<void> tela(WidgetTester t, Widget w, Size tam) async {
    t.view.physicalSize = tam;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(VeyraApp(inicio: w));
    await passar(t);
  }

  Finder quadro() => find.byKey(const ValueKey('quadro'));
  int pintados(Documento d) => d.cam.px.where((p) => p != 0).length;

  /// O centro de um pixel, na tela.
  Offset em(WidgetTester t, Documento d, int x, int y) {
    final r = t.getRect(quadro());
    final z = [(r.width - 32) / d.l, (r.height - 88) / d.a].reduce((a, b) => a < b ? a : b);
    return r.topLeft + Offset((r.width - d.l * z) / 2 + (x + 0.5) * z, (r.height - d.a * z) / 2 + (y + 0.5) * z);
  }

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('pintar, desfazer, balde e guardar ($nome)', (t) async {
      final d = Documento('Monstro', 16, 16);
      await tela(t, EditorDesenho(d, 'x1'), tam);
      final g = await t.startGesture(em(t, d, 2, 3));
      await g.moveTo(em(t, d, 9, 3));
      await g.up();
      await passar(t);
      expect(pintados(d), 8);
      expect(d.cam.px[3 * 16 + 5], 0xFF8E4EC6);
      await t.tap(find.byTooltip('Desfazer'));
      await passar(t);
      expect(pintados(d), 0);
      await t.tap(find.byTooltip('Refazer'));
      await passar(t);
      expect(pintados(d), 8);
      await t.tap(find.bySemanticsLabel('Balde'));
      await passar(t, 2);
      await t.tapAt(em(t, d, 0, 0));
      await passar(t);
      expect(pintados(d), 256);
      await t.runAsync(() async {
        await t.tap(find.text('Guardar'));
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await passar(t);
      expect(Desenhos.i.lista.single.nome, 'Monstro');
      final o = (await t.runAsync(() => Desenhos.i.abrir('x1')))!;
      expect(o.cam.px, d.cam.px);
      expect(File('${pasta.path}/desenhos/x1.png').lengthSync(), greaterThan(60));
      expect(t.takeException(), isNull);
    });

    testWidgets('todas as ferramentas e menus cabem ($nome)', (t) async {
      final d = Documento('Um nome mesmo muito comprido de desenho', 24, 24);
      for (final letra in [1.0, 1.3]) {
        Prefs.i.letra = letra;
        addTearDown(() => Prefs.i.letra = 1);
        await tela(t, EditorDesenho(d, 'x2', key: ValueKey(letra)), tam);
        for (final f in Ferramenta.values) {
          await t.tap(find.bySemanticsLabel(f.nome).first);
          await passar(t, 2);
          expect(t.takeException(), isNull, reason: '${f.nome} $letra');
        }
        final g = await t.startGesture(em(t, d, 3, 3));
        await g.moveTo(em(t, d, 12, 12));
        await g.up();
        await passar(t, 2);
        expect(d.sel, isNotNull);
        await t.tap(find.byTooltip('Copiar').first);
        await passar(t, 2);
        expect(find.text('Colar'), findsOneWidget);
        if (tam == cel) {
          await t.tap(find.byTooltip('Camadas'));
          await passar(t);
          expect(find.text('Opacidade'), findsOneWidget);
          expect(t.takeException(), isNull);
          await t.tap(find.byTooltip('Fechar'));
          await passar(t);
          await t.tap(find.bySemanticsLabel('Escolher outra cor'));
          await passar(t);
          expect(find.text('Força'), findsOneWidget);
          expect(t.takeException(), isNull);
          await t.tap(find.byTooltip('Fechar'));
          await passar(t);
        }
        await t.tap(find.byTooltip('Mais opções'));
        await passar(t);
        expect(find.text('Guardar como PNG'), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.tapAt(const Offset(5, 400));
        await passar(t);
      }
    });
  }

  for (final (nome, tam) in [('pc', pc), ('celular', cel)]) {
    testWidgets('normal: traco liso, borracha e desfazer ($nome)', (t) async {
      final d = Documento('Liso', 512, 512, suave: true);
      await tela(t, EditorDesenho(d, 'n1'), tam);
      final g = await t.startGesture(em(t, d, 100, 100));
      await g.moveTo(em(t, d, 200, 100));
      await g.moveTo(em(t, d, 400, 100));
      await g.up();
      await passar(t, 12);
      expect(d.cam.px[100 * 512 + 250], 0xFF8E4EC6);
      expect(d.cam.px.any((p) => p >>> 24 > 0 && p >>> 24 < 255), isTrue, reason: 'as bordas sao lisas');
      expect(d.cam.px[300 * 512 + 250], 0);
      await t.tap(find.bySemanticsLabel('Borracha').first);
      await passar(t, 2);
      await t.tapAt(em(t, d, 250, 100));
      await passar(t, 12);
      expect(d.cam.px[100 * 512 + 250], 0);
      expect(d.cam.px[100 * 512 + 150], 0xFF8E4EC6);
      await t.tap(find.byTooltip('Desfazer'));
      await passar(t, 12);
      expect(d.cam.px[100 * 512 + 250], 0xFF8E4EC6);
      await t.runAsync(() async {
        await t.tap(find.text('Guardar'));
        await Future<void>.delayed(const Duration(milliseconds: 1500));
      });
      await passar(t);
      expect(Desenhos.i.lista.single.suave, isTrue);
      final o = (await t.runAsync(() => Desenhos.i.abrir('n1')))!;
      expect(o.suave, isTrue);
      expect(o.cam.px, d.cam.px);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('novo desenho normal: outros tamanhos', (t) async {
    await tela(t, const NovoDesenho(), cel);
    await t.tap(find.text('Normal'));
    await passar(t, 2);
    await t.ensureVisible(find.text('1024 × 1024'));
    await passar(t, 1);
    await t.tap(find.text('1024 × 1024'));
    await passar(t, 2);
    expect(t.takeException(), isNull);
    await t.tap(find.text('Começar a desenhar'));
    await passar(t);
    final e = t.widget<EditorDesenho>(find.byType(EditorDesenho));
    expect([e.doc.l, e.doc.a, e.doc.suave], [1024, 1024, true]);
    expect(t.takeException(), isNull);
  });

  testWidgets('dois dedos aproximam e nao pintam', (t) async {
    final d = Documento('T', 16, 16);
    await tela(t, EditorDesenho(d, 'x3'), cel);
    final a = await t.startGesture(em(t, d, 4, 8), pointer: 1);
    await passar(t, 1);
    final b = await t.startGesture(em(t, d, 10, 8), pointer: 2);
    expect(find.text('2238%'), findsOneWidget);
    await a.moveBy(const Offset(-60, 0));
    await b.moveBy(const Offset(60, 0));
    await a.up();
    await b.moveBy(const Offset(0, 30));
    await b.up();
    await passar(t);
    expect(pintados(d), 0);
    expect(d.podeDesfazer, isFalse);
    expect(find.text('2238%'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('mover a selecao e teclado no PC', (t) async {
    final d = Documento('T', 16, 16);
    d.comecar();
    d.forma(1, 1, 3, 3, 0xFFFF0000, elipse: false, cheia: true);
    d.acabar();
    await tela(t, EditorDesenho(d, 'x4'), pc);
    await t.sendKeyEvent(LogicalKeyboardKey.keyM);
    await passar(t, 2);
    var g = await t.startGesture(em(t, d, 1, 1), kind: PointerDeviceKind.mouse);
    await g.moveTo(em(t, d, 3, 3));
    await g.up();
    await passar(t, 2);
    g = await t.startGesture(em(t, d, 2, 2), kind: PointerDeviceKind.mouse);
    await g.moveTo(em(t, d, 8, 9));
    await g.up();
    await passar(t, 2);
    expect(d.cam.px[8 * 16 + 7], 0xFFFF0000);
    expect(d.cam.px[1 * 16 + 1], 0);
    expect(pintados(d), 9);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await passar(t, 2);
    expect(d.cam.px[1 * 16 + 1], 0xFFFF0000);
    await t.sendKeyEvent(LogicalKeyboardKey.delete);
    await passar(t, 2);
    expect(pintados(d), 0);
    // A escrever o codigo da cor, as letras nao trocam de ferramenta.
    await t.tap(find.byTooltip('Misturar uma cor'));
    await passar(t, 2);
    await t.enterText(find.byType(TextField), 'BEE123');
    await t.sendKeyEvent(LogicalKeyboardKey.keyE);
    await passar(t, 2);
    expect(find.text('Selecionar'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('novo desenho: nome, tamanho e voltar sem pintar nao guarda nada', (t) async {
    await tela(t, const Casca(aba: Casca.criar), cel);
    await t.tap(find.text('Desenho'));
    await passar(t);
    await t.enterText(find.byType(TextField).first, 'Gato');
    FocusManager.instance.primaryFocus?.unfocus();
    await passar(t, 2);
    await t.drag(find.text('Tamanho'), const Offset(0, -300));
    await passar(t, 2);
    await t.tap(find.text('Outro'));
    await passar(t, 2);
    await t.enterText(find.widgetWithText(TextField, 'Largura'), '999');
    await t.tap(find.text('Começar a desenhar'));
    await passar(t, 2);
    expect(find.byType(EditorDesenho), findsNothing);
    expect(find.text('O tamanho vai de 1 a 256.'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Largura'), '20');
    await t.tap(find.text('Começar a desenhar'));
    await passar(t);
    final e = t.widget<EditorDesenho>(find.byType(EditorDesenho));
    expect([e.doc.nome, e.doc.l, e.doc.a], ['Gato', 20, 48]);
    await t.tap(find.byTooltip('Voltar'));
    await passar(t);
    expect(Desenhos.i.lista, isEmpty);
    expect(find.text('Seus desenhos'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('lista estragada refaz-se a partir dos desenhos', (t) async {
    await t.runAsync(() async {
      await Desenhos.i.guardar('d1', Documento('Um', 8, 8, tipo: 'Fundos'));
      File('${pasta.path}/desenhos/lista.json').writeAsStringSync('{estragado');
      Desenhos.i.esquecer();
      await Desenhos.i.carregar();
    });
    expect(Desenhos.i.lista.single.nome, 'Um');
    await tela(t, const MeusDesenhos(), cel);
    expect(find.text('Um'), findsOneWidget);
    await t.tap(find.text('Personagens'));
    await passar(t, 2);
    expect(find.text('Um'), findsNothing);
  });

  testWidgets('uma imagem cabe inteira e ao centro', (t) async {
    await t.runAsync(() async {
      final o = Documento('O', 40, 20);
      o.comecar();
      o.forma(0, 0, 39, 19, 0xFF336699, elipse: false, cheia: true);
      o.acabar();
      final px = await pixelsDe(await pngDe(o), 16, 16);
      expect(px[8 * 16 + 8], 0xFF336699);
      expect(px[0], 0);
      expect(px.where((p) => p != 0), hasLength(16 * 8));
    });
  });
}
