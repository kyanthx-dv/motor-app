import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';

import 'cartoes.dart';
import 'criar.dart';
import 'desenho_nucleo.dart';
import 'desenhos.dart';
import 'icones.dart';
import 'lingua.dart';
import 'paletas.dart';
import 'pecas.dart';
import 'registro.dart';
import 'tema.dart';

enum Ferramenta {
  pincel('Pincel', Ic.pincel, 'B'),
  borracha('Borracha', Ic.borracha, 'E'),
  balde('Balde', Ic.balde, 'G'),
  gotas('Pegar cor', Ic.gotas, 'I'),
  formas('Formas', Ic.formas, 'U'),
  selecionar('Selecionar', Ic.selecionar, 'M');

  const Ferramenta(this.nome, this.icone, this.tecla);
  final String nome, icone, tecla;
}

enum _Forma { linha, retangulo, elipse }

/// O editor de imagens. Guarda sozinho: voltar nunca perde o desenho.
class EditorDesenho extends StatefulWidget {
  const EditorDesenho(this.doc, this.id, {super.key, this.mudou = false});
  final Documento doc;
  final String id;

  /// Ja vem com algo por guardar (uma copia).
  final bool mudou;

  @override
  State<EditorDesenho> createState() => _EditorDesenhoState();
}

class _EditorDesenhoState extends State<EditorDesenho> with WidgetsBindingObserver {
  Documento get d => widget.doc;

  // Muda a cada redesenho da tela; os paineis so ouvem [_feito], que muda no fim de cada acao.
  final _tela = ValueNotifier(0), _feito = ValueNotifier(0);

  var _f = Ferramenta.pincel;
  var _forma = _Forma.retangulo;
  bool _cheia = true, _varinha = false, _espelhoX = false, _espelhoY = false, _grade = true;
  late final _tamanhos = d.suave ? {Ferramenta.pincel: 14, Ferramenta.borracha: 40, Ferramenta.formas: 8} : {Ferramenta.pincel: 1, Ferramenta.borracha: 2, Ferramenta.formas: 1};
  int get _maxTamanho => d.suave ? 150 : 32;
  bool _macio = false;
  double _forca = 1;
  int _cor = 0xFF8E4EC6;
  bool _misturar = false;
  List<int> _nele = const []; // as cores mais usadas neste desenho
  static Pedaco? _copiado; // vale entre desenhos

