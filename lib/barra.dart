import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'icones.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

/// A barra do celular: uma capsula solta, so com icones. A marca verde segue [marca], que anda com a tela.
/// Segurar ou puxar por cima dela leva a marca atras do dedo, com o nome num balao; ao largar, abre onde ficou.
class BarraFlutuante extends StatefulWidget {
  const BarraFlutuante({super.key, required this.secoes, required this.atual, required this.marca, required this.encolhida, required this.aoIr});

  /// Nome e icone, pela ordem da barra.
  final List<(String, String)> secoes;
  final int atual;
  final Animation<double> marca;
  final ValueNotifier<bool> encolhida;
  final void Function(int) aoIr;

  static const alta = 58.0, baixa = 48.0;

  /// O espaco por baixo da capsula.
  static double folga(BuildContext c) => math.max(12.0, MediaQuery.paddingOf(c).bottom + 6);

  @override
  State<BarraFlutuante> createState() => _BarraFlutuanteState();
}

class _BarraFlutuanteState extends State<BarraFlutuante> with TickerProviderStateMixin {
  /// 0 inteira, 1 encolhida.
  late final _enc = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));

  /// 0 = a marca esta com o dedo, 1 = voltou a andar com a tela.
  late final _solta = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);

  /// O balao com o nome.
  late final _balao = AnimationController(vsync: this, duration: const Duration(milliseconds: 160));

  /// A pluma que se solta ao trocar.
  late final _pluma = AnimationController(vsync: this, duration: const Duration(milliseconds: 780), value: 1);
  double _dedo = 0;
  bool _puxando = false;

  @override
  void initState() {
    super.initState();
    widget.encolhida.addListener(_encolher);
  }

  @override
  void didUpdateWidget(BarraFlutuante a) {
    super.didUpdateWidget(a);
    if (a.atual != widget.atual && widget.atual >= 0 && !semMovimento(context)) _pluma.forward(from: 0);
  }

  @override
  void dispose() {
    widget.encolhida.removeListener(_encolher);
    for (final c in [_enc, _solta, _balao, _pluma]) {
      c.dispose();
    }
    super.dispose();
  }

  void _encolher() {
    final fim = widget.encolhida.value && !_puxando ? 1.0 : 0.0;
    semMovimento(context) ? _enc.value = fim : _enc.animateTo(fim, curve: Curves.easeOutCubic);
  }

  double get _marca {
    final m = widget.marca.value;
    return _solta.value >= 1 ? m : m + (_dedo - m) * (1 - Curves.easeOutBack.transform(_solta.value));
  }

  void _pegar(double x, double w) {
    final p = (x / w - 0.5).clamp(0.0, widget.secoes.length - 1.0);
    if (!_puxando) {
      _puxando = true;
      widget.encolhida.value = false;
      _encolher();
      _balao.forward();
      HapticFeedback.selectionClick();
    } else if (p.round() != _dedo.round()) {
      HapticFeedback.selectionClick();
    }
    _solta.value = 0;
    setState(() => _dedo = p);
  }

  void _largar({bool ir = true}) {
    if (!_puxando) return;
    _puxando = false;
    _balao.reverse();
    semMovimento(context) ? _solta.value = 1 : _solta.forward(from: 0);
    if (ir) widget.aoIr(_dedo.round());
  }

  Widget _icone(int i, Color cor, bool cheio) {
    final ic = widget.secoes[i].$2;
    if (ic == Ic.pessoa) {
      return ListenableBuilder(
        listenable: Listenable.merge([Nuvem.i, Posts.i]),
        builder: (_, __) {
          final u = Nuvem.i.usuario;
          return u == null ? Icone(ic, cor: cor, tamanho: 26) : Foto(u, Posts.i.fotoDe(u), tamanho: 28);
        },
      );
    }
    if (ic == Ic.conversa) {
      return ListenableBuilder(
        listenable: Nuvem.i.conversasNovas,
        builder: (_, __) => Stack(clipBehavior: Clip.none, children: [Icone(ic, cor: cor, tamanho: 26), if (Nuvem.i.porVer > 0) Positioned(left: 14, top: -8, child: Conta(Nuvem.i.porVer))]),
      );
    }
    return Icone(ic, cor: cor, tamanho: 26, cheio: cheio && ic == Ic.inicio);
  }

  @override
  Widget build(BuildContext context) {
    final total = MediaQuery.sizeOf(context).width, folga = BarraFlutuante.folga(context), n = widget.secoes.length;
    return SizedBox(
      height: BarraFlutuante.alta + 8 + folga,
      child: Stack(clipBehavior: Clip.none, children: [
        // O que passa por tras escurece um pouco, para a barra se ver bem.
        Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Cores.fundo.withValues(alpha: 0), Cores.fundo.withValues(alpha: 0.88)]))))),
        AnimatedBuilder(
          animation: Listenable.merge([widget.marca, _enc, _solta, _balao, _pluma]),
          builder: (context, _) {
            final e = _enc.value;
            final larga = math.min(total - 32, 440.0) - 56 * e, h = BarraFlutuante.alta + (BarraFlutuante.baixa - BarraFlutuante.alta) * e;
            final w = larga / n, m = _marca;
            // Entre dois botoes a marca estica, como uma gota.
            final meio = (m - m.round()).abs() * 2, mw = math.min(w - 8, 58.0) + 16 * meio, mh = h - 14 - 5 * meio;
            final x0 = (total - larga) / 2, y0 = 8 + BarraFlutuante.alta - h;
            final t = _pluma.value;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: x0,
                top: y0,
                width: larga,
                height: h,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (d) => _pegar(d.localPosition.dx, w),
                  onHorizontalDragUpdate: (d) => _pegar(d.localPosition.dx, w),
                  onHorizontalDragEnd: (_) => _largar(),
                  onHorizontalDragCancel: () => _largar(ir: false),
                  onLongPressStart: (d) => _pegar(d.localPosition.dx, w),
                  onLongPressMoveUpdate: (d) => _pegar(d.localPosition.dx, w),
                  onLongPressEnd: (_) => _largar(),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(h / 2), border: Border.all(color: Cores.linha), boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 16, offset: Offset(0, 5))]),
                    child: Stack(clipBehavior: Clip.none, children: [
                      if (widget.atual >= 0 || _puxando)
                        Positioned(
                          left: w * (m + 0.5) - mw / 2 - 1,
                          top: (h - mh) / 2 - 1,
                          width: mw,
                          height: mh,
                          child: Transform.scale(scale: 1 + 0.07 * _balao.value, child: DecoratedBox(decoration: BoxDecoration(color: Cores.mentaFundo, borderRadius: BorderRadius.circular(mh / 2)))),
                        ),
                      Row(children: [
                        for (var i = 0; i < n; i++)
                          Expanded(
                            child: Builder(builder: (_) {
                              final perto = widget.atual < 0 && !_puxando ? 0.0 : (1 - (i - m).abs()).clamp(0.0, 1.0);
                              return Semantics(
                                selected: i == widget.atual,
                                child: Toque(
                                  aoTocar: () => widget.aoIr(i),
                                  raio: h / 2,
                                  nome: widget.secoes[i].$1,
                                  child: SizedBox(
                                    height: h,
                                    child: Center(child: Transform.scale(scale: (1 - 0.08 * e) * (0.96 + 0.14 * perto + 0.08 * perto * _balao.value), child: _icone(i, Color.lerp(Cores.texto2, Cores.menta, perto)!, perto > 0.5))),
                                  ),
                                ),
                              );
                            }),
                          ),
                      ]),
                    ]),
                  ),
                ),
              ),
              if (_balao.value > 0)
                Positioned(
                  left: x0 + w * (m + 0.5) - 80,
                  width: 160,
                  top: y0 - 46 + 8 * (1 - _balao.value),
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Opacity(
                        opacity: _balao.value,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(color: Cores.menta, borderRadius: BorderRadius.circular(14)),
                            child: Text(widget.secoes[_dedo.round()].$1, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Cores.sobreMenta)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (t < 1 && widget.atual >= 0)
                Positioned(
                  left: x0 + w * (widget.atual + 0.5) - 9 + 9 * math.sin(t * 5.2),
                  top: y0 + 2 - 42 * Curves.easeOut.transform(t),
                  child: IgnorePointer(child: ExcludeSemantics(child: Opacity(opacity: (t < 0.2 ? t / 0.2 : 1 - (t - 0.2) / 0.8).clamp(0, 1), child: Transform.rotate(angle: 0.7 * math.sin(t * 5.2), child: Icone(Ic.pluma, tamanho: 18, cor: Cores.menta))))),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
