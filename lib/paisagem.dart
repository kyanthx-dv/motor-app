import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'pecas.dart';

/// Hora do dia do fundo. Quem escolhe e o relogio do aparelho.
enum Hora {
  noite,
  amanhecer,
  dia,
  entardecer;

  static Hora agora([DateTime? t]) => switch ((t ?? DateTime.now()).hour) { >= 5 && < 8 => amanhecer, >= 8 && < 17 => dia, >= 17 && < 20 => entardecer, _ => noite };
}

class _Camada {
  _Camada(this.vel, this.pecas, this.topo, this.base);
  final double vel, topo, base;
  final List<(Path, String, String?, double, double)> pecas; // caminho, cor, segunda cor, y1, y2
}

/// O desenho (assets/paisagem.json, feito por ferramentas/paisagem.py). A altura da tela vale 1000.
class _Desenho {
  _Desenho(this.largura, this.camadas, this.paletas);
  final double largura;
  final List<_Camada> camadas;
  final Map<String, Map<String, dynamic>> paletas;

  static Future<_Desenho>? _lido;
  static Future<_Desenho> ler() => _lido ??= rootBundle.loadString('assets/paisagem.json').then((t) {
        final j = jsonDecode(t) as Map<String, dynamic>;
        final camadas = <_Camada>[];
        for (final c in (j['camadas'] as List).cast<Map<String, dynamic>>()) {
          var a = double.infinity, b = 0.0;
          final l = <(Path, String, String?, double, double)>[];
          for (final p in (c['p'] as List).cast<List<dynamic>>()) {
            final caminho = _caminho(p[1] as String), r = caminho.getBounds();
            a = min(a, r.top);
            b = max(b, r.bottom);
            l.add((caminho, p[0] as String, p.length > 2 ? p[2] as String : null, p.length > 2 ? (p[3] as num).toDouble() : 0, p.length > 2 ? (p[4] as num).toDouble() : 0));
          }
          camadas.add(_Camada((c['v'] as num).toDouble(), l, a.floorToDouble(), min(b, 1002).ceilToDouble()));
        }
        return _Desenho((j['w'] as num).toDouble(), camadas, (j['paletas'] as Map).map((k, v) => MapEntry(k as String, v as Map<String, dynamic>)));
      });

  static final _pedaco = RegExp(r'([MLQCZ])([^MLQCZ]*)');
  static final _numero = RegExp(r'-?[\d.]+');
  static Path _caminho(String d) {
    final p = Path();
    for (final m in _pedaco.allMatches(d)) {
      final n = [for (final x in _numero.allMatches(m[2]!)) double.parse(x[0]!)];
      switch (m[1]) {
        case 'M':
          p.moveTo(n[0], n[1]);
        case 'L':
          p.lineTo(n[0], n[1]);
        case 'Q':
          p.quadraticBezierTo(n[0], n[1], n[2], n[3]);
        case 'C':
          p.cubicTo(n[0], n[1], n[2], n[3], n[4], n[5]);
        default:
          p.close();
      }
    }
    return p;
  }
}

Color _cor(String h) {
  final v = int.parse(h.substring(1), radix: 16);
  return h.length == 9 ? Color((v >> 8) | ((v & 0xFF) << 24)) : Color(0xFF000000 | v);
}

/// As camadas ja pintadas em imagem, no tamanho da tela: mover imagens custa pouco, redesenhar mil caminhos nao.
class _Pintadas {
  _Pintadas(this.hora, this.escala, this.desenho, this.imagens);
  final Hora hora;
  final double escala;
  final _Desenho desenho;
  final List<ui.Image> imagens;

  static _Pintadas? _ultima;
  static Future<_Pintadas>? _aFazer;
  static (Hora, double)? _chave;

  static _Pintadas? prontas(Hora h, double e) => _ultima != null && _ultima!.hora == h && _ultima!.escala == e ? _ultima : null;

  static Future<_Pintadas> pintar(Hora h, double e) {
    if (_aFazer != null && _chave == (h, e)) return _aFazer!;
    _chave = (h, e);
    return _aFazer = _pintar(h, e);
  }