  int get _tamanho => _tamanhos[_f] ?? 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sujo = widget.mudou;
    _verCores();
    MinhasCores.i.ler().then((_) {
      if (mounted) setState(() {});
    });
    _compor();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _espera?.cancel();
    if (_sujo) unawaited(_guardar());
    for (final i in _imagens.values) {
      i.dispose();
    }
    _peca?.dispose();
    _tela.dispose();
    _feito.dispose();
    _foco.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ guardar
  bool _sujo = false;
  Timer? _espera;
  Future<void>? _aGuardar;

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed && _sujo) _guardar();
  }

  /// Um de cada vez, para dois guardados nao escreverem no mesmo arquivo.
  Future<bool> _guardar() async {
    _espera?.cancel();
    while (_aGuardar != null || _porFixar.isNotEmpty) {
      await (_aGuardar ?? _fila);
    }
    if (!_sujo) return true;
    _sujo = false;
    final c = Completer<void>();
    _aGuardar = c.future;
    try {
      await Desenhos.i.guardar(widget.id, d);
      return true;
    } catch (e) {
      _sujo = true;
      Registro.erro('Guardar desenho: $e');
      return false;
    } finally {
      _aGuardar = null;
      c.complete();
    }
  }

  Future<void> _sair() async {
    final deu = await _guardar();
    if (!mounted) return;
    if (!deu) {
      final sim = await showDialog<bool>(
        context: context,
        builder: (x) => AlertDialog(
          title: Text(tr('Não deu para guardar'), style: titulo(20)),
          content: Text(tr('Pode faltar espaço no aparelho. Se sair agora, perde o que mudou.')),
          actions: [
            TextButton(style: TextButton.styleFrom(foregroundColor: Cores.erro), onPressed: () => Navigator.pop(x, true), child: Text(tr('Sair assim'))),
            TextButton(onPressed: () => Navigator.pop(x, false), child: Text(tr('Ficar'))),
          ],
        ),
      );
      if (sim != true || !mounted) return;
      _sujo = false;
    }
    Navigator.of(context).pop();
  }

  // ------------------------------------------------------------ imagem na tela
  // Uma imagem por camada, pela lista de pixels: so se refaz a que mudou.
  final _imagens = Map<Uint32List, ui.Image>.identity();
  bool _aCompor = false, _outra = false, _outraAtual = false;

  /// [atual]: a camada atual foi pintada por cima, sem trocar de lista.
  Future<void> _compor({bool atual = false}) async {
    if (_aCompor) {
      _outra = true;
      _outraAtual |= atual;
      return;
    }
    _aCompor = true;
    final novas = [for (final c in d.camadas) if (!_imagens.containsKey(c.px) || (atual && identical(c.px, d.cam.px))) c.px];
    // Os pixels sao lidos ja aqui, antes de esperar: o desenho pode mudar entretanto.
    final l = await Future.wait([for (final p in novas) imagemDosPixels(p, d.l, d.a)]);
    _aCompor = false;
    if (!mounted) {
      for (final i in l) {
        i.dispose();
      }
      return;
    }
    for (final (i, p) in novas.indexed) {
      _imagens.remove(p)?.dispose();
      _imagens[p] = l[i];
    }
    if (!_outra) {
      final vivas = Set<Uint32List>.identity()..addAll([for (final c in d.camadas) c.px]);
      _imagens.removeWhere((p, i) {
        if (vivas.contains(p)) return false;
        i.dispose();
        return true;
      });
      _antigas = [for (final c in d.camadas) c.px];
    }
    _tela.value++;
    if (_outra) {
      final a = _outraAtual;
      _outra = _outraAtual = false;
      unawaited(_compor(atual: a));
    }
  }

  // Enquanto a imagem nova de uma camada nao chega, mostra-se a que estava no lugar dela.
  List<Uint32List> _antigas = const [];
  ui.Image? _imagemDa(int i) => _imagens[d.camadas[i].px] ?? (_antigas.length == d.camadas.length ? _imagens[_antigas[i]] : null);

  void _acabou() {
    _sujo = true;
    _contornar();
    _compor();
    if (_painel) _verCores();
    _feito.value++;
    _espera?.cancel();
    _espera = Timer(const Duration(seconds: 3), _guardar);
  }

  void _fazer(void Function() f) {
    if (_tracando) return;
    if (_porFixar.isNotEmpty) {
      // Um traco liso ainda esta a entrar na camada: a acao vem depois dele.
      _fila.then((_) {
        if (mounted) _fazer(f);
      });
      return;
    }
    f();
    _acabou();
  }

  // ------------------------------------------------------------ tracos lisos
  /// No modo normal o traco e um caminho desenhado por cima; ao largar entra nos pixels da camada.
  _Traco? _vivo;
  final _porFixar = <_Traco>[];
  Future<void> _fila = Future.value();

  void _fixar(_Traco t) {
    _porFixar.add(t);
    _fila = _fila.then((_) async {
      try {
        final limites = t.limites(d);
        final g = ui.PictureRecorder(), c = Canvas(g);
        final antes = _imagens[d.cam.px] ?? await imagemDosPixels(d.cam.px, d.l, d.a);
        c.drawImage(antes, Offset.zero, Paint());
        t.pintar(c, d);
        final f = g.endRecording(), img = await f.toImage(d.l, d.a);
        final px = await pixelsDaImagem(img);
        f.dispose();
        img.dispose();
        if (!mounted) return;
        d.trocar(px, limites.left.floor(), limites.top.floor(), limites.right.ceil(), limites.bottom.ceil());
        _imagens[d.cam.px] = await imagemDosPixels(d.cam.px, d.l, d.a);
      } catch (e) {
        Registro.erro('Traço: $e');
      }
      _porFixar.remove(t);
      if (mounted) _acabou();
    });
  }

  /// O contorno da selecao, em pixels do desenho.
  Path? _linhaSel;
  void _contornar() {
    final m = d.sel;
    if (m == null) {
      _linhaSel = null;
      return;
    }
    final p = Path(), l = d.l, a = d.a;
    int em(int x, int y) => x >= 0 && y >= 0 && x < l && y < a ? m[y * l + x] : 0;
    // As bordas seguidas viram um risco so: num desenho grande seriam milhares.
    for (var y = 0; y <= a; y++) {
      for (var x = 0; x < l; x++) {
        if (em(x, y) == em(x, y - 1)) continue;
        p.moveTo(x.toDouble(), y.toDouble());
        while (x < l && em(x, y) != em(x, y - 1)) {
          x++;
        }
        p.lineTo(x.toDouble(), y.toDouble());
      }
    }
    for (var x = 0; x <= l; x++) {
      for (var y = 0; y < a; y++) {
        if (em(x, y) == em(x - 1, y)) continue;
        p.moveTo(x.toDouble(), y.toDouble());
        while (y < a && em(x, y) != em(x - 1, y)) {
          y++;
        }
        p.lineTo(x.toDouble(), y.toDouble());
      }
    }
    _linhaSel = p;
  }

  // ------------------------------------------------------------ vista
  double _zoom = 0; // pontos por pixel; 0 = ainda por ajustar
  Offset _desloc = Offset.zero;
  Size _area = Size.zero;
  bool _mexida = false;

  void _ajustar(Size s) {
    if (s == _area && _zoom > 0) return;
    final centro = _zoom > 0 && _mexida ? (_area.center(Offset.zero) - _desloc) / _zoom : null;
    _area = s;
    if (centro != null) {
      _desloc = s.center(Offset.zero) - centro * _zoom;
      return;
    }
    _zoom = max(0.05, min((s.width - 32) / d.l, (s.height - 88) / d.a));
    _desloc = Offset((s.width - d.l * _zoom) / 2, (s.height - d.a * _zoom) / 2);
  }

  void _aproximar(double k, Offset em) {
    final z = (_zoom * k).clamp(0.05, 80.0);
    _desloc = em - (em - _desloc) * (z / _zoom);
    _zoom = z;
    _prender();
  }

  /// Fica sempre um pedaco do desenho a vista.
  void _prender() {
    _mexida = true;
    final w = d.l * _zoom, h = d.a * _zoom, f = min(60.0, min(w, h) / 2);
    _desloc = Offset(_desloc.dx.clamp(f - w, _area.width - f), _desloc.dy.clamp(f - h, _area.height - f));
    _tela.value++;
  }

  void _caber() {
    _mexida = false;
    _zoom = 0;
    _ajustar(_area);
    _tela.value++;
    setState(() {});
  }

  Offset _ponto(Offset p) => (p - _desloc) / _zoom;
  (int, int) _pixel(Offset p) => (((p.dx - _desloc.dx) / _zoom).floor(), ((p.dy - _desloc.dy) / _zoom).floor());

  // ------------------------------------------------------------ dedos e mouse
  final _dedos = <int, Offset>{};
  bool _tracando = false, _arrasta = false, _movendo = false;
  (int, int) _inicio = (0, 0), _ultimo = (0, 0);
  (Pedaco, int, int)? _solto;
  final _rato = ValueNotifier<Offset?>(null);
  bool _espaco = false;

  void _desceu(PointerDownEvent e) {
    _foco.requestFocus();
    _dedos[e.pointer] = e.localPosition;
    if (_dedos.length == 2) {
      _largar(desistir: true);
      _arrasta = true;
    } else if (_dedos.length == 1) {
      if (_espaco || e.buttons == kMiddleMouseButton || e.buttons == kSecondaryMouseButton) {
        _arrasta = true;
      } else {
        _arrasta = false;
        _comecar(_pixel(e.localPosition), _ponto(e.localPosition));
      }
    }
  }

  void _moveu(PointerMoveEvent e) {
    final antes = _dedos[e.pointer];
    if (antes == null) return;
    if (_arrasta) {
      final outros = [for (final x in _dedos.entries) if (x.key != e.pointer) x.value];
      _dedos[e.pointer] = e.localPosition;
      if (outros.isEmpty) {
        // Ficou um dedo depois de aproximar com dois: so arrasta com o mouse.
        if (e.kind == PointerDeviceKind.mouse) {
          _desloc += e.localPosition - antes;
          _prender();
        }
        return;
      }
      final o = outros.first, da = (antes - o).distance, dd = (e.localPosition - o).distance;
      _desloc += ((e.localPosition + o) - (antes + o)) / 2;
      if (da > 8 && dd > 8) _aproximar(dd / da, (e.localPosition + o) / 2);
      _prender();
      return;
    }
    _dedos[e.pointer] = e.localPosition;
    _rato.value = e.kind == PointerDeviceKind.mouse ? e.localPosition : null;
    if (!_tracando) return;
    if (_vivo != null) {
      _vivo!.ate(_ponto(e.localPosition));
      _tela.value++;
      return;
    }
    _continuar(_pixel(e.localPosition));
  }

  void _subiu(PointerEvent e) {
    _dedos.remove(e.pointer);
    if (_dedos.isEmpty) {
      _largar(desistir: e is PointerCancelEvent);
      _arrasta = false;
    }
  }

  void _sinal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || _tracando) return;
    _aproximar(exp(-e.scrollDelta.dy / 400), e.localPosition);
  }

  bool _podePintar() {
    if (d.cam.visivel) return true;
    aviso(context, tr('Esta camada está escondida.'));
    return false;
  }

  void _usarCor(int c) => setState(() {
        _cor = c;
        if (_f == Ferramenta.borracha || _f == Ferramenta.gotas || _f == Ferramenta.selecionar) _f = Ferramenta.pincel;
      });

  void _lembrarCor() => MinhasCores.i.usou(_cor);

  void _comecar((int, int) p, Offset o) {
    final (x, y) = p;
    _inicio = _ultimo = p;
    switch (_f) {
      case Ferramenta.gotas:
        _tracando = true;
        _pegar(p);
      case Ferramenta.balde:
        _tracando = _podePintar(); // pinta ao largar: ate la pode ser o primeiro dedo de um zoom
      case Ferramenta.pincel || Ferramenta.borracha || Ferramenta.formas:
        if (!_podePintar()) return;
        _tracando = true;
        if (d.suave) {
          _vivo = _Traco(o,
              cor: _f == Ferramenta.borracha ? null : Color(_cor).withValues(alpha: _forca),
              tamanho: _tamanho.toDouble(),
              forma: _f == Ferramenta.formas ? _forma : null,
              cheia: _cheia,
              macio: _macio,
              espelhoX: _espelhoX,
              espelhoY: _espelhoY);
          _tela.value++;
          return;
        }
        d.comecar();
        _pintar(p);
      case Ferramenta.selecionar:
        if (_porFixar.isNotEmpty) return;
        if (d.selecionado(x, y)) {
          if (!_podePintar()) return;
          _tracando = _movendo = true;
          _solto = d.levantar();
          _andou = Offset.zero;
          _mostrarPeca(_solto!.$1, Offset(_solto!.$2.toDouble(), _solto!.$3.toDouble()));
        } else {
          d.marcar();
          _tracando = true;
          _varinha ? d.varinha(x, y) : d.sel = null;
          _contornar();
          _tela.value++;
        }
    }
  }

  // O pedaco que se move e uma imagem a parte: so entra na camada ao largar.
  ui.Image? _peca;
  Offset _andou = Offset.zero, _pecaEm = Offset.zero;

  Future<void> _mostrarPeca(Pedaco p, Offset em) async {
    final i = await imagemDosPixels(p.px, p.l, p.a);
    if (!mounted || !_movendo || !identical(_solto?.$1, p)) return i.dispose();
    _peca?.dispose();
    _peca = i;
    _pecaEm = em;
    await _compor();
  }

  void _pegar((int, int) p) {
    final c = d.corVisivel(p.$1, p.$2);
    if (c >>> 24 != 0) setState(() => _cor = c | 0xFF000000);
  }

  void _pintar((int, int) p) {
    final cor = _f == Ferramenta.borracha ? null : _cor;
    final (x, y) = p;
    if (_f == Ferramenta.formas) {
      d.recomecar();
      final (a, b) = _inicio;
      _forma == _Forma.linha
          ? d.linha(a, b, x, y, cor, tamanho: _tamanho, forca: _forca, espelhoX: _espelhoX, espelhoY: _espelhoY)
          : d.forma(a, b, x, y, cor, elipse: _forma == _Forma.elipse, cheia: _cheia, tamanho: _tamanho, forca: _forca, espelhoX: _espelhoX, espelhoY: _espelhoY);
    } else {
      d.linha(_ultimo.$1, _ultimo.$2, x, y, cor, tamanho: _tamanho, forca: _f == Ferramenta.borracha ? 1 : _forca, espelhoX: _espelhoX, espelhoY: _espelhoY);
    }
    _ultimo = p;
    _compor(atual: true);
  }

  void _continuar((int, int) p) {
    if (p == _ultimo) return;
    if (_f == Ferramenta.gotas) {
      _ultimo = p;
      return _pegar(p);
    }
    if (_f == Ferramenta.balde) return;
    if (_f != Ferramenta.selecionar) return _pintar(p);
    _ultimo = p;
    if (_movendo) {
      _andou = Offset((p.$1 - _inicio.$1).toDouble(), (p.$2 - _inicio.$2).toDouble());
    } else if (!_varinha) {
      // So a moldura; a selecao faz-se ao largar.
      final tudo = Rect.fromLTWH(0, 0, d.l.toDouble(), d.a.toDouble());
      final r = Rect.fromLTRB(min(_inicio.$1, p.$1).toDouble(), min(_inicio.$2, p.$2).toDouble(), max(_inicio.$1, p.$1) + 1, max(_inicio.$2, p.$2) + 1).intersect(tudo);
      _linhaSel = r.width > 0 && r.height > 0 ? (Path()..addRect(r)) : null;
    }
    _tela.value++;
  }

  void _largar({bool desistir = false}) {
    if (!_tracando) return;
    _tracando = false;
    final vivo = _vivo;
    if (vivo != null) {
      _vivo = null;
      if (desistir) {
        _tela.value++;
        return;
      }
      _lembrarCor();
      _fixar(vivo);
      setState(() {});
      return;
    }
    final mover = _movendo, solto = _solto;
    _movendo = false;
    _solto = null;
    if (_f == Ferramenta.gotas) {
      if (!desistir) setState(() => _f = Ferramenta.pincel);
      return;
    }
    if (_f == Ferramenta.balde) {
      if (!desistir && d.balde(_inicio.$1, _inicio.$2, _cor, forca: _forca)) {
        _lembrarCor();
        _acabou();
        setState(() {});
      }
      return;
    }
    if (solto != null) {
      d.pousar(solto.$1, solto.$2 + _andou.dx.round(), solto.$3 + _andou.dy.round());
      // A peca fica a vista ate a camada nova estar pronta, para nao piscar.
      final peca = _peca;
      _compor().then((_) {
        if (!identical(peca, _peca)) return;
        _peca?.dispose();
        _peca = null;
        if (mounted) _tela.value++;
      });
    } else if (_f == Ferramenta.selecionar && !_varinha && _ultimo != _inicio) {
      d.selecionar(_inicio.$1, _inicio.$2, _ultimo.$1, _ultimo.$2);
    }
    d.acabar();
    if (desistir || (mover && _ultimo == _inicio)) {
      d.desistir();
      _contornar();
      _compor();
      return;
    }
    if (_f == Ferramenta.pincel || _f == Ferramenta.formas) _lembrarCor();
    _acabou();
    setState(() {});
  }

  // ------------------------------------------------------------ acoes
  void _desfazer() => _fazer(d.desfazer);
  void _refazer() => _fazer(d.refazer);

  void _copiar() {
    if (d.sel == null) return;
    _copiado = d.copiar().$1;
    aviso(context, tr('Copiado.'));
    setState(() {});
  }

  void _colar() {
    final p = _copiado;
    if (p == null || !_podePintar()) return;
    _fazer(() => d.colar(p, (d.l - p.l) ~/ 2, (d.a - p.a) ~/ 2));
    setState(() => _f = Ferramenta.selecionar);
  }

  void _apagar() {
    if (_podePintar()) _fazer(d.apagar);
  }

  void _desmarcar() => _fazer(() {
        d.marcar();
        d.sel = null;
      });

  void _transformar(Pedaco Function(Pedaco) f) {
    if (_podePintar()) _fazer(() => d.transformar(f));
  }

  Future<void> _exportar() async {
    final vezes = d.suave ? 1 : await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(title: Text(tr('Guardar como PNG'), style: titulo(20)), children: [
        for (final v in {1, 4, 8, 16, d.vezesPara(2048)}.where((v) => v * max(d.l, d.a) <= 4096))
          SimpleDialogOption(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
            onPressed: () => Navigator.pop(c, v),
            child: Row(children: [Expanded(child: Text(v == 1 ? tr('Tamanho real') : tr('{0} vezes maior', [v]), style: const TextStyle(fontWeight: FontWeight.w700))), Text('${d.l * v} × ${d.a * v}', style: apagado)]),
          ),
      ]),
    );
    if (vezes == null || !mounted) return;
    final nome = d.nome.replaceAll(RegExp(r'[^\p{L}\p{N} _-]', unicode: true), '_');
    try {
      final b = await pngDe(d, vezes: vezes);
      if (Platform.isAndroid || Platform.isIOS) {
        if (!await Gal.hasAccess(toAlbum: true) && !await Gal.requestAccess(toAlbum: true)) {
          if (mounted) aviso(context, tr('Sem permissão para guardar na galeria.'));
          return;
        }
        await Gal.putImageBytes(b, album: 'Veyra', name: nome);
        if (mounted) aviso(context, tr('Guardado na galeria, no álbum Veyra.'));
      } else {
        final onde = await getSaveLocation(suggestedName: '$nome.png', acceptedTypeGroups: const [XTypeGroup(label: 'PNG', extensions: ['png'])]);
        if (onde == null) return;
        await File(onde.path.toLowerCase().endsWith('.png') ? onde.path : '${onde.path}.png').writeAsBytes(b);
        if (mounted) aviso(context, tr('PNG guardado.'));
      }
    } catch (e) {
      Registro.erro('Exportar PNG: $e');
      if (mounted) aviso(context, tr('Não deu para guardar o PNG.'));
    }
  }

  Future<void> _renomear() async {
    final c = TextEditingController(text: d.nome);
    var tipo = d.tipo;
    final sim = await showDialog<bool>(
      context: context,
      builder: (x) => StatefulBuilder(
        builder: (x, mudar) => AlertDialog(
          title: Text(tr('Nome e tipo'), style: titulo(20)),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(controller: c, autofocus: true, maxLength: 40, onSubmitted: (_) => Navigator.pop(x, true)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final t in Desenhos.tipos) _Pilula(t, tipo == t, () => mudar(() => tipo = t))]),
          ]),
          actions: [
            TextButton(style: TextButton.styleFrom(foregroundColor: Cores.texto2), onPressed: () => Navigator.pop(x, false), child: Text(tr('Cancelar'))),
            TextButton(onPressed: () => Navigator.pop(x, true), child: Text(tr('Guardar'))),
          ],
        ),
      ),
    );
    if (sim == true && mounted) {
      setState(() {
        if (c.text.trim().isNotEmpty) d.nome = c.text.trim();
        d.tipo = tipo;
      });
      _acabou();
    }
    // A caixa ainda usa o campo enquanto se fecha.
    Future<void>.delayed(const Duration(seconds: 1), c.dispose);
  }

  Future<void> _apagarDesenho() async {
    final sim = await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        title: Text(tr('Apagar "{0}"?', [d.nome]), style: titulo(20)),
        content: Text(tr('Não dá para desfazer.')),
        actions: [
          TextButton(style: TextButton.styleFrom(foregroundColor: Cores.texto2), onPressed: () => Navigator.pop(x, false), child: Text(tr('Cancelar'))),
          TextButton(style: TextButton.styleFrom(foregroundColor: Cores.erro), onPressed: () => Navigator.pop(x, true), child: Text(tr('Apagar'))),
        ],
      ),
    );
    if (sim != true || !mounted) return;
    _espera?.cancel();
    while (_aGuardar != null) {
      await _aGuardar;
    }
    _sujo = false;
    await Desenhos.i.apagar(widget.id);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _menu() {
    PopupMenuItem<VoidCallback> item(String icone, String nome, VoidCallback f, {bool? ligado, Color? cor}) => PopupMenuItem(
          value: f,
          height: 46,
          child: Row(children: [
            Icone(icone, tamanho: 21, cor: cor ?? Cores.texto),
            const SizedBox(width: 13),
            Expanded(child: Text(nome, style: TextStyle(fontWeight: FontWeight.w700, color: cor ?? Cores.texto))),
            if (ligado == true) Icone(Ic.certo, tamanho: 20, cor: Cores.menta),
          ]),
        );
    return PopupMenuButton<VoidCallback>(
      tooltip: tr('Mais opções'),
      icon: Icone(Ic.pontos),
      color: Cores.cartao,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: (f) => f(),
      itemBuilder: (_) => [
        item(Ic.lapis, tr('Nome e tipo'), _renomear),
        item(Ic.baixar, tr('Guardar como PNG'), _exportar),
        item(Ic.comentar, tr('Publicar'), () => publicarDesenho(context, d)),
        item(Ic.pessoa, tr('Usar como foto de perfil'), () {
          if (comConta(context, tr('trocar a foto'))) usarComoFoto(context, d);
        }),
        const PopupMenuDivider(),
        item(Ic.virarH, tr('Virar para o lado'), () => _transformar((p) => p.virado(deitado: true))),
        item(Ic.virarV, tr('Virar de cabeça para baixo'), () => _transformar((p) => p.virado(deitado: false))),
        item(Ic.girar, tr('Girar'), () => _transformar((p) => p.girado())),
        const PopupMenuDivider(),
        item(Ic.virarH, tr('Espelhar os lados ao pintar'), () => setState(() => _espelhoX = !_espelhoX), ligado: _espelhoX),
        item(Ic.virarV, tr('Espelhar em cima e em baixo'), () => setState(() => _espelhoY = !_espelhoY), ligado: _espelhoY),
        if (!d.suave) item(Ic.grade, tr('Grade'), () => setState(() => _grade = !_grade), ligado: _grade),
        const PopupMenuDivider(),
        item(Ic.lixo, tr('Apagar desenho'), _apagarDesenho, cor: Cores.erro),
      ],
    );
  }

  // ------------------------------------------------------------ teclado
  final _foco = FocusNode();

  KeyEventResult _tecla(FocusNode n, KeyEvent e) {
    // Quem escreve o nome ou o codigo da cor nao esta a escolher ferramentas.
    if (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space) {
      _espaco = e is! KeyUpEvent;
      return KeyEventResult.handled;
    }
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final t = HardwareKeyboard.instance, ctrl = t.isControlPressed || t.isMetaPressed;
    final f = <LogicalKeyboardKey, VoidCallback>{
      if (ctrl) ...{
        LogicalKeyboardKey.keyZ: t.isShiftPressed ? _refazer : _desfazer,
        LogicalKeyboardKey.keyY: _refazer,
        LogicalKeyboardKey.keyC: _copiar,
        LogicalKeyboardKey.keyV: _colar,
        LogicalKeyboardKey.keyX: () {
          if (d.sel == null) return;
          _copiar();
          _apagar();
        },
        LogicalKeyboardKey.keyA: () => _fazer(() {
              d.marcar();
              d.selecionar(0, 0, d.l - 1, d.a - 1);
              setState(() => _f = Ferramenta.selecionar);
            }),
        LogicalKeyboardKey.keyS: () async {
          if (await _guardar() && mounted) aviso(context, tr('Guardado.'));
        },
        LogicalKeyboardKey.digit0: _caber,
      } else ...{
        LogicalKeyboardKey.delete: () {
          if (d.sel != null) _apagar();
        },
        LogicalKeyboardKey.escape: () {
          if (d.sel != null) _desmarcar();
        },
        LogicalKeyboardKey.bracketLeft: () => _mudarTamanho(_tamanho - (d.suave ? 5 : 1)),
        LogicalKeyboardKey.bracketRight: () => _mudarTamanho(_tamanho + (d.suave ? 5 : 1)),
        for (final x in Ferramenta.values) LogicalKeyboardKey(x.tecla.toLowerCase().codeUnitAt(0)): () => _escolher(x),
      },
    }[k];
    if (f == null) return KeyEventResult.ignored;
    f();
    return KeyEventResult.handled;
  }

  void _escolher(Ferramenta f) {
    if (!_tracando) setState(() => _f = f);
  }

  void _mudarTamanho(int t) {
    if (_tamanhos.containsKey(_f)) setState(() => _tamanhos[_f] = t.clamp(1, _maxTamanho));
  }

  // ------------------------------------------------------------ pecas da tela
  Widget _quadro() => LayoutBuilder(builder: (context, c) {
        _ajustar(c.biggest);
        return MouseRegion(
          cursor: SystemMouseCursors.precise,
          onHover: (e) => _rato.value = e.localPosition,
          onExit: (_) => _rato.value = null,
          child: Listener(
            key: const ValueKey('quadro'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: _desceu,
            onPointerMove: _moveu,
            onPointerUp: _subiu,
            onPointerCancel: _subiu,
            onPointerSignal: _sinal,
            onPointerPanZoomUpdate: (e) {
              _desloc += e.panDelta;
              _prender();
            },
            child: Semantics(
              label: tr('Desenho {0}, {1} por {2}', [d.nome, d.l, d.a]),
              child: ClipRect(
                child: RepaintBoundary(
                  child: CustomPaint(size: Size.infinite, painter: _Pintor(this)),
                ),
              ),
            ),
          ),
        );
      });

  Widget _escala(bool largo) => Material(
        color: Cores.cartao,
        borderRadius: BorderRadius.circular(12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (largo) BotaoIcone(Ic.menos, tr('Afastar'), aoTocar: () => _aproximar(1 / 1.4, _area.center(Offset.zero))),
          Tooltip(
            message: tr('Ver o desenho todo'),
            child: Toque(
              aoTocar: _caber,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                child: ValueListenableBuilder(valueListenable: _tela, builder: (_, __, ___) => Text('${(_zoom * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
              ),
            ),
          ),
          if (largo) BotaoIcone(Ic.mais, tr('Aproximar'), aoTocar: () => _aproximar(1.4, _area.center(Offset.zero))),
        ]),
      );

  Widget _ferramenta(Ferramenta f, {bool largo = false}) {
    final sim = f == _f;
    return Tooltip(
      message: largo ? '${tr(f.nome)} (${f.tecla})' : tr(f.nome),
      child: Semantics(
        selected: sim,
        child: Toque(
          aoTocar: () => _escolher(f),
          nome: tr(f.nome),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: largo ? 48 : null,
            height: largo ? 48 : 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: sim ? Cores.mentaFundo : Colors.transparent, borderRadius: BorderRadius.circular(12)),
            child: Icone(f.icone, cor: sim ? Cores.menta : Cores.texto),
          ),
        ),
      ),
    );
  }

  Widget _desliza(String nome, double v, double a, double b, String texto, void Function(double) f, {double? largura, VoidCallback? antes}) => SizedBox(
        width: largura,
        child: Row(children: [
          Text(nome, style: apagado.copyWith(fontWeight: FontWeight.w700)),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(trackHeight: 5, activeTrackColor: Cores.menta, thumbColor: Cores.menta, inactiveTrackColor: Cores.linha, overlayShape: SliderComponentShape.noOverlay, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9)),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Slider(value: v, min: a, max: b, label: texto, semanticFormatterCallback: (_) => '$nome $texto', onChangeStart: antes == null ? null : (_) => antes(), onChanged: f)),
            ),
          ),
          SizedBox(width: 30, child: Text(texto, style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      );

  /// O que se pode mudar na ferramenta escolhida.
  List<Widget> _opcoes(bool largo) {
    Widget tam([String? nome]) => _desliza(nome ?? tr('Tamanho'), _tamanho.toDouble(), 1, _maxTamanho.toDouble(), '$_tamanho', (v) => _mudarTamanho(v.round()), largura: largo ? 240 : null);
    Widget icone(String ic, String nome, bool sim, VoidCallback f) => Tooltip(
          message: nome,
          child: Semantics(
            selected: sim,
            child: Toque(
              aoTocar: f,
              nome: nome,
              child: Container(width: 44, height: 40, alignment: Alignment.center, decoration: BoxDecoration(color: sim ? Cores.mentaFundo : Cores.cartao2, borderRadius: BorderRadius.circular(10)), child: Icone(ic, tamanho: 21, cor: sim ? Cores.menta : Cores.texto)),
            ),
          ),
        );
    return switch (_f) {
      Ferramenta.pincel || Ferramenta.borracha => [largo ? tam() : Expanded(child: tam(d.suave ? '' : tr('Tamanho'))), if (d.suave) _Pilula(tr('Macio'), _macio, () => setState(() => _macio = !_macio))],
      Ferramenta.balde => [largo ? Text(tr('Toque na área para pintar'), style: apagado) : Flexible(child: Text(tr('Toque na área para pintar'), maxLines: 2, style: apagado))],
      Ferramenta.gotas => [largo ? Text(tr('Toque numa cor do desenho'), style: apagado) : Flexible(child: Text(tr('Toque numa cor do desenho'), maxLines: 2, style: apagado))],
      Ferramenta.formas => [
          icone(Ic.linha, tr('Linha'), _forma == _Forma.linha, () => setState(() => _forma = _Forma.linha)),
          icone(Ic.retangulo, tr('Retângulo'), _forma == _Forma.retangulo, () => setState(() => _forma = _Forma.retangulo)),
          icone(Ic.elipse, tr('Elipse'), _forma == _Forma.elipse, () => setState(() => _forma = _Forma.elipse)),
          if (_forma != _Forma.linha) _Pilula(tr('Cheia'), _cheia, () => setState(() => _cheia = !_cheia)),
          if (_forma == _Forma.linha || !_cheia) largo ? tam() : Expanded(child: tam('')),
        ],
      Ferramenta.selecionar => [
          icone(Ic.selecionar, tr('Selecionar um retângulo'), !_varinha, () => setState(() => _varinha = false)),
          icone(Ic.varinha, tr('Varinha: selecionar a mesma cor'), _varinha, () => setState(() => _varinha = true)),
          SizedBox(height: 26, child: VerticalDivider(width: 8, color: Cores.linha)),
          if (d.sel != null) ...[
            BotaoIcone(Ic.copiar, tr('Copiar'), aoTocar: _copiar),
            BotaoIcone(Ic.lixo, tr('Apagar o que está selecionado'), aoTocar: _apagar),
            BotaoIcone(Ic.fechar, tr('Tirar a seleção'), aoTocar: _desmarcar),
          ],
          if (_copiado != null) TextButton(onPressed: _colar, child: Text(tr('Colar'))),
        ],
    };
  }

  Widget _quadrado(int c, double altura, {double? largura, VoidCallback? depois}) => Semantics(
        selected: c == _cor,
        child: Toque(
          aoTocar: () {
            _usarCor(c);
            depois?.call();
          },
          raio: 10,
          nome: tr('Cor {0}', [_hex(c)]),
          child: Container(
            width: largura,
            height: altura,
            padding: const EdgeInsets.all(3),
            decoration: c == _cor ? BoxDecoration(borderRadius: BorderRadius.circular(11), border: Border.all(width: 2.5, color: Cores.texto)) : null,
            child: DecoratedBox(decoration: BoxDecoration(color: Color(c), borderRadius: BorderRadius.circular(8), border: Border.all(color: Cores.linha))),
          ),
        ),
      );

  static String _hex(int c) => '#${(c & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// A fila por baixo da tela: as ultimas usadas e depois os tons medios e claros da paleta.
  List<int> get _cores {
    final p = MinhasCores.i.cores, r = MinhasCores.i.recentes;
    final l = MinhasCores.i.paleta == MinhasCores.aba ? p : [...p.sublist(16, 24), ...p.sublist(24, 32), ...p.sublist(8, 16)];
    return [...r, for (final c in l) if (!r.contains(c)) c];
  }

  void _verCores() => _nele = d.suave ? const [] : d.coresUsadas(6);

  Widget _escolheCor(void Function(void Function()) mudar, {required bool forca}) {
    final m = MinhasCores.i, minhas = m.paleta == MinhasCores.aba, guardada = m.guardadas.contains(_cor);
    Widget seis(String nome, List<int> l) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nome, style: TextStyle(fontSize: 14, color: Cores.texto2)),
            const SizedBox(height: 4),
            Row(children: [for (var i = 0; i < 6; i++) Expanded(child: i < l.length ? _quadrado(l[i], 36, depois: () => mudar(() {})) : const SizedBox.shrink())]),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: Color(_cor), borderRadius: BorderRadius.circular(13), border: Border.all(width: 2, color: Cores.linha))),
          const SizedBox(width: 12),
          Expanded(child: Text(_hex(_cor), maxLines: 1, overflow: TextOverflow.ellipsis, style: forte)),
          BotaoIcone(guardada ? Ic.lixo : Ic.guardar, guardada ? tr('Tirar das minhas cores') : tr('Guardar nas minhas cores'), aoTocar: () {
            if (!m.alternar(_cor)) return aviso(context, tr('Já tem {0} cores guardadas.', [MinhasCores.maximo]));
            mudar(() {});
          }),
          // No painel estreito do PC so cabe o icone.
          if (!forca)
            BotaoIcone(Ic.paleta, tr('Misturar uma cor'), cor: _misturar ? Cores.menta : null, aoTocar: () => mudar(() => _misturar = !_misturar))
          else
            TextButton(style: TextButton.styleFrom(backgroundColor: _misturar ? Cores.mentaFundo : null), onPressed: () => mudar(() => _misturar = !_misturar), child: Text(tr('Misturar'))),
        ]),
        const SizedBox(height: 12),
        if (_misturar) ...[EscolheCor(_cor, (c) => mudar(() => _cor = c)), const SizedBox(height: 14)],
        if (forca) ...[_desliza(tr('Força'), _forca, 0.05, 1, '${(_forca * 100).round()}', (v) => mudar(() => _forca = v)), const SizedBox(height: 12)],
        if (_nele.isNotEmpty) seis(tr('Neste desenho'), _nele),
        if (m.recentes.isNotEmpty) seis(tr('Usadas há pouco'), m.recentes),
        const SizedBox(height: 4),
        Wrap(spacing: 7, runSpacing: 7, children: [
          for (final n in [...paletas.keys, MinhasCores.aba])
            Semantics(
              selected: n == m.paleta,
              child: Toque(
                aoTocar: () => mudar(() {
                  m.paleta = n;
                  m.guardar();
                }),
                raio: 11,
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  decoration: BoxDecoration(color: n == m.paleta ? Cores.mentaFundo : Cores.cartao2, borderRadius: BorderRadius.circular(11)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: Text(tr(n), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: n == m.paleta ? Cores.menta : Cores.texto)))]),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        if (minhas && m.guardadas.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(tr('Escolha uma cor e toque em guardar, ao lado do código, para a ter aqui em todos os desenhos.'), style: apagado))
        else
          for (var i = 0; i < m.cores.length; i += 8)
            Row(children: [for (var k = i; k < i + 8; k++) Expanded(child: k < m.cores.length ? _quadrado(m.cores[k], forca ? 42 : 34, depois: () => mudar(() {})) : const SizedBox.shrink())]),
      ]);
  }

  Future<void> _folha(String nome, Widget Function(void Function(void Function())) corpo) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Cores.cartao,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (c) => StatefulBuilder(
          builder: (c, refaz) => Padding(
            padding: EdgeInsets.fromLTRB(18, 14, 18, 18 + baseTapada(c)),
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [Expanded(child: Text(nome, style: titulo(20))), BotaoIcone(Ic.fechar, tr('Fechar'), aoTocar: () => Navigator.pop(c))]),
                const SizedBox(height: 8),
                corpo((f) {
                  setState(f);
                  refaz(() {});
                }),
              ]),
            ),
          ),
        ),
      );

  Widget _camadas({required bool titulado}) => ValueListenableBuilder(
        valueListenable: _feito,
        builder: (context, versao, _) {
          void acao(void Function() f) => _fazer(f);
          void nova() {
            if (d.camadas.length >= d.maxCamadas) return aviso(context, tr('O máximo são {0} camadas.', [d.maxCamadas]));
            acao(d.novaCamada);
          }

          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(child: titulado ? Text(tr('Camadas'), style: titulo(18)) : Text(tr('A de cima tapa as de baixo.'), style: apagado)),
              BotaoIcone(Ic.mais, tr('Nova camada'), aoTocar: nova),
            ]),
            for (var i = d.camadas.length - 1; i >= 0; i--)
              Semantics(
                selected: i == d.atual,
                child: Toque(
                  aoTocar: () => acao(() => d.atual = i),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.fromLTRB(8, 6, 2, 6),
                    decoration: BoxDecoration(color: i == d.atual ? Cores.mentaFundo : null, borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      ClipRRect(borderRadius: BorderRadius.circular(8), child: ColoredBox(color: const Color(0xFFE3E8EF), child: CustomPaint(size: const Size.square(42), painter: _MiniCamada(d.camadas[i].px, d.l, d.a)))),
                      const SizedBox(width: 12),
                      Expanded(child: Text(d.camadas[i].nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: d.camadas[i].visivel ? null : Cores.texto2))),
                      BotaoIcone(d.camadas[i].visivel ? Ic.olho : Ic.olhoFechado, d.camadas[i].visivel ? tr('Esconder') : tr('Mostrar'), cor: d.camadas[i].visivel ? null : Cores.texto2, aoTocar: () => acao(() {
                        d.marcar();
                        d.mudarCamada(i, visivel: !d.camadas[i].visivel);
                      })),
                    ]),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            _desliza(tr('Opacidade'), d.cam.opacidade, 0, 1, '${(d.cam.opacidade * 100).round()}', (v) => acao(() => d.mudarCamada(d.atual, opacidade: v)), antes: d.marcar),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              BotaoIcone(Ic.cima, tr('Subir a camada'), aoTocar: d.atual == d.camadas.length - 1 ? null : () => acao(() => d.moverCamada(1)), cor: d.atual == d.camadas.length - 1 ? Cores.linha : null),
              BotaoIcone(Ic.baixo, tr('Descer a camada'), aoTocar: d.atual == 0 ? null : () => acao(() => d.moverCamada(-1)), cor: d.atual == 0 ? Cores.linha : null),
              BotaoIcone(Ic.copiar, tr('Duplicar a camada'), aoTocar: d.camadas.length >= d.maxCamadas ? null : () => acao(d.duplicarCamada), cor: d.camadas.length >= d.maxCamadas ? Cores.linha : null),
              BotaoIcone(Ic.juntar, tr('Juntar com a de baixo'), aoTocar: d.atual == 0 ? null : () => acao(d.juntarComABaixo), cor: d.atual == 0 ? Cores.linha : null),
              BotaoIcone(Ic.lixo, tr('Apagar a camada'), aoTocar: d.camadas.length < 2 ? null : () => acao(d.apagarCamada), cor: d.camadas.length < 2 ? Cores.linha : null),
            ]),
          ]);
        },
      );

  Widget _voltas() => ValueListenableBuilder(
        valueListenable: _feito,
        builder: (_, __, ___) => Row(mainAxisSize: MainAxisSize.min, children: [
          BotaoIcone(Ic.desfazer, tr('Desfazer'), aoTocar: d.podeDesfazer ? _desfazer : null, cor: d.podeDesfazer ? null : Cores.texto2.withValues(alpha: 0.5)),
          BotaoIcone(Ic.refazer, tr('Refazer'), aoTocar: d.podeRefazer ? _refazer : null, cor: d.podeRefazer ? null : Cores.texto2.withValues(alpha: 0.5)),
        ]),
      );

  Widget _nome() => Text.rich(TextSpan(text: d.nome, style: titulo(16), children: [TextSpan(text: '  ${d.l} × ${d.a}', style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w700, fontSize: 14, color: Cores.texto2))]), maxLines: 1, overflow: TextOverflow.ellipsis);

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context);
    _painel = largo;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _sair();
      },
      child: Focus(
        focusNode: _foco,
        autofocus: true,
        onKeyEvent: _tecla,
        child: Scaffold(
          backgroundColor: Cores.cartao,
          resizeToAvoidBottomInset: false,
          body: SafeArea(child: largo ? _pc() : _celular()),
        ),
      ),
    );
  }

  Widget _celular() => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
          child: Row(children: [
            BotaoIcone(Ic.voltar, tr('Voltar'), aoTocar: _sair),
            _voltas(),
            BotaoIcone(Ic.camadas, tr('Camadas'), aoTocar: () => _folha(tr('Camadas'), (_) => _camadas(titulado: false))),
            _menu(),
            Expanded(child: Align(alignment: Alignment.centerRight, child: Botao(tr('Guardar'), altura: 42, compacto: true, aoTocar: _sair))),
          ]),
        ),
        Expanded(
          child: ColoredBox(
            color: Cores.cartao2,
            child: Stack(children: [
              Positioned.fill(child: _quadro()),
              Positioned(left: 16, top: 12, right: 16, child: IgnorePointer(child: _nome())),
              Positioned(right: 12, bottom: 12, child: _escala(false)),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(children: [
            SizedBox(
              height: 46,
              child: _f == Ferramenta.selecionar
                  ? ListView.separated(scrollDirection: Axis.horizontal, itemCount: _opcoes(false).length, separatorBuilder: (_, __) => const SizedBox(width: 6), itemBuilder: (_, i) => Center(child: _opcoes(false)[i]))
                  : _f == Ferramenta.formas
                  ? Row(children: [for (final (i, w) in _opcoes(false).indexed) ...[if (i > 0) const SizedBox(width: 6), w]])
                  : Row(children: [SizedBox(width: 84, child: Text(tr(_f.nome), style: forte)), ..._opcoes(false)]),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 52,
              child: Row(children: [
                Toque(
                  aoTocar: () {
                    _verCores();
                    _folha(tr('Cores'), (mudar) => _escolheCor(mudar, forca: true));
                  },
                  raio: 15,
                  nome: tr('Escolher outra cor'),
                  child: Container(width: 52, height: 52, decoration: BoxDecoration(color: Color(_cor), borderRadius: BorderRadius.circular(15), border: Border.all(width: 3, color: Cores.texto2))),
                ),
                const SizedBox(width: 12),
                Expanded(child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: _cores.length, separatorBuilder: (_, __) => const SizedBox(width: 10), itemBuilder: (_, i) => Center(child: _quadrado(_cores[i], 42, largura: 42)))),
              ]),
            ),
            const SizedBox(height: 10),
            Divider(color: Cores.linha),
            const SizedBox(height: 8),
            Row(children: [for (final f in Ferramenta.values) Expanded(child: _ferramenta(f))]),
          ]),
        ),
      ]);

  bool _painel = false; // no PC as cores estao sempre a vista

  Widget _pc() => Column(children: [
        Container(
          height: 62,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Cores.linha))),
          child: Row(children: [
            BotaoIcone(Ic.voltar, tr('Voltar'), aoTocar: _sair),
            const SizedBox(width: 6),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 250), child: _nome()),
            const SizedBox(width: 10),
            _voltas(),
            SizedBox(height: 30, child: VerticalDivider(width: 24, color: Cores.linha)),
            // Em janelas estreitas as opcoes rolam em vez de saltar da barra.
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  Text(tr(_f.nome), style: forte),
                  const SizedBox(width: 18),
                  for (final w in _opcoes(true)) ...[w, const SizedBox(width: 8)],
                  if (const {Ferramenta.pincel, Ferramenta.balde, Ferramenta.formas}.contains(_f)) ...[
                    const SizedBox(width: 12),
                    _desliza(tr('Força'), _forca, 0.05, 1, '${(_forca * 100).round()}', (v) => setState(() => _forca = v), largura: 230),
                  ],
                ]),
              ),
            ),
            _menu(),
            const SizedBox(width: 6),
            Botao(tr('Exportar'), principal: false, altura: 42, aoTocar: _exportar),
            const SizedBox(width: 10),
            Botao(tr('Guardar'), altura: 42, aoTocar: _sair),
          ]),
        ),
        Expanded(
          child: Row(children: [
            Container(
              width: 68,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(border: Border(right: BorderSide(color: Cores.linha))),
              child: Column(children: [for (final f in Ferramenta.values) Padding(padding: const EdgeInsets.only(bottom: 6), child: _ferramenta(f, largo: true))]),
            ),
            Expanded(
              child: ColoredBox(
                color: Cores.cartao2,
                child: Stack(children: [Positioned.fill(child: _quadro()), Positioned(right: 16, bottom: 16, child: _escala(true))]),
              ),
            ),
            Container(
              width: 292,
              decoration: BoxDecoration(border: Border(left: BorderSide(color: Cores.linha))),
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Text(tr('Cores'), style: titulo(18)),
                const SizedBox(height: 10),
                ValueListenableBuilder(valueListenable: _feito, builder: (_, __, ___) => _escolheCor(setState, forca: false)),
                const SizedBox(height: 20),
                _camadas(titulado: true),
              ]),
            ),
          ]),
        ),
      ]);
}

