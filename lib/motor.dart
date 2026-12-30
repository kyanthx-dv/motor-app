import 'dart:async';
import 'dart:convert';
import 'dart:ffi' hide Size;
import 'dart:ffi' as ffi show Size;
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'janela.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'registro.dart';

/// O que o motor disse de um jogo, antes de o publicar.
class Conferido {
  Conferido(Map<String, dynamic> j)
      : ok = j['ok'] == true,
        erro = '${j['erro'] ?? ''}',
        vertical = j['orientacao'] == 'vertical',
        tapa = j['tapa'] == true,
        avisos = [for (final a in (j['avisos'] as List?) ?? const []) '$a'],
        rankings = [for (final r in (j['rankings'] as List?) ?? const []) if (r is Map) {'nome': '${r['nome']}', 'maior': r['maior'] != false}],
        pesada = j['imagem_pesada'] is Map ? j['imagem_pesada'] as Map : null;
  final bool ok, vertical, tapa;
  final String erro;
  final List<String> avisos;

  /// Os rankings que o jogo traz.
  final List<Map<String, dynamic>> rankings;
  final Map? pesada;
}

/// O motor da Veyra ao lado da app: confere os jogos e abre-os num processo a parte, para um jogo que falhe nunca
/// levar a app com ele. No Windows e o `motor/player.exe`; no Android, a `JogoActivity`.
class Motor {
  static const _android = MethodChannel('veyra/jogo');

  /// Os testes nao tem motor.
  @visibleForTesting
  static Future<Conferido> Function(Uint8List)? conferirNoTeste;
  @visibleForTesting
  static Future<void> Function(String arquivo, String nome, String id)? abrirNoTeste;

  static String get _exe => '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}motor${Platform.pathSeparator}player.exe';

  static Future<Conferido> conferir(Uint8List pacote) async {
    if (conferirNoTeste != null) return conferirNoTeste!(pacote);
    try {
      if (Platform.isAndroid) return Conferido(jsonDecode(await Isolate.run(() => _porFfi(pacote))) as Map<String, dynamic>);
      final f = File('${(await getTemporaryDirectory()).path}${Platform.pathSeparator}conferir_${pid}_${DateTime.now().microsecondsSinceEpoch}.motor');
      try {
        await f.writeAsBytes(pacote);
        final r = await Process.run(_exe, ['--conferir', f.path], stdoutEncoding: utf8, stderrEncoding: utf8).timeout(const Duration(seconds: 60));
        if (r.exitCode != 0) return Conferido({'erro': 'o jogo faz o motor falhar ao abrir'});
        return Conferido(jsonDecode('${r.stdout}'.trim()) as Map<String, dynamic>);
      } finally {
        if (f.existsSync()) await f.delete();
      }
    } on Exception catch (e) {
      Registro.erro('Conferir jogo: $e');
      throw ErroNuvem('O motor da Veyra não abriu. Reinstale a app.');
    }
  }

  static String _porFfi(Uint8List b) {
    final lib = DynamicLibrary.open('libplayer_nativo.so');
    final conferir = lib.lookupFunction<Pointer<Utf8> Function(Pointer<Uint8>, ffi.Size), Pointer<Utf8> Function(Pointer<Uint8>, int)>('veyra_conferir');
    final liberar = lib.lookupFunction<Void Function(Pointer<Utf8>), void Function(Pointer<Utf8>)>('veyra_liberar');
    final p = malloc<Uint8>(b.length);
    try {
      p.asTypedList(b.length).setAll(0, b);
      final r = conferir(p, b.length);
      if (r == nullptr) return '{"ok":false,"erro":"o motor não respondeu"}';
      final t = r.toDartString();
      liberar(r);
      return t;
    } finally {
      malloc.free(p);
    }
  }

  static Process? _aberto;

