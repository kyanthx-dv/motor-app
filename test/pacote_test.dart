import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/pacote.dart';

Uint8List t(String s) => utf8.encode(s);

/// Um .zip feito a mao. [mente]: diz que o conteudo aberto tem este tamanho.
Uint8List zip(Map<String, Uint8List> a, {int? mente}) {
  final r = BytesBuilder(), dir = BytesBuilder();
  Uint8List n(int v, int k) => (ByteData(8)..setUint64(0, v, Endian.little)).buffer.asUint8List(0, k);
  for (final e in a.entries) {
    final nome = t(e.key), z = Uint8List.fromList(ZLibEncoder(raw: true).convert(e.value)), pos = r.length;
    final tam = mente ?? e.value.length;
    r..add(n(0x04034b50, 4))..add(n(20, 2))..add(n(0, 2))..add(n(8, 2))..add(n(0, 8))..add(n(z.length, 4))..add(n(tam, 4))..add(n(nome.length, 2))..add(n(0, 2))..add(nome)..add(z);
    dir..add(n(0x02014b50, 4))..add(n(20, 2))..add(n(20, 2))..add(n(0, 2))..add(n(8, 2))..add(n(0, 8))..add(n(z.length, 4))..add(n(tam, 4))..add(n(nome.length, 2))..add(n(0, 8))..add(n(0, 4))..add(n(pos, 4))..add(nome);
  }
  final ini = r.length, d = dir.takeBytes();
  r..add(d)..add(n(0x06054b50, 4))..add(n(0, 4))..add(n(a.length, 2))..add(n(a.length, 2))..add(n(d.length, 4))..add(n(ini, 4))..add(n(0, 2));
  return r.takeBytes();
}

String erro(void Function() f) {
  try {
    f();
  } on ErroPacote catch (e) {
    return e.msg;
  }
  return 'passou';
}

void main() {
  final jogo = {'cena.json': t('{"formato":1,"estado":{"id_jogo":"dele"},"entidades":[]}'), 'assets/a.png': Uint8List.fromList(List.generate(900, (i) => i % 251)), 'cenas/fase2.json': t('{}')};
  late Directory d;
  setUp(() => d = Directory.systemTemp.createTempSync('pacote'));
  tearDown(() => d.deleteSync(recursive: true));

  test('o pacote abre igual, e um estragado e recusado', () {
    final b = fazerPacote(jogo), a = abrirPacote(b);
    expect(a.keys.toSet(), jogo.keys.toSet());
    expect(a['assets/a.png'], jogo['assets/a.png']);
    for (final i in [0, 9, 40, b.length - 1]) {
      expect(erro(() => abrirPacote(Uint8List.fromList(b)..[i] ^= 1)), contains('estragado'), reason: '$i');
    }
    expect(erro(() => abrirPacote(Uint8List.sublistView(b, 0, 60))), contains('estragado'));
  });

  test('do zip sai so o jogo, sem o que e privado', () {
    final z = zip({for (final e in jogo.entries) 'meu jogo/${e.key}': e.value, 'meu jogo/exportar.json': t('{}'), 'meu jogo/assinatura.pem': t('segredo'), 'meu jogo/assets/copia.psd': t('x'), 'meu jogo/assets/chave.pem': t('x')});
    final f = File('${d.path}/j.zip')..writeAsBytesSync(z);
    final j = lerJogo(f.path);
    expect(j.arquivos.keys.toSet(), jogo.keys.toSet());
    expect(j.base, isNull);
    expect(j.soma, hasLength(64));
    expect(lerJogo((File('${d.path}/j.motor')..writeAsBytesSync(j.bytes)).path).soma, j.soma);
  });

  test('um zip perigoso nao passa', () {
    // Nomes que sairiam da pasta sao ignorados.
    expect(abrirZip(zip({'../fora.png': t('x'), '/raiz.png': t('x'), 'C:/x.png': t('x'), 'bom.png': t('x')})).keys, ['bom.png']);
    // Diz que tem 10 bytes e tem 80 MB.
    expect(erro(() => abrirZip(zip({'cena.json': Uint8List(80 << 20)}, mente: 10))), contains('grande demais'));
    final z = zip({'cena.json': t('oi')});
    for (var i = 0; i < z.length; i++) {
      // Um byte trocado em qualquer lugar: ou abre, ou diz o que foi. Nunca rebenta de outra maneira.
      erro(() => abrirZip(Uint8List.fromList(z)..[i] ^= 0xFF));
      erro(() => abrirZip(Uint8List.sublistView(z, 0, i)));
    }
  });

  test('pastas: a do jogo serve, a do editor explica o que fazer', () {
    gravarPasta(Directory('${d.path}/jogo'), jogo);
    expect(lerJogo('${d.path}/jogo').arquivos.keys.toSet(), jogo.keys.toSet());
    File('${d.path}/projeto.json').writeAsStringSync('{}');
    expect(erro(() => lerJogo(d.path)), contains('projeto do editor'));
    expect(erro(() => lerJogo((File('${d.path}/a.exe')..writeAsStringSync('MZ')).path)), contains('não é um jogo'));
  });

  test('um modelo vira projeto do editor, com o credito', () {
    const id = '11111111-2222-3333-4444-555555555555';
    final p = projetoDoModelo(jogo, nome: 'Meu', id: id, titulo: 'Gruta', autor: 'zed');
    expect(jsonDecode(utf8.decode(p['projeto.json']!)), {'versao': 1, 'nome': 'Meu', 'cena_inicial': 'principal'});
    expect(utf8.decode(p['cenas/principal.json']!), isNot(contains('dele')));
    final de = {'cena.json': jogo['cena.json']!, ...p}..remove('projeto.json');
    final j = ArquivoJogo('x', fazerPacote(de), de);
    expect(j.base, id);
    expect(erro(() => gravarPasta(d, p)), contains('Já existe'));
  });
}