/// Um traco liso, em pixels do desenho. O mesmo codigo mostra-o enquanto se faz e pinta-o na camada.
class _Traco {
  _Traco(this.de, {required this.cor, required this.tamanho, required this.forma, required this.cheia, required this.macio, required this.espelhoX, required this.espelhoY}) : _fim = de {
    _caminho.moveTo(de.dx, de.dy);
  }
  final Offset de;
  final Color? cor; // null = borracha
  final double tamanho;
  final _Forma? forma; // null = mao livre
  final bool cheia, macio, espelhoX, espelhoY;
  final _caminho = Path();
  Offset _fim;
  bool _mexeu = false;

  void ate(Offset p) {
    if ((p - _fim).distance < 0.5) return;
    // Passa pelo meio dos pontos em curva: a mao treme e o traco fica liso.
    if (forma == null) _caminho.quadraticBezierTo(_fim.dx, _fim.dy, (_fim.dx + p.dx) / 2, (_fim.dy + p.dy) / 2);
    _fim = p;
    _mexeu = true;
  }

  double get _desfoque => macio ? tamanho * 0.28 : 0;

  Rect limites(Documento d) {
    if (espelhoX || espelhoY) return Rect.fromLTWH(0, 0, d.l.toDouble(), d.a.toDouble());
    return (forma == null ? _caminho.getBounds().expandToInclude(Rect.fromPoints(de, _fim)) : Rect.fromPoints(de, _fim)).inflate(tamanho / 2 + _desfoque * 3 + 2);
  }

