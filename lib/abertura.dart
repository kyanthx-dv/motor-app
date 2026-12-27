import 'dart:math';

import 'package:flutter/material.dart';

import 'casca.dart';
import 'entrar.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'tema.dart';

/// O passaro entra a voar, as letras sobem uma a uma e a barra enche enquanto a sessao e lida.
class Abertura extends StatefulWidget {
  const Abertura({super.key, required this.preparar});
  final Future<void> Function() preparar;

  @override
  State<Abertura> createState() => _AberturaState();
}

class _AberturaState extends State<Abertura> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000));
  late final Future<void> _pronto = widget.preparar();
  bool _comecou = false, _saiu = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    // A logo carregada antes do primeiro quadro: sem isto o passaro aparece a meio do voo.
    precacheImage(const AssetImage('assets/logo.png'), context).whenComplete(() async {
      if (!mounted) return;
      if (semMovimento(context)) {
        _c.value = 1;
      } else {
        await _c.forward().orCancel.catchError((_) {});
      }
      _seguir();
    });
  }

  Future<void> _seguir() async {
    await _pronto;
    if (!mounted || _saiu) return;
    _saiu = true;
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, __, ___) => Nuvem.i.logado ? const Casca() : const Entrar(),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _entre(double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((_c.value * 3000 - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _seguir,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final tam = MediaQuery.sizeOf(context);
              final ms = _c.value * 3000;
              final voo = _entre(0, 1100, Curves.easeOutBack);
              final bate = ms < 1300 ? 1 - 0.28 * sin(ms / 240 * 2 * pi).abs() : 1.0;
              final flutua = ms < 1300 ? 0.0 : sin((ms - 1300) / 1700 * pi) * -8;
              final barra = _entre(1500, 2850, Curves.easeInOutCubic);
              final logo = min(tam.width * 0.62, 330.0);
              return Stack(fit: StackFit.expand, children: [
                CustomPaint(painter: _Noite(_entre(0, 800), ms)),
                Padding(
                  padding: EdgeInsets.only(bottom: tam.height * 0.12),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.translationValues((voo - 1) * (tam.width / 2 + logo), (1 - voo) * 220 + flutua, 0)..rotateZ((voo - 1) * 0.3),
                      child: Transform.scale(scaleY: bate, scaleX: 1, child: Image.asset('assets/logo.png', width: logo, filterQuality: FilterQuality.medium)),
                    ),
                    const SizedBox(height: 22),
                    Semantics(
                      label: 'Veyra',
                      excludeSemantics: true,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final (i, l) in 'veyra'.split('').indexed)
                          Opacity(
                            opacity: _entre(950 + i * 80, 1250 + i * 80),
                            child: Transform.translate(
                              offset: Offset(0, 44 * (1 - _entre(950 + i * 80, 1450 + i * 80, Curves.easeOutBack))),
                              child: Text(l, style: titulo(tam.width < 600 ? 58 : 80).copyWith(color: i < 3 ? Cores.texto : Cores.menta)),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 22),
                    Opacity(
                      opacity: _entre(1400, 1650),
                      child: Container(
                        width: 220,
                        height: 7,
                        alignment: Alignment.centerLeft,
                        decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(4)),
                        child: FractionallySizedBox(widthFactor: barra, heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(color: Cores.menta, borderRadius: BorderRadius.circular(4)))),
                      ),
                    ),
                  ]),
                ),
              ]);
            },
          ),
        ),
      );
}

/// Estrelas que piscam e o chao que sobe.
class _Noite extends CustomPainter {
  _Noite(this.chao, this.ms);
  final double chao, ms;

  static final _estrelas = () {
    final r = Random(4);
    return [for (var i = 0; i < 46; i++) (r.nextDouble(), r.nextDouble() * 0.7, 2 + r.nextInt(3), r.nextDouble() * 4)];
  }();

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..isAntiAlias = false;
    for (final (x, y, l, fase) in _estrelas) {
      p.color = const Color(0xFFA9C4E8).withValues(alpha: 0.35 + 0.65 * (0.5 + 0.5 * cos((ms / 1000 + fase) * pi / 2)));
      c.drawRect(Rect.fromLTWH(x * s.width, y * s.height, l.toDouble(), l.toDouble()), p);
    }
    final y = s.height - 78 + 190 * (1 - chao);
    p.color = const Color(0xFF13273A);
    for (var i = 0; i * 48 < s.width; i++) {
      c.drawRect(Rect.fromLTWH(i * 48, y - 84 + ((i * 7) % 3) * 16, 48, 200), p);
    }
    c.drawRect(Rect.fromLTWH(0, y, s.width, 200), p..color = Cores.mentaFundo);
    c.drawRect(Rect.fromLTWH(0, y, s.width, 7), p..color = Cores.menta);
  }

  @override
  bool shouldRepaint(_Noite o) => o.ms != ms || o.chao != chao;
}
