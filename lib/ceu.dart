import 'dart:math';

import 'package:flutter/material.dart';

import 'pecas.dart';

/// O ceu do login: ilhas que flutuam, nuvens que passam e moedas. Desenhado aqui, sem imagem.
class Ceu extends StatefulWidget {
  const Ceu({super.key});

  @override
  State<Ceu> createState() => _CeuState();
}

class _CeuState extends State<Ceu> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    semMovimento(context) ? _c.stop() : (_c.isAnimating ? null : _c.repeat());
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _Pintor(_c)));
}

class _Pintor extends CustomPainter {
  _Pintor(this.tempo) : super(repaint: tempo);
  final Animation<double> tempo;

  @override
  void paint(Canvas c, Size s) {
    final t = tempo.value * 60;
    final p = Paint()..isAntiAlias = false;
    c.clipRect(Offset.zero & s);
    c.drawRect(Offset.zero & s, p..color = const Color(0xFF4A8FD6));
    // A cena tem 100x112; enche a area sem deformar.
    final k = max(s.width / 100, s.height / 112);
    c.translate((s.width - 100 * k) / 2, (s.height - 112 * k) / 2);
    c.scale(k);
    void r(double x, double y, double w, double h, int cor) => c.drawRect(Rect.fromLTWH(x, y, w, h), p..color = Color(cor));
    double onda(double periodo, double fase, double alto) => -alto * (0.5 - 0.5 * cos((t / periodo + fase) * 2 * pi));

    r(72, 10, 20, 20, 0xFFFFE08A);
    // Voltas inteiras em 60 s, para o ciclo nao saltar.
    for (final (y, voltas, fase) in const [(13.0, 1, 0.62), (33.0, 2, 0.18)]) {
      final x = ((t / 60 * voltas + fase) % 1) * 260 - 110;
      r(x, y + 6, 28, 8, 0xCCFFFFFF);
      r(x + 6, y, 14, 6, 0xCCFFFFFF);
    }
    void ilha(double x, double y, double w) {
      r(x, y, w, 7, 0xFF6CC46F);
      r(x + 4, y + 7, w - 8, 8, 0xFF8A6242);
      r(x + 10, y + 15, w - 20, 6, 0xFF6B4A32);
    }

    void moeda(double x, double y, double fase) => r(x, y + onda(1.5, fase, 2), 6, 8, 0xFFFFC857);

    c.save();
    c.translate(0, onda(5, 0, 3));
    ilha(28, 60, 48);
    r(44, 44, 8, 3, 0xFF10213F);
    r(42, 47, 12, 9, 0xFF4C7FE0);
    r(48, 48, 3, 3, 0xFFFFFFFF);
    r(43, 56, 4, 4, 0xFF10213F);
    r(49, 56, 4, 4, 0xFF10213F);
    r(39, 50, 3, 4, 0xFF6BE8BB);
    moeda(64, 48, 0.3);
    c.restore();
    c.save();
    c.translate(0, onda(6, 0.4, 3));
    ilha(-22, 84, 46);
    moeda(6, 72, 0.6);
    c.restore();
    c.save();
    c.translate(0, onda(5, 0.7, 3));
    ilha(84, 82, 46);
    moeda(90, 70, 0);
    c.restore();
  }

  @override
  bool shouldRepaint(_Pintor o) => false;
}