  void pintar(Canvas c, Documento d) {
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, d.l.toDouble(), d.a.toDouble()));
    if (d.sel != null) {
      final (x, y, w, h) = d.caixa;
      c.clipRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()));
    }
    _um(c);
    if (espelhoX) _virado(c, d, true, false);
    if (espelhoY) _virado(c, d, false, true);
    if (espelhoX && espelhoY) _virado(c, d, true, true);
    c.restore();
  }

  void _virado(Canvas c, Documento d, bool x, bool y) {
    c.save();
    c.translate(x ? d.l.toDouble() : 0, y ? d.a.toDouble() : 0);
    c.scale(x ? -1 : 1, y ? -1 : 1);
    _um(c);
    c.restore();
  }

  void _um(Canvas c) {
    final cheio = forma != null && forma != _Forma.linha && cheia;
    final t = Paint()
      ..color = cor ?? const Color(0xFF000000)
      ..blendMode = cor == null ? BlendMode.dstOut : BlendMode.srcOver
      ..style = cheio ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = tamanho
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = macio && forma == null ? MaskFilter.blur(BlurStyle.normal, _desfoque) : null;
    switch (forma) {
      case null:
        _mexeu ? c.drawPath(Path.from(_caminho)..lineTo(_fim.dx, _fim.dy), t) : c.drawCircle(de, tamanho / 2, t..style = PaintingStyle.fill);
      case _Forma.linha:
        c.drawLine(de, _fim, t);
      case _Forma.retangulo:
        c.drawRect(Rect.fromPoints(de, _fim), t..strokeJoin = StrokeJoin.miter);
      case _Forma.elipse:
        c.drawOval(Rect.fromPoints(de, _fim), t);
    }
  }
}

