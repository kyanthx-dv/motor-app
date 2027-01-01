// O arquivo de um jogo (`.motor`), sem interface: ler um .zip ou uma pasta, fazer o pacote e abri-lo de novo.
// O formato e o de `empacotar.rs`, no motor: MOTORPK1 | u32 quantos | corpo baralhado | u64 soma FNV-1a.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'lingua.dart';

class ErroPacote implements Exception {
  ErroPacote(this.msg);
  final String msg;
  @override
  String toString() => msg;
}

const limiteJogo = 20 * 1024 * 1024;

/// O que um .zip pode ocupar depois de aberto. Um maior e engano, ou feito para encher o aparelho.
const _limiteAberto = 64 * 1024 * 1024;
const _limiteArquivos = 4096;
const _magia = [0x4D, 0x4F, 0x54, 0x4F, 0x52, 0x50, 0x4B, 0x31]; // MOTORPK1

/// Marca de um jogo feito a partir de um modelo. Vai em `assets/`, para o editor a levar em cada exportacao.
const arquivoBase = 'assets/veyra.json';

/// So o que o motor usa. O resto (assinaturas, desenhos por acabar, copias) fica de fora sem avisar ninguem.
const _servem = {'json', 'png', 'wav', 'ogg', 'ttf', 'otf', 'luau', 'rhai', 'txt'};

class ArquivoJogo {
  ArquivoJogo(this.nome, this.bytes, this.arquivos);

  /// Nome do arquivo escolhido, para mostrar.
  final String nome;
  final Uint8List bytes;
  final Map<String, Uint8List> arquivos;

  String get soma => sha256.convert(bytes).toString();

  /// O modelo de onde veio, se veio de um.
  String? get base {
    final b = arquivos[arquivoBase];
    if (b == null) return null;
    try {
      final j = jsonDecode(utf8.decode(b));
      final id = j is Map ? j['base'] : null;
      return id is String && RegExp(r'^[0-9a-f-]{36}$').hasMatch(id) ? id : null;
    } on FormatException {
      return null;
    }
  }
}

/// Le o que a pessoa escolheu: `.motor`, `.zip` ou uma pasta.
ArquivoJogo lerJogo(String caminho) {
  final nome = caminho.replaceAll('\\', '/').split('/').lastWhere((p) => p.isNotEmpty, orElse: () => 'jogo');
  try {
    if (FileSystemEntity.isDirectorySync(caminho)) return _montar(nome, _daPasta(Directory(caminho)));
    final f = File(caminho);
    if (f.lengthSync() > _limiteAberto) throw ErroPacote('Este arquivo é grande demais para ser um jogo da Veyra.');
    final b = f.readAsBytesSync();
    if (_comeca(b, _magia)) {
      if (b.length > limiteJogo) throw ErroPacote(_grande(b.length));
      return ArquivoJogo(nome, b, abrirPacote(b));
    }
    if (b.length > 4 && b[0] == 0x50 && b[1] == 0x4B) return _montar(nome, abrirZip(b));
  } on FileSystemException {
    throw ErroPacote('Não deu para ler este arquivo.');
  }
  throw ErroPacote('Isto não é um jogo da Veyra. Escolha o .zip ou o .motor exportado pelo editor.');
}

String _grande(int n) => tr('O jogo tem {0} MB e o máximo é 20 MB. Diminua as imagens ou os sons.', [(n / 1048576).toStringAsFixed(1).decimal]);
bool _comeca(List<int> b, List<int> m) => b.length >= m.length && [for (var i = 0; i < m.length; i++) b[i] == m[i]].every((x) => x);

ArquivoJogo _montar(String nome, Map<String, Uint8List> tudo) {
  final a = soOJogo(tudo), b = fazerPacote(a);
  if (b.length > limiteJogo) throw ErroPacote(_grande(b.length));
  return ArquivoJogo(nome, b, a);
}

/// Acha a pasta do jogo (a que tem o `cena.json`) e fica so com o que o motor usa.
Map<String, Uint8List> soOJogo(Map<String, Uint8List> tudo) {
  final cenas = tudo.keys.where((n) => n == 'cena.json' || n.endsWith('/cena.json')).toList()..sort((a, b) => a.length.compareTo(b.length));
  if (cenas.isEmpty) {
    throw ErroPacote(tudo.keys.any((n) => n == 'projeto.json' || n.endsWith('/projeto.json'))
        ? 'Este é o projeto do editor. No editor, use Exportar jogo e escolha Para a Veyra ou Pasta do jogo.'
        : 'Falta o cena.json: não é um jogo exportado pelo editor da Veyra.');
  }
  final raiz = cenas.first.substring(0, cenas.first.length - 'cena.json'.length);
  final r = <String, Uint8List>{};
  for (final e in tudo.entries) {
    if (!e.key.startsWith(raiz)) continue;
    final n = e.key.substring(raiz.length);
    final fim = n.contains('.') ? n.split('.').last.toLowerCase() : '';
    if (n == 'cena.json' || (n.startsWith('cenas/') && fim == 'json') || (n.startsWith('assets/') && _servem.contains(fim))) r[n] = e.value;
  }
  return r;
}

