import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'icones.dart';
import 'imagem.dart';
import 'motor.dart';
import 'nuvem.dart';
import 'posts.dart';
import 'registro.dart';

/// Uma partida de um jogo publicado: a conversa entre o jogo, que nunca toca na internet, e o servidor.
///
/// Vai tudo por dois arquivos numa pasta desta conta e deste jogo (ver `rede.rs`, no motor):
/// `entrada.json`, escrito aqui (quem joga, a nuvem dele e os rankings), e `saida.json`, escrito pelo jogo (o que mudou).
/// O jogo e de um estranho: o que vem em `saida.json` tem tamanho limitado aqui, e o servidor confere cada valor.
class Partida with WidgetsBindingObserver {
  Partida._(this.id, this.pasta);
  final String id;
  final Directory pasta;

  static const _maxSaida = 100 * 1024;
  static const _cada = Duration(seconds: 3);

  Map<String, dynamic> _entrada = {};
  Timer? _relogio;
  bool _mandando = false, _fim = false, _saiu = false;
  DateTime? _batida;

  static final _reId = RegExp(r'^[0-9a-f-]{36}$');

  static Future<Directory> _pastaDe(String id) async {
    if (!_reId.hasMatch(id)) throw ErroNuvem('Este jogo tem um endereço estranho e não foi aberto.');
    return Directory('${(await getApplicationSupportDirectory()).path}/canal/${Nuvem.i.usuarioId ?? 'convidado'}/$id');
  }

  /// Prepara a partida enquanto o jogo carrega. Sem internet vale o que ficou da ultima vez.
  static Future<Partida> preparar(String id) async {
    final p = Partida._(id, await _pastaDe(id));
    p.pasta.createSync(recursive: true);
    p._entrada = p._ler('entrada.json') ?? {};
    p._entrada.addAll({'nome': Nuvem.i.usuario ?? '', 'internet': false});
    try {
      if (Nuvem.i.logado) await p._comServidor().timeout(const Duration(seconds: 5));
    } on TimeoutException {
      // abre na mesma; o que faltar vai a meio da partida
    } on ErroNuvem catch (e) {
      Registro.erro('Nuvem do jogo: $e');
    }
    p._gravar();
    return p;
  }

  /// Um jogo por publicar: nada sai do aparelho e cada teste comeca do zero.
  static Future<Partida> teste(String id) async {
    final p = Partida._(id, await _pastaDe(id));
    if (p.pasta.existsSync()) p.pasta.deleteSync(recursive: true);
    p.pasta.createSync(recursive: true);
    p._entrada = {'nome': Nuvem.i.usuario ?? '', 'internet': true, 'enviado': 0};
    p._gravar();
    return p;
  }

  Future<void> _comServidor() async {
    await _mandar();
    final r = await Nuvem.i.abrirNuvemDoJogo(id);
    if (r == null) return;
    _entrada.addAll({'internet': true, 'nuvem': r['nuvem'], 'rankings': r['rankings']});
  }

  Map<String, dynamic>? _ler(String nome) {
    try {
      final f = File('${pasta.path}/$nome');
      if (!f.existsSync() || (nome == 'saida.json' && f.lengthSync() > _maxSaida)) return null;
      final j = jsonDecode(f.readAsStringSync());
      return j is Map<String, dynamic> ? j : null;
    } catch (_) {
      return null; // a meio de ser escrito, ou estragado: fica para a proxima
    }
  }

  void _gravar() {
    try {
      final t = File('${pasta.path}/entrada.tmp')..writeAsStringSync(jsonEncode(_entrada), flush: true);
      t.renameSync('${pasta.path}/entrada.json');
    } on FileSystemException catch (e) {
      Registro.erro('Partida: $e');
    }
  }

  int get _enviado => (_entrada['enviado'] as num?)?.toInt() ?? 0;

  /// Manda o que o jogo mudou, se mudou. true = a entrada tem coisas novas.
  Future<bool> _mandar() async {
    final s = _ler('saida.json');
    final vez = (s?['vez'] as num?)?.toInt() ?? 0;
    if (s == null || vez <= _enviado) return false;
    final nuvem = s['nuvem'] is Map ? s['nuvem'] as Map : const {}, pontos = s['pontos'] is Map ? s['pontos'] as Map : const {};
    try {
      final r = await Nuvem.i.mandarDoJogo(id, nuvem, pontos);
      if (r != null) _entrada['rankings'] = r;
    } on ErroRecusado catch (e) {
      // O servidor nao quer estes dados: insistir nao os torna bons.
      Registro.erro('Dados de um jogo recusados: $e');
    }
    // Sem isto, abrir o jogo sem internet a seguir mostrava a nuvem de antes.
    final minha = {...?(_entrada['nuvem'] as Map?)};
    for (final e in nuvem.entries) {
      e.value == null ? minha.remove(e.key) : minha[e.key] = e.value;
    }
    _entrada['nuvem'] = minha;
    _entrada['enviado'] = vez;
    return true;
  }