class _Pilula extends StatelessWidget {
  const _Pilula(this.nome, this.sim, this.aoTocar);
  final String nome;
  final bool sim;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: sim,
        child: Toque(
          aoTocar: aoTocar,
          raio: 10,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: sim ? Cores.mentaFundo : Cores.cartao2, borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Text(tr(nome), style: TextStyle(fontWeight: FontWeight.w700, color: sim ? Cores.menta : Cores.texto))]),
          ),
        ),
      );
}

/// Quadro de cor, barra do arco-iris e o codigo.
class EscolheCor extends StatefulWidget {
  const EscolheCor(this.cor, this.mudar, {super.key});
  final int cor;
  final void Function(int) mudar;

  @override
  State<EscolheCor> createState() => _EscolheCorState();
}

class _EscolheCorState extends State<EscolheCor> {
  late HSVColor _c = HSVColor.fromColor(Color(widget.cor));
  late final _codigo = TextEditingController(text: _hex(widget.cor));
  final _foco = FocusNode();

  static String _hex(int c) => (c & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void didUpdateWidget(EscolheCor o) {
    super.didUpdateWidget(o);
    // So quando a cor veio de fora: preto e cinza nao guardam o tom, e a barra saltava.
    if (widget.cor != _c.toColor().toARGB32()) _c = HSVColor.fromColor(Color(widget.cor));
    if (!_foco.hasFocus) _codigo.text = _hex(widget.cor);
  }

  @override
  void dispose() {
    _codigo.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _por(HSVColor c) {
    setState(() => _c = c);
    widget.mudar(c.toColor().toARGB32());
  }

  Widget _arrasta(double altura, CustomPainter p, void Function(double x, double y) f, String nome) => LayoutBuilder(builder: (_, c) {
        void em(Offset o) => f((o.dx / c.maxWidth).clamp(0, 1), (o.dy / altura).clamp(0, 1));
        return Semantics(
          label: nome,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanDown: (e) => em(e.localPosition),
            onPanUpdate: (e) => em(e.localPosition),
            child: CustomPaint(size: Size(c.maxWidth, altura), painter: p),
          ),
        );
      });

  @override
  Widget build(BuildContext context) => Column(children: [
        _arrasta(150, _QuadroCor(_c), (x, y) => _por(_c.withSaturation(x).withValue(1 - y)), tr('Força e brilho da cor')),
        const SizedBox(height: 12),
        _arrasta(26, _BarraTom(_c.hue), (x, _) => _por(_c.withHue(min(359.9, x * 360))), tr('Tom da cor')),
        const SizedBox(height: 12),
        Row(children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: Color(widget.cor), borderRadius: BorderRadius.circular(12), border: Border.all(color: Cores.linha))),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _codigo,
              focusNode: _foco,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')), LengthLimitingTextInputFormatter(6)],
              decoration: const InputDecoration(prefixText: '# ', isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
              onChanged: (t) {
                final v = t.length == 6 ? int.tryParse(t, radix: 16) : null;
                if (v != null) widget.mudar(0xFF000000 | v);
              },
            ),
          ),
        ]),
      ]);
}