Map<String, Uint8List> _daPasta(Directory d) {
  final r = <String, Uint8List>{};
  var total = 0;
  // Uma pasta errada (o disco inteiro, por exemplo) para logo: so se entra onde ha um jogo.
  final raiz = d.path.length;
  if (!File('${d.path}/cena.json').existsSync()) {
    return soNomes(d);
  }
  for (final nome in const ['cena.json', 'cenas', 'assets']) {
    final alvo = '${d.path}/$nome';
    final lista = FileSystemEntity.isDirectorySync(alvo) ? Directory(alvo).listSync(recursive: true, followLinks: false).whereType<File>() : [if (File(alvo).existsSync()) File(alvo)];
    for (final f in lista) {
      total += f.lengthSync();
      if (total > _limiteAberto || r.length >= _limiteArquivos) throw ErroPacote('Esta pasta é grande demais para um jogo.');
      r[f.path.substring(raiz + 1).replaceAll('\\', '/')] = f.readAsBytesSync();
    }
  }
  return r;
}

/// Sem `cena.json`: so os nomes do primeiro nivel, para a mensagem de erro dizer o que a pasta e.
Map<String, Uint8List> soNomes(Directory d) => {for (final f in d.listSync(followLinks: false).whereType<File>()) f.path.replaceAll('\\', '/').split('/').last: Uint8List(0)};

bool nomeValido(String n) =>
    n.isNotEmpty && utf8.encode(n).length <= 512 && !n.startsWith('/') && !n.contains('\\') && !n.contains(':') && !n.contains('\u0000') && n.split('/').every((p) => p.isNotEmpty && p != '.' && p != '..');

// ------------------------------------------------------------------ zip
/// Le um .zip sem confiar nos tamanhos que ele diz: para assim que o conteudo passa do limite.
Map<String, Uint8List> abrirZip(Uint8List b) {
  Never ruim() => throw ErroPacote('Este .zip está estragado. Faça-o de novo.');
  final d = ByteData.sublistView(b);
  int u16(int i) => i < 0 || i + 2 > b.length ? ruim() : d.getUint16(i, Endian.little);
  int u32(int i) => i < 0 || i + 4 > b.length ? ruim() : d.getUint32(i, Endian.little);
  var fim = b.length - 22;
  while (fim >= 0 && u32(fim) != 0x06054b50) {
    if (b.length - fim > 65600) ruim();
    fim--;
  }
  if (fim < 0) ruim();
  final quantos = u16(fim + 10);
  var i = u32(fim + 16);
  if (quantos > _limiteArquivos) throw ErroPacote('Este .zip tem arquivos demais.');
  final r = <String, Uint8List>{};
  var total = 0;
  for (var k = 0; k < quantos; k++) {
    if (u32(i) != 0x02014b50) ruim();
    final marcas = u16(i + 8), modo = u16(i + 10), dentro = u32(i + 20), aberto = u32(i + 24), nn = u16(i + 28), ex = u16(i + 30), co = u16(i + 32), local = u32(i + 42);
    if (i + 46 + nn > b.length) ruim();
    final cru = Uint8List.sublistView(b, i + 46, i + 46 + nn);
    final nome = utf8.decode(cru, allowMalformed: true).replaceAll('\\', '/');
    i += 46 + nn + ex + co;
    if (nome.endsWith('/') || !nomeValido(nome)) continue;
    if (marcas & 1 != 0) throw ErroPacote('Este .zip tem senha. Faça um sem senha.');
    if (u32(local) != 0x04034b50) ruim();
    final ini = local + 30 + u16(local + 26) + u16(local + 28);
    if (ini + dentro > b.length) ruim();
    if (total + aberto > _limiteAberto) throw ErroPacote('Este .zip é grande demais depois de aberto.');
    final dados = Uint8List.sublistView(b, ini, ini + dentro);
    final Uint8List x;
    if (modo == 0) {
      x = Uint8List.fromList(dados);
    } else if (modo == 8) {
      final s = _Teto(_limiteAberto - total);
      try {
        final z = ZLibDecoder(raw: true).startChunkedConversion(s);
        for (var p = 0; p < dados.length; p += 16384) {
          z.add(Uint8List.sublistView(dados, p, p + 16384 > dados.length ? dados.length : p + 16384));
        }
        z.close();
      } on FormatException {
        ruim();
      }
      x = s.b.takeBytes();
    } else {
      throw ErroPacote('Este .zip usa uma compressão que a Veyra não abre. Use a compressão normal.');
    }
    total += x.length;
    r[nome] = x;
  }
  return r;
}

class _Teto implements Sink<List<int>> {
  _Teto(this.max);
  final int max;
  final b = BytesBuilder(copy: true);
  @override
  void add(List<int> p) {
    b.add(p);
    if (b.length > max) throw ErroPacote('Este .zip é grande demais depois de aberto.');
  }

