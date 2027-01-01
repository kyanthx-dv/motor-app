import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/desenho_nucleo.dart';

const v = 0xFFFF0000, z = 0xFF0000FF;

void main() {
  Documento doc([int l = 8, int a = 8]) => Documento('T', l, a);
  int cor(Documento d, int x, int y) => d.cam.px[y * d.l + x];
  int pintados(Documento d) => d.cam.px.where((p) => p != 0).length;
  void traco(Documento d, void Function() f) {
    d.comecar();
    f();
    d.acabar();
  }

  test('linha, espelho e borracha', () {
    final d = doc();
    traco(d, () => d.linha(0, 0, 3, 3, v, espelhoX: true));
    expect([cor(d, 0, 0), cor(d, 3, 3), cor(d, 7, 0), cor(d, 4, 3)], everyElement(v));
    expect(pintados(d), 8);
    traco(d, () => d.linha(0, 0, 0, 0, null));
    expect(cor(d, 0, 0), 0);
  });

  test('a forca nao acumula ao passar duas vezes no mesmo traco', () {
    final d = doc();
    traco(d, () {
      d.linha(0, 0, 5, 0, v, forca: 0.5);
      d.linha(5, 0, 0, 0, v, forca: 0.5);
    });
    expect(cor(d, 2, 0) >>> 24, closeTo(128, 1));
    traco(d, () => d.linha(0, 0, 5, 0, v, forca: 0.5));
    expect(cor(d, 2, 0) >>> 24, closeTo(191, 2));
  });

  test('desfazer e refazer, com muitos passos', () {
    final d = doc();
    for (var i = 0; i < 80; i++) {
      traco(d, () => d.ponto(i % 8, i ~/ 8 % 8, 0xFF000000 | (i + 1)));
    }
    final fim = Uint32List.fromList(d.cam.px);
    var n = 0;
    while (d.podeDesfazer) {
      d.desfazer();
      n++;
    }
    expect(n, d.maxPassos);
    expect(pintados(d), 20);
    while (d.podeRefazer) {
      d.refazer();
    }
    expect(d.cam.px, fim);
    d.desfazer();
    traco(d, () => d.ponto(0, 0, v));
    expect(d.podeRefazer, isFalse);
  });

  test('desistir de um traco nao deixa rasto', () {
    final d = doc();
    d.comecar();
    d.linha(0, 0, 7, 7, v);
    d.desistir();
    expect(pintados(d), 0);
    expect(d.podeDesfazer, isFalse);
  });

  test('balde pinta so a area ligada e respeita a selecao', () {
    final d = doc();
    traco(d, () => d.linha(4, 0, 4, 7, v));
    d.balde(0, 0, z);
    expect(cor(d, 3, 7), z);
    expect(cor(d, 5, 0), 0);
    d.selecionar(6, 0, 7, 1);
    d.balde(7, 0, v);
    expect(cor(d, 6, 1), v);
    expect(cor(d, 6, 2), 0);
    expect(d.balde(0, 0, v), isFalse);
    expect(d.balde(-1, 0, v), isFalse);
  });

  test('formas', () {
    final d = doc();
    traco(d, () => d.forma(1, 1, 5, 5, v, elipse: false, cheia: false));
    expect(pintados(d), 16);
    d.desfazer();
    traco(d, () => d.forma(5, 5, 1, 1, v, elipse: false, cheia: true));
    expect(pintados(d), 25);
    d.desfazer();
    traco(d, () => d.forma(0, 0, 7, 7, v, elipse: true, cheia: true));
    expect(cor(d, 0, 0), 0);
    expect(cor(d, 4, 0), v);
    d.desfazer();
    traco(d, () => d.forma(-20, -20, 40, 40, v, elipse: true, cheia: true));
    expect(pintados(d), 64);
  });

  test('mover a selecao leva os pixels e e um passo so', () {
    final d = doc();
    traco(d, () => d.forma(0, 0, 1, 1, v, elipse: false, cheia: true));
    d.selecionar(0, 0, 1, 1);
    final (p, x, y) = d.levantar();
    d.pousar(p, x + 3, y + 1);
    d.pousar(p, x + 4, y + 4);
    d.acabar();
    expect(pintados(d), 4);
    expect(cor(d, 5, 5), v);
    expect(d.selecionado(4, 4), isTrue);
    d.desfazer();
    expect(cor(d, 0, 0), v);
    expect(pintados(d), 4);
  });

  test('mover para fora e transparente nao estraga nada', () {
    final d = doc();
    traco(d, () => d.forma(0, 0, 7, 7, z, elipse: false, cheia: true));
    d.selecionar(0, 0, 3, 3);
    final (p, _, __) = d.levantar();
    d.pousar(p, -50, 90);
    d.acabar();
    expect(pintados(d), 48);
  });

  test('girar e virar', () {
    final d = doc(4, 2);
    traco(d, () => d.ponto(0, 0, v));
    d.transformar((p) => p.virado(deitado: true));
    expect(cor(d, 3, 0), v);
    expect(d.sel, isNull);
    d.transformar((p) => p.virado(deitado: false));
    expect(cor(d, 3, 1), v);
    final q = doc();
    traco(q, () => q.ponto(0, 0, v));
    for (final (x, y) in const [(7, 0), (7, 7), (0, 7), (0, 0)]) {
      q.transformar((p) => p.girado());
      expect(cor(q, x, y), v);
    }
  });

  test('camadas: juntar mantem o que se via', () {
    final d = doc();
    traco(d, () => d.forma(0, 0, 7, 7, z, elipse: false, cheia: true));
    d.mudarCamada(0, opacidade: 0.6);
    d.novaCamada();
    traco(d, () => d.linha(0, 0, 7, 0, v));
    d.mudarCamada(1, opacidade: 0.5);
    final antes = d.compor();
    d.juntarComABaixo();
    expect(d.camadas, hasLength(1));
    final depois = d.compor();
    for (var i = 0; i < antes.length; i++) {
      expect(depois[i], closeTo(antes[i], 2));
    }
    d.desfazer();
    expect(d.camadas, hasLength(2));
    d.apagarCamada();
    d.apagarCamada();
    expect(d.camadas, hasLength(1));
    while (d.novaCamada()) {}
    expect(d.camadas, hasLength(d.maxCamadas));
  });

  test('guardar e abrir da o mesmo desenho', () {
    final d = Documento('Monstro', 256, 256, tipo: 'Fundos');
    traco(d, () => d.forma(10, 10, 200, 180, 0x80123456, elipse: true, cheia: true));
    d.novaCamada();
    d.mudarCamada(1, visivel: false, nome: 'Olhos');
    final o = Documento.deJson(jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>);
    expect([o.nome, o.tipo, o.l, o.atual, o.camadas[1].nome, o.camadas[1].visivel], ['Monstro', 'Fundos', 256, 1, 'Olhos', false]);
    expect(o.camadas[0].px, d.camadas[0].px);
    expect(() => Documento.deJson({...d.toJson(), 'l': 99999}), throwsA(isA<FormatException>()));
    expect(() => Documento.deJson({...d.toJson(), 'l': 10}), throwsA(isA<FormatException>()));
  });

  test('aumentar repete os pixels sem borrar', () {
    final d = doc(2, 1);
    traco(d, () => d.ponto(1, 0, v));
    expect(d.compor(vezes: 2), [0, 0, 0, 0, 0, 0, 0, 0, 255, 0, 0, 255, 255, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0, 255, 0, 0, 255, 255, 0, 0, 255]);
    expect([Documento('T', 24, 24).vezesPara(1024), Documento('T', 256, 9).vezesPara(1024), doc().vezesPara(4)], [42, 4, 1]);
  });

  test('normal: balde com bordas lisas nao deixa fio claro', () {
    final d = Documento('T', 30, 30, suave: true);
    traco(d, () {
      for (var y = 0; y < 30; y++) {
        d.ponto(14, y, v, forca: 0.4);
        d.ponto(15, y, v);
        d.ponto(16, y, v, forca: 0.4);
      }
    });
    d.balde(0, 0, z);
    expect(cor(d, 13, 5), z);
    expect(cor(d, 14, 5) >>> 24, 255);
    expect(cor(d, 15, 5), v);
    expect(cor(d, 20, 5), 0);
  });

  test('normal: trocar so mexe na zona e na selecao; o historico nao enche a memoria', () {
    final d = Documento('T', 1280, 1280, suave: true);
    final novo = Uint32List(1280 * 1280)..fillRange(0, 1280 * 1280, v);
    d.trocar(novo, -5, 2, 4, 9);
    expect(pintados(d), 4 * 7);
    d.desfazer();
    d.selecionar(0, 0, 1, 1);
    d.trocar(novo, 0, 0, 9, 9);
    expect(pintados(d), 4);
    expect(d.maxPassos, inInclusiveRange(10, 20));
    expect(() => Documento.deJson({...d.leve().toJson(), 'suave': false}), throwsA(isA<FormatException>()));
  });

  test('paraRgba da o mesmo que compor uma camada so', () {
    final d = doc();
    traco(d, () {
      d.linha(0, 0, 7, 7, 0xFF123456);
      d.linha(0, 7, 7, 0, 0x80FF8040);
    });
    expect(Documento.paraRgba(d.cam.px), d.compor());
  });

  test('ponta do pincel', () {
    expect(Documento.ponta(1), [(0, 0)]);
    expect(Documento.ponta(2), hasLength(4));
    expect(Documento.ponta(3), hasLength(5));
    expect(Documento.ponta(32).length, inInclusiveRange(700, 860));
  });

  test('as cores mais usadas, sem as camadas escondidas', () {
    final d = doc();
    traco(d, () => d.forma(0, 0, 7, 3, v, elipse: false, cheia: true));
    d.novaCamada();
    traco(d, () => d.forma(0, 7, 2, 7, z, elipse: false, cheia: true));
    expect(d.coresUsadas(6), [v, z]);
    expect(d.coresUsadas(1), [v]);
    d.mudarCamada(1, visivel: false);
    expect(d.coresUsadas(6), [v]);
  });

  test('rapidez no maior tamanho', () {
    final d = Documento('T', 256, 256);
    while (d.camadas.length < 6) {
      d.novaCamada();
      d.balde(0, 0, 0x90334455);
    }
    final r = Stopwatch()..start();
    for (var i = 0; i < 10; i++) {
      d.compor();
    }
    // ignore: avoid_print
    print('juntar 6 camadas de 256: ${r.elapsedMilliseconds / 10} ms');
  });
}