void _bolinha(Canvas c, Offset o, Color cor) {
  c.drawCircle(o, 10, Paint()..color = const Color(0x66000000));
  c.drawCircle(o, 9, Paint()..color = Colors.white);
  c.drawCircle(o, 6, Paint()..color = cor);
}

class _QuadroCor extends CustomPainter {
  _QuadroCor(this.cor);
  final HSVColor cor;

  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s, rr = RRect.fromRectAndRadius(r, const Radius.circular(12));
    c.drawRRect(rr, Paint()..shader = LinearGradient(colors: [Colors.white, HSVColor.fromAHSV(1, cor.hue, 1, 1).toColor()]).createShader(r));
    c.drawRRect(rr, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xFF000000)]).createShader(r));
    _bolinha(c, Offset(cor.saturation * s.width, (1 - cor.value) * s.height), cor.toColor());
  }

  @override
  bool shouldRepaint(_QuadroCor o) => o.cor != cor;
}

class _BarraTom extends CustomPainter {
  _BarraTom(this.tom);
  final double tom;

  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTWH(0, 5, s.width, s.height - 10);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), Paint()..shader = LinearGradient(colors: [for (var i = 0; i <= 6; i++) HSVColor.fromAHSV(1, i * 60 % 360, 1, 1).toColor()]).createShader(r));
    _bolinha(c, Offset(tom / 360 * s.width, s.height / 2), HSVColor.fromAHSV(1, tom, 1, 1).toColor());
  }

  @override
  bool shouldRepaint(_BarraTom o) => o.tom != tom;
}

