import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'nuvem.dart';
import 'registro.dart';

/// Imagem da nuvem que fica guardada no aparelho. O nome de cada arquivo nunca muda de conteudo,
/// por isso a copia guardada vale sempre.
@immutable
class ImagemNuvem extends ImageProvider<ImagemNuvem> {
  const ImagemNuvem(this.url);
  final String url;

  static const _limite = 120 * 1024 * 1024;
  static Future<Directory>? _pasta;

  static Future<Directory> _abrirPasta() async {
    final d = Directory('${(await getTemporaryDirectory()).path}/imagens');
    await d.create(recursive: true);
    unawaited(_arrumar(d));
    return d;
  }

  /// Apaga as mais antigas quando a pasta passa do limite.
  static Future<void> _arrumar(Directory d) async {
    try {
      final l = <(File, FileStat)>[];
      var total = 0;
      await for (final f in d.list()) {
        if (f is! File) continue;
        final s = await f.stat();
        total += s.size;
        l.add((f, s));
      }
      l.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
      if (total <= _limite) return;
      for (final (f, s) in l) {
        if (total <= _limite * 0.8) break;
        await f.delete();
        total -= s.size;
      }
    } catch (e) {
      Registro.erro('Imagens guardadas: $e');
    }
  }

  /// Quanto as imagens guardadas ocupam, em bytes.
  static Future<int> tamanho() async {
    var total = 0;
    try {
      await for (final f in (await (_pasta ??= _abrirPasta())).list()) {
        if (f is File) total += await f.length();
      }
    } catch (e) {
      Registro.erro('Imagens guardadas: $e');
    }
    return total;
  }

  static Future<void> limpar() async {
    try {
      await for (final f in (await (_pasta ??= _abrirPasta())).list()) {
        if (f is File) await f.delete();
      }
      PaintingBinding.instance.imageCache.clear();
    } catch (e) {
      Registro.erro('Imagens guardadas: $e');
    }
  }

  Future<Uint8List> _bytes() async {
    File? f;
    try {
      f = File('${(await (_pasta ??= _abrirPasta())).path}/${url.substring(Nuvem.pastaPublica.length).replaceAll(RegExp('[^A-Za-z0-9._-]'), '_')}');
      if (await f.exists()) {
        final b = await f.readAsBytes();
        if (b.isNotEmpty) return b;
      }
    } catch (e) {
      _pasta = null;
      Registro.erro('Imagem guardada: $e');
    }
    final r = await (await Nuvem.cliente.getUrl(Uri.parse(url))).close().timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) {
      await r.drain<void>();
      throw NetworkImageLoadException(statusCode: r.statusCode, uri: Uri.parse(url));
    }
    final b = await consolidateHttpClientResponseBytes(r).timeout(const Duration(seconds: 40));
    if (f != null) unawaited(_guardar(f, b));
    return b;
  }

  static Future<void> _guardar(File f, Uint8List b) async {
    try {
      final t = File('${f.path}.tmp');
      await t.writeAsBytes(b);
      await t.rename(f.path);
    } catch (e) {
      Registro.erro('Imagem não guardada: $e');
    }
  }

  @override
  Future<ImagemNuvem> obtainKey(ImageConfiguration c) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(ImagemNuvem key, ImageDecoderCallback decode) => MultiFrameImageStreamCompleter(
        codec: _bytes().then(ui.ImmutableBuffer.fromUint8List).then(decode),
        scale: 1,
        debugLabel: url,
      );

  @override
  bool operator ==(Object o) => o is ImagemNuvem && o.url == url;

  @override
  int get hashCode => url.hashCode;
}

/// Uma imagem tirada do comeco de um video da nuvem. Faz-se no aparelho, uma de cada vez, e fica guardada com as outras.
@immutable
class QuadroNuvem extends ImageProvider<QuadroNuvem> {
  const QuadroNuvem(this.url);
  final String url;

  static const _canal = MethodChannel('veyra/jogo');
  static Future<void> _vez = Future.value();
  static final _semImagem = <String>{};

  Future<Uint8List> _bytes() async {
    final f = File('${(await (ImagemNuvem._pasta ??= ImagemNuvem._abrirPasta())).path}/${url.substring(Nuvem.pastaPublica.length).replaceAll(RegExp('[^A-Za-z0-9._-]'), '_')}.jpg');
    if (!f.existsSync()) {
      if (_semImagem.contains(url)) throw StateError('video sem imagem');
      final antes = _vez, fim = Completer<void>();
      _vez = fim.future;
      await antes;
      try {
        if (!f.existsSync()) await _canal.invokeMethod<void>('quadro', {'url': url, 'para': f.path}).timeout(const Duration(seconds: 25));
      } catch (_) {
        _semImagem.add(url);
        rethrow;
      } finally {
        fim.complete();
      }
    }
    return f.readAsBytes();
  }

  @override
  Future<QuadroNuvem> obtainKey(ImageConfiguration c) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(QuadroNuvem key, ImageDecoderCallback decode) => MultiFrameImageStreamCompleter(codec: _bytes().then(ui.ImmutableBuffer.fromUint8List).then(decode), scale: 1, debugLabel: url);

  @override
  bool operator ==(Object o) => o is QuadroNuvem && o.url == url;

  @override
  int get hashCode => url.hashCode;
}