  Future<void> _passo() async {
    if (_mandando || _fim) return;
    _mandando = true;
    try {
      if (_batida == null || DateTime.now().difference(_batida!) > const Duration(seconds: 55)) {
        _batida = DateTime.now();
        unawaited(Nuvem.i.contar('estou_jogando', id));
      }
      final antes = _entrada['internet'];
      var mudou = false;
      try {
        mudou = await _mandar();
        if (mudou) _entrada['internet'] = true;
      } on ErroNuvem {
        _entrada['internet'] = false;
      }
      if (mudou || antes != _entrada['internet']) _gravar();
      if (mudou) unawaited(_porFotos());
    } finally {
      _mandando = false;
    }
  }

  bool _nasFotos = false;

  /// As fotos dos cinco primeiros de cada ranking e a minha, redondas, para o jogo as mostrar.
  Future<void> _porFotos() async {
    if (_nasFotos) return;
    _nasFotos = true;
    try {
      final eu = Nuvem.i.usuario ?? '';
      _entrada['foto'] = await _foto(eu, Posts.i.fotoDe(eu));
      for (final r in (_entrada['rankings'] as List? ?? const []).cast<Map>()) {
        for (final l in (r['linhas'] as List).take(5).cast<Map>()) {
          l['foto'] = await _foto('${l['nome']}', l['avatar'] as String?);
        }
      }
      _gravar();
    } catch (e) {
      Registro.erro('Fotos do ranking: $e');
    } finally {
      _nasFotos = false;
    }
  }

  Future<String> _foto(String usuario, String? url) async {
    final nome = 'f_${sha256.convert(utf8.encode('$usuario|$url')).toString().substring(0, 24)}.png';
    final f = File('${pasta.path}/fotos/$nome');
    if (f.existsSync()) return nome;
    const lado = 90.0;
    final gravador = ui.PictureRecorder(), c = Canvas(gravador);
    c.clipPath(Path()..addOval(const Rect.fromLTWH(0, 0, lado, lado)));
    final imagem = url == null ? null : await _imagem(url);
    if (imagem == null) {
      PintaPassaro(Passaro.fundoDe(usuario), semCara: true).paint(c, const Size.square(lado));
    } else {
      paintImage(canvas: c, rect: const Rect.fromLTWH(0, 0, lado, lado), image: imagem.image, fit: BoxFit.cover);
      imagem.dispose();
    }
    final desenho = gravador.endRecording();
    final i = await desenho.toImage(lado.toInt(), lado.toInt());
    final b = await i.toByteData(format: ui.ImageByteFormat.png);
    i.dispose();
    desenho.dispose();
    f.parent.createSync(recursive: true);
    final t = File('${f.path}.tmp')..writeAsBytesSync(b!.buffer.asUint8List());
    t.renameSync(f.path);
    return nome;
  }

  static Future<ImageInfo?> _imagem(String url) {
    final fim = Completer<ImageInfo?>();
    final s = ResizeImage(ImagemNuvem(url), width: 180).resolve(ImageConfiguration.empty);
    late final ImageStreamListener o;
    void acabar(ImageInfo? i) {
      s.removeListener(o);
      fim.isCompleted ? i?.dispose() : fim.complete(i);
    }

    o = ImageStreamListener((i, _) => acabar(i), onError: (_, __) => acabar(null));
    s.addListener(o);
    return fim.future.timeout(const Duration(seconds: 6), onTimeout: () => null);
  }

  /// O jogo abriu.
  void comecar() {
    unawaited(_porFotos());
    if (!Nuvem.i.logado) return;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_passo());
    _relogio = Timer.periodic(_cada, (_) => _passo());
  }

  /// No celular o jogo e outra tela: a partida acaba quando a app volta a frente.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (!Platform.isAndroid) return;
    if (s == AppLifecycleState.paused) _saiu = true;
    if (s == AppLifecycleState.resumed && _saiu) unawaited(acabar());
  }

  Future<void> acabar() async {
    if (_fim) return;
    _relogio?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (!Nuvem.i.logado) {
      _fim = true;
      return;
    }
    for (var i = 0; _mandando && i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    _fim = true;
    try {
      if (await _mandar()) _gravar();
    } on ErroNuvem {
      // vai na proxima vez que o jogo abrir
    }
    unawaited(Nuvem.i.contar('estou_jogando', null));
    acabou.value++;
  }

  /// Sobe quando uma partida acaba: a pagina do jogo le os rankings de novo.
  static final acabou = ValueNotifier(0);

  static Future<bool> temNuvem(String id) async {
    final p = Partida._(id, await _pastaDe(id));
    final n = p._ler('entrada.json')?['nuvem'];
    return n is Map && n.isNotEmpty || p._ler('saida.json') != null;
  }

  /// Apaga tudo o que o jogo guardou desta conta: no aparelho e na nuvem. Os pontos dos rankings ficam.
  static Future<void> apagar(String id) async {
    if (Nuvem.i.logado) await Nuvem.i.apagarNuvemDoJogo(id);
    final d = await _pastaDe(id);
    if (d.existsSync()) d.deleteSync(recursive: true);
    await Motor.apagarProgresso(id);
  }
}
