import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/caixas.dart';
import 'package:veyra/casca.dart';
import 'package:veyra/criar.dart';
import 'package:veyra/desenho_nucleo.dart';
import 'package:veyra/desenhos.dart';
import 'package:veyra/editor.dart';
import 'package:veyra/editor_blocos.dart';
import 'package:veyra/editor_cenas.dart';
import 'package:veyra/editor_tela.dart';
import 'package:veyra/frases.dart';
import 'package:veyra/main.dart';
import 'package:veyra/mesa.dart';
import 'package:veyra/momentos.dart';
import 'package:veyra/motor.dart';
import 'package:veyra/nucleo/blocos.dart';
import 'package:veyra/nucleo/modelos_projeto.dart';
import 'package:veyra/nucleo/ui_modelo.dart' show ModeloUi;
import 'package:veyra/nuvem.dart';
import 'package:veyra/pacote.dart';
import 'package:veyra/pecas.dart';
import 'package:veyra/prefs.dart';
import 'package:veyra/projetos.dart';
import 'package:veyra/publicar.dart';
import 'package:veyra/sons.dart';
import 'package:veyra/tema.dart';

import 'servidor.dart';

const cel = Size(390, 844), deitado = Size(844, 390);

/// O editor do celular com o nucleo de verdade (Rust, compilado para Linux no CI).
void main() {
  final nucleo = Platform.environment['EDITOR_NUCLEO'];
  final salta = nucleo == null ? 'sem o nucleo compilado' : null;
  late Directory pasta;

  setUp(() {
    Servidor().ligar();
    Projetos.biblioteca = nucleo;
    Projetos.i.lista = [];
    pasta = Directory.systemTemp.createTempSync('veyra');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => pasta.path);
    Desenhos.i.esquecer();
  });
  tearDown(() async {
    Projetos.biblioteca = null;
    Motor.abrirNoTeste = null;
    await Nuvem.i.sair();
  });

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

  ModeloProjeto modelo(String id) => modelosDeProjeto.firstWhere((m) => m.id == id);
  Future<Mesa> mesa(WidgetTester t, String id, {bool vertical = false}) async {
    final p = (await t.runAsync(() => Projetos.i.criar('Prova', modelo(id), vertical: vertical)))!;
    return Mesa(p);
  }

  Finder mapa() => find.bySemanticsLabel('Mapa do jogo');

  /// Onde esta um ponto do jogo, na tela (enquadrado, como ao abrir).
  Offset em(WidgetTester t, Mesa m, Offset p) {
    final r = t.getRect(mapa()), z = [(r.width - 36) / m.telaW, (r.height - 36) / m.telaH].reduce((a, b) => a < b ? a : b);
    return r.topLeft + Offset((r.width - m.telaW * z) / 2 + p.dx * z, (r.height - m.telaH * z) / 2 + p.dy * z);
  }

  testWidgets('todos os modelos abrem, e o que se junta exporta um jogo valido', (t) async {
    for (final id in ['plataforma', 'cima', 'guarda', 'vazio']) {
      for (final v in [false, if (modelo(id).emPe) true]) {
        final m = await mesa(t, id, vertical: v);
        final erros = <String>[];
        m.aoFalhar = erros.add;
        expect(m.telaH > m.telaW, v, reason: id);
        for (var i = 0; i < m.quadro.n; i++) {
          expect([m.quadro.w(i), m.quadro.h(i)], everyElement(greaterThan(3)), reason: '$id: ${m.nomes[i]} nao se ve');
        }
        int joysticks() => (m.estado['interface'] as List? ?? const []).where((x) => (x as Map)['tipo'] == 'joystick').length;
        final antes = m.quadro.n, tinha = joysticks();
        const tipos = ['jogador', 'inimigo', 'chao', 'coletavel', 'texto', 'luz', 'sensor', 'circulo', 'vazio'];
        for (final (i, x) in tipos.indexed) {
          m.juntar(x, Offset(60.0 + i * 30, 120));
        }
        expect(erros, isEmpty);
        expect(m.quadro.n, antes + tipos.length);
        expect(joysticks(), tinha == 0 ? 1 : tinha, reason: id); // o Guarda-Noturno tem dois: andar e lanterna
        final d = Directory('${pasta.path}/saida');
        m.exportar(d);
        expect(lerJogo(d.path).arquivos.keys, contains('cena.json'));
        // Fica uma copia para o motor a abrir no CI.
        if (Platform.environment['JOGOS'] case final String s) {
          File('$s/$id${v ? '_em_pe' : ''}.motor').writeAsBytesSync(lerJogo(d.path).bytes);
        }
        for (var i = 0; i < tipos.length; i++) {
          m.desfazer();
        }
        expect(m.quadro.n, antes);
        await t.pump(const Duration(seconds: 1));
        m.dispose();
      }
    }
  }, skip: nucleo == null);

  testWidgets('mudar o tamanho leva o corpo atras, sem enterrar no chao', (t) async {
    final m = await mesa(t, 'plataforma'), id = m.quadro.id(m.nomes.indexOf('jogador'));
    m.escolher(id);
    final b = m.comp(id, 'Body')!, y = m.ed.propriedades(id).y;
    double de(String k) => (m.comp(id, 'Body')![k] as num).toDouble();
    m.escala(id, 2 * m.sprites[id]!.escala);
    expect((de('w'), de('h')), ((b['w'] as num) * 2, (b['h'] as num) * 2));
    // A base do corpo fica onde estava.
    expect(m.ed.propriedades(id).y + de('h') / 2, closeTo(y + (b['h'] as num) / 2, 0.01));
    m.desfazer();
    expect((m.comp(id, 'Body')!['h'], m.ed.propriedades(id).y), (b['h'], y));
    // Ao puxar um canto tambem.
    final r = m.caixa(id)!;
    m
      ..comecarGesto()
      ..puxar(true, true, r.bottomRight + Offset(r.width, r.height))
      ..acabarGesto();
    expect(de('w'), closeTo((b['w'] as num) * m.caixa(id)!.width / r.width, 0.1));
    await t.pump(const Duration(seconds: 1));
    m.dispose();
  }, skip: nucleo == null);

  testWidgets('mover, puxar, desfazer e ficar guardado', (t) async {
    final m = await mesa(t, 'vazio');
    m.juntar('chao', const Offset(400, 200));
    m.escolher(null);
    await tela(t, EditorJogo(m), cel);
    await t.tap(find.byTooltip('Ver a tela toda'));
    await passar(t, 2);
    // Tocar escolhe; so depois e que arrastar move.
    await t.tapAt(em(t, m, const Offset(400, 200)));
    await passar(t, 3);
    expect(m.nomeDe(m.sel!), 'chão');
    final r = m.caixa(m.sel)!;
    await t.dragFrom(em(t, m, const Offset(400, 200)), const Offset(0, 40));
    await passar(t, 3);
    final r2 = m.caixa(m.sel)!;
    expect(r2.top, greaterThan(r.top + 40));
    expect(r2.size, r.size);
    expect(r2.top % 8, 0); // preso a grade
    // O corpo cresce com o desenho.
    m
      ..comecarGesto()
      ..puxar(true, true, r2.bottomRight + const Offset(80, 16))
      ..acabarGesto();
    final r3 = m.caixa(m.sel)!;
    expect(r3.topLeft, r2.topLeft);
    expect((r3.width - r2.width, r3.height - r2.height), (80, 16));
    expect(m.comp(m.sel!, 'Body')!['w'], r3.width);
    await t.pump();
    await t.tap(find.byTooltip('Desfazer'));
    await passar(t, 3);
    expect(m.caixa(m.sel), r2);
    expect(m.comp(m.sel!, 'Body')!['w'], r2.width);
    await t.pump(const Duration(seconds: 1)); // guarda sozinho
    expect(m.ed.alterado, isFalse);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    final p = m.projeto;
    m.dispose();
    final outra = Mesa(p);
    expect(outra.caixa(outra.quadro.id(0)), r2);
    outra.dispose();
  }, skip: nucleo == null);

  testWidgets('dois dedos aproximam sem mexer no objeto', (t) async {
    final m = await mesa(t, 'vazio');
    m.juntar('inimigo', const Offset(400, 225));
    await tela(t, EditorJogo(m), cel);
    final r = m.caixa(m.sel), meio = t.getCenter(mapa());
    final a = await t.startGesture(meio - const Offset(60, 120)), b = await t.startGesture(meio + const Offset(60, 120));
    await a.moveBy(const Offset(-40, -60));
    await b.moveBy(const Offset(40, 60));
    await a.moveBy(const Offset(-10, -10));
    await a.up();
    await b.up();
    await passar(t, 3);
    expect(m.caixa(m.sel), r);
    expect(find.text('44%'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(const SizedBox());
    m.dispose();
  }, skip: nucleo == null);

  for (final (nome, tam) in [('celular', cel), ('deitado', deitado)]) {
    testWidgets('ajustes de cada objeto cabem e funcionam ($nome)', (t) async {
      final m = await mesa(t, 'plataforma');
      await tela(t, EditorJogo(m), tam);
      for (final x in ['jogador', 'texto', 'luz', 'chao']) {
        m.juntar(x, const Offset(300, 200));
        await passar(t, 2);
        await t.tap(find.byTooltip('Ajustes do objeto'));
        await passar(t, 3);
        for (final a in ['Aparência', 'O que faz', 'Corpo']) {
          await t.ensureVisible(find.text(a));
          await passar(t, 2);
          await t.tap(find.text(a));
          await passar(t, 2);
          expect(t.takeException(), isNull, reason: '$x, $a');
        }
        await t.tap(find.byTooltip('Fechar'));
        await passar(t, 2);
      }
      await t.tap(find.byTooltip('Ajustes do objeto'));
      await passar(t, 2);
      await t.ensureVisible(find.widgetWithText(TextField, '400'));
      await passar(t, 2);
      await t.enterText(find.widgetWithText(TextField, '400'), '160');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await passar(t, 3);
      expect(m.caixa(m.sel)!.width, 160);
      expect(m.comp(m.sel!, 'Body')!['w'], 160);
      // As caixas lembram-se de como ficaram, de objeto para objeto.
      final corpo = find.byWidgetPredicate((w) => w is SimNao && w.nome == 'Tem corpo');
      if (corpo.evaluate().isEmpty) {
        await t.ensureVisible(find.text('Corpo'));
        await passar(t, 2);
        await t.tap(find.text('Corpo'));
        await passar(t, 2);
      }
      await t.ensureVisible(corpo);
      await passar(t, 2);
      await t.tap(corpo);
      await passar(t, 2);
      expect(m.comp(m.sel!, 'Body'), isNull);
      // Voltar fecha primeiro os ajustes.
      await t.binding.handlePopRoute();
      await passar(t, 2);
      expect(find.byTooltip('Ajustes do objeto'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 1));
      await t.pumpWidget(const SizedBox());
      m.dispose();
    }, skip: nucleo == null);
  }

  for (final (nome, tam) in [('celular', cel), ('deitado', deitado)]) {
    testWidgets('puxar um painel muda o tamanho, fica guardado e dois toques desfazem ($nome)', (t) async {
      final m = await mesa(t, 'plataforma'), lado = tam.width > tam.height, chave = lado ? 'ajustes_lado' : 'ajustes';
      Prefs.i.paineis = {};
      m.juntar('chao', const Offset(300, 200));
      await tela(t, EditorJogo(m), tam);
      double medida() => lado ? t.getSize(find.byType(Puxavel)).width : t.getSize(find.byType(Puxavel)).height;
      Future<void> abrir() async {
        await t.tap(find.byTooltip('Ajustes do objeto'));
        await passar(t, 2);
      }

      await abrir();
      final antes = medida(), pega = find.byKey(ValueKey('pega-$chave'));
      await t.drag(pega, lado ? const Offset(60, 0) : const Offset(0, 160));
      await passar(t, 2);
      final menor = medida();
      expect(menor, lessThan(antes - 20));
      // Muito para baixo, para no minimo; o painel continua a caber.
      await t.drag(pega, lado ? const Offset(700, 0) : const Offset(0, 900));
      await passar(t, 2);
      expect(medida(), greaterThan(160));
      expect(t.takeException(), isNull);
      final ficou = medida();
      await t.tap(find.byTooltip('Fechar'));
      await passar(t, 2);
      await abrir();
      expect(medida(), closeTo(ficou, 1));
      expect(Prefs.i.paineis[chave], isNotNull);
      await t.tap(pega);
      await t.pump(const Duration(milliseconds: 80));
      await t.tap(pega);
      await passar(t, 3);
      expect(medida(), closeTo(antes, 1));
      await t.pump(const Duration(seconds: 1));
      await t.pumpWidget(const SizedBox());
      m.dispose();
    }, skip: nucleo == null);
  }

  testWidgets('opcoes do editor: formato, cores, cada cor e sons', (t) async {
    final m = await mesa(t, 'plataforma'), p = Prefs.i;
    addTearDown(() => p
      ..formatoBlocos = 'padrao'
      ..coresBlocos = 'veyra'
      ..corDeCada = {}
      ..sonsEditor = true);
    await tela(t, EditorJogo(m), cel);
    await t.tap(find.byTooltip('Opções do editor'));
    await passar(t, 8);
    await t.tap(find.text('Aparência'));
    await passar(t, 8);
    for (final f in CoresDosBlocos.formatos.entries) {
      for (final c in CoresDosBlocos.temas.entries) {
        await t.ensureVisible(find.text(f.value).last);
        await t.tap(find.text(f.value).last);
        await passar(t, 1);
        await t.ensureVisible(find.text(c.value.$1).last);
        await t.tap(find.text(c.value.$1).last);
        await passar(t, 1);
        expect((p.formatoBlocos, p.coresBlocos), (f.key, c.key));
        expect(t.takeException(), isNull);
      }
    }
    await t.ensureVisible(find.text('Escolher cada cor'));
    await t.tap(find.text('Escolher cada cor'));
    await passar(t);
    await t.tap(find.text('Mover').last);
    await passar(t);
    await t.tap(find.bySemanticsLabel('Cor 5').last);
    await passar(t);
    expect(p.coresBlocos, 'minhas');
    expect(CoresDosBlocos.atual.categoria('mover'), const Color(0xFFE05C50));
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(const SizedBox());
    m.dispose();
  }, skip: nucleo == null);

  test('a letra le-se em cima dos blocos em todos os temas e formatos', () {
    for (final f in CoresDosBlocos.formatos.keys) {
      for (final k in CoresDosBlocos.temas.keys) {
        final j = CoresDosBlocos(f, k);
        for (final c in categorias.keys) {
          final cor = j.categoria(c), a = j.corpo(cor).computeLuminance(), b = j.letra(cor).computeLuminance();
          final contraste = ((a > b ? a : b) + 0.05) / ((a > b ? b : a) + 0.05);
          expect(contraste, greaterThan(3), reason: '$f, $k, $c');
        }
      }
    }
  });

  testWidgets('do Criar ao teste: novo jogo, juntar um desenho, testar, sair e continuar', (t) async {
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    await t.runAsync(() async {
      final d = Documento('Gato', 16, 16, tipo: 'Personagens');
      d.cam.px.fillRange(0, 256, 0xFFFF0000);
      await Desenhos.i.guardar('d1', d);
    });
    final abertos = <(String, String)>[];
    Motor.abrirNoTeste = (a, n, _) async => abertos.add((a, n));
    await tela(t, const Casca(aba: Casca.criar), cel);
    await t.tap(find.text('Jogo'));
    await passar(t);
    await t.enterText(find.byType(TextField), 'Ilha');
    await t.tap(find.text('RPG'));
    await passar(t, 2);
    await t.tap(find.text('Criar').last);
    await passar(t, 14);
    expect(find.byType(EditorJogo), findsOneWidget);
    expect(Cores.tema, Tema.escuro);
    await t.tap(find.byTooltip('Juntar'));
    await passar(t);
    await t.tap(find.text('Meus desenhos'));
    await passar(t);
    await t.tap(find.text('Gato').last);
    await passar(t, 12);
    final m = t.widget<EditorJogo>(find.byType(EditorJogo)).mesa;
    expect(m.nomeDe(m.sel!), 'Gato');
    expect(m.caixa(m.sel)!.size, const Size(48, 48)); // 16 x 16, tres vezes maior
    await t.tap(find.text('Testar'));
    await passar(t, 24);
    expect(abertos.single.$2, 'Ilha');
    final b = File(abertos.single.$1).readAsBytesSync();
    expect(utf8.decode(abrirPacote(b)['cena.json']!), contains('Gato'));
    expect(t.takeException(), isNull);
    await t.tap(find.byTooltip('Sair do editor'));
    await passar(t, 16);
    expect(find.byType(EditorJogo), findsNothing);
    expect(Cores.tema, Prefs.i.tema);
    expect(find.text('Continuar a criar'), findsOneWidget);
    expect(find.text('Ilha'), findsOneWidget);
    expect(Projetos.i.lista.single.capa.existsSync(), isTrue);
    await t.tap(find.byWidgetPredicate((w) => w is Toque && w.nome == 'Continuar Ilha'));
    await passar(t, 12);
    expect(t.widget<EditorJogo>(find.byType(EditorJogo)).mesa.nomes, contains('Gato'));
    await t.tap(find.byTooltip('Sair do editor'));
    await passar(t, 16);
    await t.tap(find.byTooltip('Opções de Ilha'));
    await passar(t);
    await t.tap(find.text('Apagar'));
    await passar(t);
    await t.tap(find.text('Apagar').last);
    await passar(t);
    expect(find.text('Ilha'), findsNothing);
    expect(Directory('${pasta.path}/projetos').listSync(), isEmpty);
    expect(t.takeException(), isNull);
  }, skip: nucleo == null);

  /// Segura e leva: e assim que se arrasta um bloco ou uma pilula.
  Future<void> levar(WidgetTester t, Offset de, Offset para) async {
    final g = await t.startGesture(de);
    await t.pump(const Duration(milliseconds: 260));
    for (var i = 1; i <= 8; i++) {
      await g.moveTo(Offset.lerp(de, para, i / 8)!);
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await passar(t, 3);
  }

  for (final (nome, tam) in [('celular', cel), ('deitado', deitado)]) {
    testWidgets('blocos: marcar momentos, tocar, arrastar blocos e pilulas, apagar e desfazer ($nome)', (t) async {
      final m = await mesa(t, 'vazio');
      m.juntar('inimigo', const Offset(400, 225));
      final id = m.sel!;
      await tela(t, EditorJogo(m), tam);
      await t.tap(find.byTooltip('Blocos do objeto'));
      await passar(t);
      // Nenhum momento ainda: pergunta primeiro quando.
      expect(find.text('Quando inimigo…'), findsOneWidget);
      await t.tap(find.text('for criado'));
      await passar(t, 3);
      await t.ensureVisible(find.text('Abrir os blocos'));
      await passar(t, 2);
      await t.tap(find.text('Abrir os blocos'));
      await passar(t, 12);
      final r = t.widget<EditorBlocos>(find.byType(EditorBlocos)).r;
      List<Object?> corpo() => [for (final b in r.atual!['corpo'] as List) (b as Map)['t']];
      Finder gaveta(String x) => find.byKey(ValueKey('gaveta-$x'));
      Future<void> categoria(String n) async {
        final f = find.byWidgetPredicate((w) => w is Toque && w.nome == n);
        await t.ensureVisible(f);
        await passar(t, 2);
        await t.tap(f);
        await passar(t, 2);
      }

      Sons.ouvidos = [];
      addTearDown(() => Sons.ouvidos = null);
      // Tocar junta no fim.
      await t.ensureVisible(gaveta('controle'));
      await passar(t, 2);
      await t.tap(gaveta('controle'));
      await passar(t, 3);
      expect(corpo(), ['controle']);
      // Arrastar: solta-se por cima do primeiro.
      await categoria('Tempo');
      final chapeu = t.getRect(find.textContaining('for criado').hitTestable().first);
      await levar(t, t.getTopLeft(gaveta('esperar')) + const Offset(14, 14), Offset(chapeu.left - 10, chapeu.bottom + 24));
      expect(corpo(), ['esperar', 'controle']);
      // Uma pilula vai para o encaixe que a aceita.
      await categoria('Valores');
      await t.ensureVisible(find.text('sorteio'));
      await passar(t, 2);
      await levar(t, t.getCenter(find.text('sorteio')), t.getCenter(find.text('1').hitTestable().first));
      final espera = (r.atual!['corpo'] as List).first as Map;
      expect((espera['s'] as Map)['v'], 'sorteio');
      // Levar para baixo apaga; Desfazer traz de volta.
      await levar(t, t.getCenter(find.text('andar com o controle a').hitTestable().first), Offset(tam.width - 40, tam.height - 30));
      expect(corpo(), ['esperar']);
      expect(Sons.ouvidos, [Som.encaixar, Som.pegar, Som.encaixar, Som.pegar, Som.pilula, Som.pegar, Som.apagar]);
      Prefs.i.sonsEditor = false;
      Sons.tocar(Som.apagar);
      expect(Sons.ouvidos, hasLength(7));
      Prefs.i.sonsEditor = true;
      await t.tap(find.byTooltip('Desfazer'));
      await passar(t, 3);
      expect(corpo(), ['esperar', 'controle']);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byTooltip('Voltar ao mapa'));
      await passar(t, 14);
      expect(m.comp(id, 'Script')!['arquivo'], 'scripts/inimigo.luau');
      final guardado = lerBlocos(m.ed.lerScript('inimigo.luau'))!;
      expect([for (final b in guardado.single['corpo'] as List) (b as Map)['t']], ['esperar', 'controle']);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      m.dispose();
    }, skip: nucleo == null);
  }

  testWidgets('mesa livre: soltar no vazio, levar o grupo, zoom, arrumar e desfazer', (t) async {
    final m = await mesa(t, 'vazio');
    m.juntar('inimigo', const Offset(400, 225));
    final r = Roteiro(m, m.sel)
      ..marcar('comecar', true)
      ..marcar('quadro', true);
    r.mudar(() => (r.de('comecar').single['corpo'] as List).addAll([novoBloco('esperar'), novoBloco('destruir')]));
    r.ver(r.de('comecar').single);
    await tela(t, EditorBlocos(r), cel);
    Finder texto(String x) => find.textContaining(x).hitTestable();
    List<Object?> corpo(Bloco g) => [for (final b in g['corpo'] as List) (b as Map)['t']];
    String zoom() => t.widget<Text>(find.textContaining(RegExp(r'^\d+%$'))).data!;
    // Os dois momentos ja tem lugar, sem se taparem.
    expect([for (final g in r.naMesa) lugarDe(g)], everyElement(isNotNull));
    expect(lugarDe(r.raizes[0]), isNot(lugarDe(r.raizes[1])));
    // No vazio o bloco fica solto: guarda-se, mas nao vai para o jogo.
    expect(gerarLua(r.raizes).texto, contains('destruir'));
    final d = t.getRect(texto('destruir').first);
    await levar(t, d.topLeft + const Offset(4, 4), const Offset(90, 430));
    expect(corpo(r.de('comecar').single), ['esperar']);
    expect(corpo(r.raizes.last), ['destruir']);
    expect(solto(r.raizes.last), isTrue);
    expect(gerarLua(r.raizes).texto, isNot(contains('destruir')));
    r.gravar();
    expect(lerBlocos(m.ed.lerScript(r.arquivo!))!.where(solto), hasLength(1));
    // Levar o grupo solto por cima de um momento junta-o todo.
    final esperar = t.getRect(texto('esperar').first);
    await levar(t, t.getCenter(texto('Solto:').first), Offset(t.getCenter(texto('Solto:').first).dx, esperar.bottom + 14));
    expect(corpo(r.de('comecar').single), ['esperar', 'destruir']);
    expect(r.raizes.where(solto), isEmpty);
    await t.tap(find.byTooltip('Desfazer'));
    await passar(t, 3);
    expect(r.raizes.where(solto), hasLength(1));
    // O momento inteiro anda com o dedo e fica onde se larga.
    final antes = lugarDe(r.de('comecar').single)!, chapeu = t.getCenter(texto('for criado').first);
    await levar(t, chapeu, chapeu + const Offset(66, 33));
    expect(lugarDe(r.de('comecar').single)! - antes, const Offset(66, 33));
    // Dois dedos.
    final a = await t.startGesture(const Offset(120, 300), pointer: 21), b = await t.startGesture(const Offset(280, 420), pointer: 22);
    for (var i = 1; i <= 8; i++) {
      await a.moveBy(const Offset(7, 5));
      await b.moveBy(const Offset(-7, -5));
      await t.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await b.up();
    await passar(t, 12);
    expect(zoom(), isNot('100%'));
    // De longe, um bloco continua a encaixar onde se ve.
    await levar(t, t.getRect(texto('destruir').first).topLeft + const Offset(3, 3), t.getRect(texto('esperar').first).bottomLeft + const Offset(-6, 14));
    expect(corpo(r.de('comecar').single), ['esperar', 'destruir']);
    await t.tap(find.byTooltip('Ver tudo'));
    await passar(t, 6);
    expect(texto('O tempo todo'), findsWidgets);
    await t.tap(find.byTooltip('Arrumar os blocos'));
    await passar(t, 8);
    expect(lugarDe(r.de('comecar').single), Offset.zero);
    await t.tap(find.byTooltip('Voltar a 100%'));
    await passar(t, 2);
    expect(zoom(), '100%');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    r.dispose();
    await t.pump(const Duration(seconds: 1));
    m.dispose();
  }, skip: nucleo == null);

  testWidgets('tela do jogo: juntar de tudo, mover, mudar, telas com nome e sons, e o jogo abre', (t) async {
    final m = await mesa(t, 'vazio');
    await tela(t, EditorTela(m), cel);
    Finder junta(String n) => find.byWidgetPredicate((w) => w is Toque && w.nome == 'Juntar $n');
    Future<void> por(String n) async {
      await t.scrollUntilVisible(junta(n), 90, scrollable: find.byType(Scrollable).last);
      await t.ensureVisible(junta(n));
      await passar(t, 2);
      await t.tap(junta(n));
      await passar(t, 4);
    }

    Future<void> fechar() async {
      await t.tap(find.byTooltip('Fechar').last);
      await passar(t, 3);
    }

    List<Map> ui() => [for (final e in m.estado['interface'] as List? ?? const []) e as Map];
    await por('Botão');
    expect(ui().single['ancora'], 'base_dir');
    // O texto do botao.
    await t.tap(find.text('Botão').hitTestable().last);
    await passar(t, 5);
    await t.enterText(find.byType(TextField).hitTestable().last, 'Pular');
    await t.tap(find.text('Certo'));
    await passar(t, 5);
    expect(ModeloUi.textoDe(ui().single.cast())!['texto'], 'Pular');
    // O que faz ao tocar.
    await t.ensureVisible(find.text('Só o que os blocos mandarem'));
    await passar(t, 2);
    await t.tap(find.text('Só o que os blocos mandarem'));
    await passar(t, 5);
    await t.tap(find.text('Pausar o jogo'));
    await passar(t, 5);
    expect('${m.estado['regras']}', contains('pausar'));
    // Levar para o outro canto: fica preso a esse.
    final quadro = t.getRect(find.bySemanticsLabel('Tela do jogo'));
    final z = (quadro.width - 32) / 1000, botao = Offset(quadro.left + 16 + (1000 - 105) * z, quadro.center.dy + (225 - 55) * z);
    await t.dragFrom(botao, Offset(-700 * z, 0));
    await passar(t, 4);
    expect(ui().single['ancora'], 'base_esq');
    await t.tap(find.byTooltip('Desfazer'));
    await passar(t, 3);
    expect(ui().single['ancora'], 'base_dir');
    await fechar();
    for (final n in ['Texto', 'Barra', 'Joystick', 'Analógico', 'Interruptor', 'Deslizante', 'Painel']) {
      await por(n);
      expect(t.takeException(), isNull, reason: n);
      await fechar();
    }
    expect(ui(), hasLength(8));
    // Uma tela com nome.
    await t.tap(find.byWidgetPredicate((w) => w is Toque && w.nome == 'Trocar de tela'));
    await passar(t, 5);
    await t.tap(find.text('Nova tela'));
    await passar(t, 5);
    await t.enterText(find.byType(TextField).hitTestable().last, 'Fim do jogo');
    await t.tap(find.text('Certo'));
    await passar(t, 8);
    expect((m.estado['interfaces'] as Map).keys, ['fim_do_jogo']);
    await por('Botão');
    expect(((m.estado['interfaces'] as Map)['fim_do_jogo'] as Map)['elementos'], hasLength(1));
    // Um som pronto.
    final som = await t.runAsync(() async {
      final f = File('${pasta.path}/moeda.wav');
      return f.writeAsBytes(File('assets/jogo_sons/moeda.wav').readAsBytesSync());
    });
    expect([m.porSom(som!), m.porSom(som)], ['moeda', 'moeda_2']);
    m.tirarSom('moeda_2');
    expect(m.porSom(som), 'moeda_2'); // tirado, pode voltar
    m.tirarSom('moeda_2');
    expect(m.sons, {'moeda': 'sons/moeda.wav'});
    expect(t.takeException(), isNull);
    final d = Directory('${pasta.path}/saida');
    m.exportarJogo(d);
    if (Platform.environment['JOGOS'] case final String s) File('$s/tela.motor').writeAsBytesSync(lerJogo(d.path).bytes);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    m.dispose();
  }, skip: nucleo == null);

  testWidgets('trocar de visto de cima para de lado muda tambem o jogador, e volta', (t) async {
    final m = await mesa(t, 'vazio');
    if (m.plataforma) m.comoSeJoga(false);
    m.juntar('jogador', const Offset(200, 100));
    final j = m.sel!;
    m.fazer(() => m.definir(j, 'Body', {...m.comp(j, 'Body')!, 'w': 20}));
    expect(m.comp(j, 'Body')!['amortecimento'], 12);
    expect(m.comoSeJoga(true), isTrue);
    expect(m.plataforma, isTrue);
    expect(m.comp(j, 'Body')!.containsKey('amortecimento'), isFalse);
    expect(m.comp(j, 'Body')!['w'], 20);
    expect(m.comp(j, 'Controller'), isNull);
    expect(m.comp(j, 'Script'), isNotNull);
    expect('${m.estado['interface']}', contains('pular'));
    m.juntar('chao', const Offset(200, 420));
    final d = Directory('${pasta.path}/saida_queda');
    m.exportarJogo(d);
    if (Platform.environment['JOGOS'] case final String s) File('$s/queda.motor').writeAsBytesSync(lerJogo(d.path).bytes);
    expect(m.comoSeJoga(false), isTrue);
    expect(m.comp(j, 'Controller'), isNotNull);
    expect(m.comp(j, 'Script'), isNull);
    expect('${m.estado['interface']}', isNot(contains('pular')));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    m.dispose();
  }, skip: nucleo == null);

  testWidgets('modelos: guardar, por outra vez, e atualizar sem estragar o que se ajustou', (t) async {
    final m = await mesa(t, 'vazio');
    m.juntar('inimigo', const Offset(200, 200));
    final a = m.sel!;
    expect(m.modeloDe(a), isNull);
    expect(m.novoModelo(a, 'Lobo'), isTrue);
    expect(m.modeloDe(a), 'Lobo');
    m.porModelo('Lobo', const Offset(300, 200));
    final b = m.sel!;
    m.porModelo('Lobo', const Offset(400, 200));
    final c = m.sel!;
    // Um foi ajustado a mao: mais rapido e maior.
    m.fazer(() {
      m.ed.nome(b, 'chefe');
      m.ed.tamanho(b, 90, 90);
      m.definir(b, 'Brilho', {'cor': [255, 0, 0]});
    });
    final ondeB = m.caixa(b)!.center;
    m.fazer(() {
      m.ed.cor(a, 10, 20, 30);
      m.ed.tamanho(a, 60, 60);
    });
    expect(m.copiasDoModelo('Lobo', a), 2);
    // So o modelo: as copias nao mudam.
    expect(m.atualizarModelo(a, 'Lobo'), isTrue);
    expect(m.caixa(c)!.width, isNot(60));
    m.fazer(() => m.ed.tamanho(a, 70, 70));
    // A copia c ficou para tras, mas ninguem a ajustou: tem de acompanhar o modelo.
    m.porModelo('Lobo', const Offset(500, 200));
    final d = m.sel!;
    expect(m.caixa(d)!.width, 60);
    expect(m.atualizarModelo(a, 'Lobo', todos: true), isTrue);
    expect(m.caixa(d)!.width, 70);
    expect(m.caixa(c)!.width, 70);
    expect(m.caixa(b)!.width, 90);
    expect(m.caixa(b)!.center, ondeB);
    expect(m.nomeDe(b), 'chefe');
    expect(m.comp(b, 'Brilho'), isNotNull);
    m.desfazer();
    expect(m.caixa(d)!.width, 60);
    expect(m.comoOModelo(b, 'Lobo'), isTrue);
    expect(m.caixa(b)!.width, 70);
    expect(m.nomeDe(b), 'chefe');
    expect(m.comp(b, 'Brilho'), isNull);
    expect(m.modeloDe(c), 'Lobo');
    final d1 = Directory('${pasta.path}/saida_modelos');
    m.atualizarModelo(a, 'Lobo'); // as copias levam a marca com a base: o motor tem de as aceitar
    m.exportarJogo(d1);
    if (Platform.environment['JOGOS'] case final String s) File('$s/modelos.motor').writeAsBytesSync(lerJogo(d1.path).bytes);
    // Pela tela: esta no + e o painel diz de onde veio.
    await tela(t, EditorJogo(m), cel);
    await t.tap(find.byWidgetPredicate((w) => w is Toque && w.nome == 'Juntar').first);
    await passar(t, 5);
    expect(find.text('Meus modelos'), findsOneWidget);
    final n = m.quadro.n;
    await t.tap(find.text('Lobo'));
    await passar(t, 5);
    expect(m.quadro.n, n + 1);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    m.dispose();
  }, skip: nucleo == null);

  testWidgets('escolher varios: segurar, laco, mover juntos, duplicar e apagar', (t) async {
    final m = await mesa(t, 'vazio');
    for (final x in [160.0, 260.0, 360.0]) {
      m.juntar('coletavel', Offset(x, 200));
    }
    final ids = [for (var i = 0; i < m.quadro.n; i++) m.quadro.id(i)];
    m.escolher(null);
    await tela(t, EditorJogo(m), cel);
    await t.tap(find.byTooltip('Ver a tela toda'));
    await passar(t, 2);
    await t.longPressAt(em(t, m, const Offset(160, 200)));
    await passar(t, 2);
    expect(m.varios, {ids[0]});
    await t.tapAt(em(t, m, const Offset(260, 200)));
    await passar(t, 2);
    expect(find.text('2 escolhidos'), findsOneWidget);
    // Os dois andam o mesmo; o outro fica.
    final antes = {for (final id in ids) id: m.caixa(id)!.topLeft};
    await t.dragFrom(em(t, m, const Offset(160, 200)), em(t, m, const Offset(160, 280)) - em(t, m, const Offset(160, 200)));
    await passar(t, 3);
    final foi = m.caixa(ids[0])!.topLeft - antes[ids[0]]!;
    expect(foi.dy, greaterThan(30));
    expect(m.caixa(ids[1])!.topLeft - antes[ids[1]]!, foi);
    expect(m.caixa(ids[2])!.topLeft, antes[ids[2]]);
    await t.tap(find.byTooltip('Desfazer'));
    await passar(t, 2);
    expect(m.caixa(ids[0])!.topLeft, antes[ids[0]]);
    await t.tap(find.text('Todos iguais'));
    await passar(t, 2);
    expect(m.varios, ids.toSet());
    await t.tap(find.byTooltip('Duplicar todos'));
    await passar(t, 2);
    expect(m.quadro.n, 6);
    expect(m.varios, hasLength(3));
    await t.tap(find.byTooltip('Apagar todos'));
    await passar(t, 2);
    expect(m.quadro.n, 3);
    // O laco apanha os que toca.
    await t.longPressAt(em(t, m, const Offset(360, 200)));
    await t.dragFrom(em(t, m, const Offset(110, 120)), em(t, m, const Offset(290, 300)) - em(t, m, const Offset(110, 120)));
    await passar(t, 2);
    expect(m.varios, ids.toSet());
    await passar(t, 70); // o aviso de ha pouco tapa a barra
    await t.tap(find.byTooltip('Deixar de escolher vários'));
    await passar(t, 2);
    expect(m.varios, isEmpty);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    m.dispose();
  }, skip: nucleo == null);

  testWidgets('publicar do editor: a ficha vem preenchida e a segunda vez e uma versao nova', (t) async {
    final s = Servidor()..ligar();
    Motor.conferirNoTeste = (_) async => Conferido({'ok': true, 'orientacao': 'horizontal'});
    Nuvem.midiaNoTeste = (f) => 'https://x/${f.uri.pathSegments.last}';
    addTearDown(() {
      Motor.conferirNoTeste = null;
      Nuvem.midiaNoTeste = null;
    });
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    final m = await mesa(t, 'plataforma');
    await tela(t, EditorJogo(m), cel);
    await t.tap(find.text('Publicar'));
    await passar(t, 30);
    final tela1 = t.widget<Publicar>(find.byType(Publicar));
    expect(tela1.jogo, isNull);
    expect(tela1.capa!.existsSync(), isTrue);
    expect(find.text('Prova'), findsWidgets);
    expect(find.text('Procurar'), findsNothing);
    // Sair a meio guarda o que se escreveu no projeto.
    await t.enterText(find.widgetWithText(TextField, 'Prova'), 'Prova 2');
    await t.tap(find.byTooltip('Voltar').hitTestable().first);
    await passar(t, 10);
    expect(m.projeto.ficha['nome'], 'Prova 2');
    expect(m.projeto.ficha['capa'], isNull);
    // Publicar mesmo: envia o arquivo e a capa, e o projeto fica ligado ao jogo.
    await t.tap(find.text('Publicar'));
    await passar(t, 30);
    expect(find.text('Prova 2'), findsWidgets);
    await t.tap(find.text('Continuar'));
    await passar(t);
    await t.scrollUntilVisible(find.textContaining('Fui eu que fiz este jogo'), 200, scrollable: find.byType(Scrollable).hitTestable().first);
    await t.tap(find.textContaining('Fui eu que fiz este jogo'));
    await passar(t, 3);
    await t.tap(find.widgetWithText(Botao, 'Publicar'));
    for (var i = 0; i < 12 && m.projeto.jogo == null; i++) {
      await passar(t);
    }
    final p = s.pedidos.singleWhere((x) => x.$2.endsWith('rpc/publicar_jogo')).$3! as Map;
    expect((p['id_'], p['titulo_'], p['orientacao_']), (null, 'Prova 2', 'horizontal'));
    expect(m.projeto.jogo, Servidor.eu); // o servidor dos testes responde sempre este id
    await t.runAsync(() => Projetos.i.carregar());
    expect(Projetos.i.lista.single.jogo, Servidor.eu);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    m.dispose();
  }, skip: nucleo == null);

  test('sons: a nota sobe ao encaixar seguido e recomeca depois de uma pausa', () {
    final t0 = DateTime(2031);
    expect([for (var i = 0; i < 9; i++) Sons.nota(t0.add(Duration(seconds: i)))], [1, 2, 3, 4, 5, 4, 3, 2, 1]);
    expect(Sons.nota(t0.add(const Duration(minutes: 1))), 1);
  });

  testWidgets('cada categoria de blocos abre, nos dois modos, e cada bloco entra', (t) async {
    final m = await mesa(t, 'vazio');
    m.juntar('inimigo', const Offset(400, 225));
    for (final id in [m.sel, null]) {
      final r = Roteiro(m, id)..outro('comecar');
      Prefs.i.blocosTodos = true;
      await tela(t, EditorBlocos(r), cel);
      for (final d in definicoes.entries) {
        if (d.value.evento) continue;
        r.mudar(() => (r.atual!['corpo'] as List)
          ..clear()
          ..add({...novoBloco(d.key), for (final x in d.value.extras.entries) x.key: copiarJson(x.value.$2.padrao)}));
        await t.pump();
        expect(t.takeException(), isNull, reason: '${d.key}, ${id == null ? 'cena' : 'objeto'}');
      }
      for (final c in Cabe.values) {
        for (final p in pilulasFixas(c)) {
          if (c == Cabe.objeto || c == Cabe.lista) continue;
          r.mudar(() => (r.atual!['corpo'] as List)
            ..clear()
            ..add({...novoBloco('escrever'), 'v': copiarJson(p.$3)}));
          await t.pump();
          expect(t.takeException(), isNull, reason: p.$1);
        }
      }
      for (final b in t.widgetList<Toque>(find.byType(Toque)).where((w) => w.raio == 21).toList()) {
        b.aoTocar!();
        await t.pump();
        expect(t.takeException(), isNull, reason: b.nome);
      }
      await t.pumpWidget(const SizedBox());
      r.dispose();
      await t.pump(const Duration(seconds: 1));
    }
    Prefs.i.blocosTodos = false;
    m.dispose();
  }, skip: nucleo == null);

  testWidgets('momentos: dormir nao apaga, separar copias, e o jogo corre no motor', (t) async {
    final m = await mesa(t, 'vazio');
    Bloco b(String x, [Map<String, dynamic> c = const {}]) => {...novoBloco(x), ...c};
    m.juntar('coletavel', const Offset(200, 200));
    final a = m.sel!;
    final r = Roteiro(m, a);
    r
      ..marcar('comecar', true)
      ..mudar(() => (r.atual!['corpo'] as List).addAll([b('esperar', {'s': 0.2}), b('destruir')]))
      ..marcar('destruido', true)
      ..mudar(() => (r.atual!['corpo'] as List).add(b('var_somar', {'n': r.criarVariavel('jogo', 'pontos'), 'v': 7})))
      ..marcar('quadro', true)
      ..mudar(() => (r.atual!['corpo'] as List).add(b('controle')))
      ..marcar('quadro', false)
      ..gravar();
    expect(r.acordados.length, 2);
    expect(m.estado['vars'], containsPair('pontos', 0));
    final lua = m.ed.lerScript(r.arquivo!);
    expect(lua, contains('quando("destruido"'));
    expect(lua, isNot(contains('quando("passo"')));
    expect(quantos(r.de('quadro').single), 1); // adormecido, com os blocos
    r.marcar('quadro', true);
    expect(gerarLua(r.raizes).texto, contains('quando("passo"'));
    r
      ..desfazer()
      ..gravar();
    expect(dorme(r.de('quadro').single), isTrue);
    // Uma copia usa os mesmos blocos ate se separar.
    m.duplicar(a);
    final copia = m.sel!, r2 = Roteiro(m, copia);
    expect(r2.arquivo, r.arquivo);
    expect(r2.iguais, [a]);
    r2.separar();
    expect(r2.iguais, isEmpty);
    expect(r2.arquivo, isNot(r.arquivo));
    // A cena tem os seus.
    final c = Roteiro(m, null);
    c
      ..marcar('cena_fim', true)
      ..mudar(() => (c.atual!['corpo'] as List).add(b('var_somar', {'n': {'v': 'var', 'onde': 'jogo', 'n': 'pontos'}, 'v': 100})))
      ..gravar();
    expect(m.estado['scripts'], ['scripts/${c.arquivo}']);
    expect(c.problemas, isEmpty);
    final d = Directory('${pasta.path}/saida');
    m.exportar(d);
    if (Platform.environment['JOGOS'] case final String s) File('$s/momentos.motor').writeAsBytesSync(lerJogo(d.path).bytes);
    for (final x in [r, r2, c]) {
      x.dispose();
    }
    await t.pump(const Duration(seconds: 1));
    m.dispose();
  }, skip: nucleo == null);

  testWidgets('mapa: tamanho com maximo, borda com o dedo, fundo e camera', (t) async {
    final m = await mesa(t, 'vazio');
    expect((m.mapa, m.cameraSegue), (const Size(800, 450), false));
    await tela(t, EditorJogo(m), cel);
    await t.tap(find.byTooltip('Ver a tela toda'));
    await passar(t, 2);
    await t.dragFrom(em(t, m, const Offset(800, 225)), const Offset(80, 0));
    await passar(t, 3);
    expect(m.mapa.width, greaterThan(900));
    expect(m.mapa.width % 50, 0);
    expect((m.mapa.height, m.cameraSegue), (450, true)); // maior que a tela: a camera liga sozinha
    await t.tap(find.byTooltip('Desfazer'));
    await passar(t, 3);
    expect(m.mapa, const Size(800, 450));
    await t.tap(find.byTooltip('Cena'));
    await passar(t);
    await t.tap(find.text('2 telas'));
    await passar(t, 3);
    expect(m.mapa, const Size(1600, 450));
    await t.enterText(find.widgetWithText(TextField, '1600'), '99999');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await passar(t, 3);
    expect(m.mapa.width, Mesa.mapaMax.width);
    await t.ensureVisible(find.bySemanticsLabel('Cor 1'));
    await passar(t, 2);
    await t.tap(find.bySemanticsLabel('Cor 1'));
    await passar(t, 3);
    expect(m.corDoFundo, [0x70, 0xAC, 0xD6]);
    final d = Directory('${pasta.path}/saida');
    m.exportar(d);
    if (Platform.environment['JOGOS'] case final String s) File('$s/mapa_sem_jogador.motor').writeAsBytesSync(lerJogo(d.path).bytes);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(const SizedBox());
    m.dispose();
  }, skip: nucleo == null);

  testWidgets('cenas: criar, voltar, dizer qual comeca, duplicar, mudar o nome e apagar', (t) async {
    final m = await mesa(t, 'plataforma');
    final erros = <String>[];
    await tela(t, EditorJogo(m), cel);
    m.aoFalhar = erros.add;
    await t.tap(find.text('principal'));
    await passar(t, 12);
    expect(find.text('Começa aqui'), findsOneWidget);
    expect(find.text('1600 × 450'), findsOneWidget);
    await t.tap(find.text('Nova'));
    await passar(t);
    await t.enterText(find.byType(TextField), 'caverna');
    await t.tap(find.text('Guardar'));
    await passar(t, 14);
    expect(find.byType(GerenteCenas), findsNothing); // abre logo a nova
    expect((m.cena, m.quadro.n, m.plataforma, m.mapa.width), ('caverna', 0, true, 1600));
    m.juntar('chao', const Offset(300, 300));
    await t.tap(find.text('caverna'));
    await passar(t, 12);
    await t.tap(find.byTooltip('Opções de caverna'));
    await passar(t);
    await t.tap(find.text('O jogo começa aqui'));
    await passar(t, 12);
    expect(m.cenas.singleWhere((c) => c.primeira).nome, 'caverna');
    await t.tap(find.byTooltip('Opções de principal'));
    await passar(t);
    await t.tap(find.text('Duplicar'));
    await passar(t, 12);
    expect([for (final c in m.cenas) c.nome], ['caverna', 'principal', 'principal 2']);
    await t.tap(find.byTooltip('Opções de principal 2'));
    await passar(t);
    await t.tap(find.text('Mudar o nome'));
    await passar(t);
    await t.enterText(find.byType(TextField), 'fim');
    await t.tap(find.text('Guardar'));
    await passar(t, 12);
    // Guardar e fotografar levam o tempo que levarem.
    for (var i = 0; i < 6 && !m.cenas.any((c) => c.nome == 'fim'); i++) {
      await passar(t);
    }
    expect([for (final c in m.cenas) c.nome], ['caverna', 'fim', 'principal']);
    await t.tap(find.byTooltip('Opções de fim'));
    await passar(t);
    await t.tap(find.text('Apagar'));
    await passar(t);
    await t.tap(find.text('Apagar').last);
    await passar(t, 12);
    expect(m.cenas, hasLength(2));
    // O que se juntou a caverna ficou guardado ao trocar de cena.
    await t.tap(find.byWidgetPredicate((w) => w is Toque && w.nome == 'Abrir a cena principal'));
    await passar(t, 14);
    for (var i = 0; i < 8 && m.cena != 'principal'; i++) {
      await passar(t);
    }
    expect(m.cena, 'principal');
    expect(m.ed.cenas(), hasLength(2));
    m.ed.cenaAbrir('caverna');
    m.ler();
    expect(m.nomes, ['chão']);
    expect(erros, isEmpty);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(const SizedBox());
    m.dispose();
  }, skip: nucleo == null);

  testWidgets('projeto antigo: os comandos passam para os cantos', (t) async {
    final p = (await t.runAsync(() => Projetos.i.criar('Velho', modelo('vazio'), vertical: false)))!;
    final f = File('${p.raiz}/cenas/principal.json'), j = jsonDecode(f.readAsStringSync()) as Map;
    (j['estado'] as Map)['interface'] = [
      {'id': 'joystick', 'tipo': 'joystick', 'x': 30, 'y': 300, 'w': 120, 'h': 120, 'so_em': 'celular'},
      {'id': 'pular', 'tipo': 'botao', 'texto': 'Pular', 'x': 686, 'y': 360, 'w': 84, 'h': 60, 'so_em': 'celular'},
    ];
    f.writeAsStringSync(jsonEncode(j));
    final m = Mesa(p), ui = m.estado['interface'] as List;
    expect((ui[0]['ancora'], ui[0]['x'], ui[0]['y']), ('base_esq', 30, -30));
    expect((ui[1]['ancora'], ui[1]['x'], ui[1]['y']), ('base_dir', -30, -30));
    await t.pump(const Duration(seconds: 1));
    m.dispose();
  }, skip: nucleo == null);

  test('ha nucleo no CI', () => expect(nucleo, isNotNull), skip: Platform.environment['CI'] == null ? salta : null);
  test('sem nucleo, o Criar fica como no PC', () {
    Projetos.biblioteca = null;
    expect(Projetos.ha, isFalse);
    expect(const Criar(), isA<Widget>());
  });
}