  static Future<_Pintadas> _pintar(Hora h, double e) async {
    final d = await _Desenho.ler();
    final cores = d.paletas[h.name]!;
    final l = <ui.Image>[];
    for (final c in d.camadas) {
      final g = ui.PictureRecorder();
      final t = Canvas(g)
        ..scale(e)
        ..translate(0, -c.topo);
      // O que passa da borda aparece do outro lado, para emendar sem corte.
      for (final x in [-d.largura, 0.0, d.largura]) {
        t.save();
        t.translate(x, 0);
        for (final (p, a, b, y1, y2) in c.pecas) {
          final r = p.getBounds();
          if (r.right + x < 0 || r.left + x > d.largura) continue;
          final tinta = Paint();
          b == null ? tinta.color = _cor(cores[a] as String) : tinta.shader = ui.Gradient.linear(Offset(0, y1), Offset(0, y2), [_cor(cores[a] as String), _cor(cores[b] as String)]);
          t.drawPath(p, tinta);
        }
        t.restore();
      }
      final f = g.endRecording();
      l.add(await f.toImage((d.largura * e).round(), max(1, ((c.base - c.topo) * e).ceil())));
      f.dispose();
    }
    return _ultima = _Pintadas(h, e, d, l);
  }
}

/// A paisagem da Veyra a passar: ceu, lua ou sol, montanhas, floresta e chao.
class Paisagem extends StatefulWidget {
  const Paisagem({super.key, this.hora});
  final Hora? hora;

  /// Le e pinta tudo antes de mostrar. [altura] em pontos da tela.
  static Future<void> preparar(double altura, double densidade, [Hora? hora]) => _Pintadas.pintar(hora ?? Hora.agora(), _escala(altura, densidade));

  // Passos de 0,1 para nao repintar a cada pixel quando se estica a janela; e a imagem cabe em 4096.
  static double _escala(double altura, double densidade) => ((altura * densidade / 1000).clamp(0.3, 2.2) * 10).ceil() / 10;

  // O mesmo relogio em toda a app: a paisagem do login continua de onde a da abertura estava.
  static final relogio = Stopwatch()..start();

  @override
  State<Paisagem> createState() => _PaisagemState();
}

class _PaisagemState extends State<Paisagem> with SingleTickerProviderStateMixin {
  final _t = ValueNotifier<double>(Paisagem.relogio.elapsedMicroseconds / 1e6);
  late final Ticker _bate = createTicker((_) => _t.value = Paisagem.relogio.elapsedMicroseconds / 1e6);
  late final Hora _hora = widget.hora ?? Hora.agora();
  _Pintadas? _p;
  double? _pedida;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final para = semMovimento(context);
    if (para && _bate.isActive) _bate.stop();
    if (!para && !_bate.isActive) _bate.start();
  }

  @override
  void dispose() {
    _bate.dispose();
    _t.dispose();
    super.dispose();
  }

  void _pedir(double altura) {
    final e = Paisagem._escala(altura, MediaQuery.devicePixelRatioOf(context));
    if (_pedida == e) return;
    _pedida = e;
    _p = _Pintadas.prontas(_hora, e) ?? _p;
    if (_p?.escala != e) {
      _Pintadas.pintar(_hora, e).then((x) {
        if (mounted && _pedida == e) setState(() => _p = x);
      });
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        _pedir(c.maxHeight);
        return RepaintBoundary(child: ClipRect(child: CustomPaint(size: Size.infinite, painter: _Pintor(_t, _p, _hora, MediaQuery.devicePixelRatioOf(context)))));
      });
}

class _Pintor extends CustomPainter {
  _Pintor(this.t, this.p, this.hora, this.densidade) : super(repaint: t);
  final ValueNotifier<double> t;
  final _Pintadas? p;
  final Hora hora;
  final double densidade;

  static final _estrelas = () {
    final r = Random(5);
    return [for (var i = 0; i < 130; i++) (r.nextDouble(), r.nextDouble() * 0.47, [1.0, 1.2, 1.5, 2.2][r.nextInt(4)], r.nextDouble() * 6, 0.45 + r.nextDouble() * 0.55)];
  }();
  static final _luzes = () {
    final r = Random(9);
    return [for (var i = 0; i < 16; i++) (r.nextDouble(), 0.78 + r.nextDouble() * 0.12, 6 + r.nextDouble() * 7, r.nextDouble() * 6)];
  }();