  /// Abre o jogo. [aoVer]: ja se ve (so no PC). [canal]: a pasta da [Partida]. No PC o futuro acaba quando ele fecha; no celular, logo que a tela do jogo abre.
  static Future<void> abrir({required File arquivo, required String nome, required String id, required bool vertical, required String convite, required String canal, void Function()? aoVer}) async {
    if (abrirNoTeste != null) return abrirNoTeste!(arquivo.path, nome, id);
    final saves = await pastaDoProgresso(id);
    if (Platform.isAndroid) {
      try {
        await _android.invokeMethod<void>('abrir', {'arquivo': arquivo.path, 'nome': nome, 'id': id, 'saves': saves.path, 'convite': convite, 'vertical': vertical, 'lingua': linguaAtual, 'canal': canal});
      } on PlatformException catch (e) {
        Registro.erro('Abrir jogo: $e');
        throw ErroNuvem('O jogo não abriu.');
      }
      return;
    }
    if (_aberto != null) throw ErroNuvem('Já há um jogo aberto. Feche-o primeiro.');
    // O jogo desenha-se dentro da janela da app e fecha com ela.
    final janela = JanelaApp.achar();
    try {
      final p = _aberto = await Process.start(_exe, ['--jogo', arquivo.path, '--app', nome, '--convite', convite, '--id-jogo', id, '--pasta-save', saves.path, '--lingua', linguaAtual, '--canal', canal, if (janela != null) ...['--dentro', '$janela']]);
      p.stdout.transform(const Utf8Decoder(allowMalformed: true)).transform(const LineSplitter()).listen((l) {
        if (l == 'player: à vista') aoVer?.call();
      });
      unawaited(p.stderr.drain<void>());
      final c = await p.exitCode;
      if (c == 3) throw ErroNuvem('O jogo travou e foi fechado.');
      if (c != 0) throw ErroNuvem('O jogo falhou e foi fechado.');
    } on ProcessException catch (e) {
      Registro.erro('Abrir jogo: $e');
      throw ErroNuvem('O motor da Veyra não abriu. Reinstale a app.');
    } finally {
      _aberto = null;
      if (janela != null) JanelaApp.retomar(janela);
    }
  }

  /// Compartilha um texto. true = abriu a janela do sistema; false = ficou copiado.
  static Future<bool> compartilhar(String texto) async {
    if (Platform.isAndroid) {
      try {
        await _android.invokeMethod<void>('compartilhar', texto);
        return true;
      } on Exception catch (e) {
        Registro.erro('Compartilhar: $e');
      }
    }
    await Clipboard.setData(ClipboardData(text: texto));
    return false;
  }

  // ------------------------------------------------------------ arquivos no aparelho
  static final _reId = RegExp(r'^[0-9a-f-]{36}$');

  static Future<Directory> pastaDoProgresso(String id) async {
    // O id vem do servidor e vira nome de pasta: nada que nao seja um id passa daqui.
    if (!_reId.hasMatch(id)) throw ErroNuvem('Este jogo tem um endereço estranho e não foi aberto.');
    return Directory('${(await getApplicationSupportDirectory()).path}/progresso/$id').create(recursive: true);
  }

  static Future<bool> temProgresso(String id) async => (await pastaDoProgresso(id)).listSync().isNotEmpty;

  static Future<void> apagarProgresso(String id) async => (await pastaDoProgresso(id)).delete(recursive: true);

  static Future<Directory> _pastaJogos() async => Directory('${(await getApplicationSupportDirectory()).path}/jogos').create(recursive: true);

  static Future<File> _guardado(String arquivo) async => File('${(await _pastaJogos()).path}/${arquivo.split('/').last}');

  static Future<bool> baixado(String arquivo) async => (await _guardado(arquivo)).existsSync();

  static const _limite = 300 * 1024 * 1024;

  /// O arquivo do jogo no aparelho; descarrega-o se ainda nao estiver.
  static Future<File> obter(String arquivo, void Function(double) aoAndar) async {
    final f = await _guardado(arquivo);
    if (f.existsSync()) {
      try {
        f.setLastModifiedSync(DateTime.now()); // os jogados ha mais tempo saem primeiro
      } on FileSystemException {
        // so serve para a arrumacao
      }
      return f;
    }
    final b = await Nuvem.i.descarregarJogo(arquivo, aoAndar);
    final t = File('${f.path}.tmp');
    await t.writeAsBytes(b, flush: true);
    await t.rename(f.path);
    unawaited(_arrumar(f.path));
    return f;
  }

  static Future<List<(File, FileStat)>> _todos() async => [
        for (final f in (await _pastaJogos()).listSync())
          if (f is File) (f, f.statSync()),
      ]..sort((a, b) => a.$2.modified.compareTo(b.$2.modified));

  static Future<void> _arrumar(String menos) async {
    try {
      final l = await _todos();
      var total = l.fold<int>(0, (a, x) => a + x.$2.size);
      for (final (f, s) in l) {
        if (total <= _limite) break;
        if (f.path == menos) continue;
        f.deleteSync();
        total -= s.size;
      }
    } catch (e) {
      Registro.erro('Jogos guardados: $e');
    }
  }

  static Future<int> tamanho() async {
    try {
      return (await _todos()).fold<int>(0, (a, x) => a + x.$2.size);
    } catch (_) {
      return 0;
    }
  }

  static Future<void> limpar() async {
    try {
      for (final (f, _) in await _todos()) {
        f.deleteSync();
      }
    } catch (e) {
      Registro.erro('Jogos guardados: $e');
    }
  }
}