  @override
  void close() {}
}

// ------------------------------------------------------------------ .motor
Uint8List fazerPacote(Map<String, Uint8List> arquivos) {
  final corpo = BytesBuilder();
  final nomes = arquivos.keys.toList()..sort();
  for (final n in nomes) {
    if (!nomeValido(n)) throw ErroPacote(tr('O nome "{0}" não serve dentro de um jogo.', [n]));
    final nome = utf8.encode(n), dados = arquivos[n]!;
    corpo
      ..add((ByteData(2)..setUint16(0, nome.length, Endian.little)).buffer.asUint8List())
      ..add(nome)
      ..add((ByteData(4)..setUint32(0, dados.length, Endian.little)).buffer.asUint8List())
      ..add(dados);
  }
  final c = corpo.takeBytes(), r = Uint8List(c.length + 20), v = ByteData.sublistView(r);
  _baralhar(c, nomes.length);
  r.setAll(0, _magia);
  v.setUint32(8, nomes.length, Endian.little);
  r.setAll(12, c);
  v.setInt64(r.length - 8, _soma(r, r.length - 8), Endian.little);
  return r;
}

Map<String, Uint8List> abrirPacote(Uint8List b) {
  Never ruim() => throw ErroPacote('O arquivo do jogo está estragado.');
  if (b.length < 20 || !_comeca(b, _magia)) ruim();
  final v = ByteData.sublistView(b), n = v.getUint32(8, Endian.little);
  if (n > _limiteArquivos || v.getInt64(b.length - 8, Endian.little) != _soma(b, b.length - 8)) ruim();
  final c = Uint8List.fromList(Uint8List.sublistView(b, 12, b.length - 8)), d = ByteData.sublistView(c);
  _baralhar(c, n);
  final r = <String, Uint8List>{};
  var i = 0;
  Uint8List pegar(int k) {
    if (i + k > c.length) ruim();
    return Uint8List.sublistView(c, i, i += k);
  }

  for (var k = 0; k < n; k++) {
    if (i + 2 > c.length) ruim();
    final nl = d.getUint16(i, Endian.little);
    i += 2;
    final nome = utf8.decode(pegar(nl), allowMalformed: true);
    if (i + 4 > c.length || !nomeValido(nome) || r.containsKey(nome)) ruim();
    final t = d.getUint32(i, Endian.little);
    i += 4;
    r[nome] = pegar(t);
  }
  if (i != c.length) ruim();
  return r;
}

/// Mascara xorshift de 64 bits: aplicar duas vezes devolve o original. Os inteiros do Dart ja dao a volta em 64 bits.
void _baralhar(Uint8List b, int n) {
  var x = (0x9E3779B97F4A7C15 ^ n) | 1;
  for (var i = 0; i < b.length; i++) {
    x ^= x << 13;
    x ^= x >>> 7;
    x ^= x << 17;
    b[i] ^= (x >>> 32) & 0xFF;
  }
}

int _soma(Uint8List b, int ate) {
  var h = 0xcbf29ce484222325;
  for (var i = 0; i < ate; i++) {
    h = (h ^ b[i]) * 0x100000001b3;
  }
  return h;
}

// ------------------------------------------------------------------ modelo -> projeto do editor
/// Os arquivos de um projeto que o editor abre, a partir de um jogo publicado como modelo.
Map<String, Uint8List> projetoDoModelo(Map<String, Uint8List> jogo, {required String nome, required String id, required String titulo, required String autor}) {
  Uint8List j(Object o) => utf8.encode(const JsonEncoder.withIndent('  ').convert(o));
  final cena = jogo['cena.json'];
  if (cena == null) throw ErroPacote('O arquivo do jogo está estragado.');
  Object? c;
  try {
    c = jsonDecode(utf8.decode(cena));
  } on FormatException {
    throw ErroPacote('O arquivo do jogo está estragado.');
  }
  // O progresso e de quem fez o modelo: o jogo novo ganha o seu.
  if (c is Map && c['estado'] is Map) (c['estado'] as Map).remove('id_jogo');
  final inicial = jogo.containsKey('cenas/principal.json') ? 'inicio' : 'principal';
  return {
    for (final e in jogo.entries)
      if (e.key != 'cena.json' && e.key != arquivoBase) e.key: e.value,
    'cenas/$inicial.json': j(c!),
    'projeto.json': j({'versao': 1, 'nome': nome, 'cena_inicial': inicial}),
    arquivoBase: j({'base': id, 'titulo': titulo, 'autor': autor}),
  };
}

/// Grava os arquivos numa pasta nova. Cada nome ja foi conferido, e aqui volta a ser: nada sai da pasta.
void gravarPasta(Directory d, Map<String, Uint8List> arquivos) {
  if (d.existsSync()) throw ErroPacote('Já existe uma pasta com este nome aí.');
  for (final e in arquivos.entries) {
    if (!nomeValido(e.key)) throw ErroPacote('O arquivo do jogo está estragado.');
    File('${d.path}/${e.key}')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(e.value);
  }
}
