import 'dart:math';

import 'package:flutter/material.dart';

import 'casca.dart';
import 'entrar.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'paisagem.dart';
import 'pecas.dart';
import 'tema.dart';

/// A paisagem passa, o passaro chega a voar e o nome aparece, enquanto a sessao e lida.
class Abertura extends StatefulWidget {
  const Abertura({super.key, required this.preparar, this.hora});
  final Future<void> Function() preparar;
  final Hora? hora;

  @override
  State<Abertura> createState() => _AberturaState();
}

class _AberturaState extends State<Abertura> with SingleTickerProviderStateMixin {
  static const _dura = 2000;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: _dura));
  late final Future<void> _pronto = widget.preparar();
  bool _comecou = false, _mostra = false, _saiu = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    _abrir();
  }

  Future<void> _abrir() async {
    // Espera o fundo e o passaro para nada aparecer a meio; mas nunca mais de 0,7 s.
    await Future.any([
      Future.wait([Paisagem.preparar(MediaQuery.sizeOf(context).height, MediaQuery.devicePixelRatioOf(context), widget.hora), precacheImage(const AssetImage('assets/voo.png'), context)]),
      Future<void>.delayed(const Duration(milliseconds: 700)),
    ]);
    if (!mounted) return;
    setState(() => _mostra = true);
    // Sem animacao no sistema: tudo ja no lugar, por um instante curto.
    if (semMovimento(context)) {
      _c.value = 1;
      await Future<void>.delayed(const Duration(milliseconds: 700));
    } else {
      await _c.forward().orCancel.catchError((_) {});
    }
    _seguir();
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

  double _entre(double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((_c.value * _dura - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final tam = MediaQuery.sizeOf(context);
    const sombra = [Shadow(color: Color(0x55060B18), blurRadius: 18, offset: Offset(0, 2))];
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _seguir,
        child: AnimatedOpacity(
          opacity: _mostra ? 1 : 0,
          duration: const Duration(milliseconds: 300),
          child: Stack(fit: StackFit.expand, children: [
            Paisagem(hora: widget.hora),
            if (_mostra)
              AnimatedBuilder(
                animation: _c,
                builder: (context, voo) => Stack(children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: tam.height * 0.17,
                    child: Column(children: [
                      Semantics(
                        label: 'Veyra',
                        excludeSemantics: true,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          for (final (i, l) in 'veyra'.split('').indexed)
                            Opacity(
                              opacity: _entre(150 + i * 70, 420 + i * 70),
                              child: Transform.translate(
                                offset: Offset(0, 34 * (1 - _entre(150 + i * 70, 640 + i * 70, Curves.easeOutBack))),
                                child: Text(l, style: titulo(min(tam.width * 0.17, tam.height * 0.105)).copyWith(shadows: sombra)),
                              ),
                            ),
                        ]),
                      ),
                      Opacity(opacity: _entre(800, 1200), child: Text(tr('crie · jogue · compartilhe'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, shadows: sombra))),
                    ]),
                  ),
                  Positioned(left: 0, right: 0, top: tam.height * 0.37, child: Center(child: voo)),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: tam.height * 0.022,
                    child: Opacity(opacity: 0.65 + 0.35 * cos(_c.value * 3 * 2 * pi), child: Text(tr('Carregando…'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
                  ),
                ]),
                child: Voo(largura: min(tam.width * 0.48, tam.height * 0.29)),
              ),
          ]),
        ),
      ),
    );
  }
}
