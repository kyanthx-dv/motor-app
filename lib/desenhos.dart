import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'desenho_nucleo.dart';
import 'registro.dart';

/// Um desenho guardado, como aparece nas listas.
class Desenho {
  Desenho(this.id, this.nome, this.tipo, this.l, this.a, this.quando, this.suave);
  final String id;
  String nome, tipo;
  final int l, a;
  DateTime quando;
  final bool suave;

  Map<String, dynamic> toJson() => {'id': id, 'nome': nome, 'tipo': tipo, 'l': l, 'a': a, 'quando': quando.toIso8601String(), 'suave': suave};
  static Desenho deJson(Map<String, dynamic> j) => Desenho(j['id'] as String, j['nome'] as String, j['tipo'] as String, j['l'] as int, j['a'] as int, DateTime.parse(j['quando'] as String), j['suave'] == true);
}

Future<ui.Image> _imagem(Uint8List rgba, int l, int a) {
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, l, a, ui.PixelFormat.rgba8888, c.complete);
  return c.future;
}

/// Os pixels de uma camada, numa imagem que se pode desenhar.
Future<ui.Image> imagemDosPixels(Uint32List px, int l, int a) => _imagem(Documento.paraRgba(px), l, a);

/// O contrario: os pixels de uma imagem.
Future<Uint32List> pixelsDaImagem(ui.Image i) async {
  final b = (await i.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer.asUint32List();
  final r = Uint32List(b.length);
  for (var k = 0; k < b.length; k++) {
    final v = b[k]; // na memoria R, G, B, A: lido como ABGR
    if (v != 0) r[k] = (v & 0xFF00FF00) | ((v & 255) << 16) | ((v >>> 16) & 255);
  }
  return r;
}

Future<Uint8List> pngDe(Documento d, {int vezes = 1}) async {
  final leve = d.leve();
  return _png(d.suave ? await Isolate.run(() => leve.compor(vezes: vezes)) : d.compor(vezes: vezes), d.l * vezes, d.a * vezes);
}

Future<Uint8List> _png(Uint8List rgba, int l, int a) async {
  final img = await _imagem(rgba, l, a);
  final b = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return b!.buffer.asUint8List();
}

/// Le uma imagem do aparelho e encaixa-a, inteira e ao centro, num desenho de [l] por [a].
Future<Uint32List> pixelsDe(Uint8List arquivo, int l, int a) async {
  final d = await ui.ImageDescriptor.encoded(await ui.ImmutableBuffer.fromUint8List(arquivo));
  final k = [l / d.width, a / d.height].reduce((x, y) => x < y ? x : y);
  final w = (d.width * k).round().clamp(1, l), h = (d.height * k).round().clamp(1, a);
  final codec = await d.instantiateCodec(targetWidth: w, targetHeight: h);
  final img = (await codec.getNextFrame()).image;
  final b = (await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  img.dispose();
  codec.dispose();
  d.dispose();
  final r = Uint32List(l * a), dx = (l - w) ~/ 2, dy = (a - h) ~/ 2;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final v = b.getUint32((y * w + x) * 4); // RGBA
      if (v & 255 != 0) r[(y + dy) * l + x + dx] = (v >>> 8) | ((v & 255) << 24);
    }
  }
  return r;
}

/// Os desenhos da pessoa, neste aparelho: `ID.json` com as camadas e `ID.png` com o resultado.
class Desenhos extends ChangeNotifier {
  Desenhos._();
  static final i = Desenhos._();

  static const tipos = ['Personagens', 'Objetos', 'Fundos'];

  List<Desenho> lista = [];
  bool carregou = false;
  Directory? _dir;

  Future<Directory> _pasta() async => _dir ??= await Directory('${(await getApplicationSupportDirectory()).path}/desenhos').create(recursive: true);

  Future<void> carregar() async {
    if (carregou) return;
    try {
      final f = File('${(await _pasta()).path}/lista.json');
      if (f.existsSync()) lista = [for (final x in jsonDecode(f.readAsStringSync()) as List) Desenho.deJson((x as Map).cast<String, dynamic>())];
    } catch (e) {
      Registro.erro('Lista de desenhos: $e');
      lista = await _refazer();
    }
    _ordenar();
    carregou = true;
    notifyListeners();
  }