/// Miniatura de uma camada: no maximo 42 x 42 amostras, para o painel nao pesar.
class _MiniCamada extends CustomPainter {
  _MiniCamada(this.px, this.l, this.a);
  final Uint32List px;
  final int l, a;

  @override
  void paint(Canvas c, Size s) {
    final maior = max(l, a), n = min(42, maior), k = s.width / n;
    final dx = (maior - l) / 2, dy = (maior - a) / 2, t = Paint()..isAntiAlias = false;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final ox = ((x + 0.5) * maior / n - dx).floor(), oy = ((y + 0.5) * maior / n - dy).floor();
        if (ox < 0 || oy < 0 || ox >= l || oy >= a) continue;
        final v = px[oy * l + ox];
        if (v >>> 24 != 0) c.drawRect(Rect.fromLTWH(x * k, y * k, k + 0.3, k + 0.3), t..color = Color(v));
      }
    }
  }

  @override
  bool shouldRepaint(_MiniCamada o) => !identical(o.px, px);
}

class _Pintor extends CustomPainter {
  _Pintor(this.e) : super(repaint: Listenable.merge([e._tela, e._rato]));
  final _EditorDesenhoState e;

  @override
  void paint(Canvas c, Size s) {
    final d = e.d, z = e._zoom, r = Rect.fromLTWH(e._desloc.dx, e._desloc.dy, d.l * z, d.a * z);
    c.save();
    c.clipRect(Offset.zero & s);
    // Quadriculado que mostra o transparente: anda com o desenho.
    c.drawRect(r, Paint()..color = const Color(0xFFE3E8EF));
    final q = max(1, (max(d.l, d.a) / (d.suave ? 48 : 32)).ceil()), escuro = Paint()
      ..color = const Color(0xFFCBD3DF)
      ..isAntiAlias = false;
    c.save();
    c.clipRect(r);
    for (var y = 0; y * q < d.a; y++) {
      for (var x = y % 2; x * q < d.l; x += 2) {
        c.drawRect(Rect.fromLTWH(r.left + x * q * z, r.top + y * q * z, q * z, q * z), escuro);
      }
    }
    c.translate(r.left, r.top);
    c.scale(z);
    for (var i = 0; i < d.camadas.length; i++) {
      final cam = d.camadas[i], img = e._imagemDa(i), aqui = i == d.atual;
      if (!cam.visivel) continue;
      final tracos = aqui ? [...e._porFixar, if (e._vivo != null) e._vivo!] : const <_Traco>[];
      final alfa = Paint()..color = Color.fromRGBO(0, 0, 0, cam.opacidade);
      final junto = tracos.isNotEmpty || (aqui && e._peca != null);
      if (junto) c.saveLayer(Rect.fromLTWH(0, 0, d.l.toDouble(), d.a.toDouble()), alfa);
      final tinta = junto ? Paint() : alfa;
      tinta.filterQuality = d.suave && z < 4 || z < 1 ? FilterQuality.medium : FilterQuality.none;
      if (img != null) c.drawImage(img, Offset.zero, tinta);
      if (aqui && e._peca != null) c.drawImage(e._peca!, e._pecaEm + e._andou, Paint()..filterQuality = tinta.filterQuality);
      for (final t in tracos) {
        t.pintar(c, d);
      }
      if (junto) c.restore();
    }
    c.restore();
    c.save();
    c.clipRect(r);
    if (e._grade && !d.suave && z >= 7) {
      final g = Paint()
        ..color = const Color(0x2414203A)
        ..strokeWidth = 1;
      for (var x = max(1, (-r.left / z).floor()); x < d.l && r.left + x * z < s.width; x++) {
        c.drawLine(Offset(r.left + x * z, r.top), Offset(r.left + x * z, r.bottom), g);
      }
      for (var y = max(1, (-r.top / z).floor()); y < d.a && r.top + y * z < s.height; y++) {
        c.drawLine(Offset(r.left, r.top + y * z), Offset(r.right, r.top + y * z), g);
      }
    }
    final eixo = Paint()
      ..color = const Color(0xFF0E9E70)
      ..strokeWidth = 1.5;
    if (e._espelhoX) c.drawLine(r.topCenter, r.bottomCenter, eixo);
    if (e._espelhoY) c.drawLine(r.centerLeft, r.centerRight, eixo);
    c.restore();
    final sel = e._linhaSel;
    if (sel != null) {
      final o = e._movendo ? e._andou * z : Offset.zero;
      final p = sel.transform((Matrix4.translationValues(r.left + o.dx, r.top + o.dy, 0)..scaleByDouble(z, z, 1, 1)).storage);
      c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xFF14203A));
      c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = Colors.white);
    }
    // Onde o pincel vai pintar, no PC.
    final m = e._rato.value;
    if (m != null && !e._arrasta && d.suave) {
      if (e._tamanhos.containsKey(e._f)) {
        final raio = max(2.0, e._tamanho * z / 2);
        c.drawCircle(m, raio, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = const Color(0x8014203A));
        c.drawCircle(m, raio, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Colors.white);
      }
    } else if (m != null && !e._arrasta && z >= 2) {
      final t = e._tamanho, k = (t - 1) ~/ 2;
      final (x, y) = e._pixel(m);
      final o = Rect.fromLTWH(r.left + (x - k) * z, r.top + (y - k) * z, t * z, t * z);
      c.drawRect(o, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = const Color(0x8014203A));
      c.drawRect(o, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Colors.white);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Pintor o) => true;
}
