import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pecas.dart';

/// Onde a tela de uma secao se apresenta a casca: o dedo passa primeiro pelas subabas, e so na ultima muda de secao.
class VagaSub {
  DeslizavelState? tela;
}

class CascaSub extends InheritedWidget {
  const CascaSub({super.key, required this.vaga, required super.child});
  final VagaSub vaga;

  @override
  bool updateShouldNotify(CascaSub a) => a.vaga != vaga;
}

/// O conteudo de umas [Abas]: desliza-se para o lado para passar a seguinte. Fora da casca, trata ele do gesto.
class Deslizavel extends StatefulWidget {
  const Deslizavel({super.key, required this.total, required this.atual, required this.mudar, required this.child});
  final int total, atual;
  final void Function(int) mudar;
  final Widget child;

  @override
  State<Deslizavel> createState() => DeslizavelState();
}

class DeslizavelState extends State<Deslizavel> with SingleTickerProviderStateMixin {
  /// Quanto o conteudo saiu do lugar, em larguras.
  late final _fora = AnimationController.unbounded(vsync: this, value: 0);
  VagaSub? _vaga;
  double _puxei = 0;
  bool _eu = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _vaga = context.dependOnInheritedWidgetOfExactType<CascaSub>()?.vaga;
    _vaga?.tela = this;
  }

  @override
  void didUpdateWidget(Deslizavel a) {
    super.didUpdateWidget(a);
    // Tocou-se no nome da aba: entra do lado certo.
    if (a.atual != widget.atual && !_eu && !semMovimento(context)) {
      _fora.value = widget.atual > a.atual ? 0.18 : -0.18;
      _voltar(240);
    }
    _eu = false;
  }

  @override
  void dispose() {
    if (_vaga?.tela == this) _vaga!.tela = null;
    _fora.dispose();
    super.dispose();
  }

  void _voltar(int ms) => _fora.animateTo(0, duration: Duration(milliseconds: ms), curve: Curves.easeOutCubic);

  /// Ha uma subaba para la? 1 = a seguinte, -1 = a de antes.
  bool pode(int lado) => widget.atual + lado >= 0 && widget.atual + lado < widget.total;

  void arrastar(double d) => _fora.value = pode(d < 0 ? 1 : -1) ? d.clamp(-1.0, 1.0) : d.clamp(-1.0, 1.0) * 0.15;

  /// [velocidade] em larguras por segundo, com o sinal do dedo.
  Future<void> largar(double velocidade) async {
    final d = _fora.value, lado = d < 0 ? 1 : -1, v = -velocidade * lado;
    if (d == 0 || !pode(lado) || !(v > 0.9 || (d.abs() > 0.3 && v > -0.6))) return _voltar(200);
    HapticFeedback.selectionClick();
    final novo = widget.atual + lado;
    if (!semMovimento(context)) await _fora.animateTo(-lado * 1.0, duration: const Duration(milliseconds: 110), curve: Curves.easeOut).orCancel.catchError((Object _) {});
    if (!mounted) return;
    _eu = true;
    widget.mudar(novo);
    _fora.value = semMovimento(context) ? 0 : lado * 0.45;
    _voltar(230);
  }

  @override
  Widget build(BuildContext context) {
    final corpo = ClipRect(
      child: AnimatedBuilder(
        animation: _fora,
        builder: (_, filho) => FractionalTranslation(translation: Offset(_fora.value, 0), child: Opacity(opacity: (1 - _fora.value.abs() * 0.85).clamp(0.0, 1.0), child: filho)),
        child: widget.child,
      ),
    );
    if (_vaga != null) return corpo;
    return LayoutBuilder(
      builder: (_, c) => GestureDetector(
        supportedDevices: const {PointerDeviceKind.touch},
        onHorizontalDragStart: (_) => _puxei = 0,
        onHorizontalDragUpdate: (d) => arrastar((_puxei += d.delta.dx) / c.maxWidth),
        onHorizontalDragEnd: (d) => largar((d.primaryVelocity ?? 0) / c.maxWidth),
        onHorizontalDragCancel: () => _voltar(200),
        child: corpo,
      ),
    );
  }
}
