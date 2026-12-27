import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/abertura.dart';
import 'package:veyra/casca.dart';
import 'package:veyra/entrar.dart';
import 'package:veyra/main.dart';
import 'package:veyra/novo_post.dart';
import 'package:veyra/nuvem.dart';
import 'package:veyra/paisagem.dart';
import 'package:veyra/post.dart';
import 'package:veyra/posts.dart';

import 'servidor.dart';

/// Tira fotos das telas para eu as ver. So corre com FOTOS=pasta.
void main() {
  final saida = Platform.environment['FOTOS'];
  if (saida == null) return;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final m = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final f in m.cast<Map<String, dynamic>>()) {
      final l = FontLoader(f['family'] as String);
      for (final a in (f['fonts'] as List).cast<Map<String, dynamic>>()) {
        l.addFont(rootBundle.load(a['asset'] as String));
      }
      await l.load();
    }
  });

  final s = Servidor();
  setUp(() {
    s
      ..ligar()
      ..posts = [
        Servidor.post('p1', Servidor.nia, 'nia', 'Os gatos agora miam quando você chega perto', texto: 'Usei o bloco de som com a distância até o jogador.', curtidas: 204, comentarios: 2),
        Servidor.post('p2', Servidor.zed, 'zed', 'Como fiz plataformas que se mexem usando só blocos', video: true, m: '${Nuvem.pastaPublica}z/v.mp4', curtidas: 1312, horas: 30),
        Servidor.post('p3', Servidor.eu, 'kyan', 'Guarda-Noturno: a primeira noite', curtidas: 3, horas: 60),
        Servidor.post('p4', Servidor.nia, 'nia', 'Cristais novos', curtidas: 41, horas: 90),
      ]
      ..comentarios = [
        {'id': 'c1', 'pai': null, 'texto': 'Ficou ótimo!', 'criado_em': DateTime.now().toIso8601String(), 'perfis': {'usuario': 'zed'}},
        {'id': 'c2', 'pai': 'c1', 'texto': 'Obrigado! Já estou a fazer a fase 2.', 'criado_em': DateTime.now().toIso8601String(), 'perfis': {'usuario': 'nia'}},
      ];
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    Posts.i.limpar();
  });

  Future<void> foto(WidgetTester t, String nome, Widget w, {int ms = 2400, Hora? hora}) async {
    for (final (sufixo, tam) in [('pc', const Size(1440, 900)), ('cel', const Size(390, 844))]) {
      t.view.physicalSize = tam;
      t.view.devicePixelRatio = 1;
      final chave = GlobalKey();
      // Antes de montar: pedido por uma tela, o fundo so avanca com `pump` e esperar por ele aqui nunca acabava.
      if (hora != null) await t.runAsync(() => Paisagem.preparar(w is Entrar && sufixo == 'cel' ? 844 * 0.36 : tam.height, 1, hora));
      await t.pumpWidget(RepaintBoundary(key: chave, child: VeyraApp(key: UniqueKey(), inicio: w)));
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/logo.png'), chave.currentContext!);
        await precacheImage(const AssetImage('assets/voo.png'), chave.currentContext!);
      });
      for (var i = 0; i < ms ~/ 100; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.runAsync(() async {
        final img = await (chave.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$saida/${nome}_$sufixo.png').writeAsBytesSync(b!.buffer.asUint8List());
      });
      await t.pumpWidget(const SizedBox());
    }
    t.view.reset();
  }

  testWidgets('fotos', (t) async {
    for (final h in Hora.values) {
      await foto(t, 'abertura_${h.name}', Abertura(preparar: () async {}, hora: h), ms: 2400, hora: h);
    }
    await foto(t, 'entrar', const Entrar(), hora: Hora.agora());
    await foto(t, 'criar', const Entrar(criar: true), hora: Hora.agora());
    await foto(t, 'inicio', const Casca());
    await foto(t, 'comunidade', const Casca(aba: 1));
    await foto(t, 'perfil', const Casca(aba: 2));
    await foto(t, 'post', PostTela(Post(s.posts.first)));
    await foto(t, 'novo', const NovoPost());
    s.posts = [];
    await foto(t, 'vazio', const Casca());
    Nuvem.i.entrarNoTeste('', 'x');
  });
}