  /// A lista estragou-se: os desenhos continuam nos arquivos, por isso le-se deles.
  Future<List<Desenho>> _refazer() async {
    final r = <Desenho>[];
    await for (final f in (await _pasta()).list()) {
      if (f is! File || !f.path.endsWith('.json') || f.path.endsWith('lista.json')) continue;
      try {
        final d = Documento.deJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
        r.add(Desenho(f.uri.pathSegments.last.replaceAll('.json', ''), d.nome, d.tipo, d.l, d.a, (await f.stat()).modified, d.suave));
      } catch (e) {
        Registro.erro('Desenho ilegível: $e');
      }
    }
    return r;
  }

  void _ordenar() => lista.sort((a, b) => b.quando.compareTo(a.quando));

  // Escreve ao lado e troca no fim: se a app fechar a meio, fica o desenho anterior.
  static (Uint8List, Uint8List) _preparar(Documento d) => (utf8.encode(jsonEncode(d.toJson())), d.compor());

  static Future<void> _escrever(String caminho, List<int> b) async {
    final t = File('$caminho.tmp');
    await t.writeAsBytes(b, flush: true);
    await t.rename(caminho);
  }

  Future<void> _gravarLista() async => _escrever('${(await _pasta()).path}/lista.json', utf8.encode(jsonEncode([for (final d in lista) d.toJson()])));

  static String novoId() => 'd${DateTime.now().microsecondsSinceEpoch}';

  Future<void> guardar(String id, Documento d) async {
    final p = (await _pasta()).path;
    // Um desenho grande leva tempo a comprimir: faz-se fora do nucleo que desenha a tela.
    final leve = d.leve();
    final (json, rgba) = d.suave ? await Isolate.run(() => _preparar(leve)) : _preparar(leve);
    await _escrever('$p/$id.json', json);
    await _escrever('$p/$id.png', await _png(rgba, d.l, d.a));
    lista
      ..removeWhere((x) => x.id == id)
      ..add(Desenho(id, leve.nome, leve.tipo, d.l, d.a, DateTime.now(), d.suave));
    _ordenar();
    await _gravarLista();
    // O nome do arquivo e o mesmo: sem isto aparecia a miniatura antiga.
    miniaturas.remove(id)?.dispose();
    notifyListeners();
  }

  Future<Documento> abrir(String id) async {
    final b = await File('${(await _pasta()).path}/$id.json').readAsBytes();
    Documento ler() => Documento.deJson(jsonDecode(utf8.decode(b)) as Map<String, dynamic>);
    return b.length > 200000 ? Isolate.run(ler) : ler();
  }

  Future<void> apagar(String id) async {
    lista.removeWhere((x) => x.id == id);
    await _gravarLista();
    for (final e in const ['json', 'png']) {
      final f = File('${(await _pasta()).path}/$id.$e');
      if (await f.exists()) await f.delete();
    }
    miniaturas.remove(id)?.dispose();
    notifyListeners();
  }

  final miniaturas = <String, ui.Image>{};
  final _aLer = <String>{};

  /// A imagem do desenho, ou null enquanto se le. Avisa quando chega.
  ui.Image? miniatura(String id) {
    if (miniaturas[id] == null && _aLer.add(id)) unawaited(_ler(id));
    return miniaturas[id];
  }

  Future<void> _ler(String id) async {
    try {
      final grande = lista.any((d) => d.id == id && d.l > 400);
      final codec = await ui.instantiateImageCodec(await File('${(await _pasta()).path}/$id.png').readAsBytes(), targetWidth: grande ? 400 : null);
      miniaturas[id] = (await codec.getNextFrame()).image;
      codec.dispose();
      notifyListeners();
    } catch (e) {
      Registro.erro('Miniatura do desenho: $e');
      return; // fica em _aLer: nao se tenta outra vez a cada redesenho
    }
    _aLer.remove(id);
  }

  @visibleForTesting
  void esquecer() {
    lista = [];
    miniaturas.clear();
    _aLer.clear();
    carregou = false;
    _dir = null;
  }
}