  @override
  void paint(Canvas c, Size s) {
    final x = p;
    if (x == null) {
      c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF0B1220));
      return;
    }
    final k = s.height / 1000, seg = t.value, larg = x.desenho.largura;
    final cores = x.desenho.paletas[hora.name]!;
    final ceu = (cores['ceu'] as List).cast<List<dynamic>>();
    c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), [for (final q in ceu) _cor(q[0] as String)], [for (final q in ceu) (q[1] as num).toDouble()]));

    final forca = (cores['estrelas'] as num).toDouble();
    if (forca > 0) {
      final tinta = Paint();
      final n = min(_estrelas.length, (s.width / k / 13).round());
      for (final (a, b, raio, fase, brilho) in _estrelas.take(n)) {
        tinta.color = const Color(0xFFE8ECFF).withValues(alpha: forca * brilho * (0.55 + 0.45 * cos(seg * 1.3 + fase)));
        c.drawCircle(Offset(a * s.width, b * s.height), raio * k, tinta);
      }
    }
    final astro = (cores['astro'] as List).cast<String>();
    final ay = (cores['astroY'] as num).toDouble(), alto = ay < 0.3;
    final centro = Offset(s.width * (alto ? 0.8 : 0.5), ay * s.height), raio = (alto ? 46 : 62) * k;
    final halo = _cor(astro[2]);
    c.drawCircle(centro, raio * 5, Paint()..shader = ui.Gradient.radial(centro, raio * 5, [halo.withValues(alpha: 0.55), halo.withValues(alpha: 0.16), halo.withValues(alpha: 0)], [0, 0.45, 1]));
    c.drawCircle(centro, raio, Paint()..color = _cor(astro[0]));
    if (hora == Hora.noite) {
      for (final (a, b, r) in const [(-15, -10, 10), (14, 13, 13), (15, -19, 6), (-13, 20, 6)]) {
        c.drawCircle(centro + Offset(a * k, b * k), r * k, Paint()..color = _cor(astro[1]));
      }
    }

    final tinta = Paint()..filterQuality = FilterQuality.low;
    for (final (i, cam) in x.desenho.camadas.indexed) {
      final img = x.imagens[i];
      final passo = larg * k;
      // Anda em pixels inteiros: sem tremer e sem risco na emenda.
      var a = -((seg * cam.vel % larg) * k * densidade).round() / densidade;
      final de = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      while (a < s.width) {
        c.drawImageRect(img, de, Rect.fromLTRB(a, cam.topo * k, a + passo + 0.5, cam.topo * k + img.height / x.escala * k), tinta);
        a += passo;
      }
    }
    if (hora == Hora.noite || hora == Hora.entardecer) {
      final n = min(_luzes.length, 5 + (s.width / k / 110).round());
      for (final (a, b, per, fase) in _luzes.take(n)) {
        final o = Offset((a * s.width + sin(seg / per * 2 * pi + fase) * 40 * k), b * s.height + cos(seg / per * 3 + fase) * 16 * k);
        final v = pow(0.5 + 0.5 * sin(seg * 1.7 + fase * 3), 2).toDouble();
        final cor = _cor(cores['folha'] as String);
        c.drawCircle(o, 9 * k, Paint()..color = cor.withValues(alpha: 0.16 * v));
        c.drawCircle(o, 2.6 * k, Paint()..color = cor.withValues(alpha: 0.9 * v));
      }
    }
  }

  @override
  bool shouldRepaint(_Pintor o) => o.p != p || o.hora != hora;
}

/// O passaro a voar: chega do lado e fica a flutuar.
class Voo extends StatefulWidget {
  const Voo({super.key, required this.largura});
  final double largura;

  @override
  State<Voo> createState() => _VooState();
}

class _VooState extends State<Voo> with TickerProviderStateMixin {
  late final _chega = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  late final _paira = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (semMovimento(context)) {
      _chega.value = 1;
      _paira.stop();
    } else if (!_paira.isAnimating) {
      _chega.forward();
      _paira.repeat();
    }
  }

  @override
  void dispose() {
    _chega.dispose();
    _paira.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_chega, _paira]),
        child: Image.asset('assets/voo.png', width: widget.largura, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
        builder: (_, child) {
          final a = Curves.easeOutCubic.transform(_chega.value), onda = sin(_paira.value * 2 * pi);
          // Durante a chegada bate as asas; depois so paira.
          final bate = 1 - 0.22 * (1 - a) * sin(_chega.value * 5 * 2 * pi).abs() - 0.03 * (0.5 + 0.5 * onda);
          return Opacity(
            opacity: min(1, a * 1.6),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.translationValues(-widget.largura * 0.9 * (1 - a), -widget.largura * 0.5 * (1 - a) + onda * 6, 0)
                ..rotateZ((1 - a) * 0.25 + onda * 0.02)
                ..scaleByDouble(0.6 + 0.4 * a, (0.6 + 0.4 * a) * bate, 1, 1),
              child: child,
            ),
          );
        },
      );
}
