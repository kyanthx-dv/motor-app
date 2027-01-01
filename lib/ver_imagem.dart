import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'icones.dart';
import 'imagem.dart';
import 'lingua.dart';
import 'pecas.dart';

/// Abre uma imagem da nuvem na tela toda: dois dedos (ou a roda do rato) para aproximar,
/// dois toques para ir e voltar, puxar para baixo para fechar.
Future<void> verImagem(BuildContext c, String url, {String? nome, String? texto, String? acao, VoidCallback? aoTocar}) =>
    abrir<void>(c, VerImagem(url, nome: nome, texto: texto, acao: acao, aoTocar: aoTocar), inteira: true);

class VerImagem extends StatefulWidget {
  const VerImagem(this.url, {super.key, this.nome, this.texto, this.acao, this.aoTocar});
  final String url;

  /// Por baixo da imagem: o nome e uma linha menor. Sem eles, so a imagem.
  final String? nome, texto, acao;
  final VoidCallback? aoTocar;

  @override
  State<VerImagem> createState() => _VerImagemState();
}

class _VerImagemState extends State<VerImagem> with SingleTickerProviderStateMixin {
  final _zoom = TransformationController();
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 200))..addListener(() => _zoom.value = _ate!.evaluate(CurvedAnimation(parent: _a, curve: Curves.easeOutCubic)));
  Matrix4Tween? _ate;
  Offset _toque = Offset.zero;
  double _desce = 0;
  bool _sozinho = true;

  bool get _perto => _zoom.value.getMaxScaleOnAxis() > 1.01;

  void _doisToques() {
    const k = 2.5;
    final fim = _perto ? Matrix4.identity() : (Matrix4.identity()..translateByDouble(-_toque.dx * (k - 1), -_toque.dy * (k - 1), 0, 1)..scaleByDouble(k, k, 1, 1));
    _ate = Matrix4Tween(begin: _zoom.value, end: fim);
    _a.forward(from: 0);
  }

  void _largou(ScaleEndDetails d) {
    if (!_perto && _sozinho && (_desce > 110 || _desce > 20 && d.velocity.pixelsPerSecond.dy > 900)) {
      Navigator.of(context).maybePop();
    } else if (_desce != 0) {
      setState(() => _desce = 0);
    }
  }

  @override
  void dispose() {
    _a.dispose();
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tem = widget.nome != null || widget.texto != null || widget.acao != null;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop()},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: const Color(0xFF05080F),
          body: SafeArea(
            child: Column(children: [
              Align(alignment: Alignment.centerRight, child: Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 6), child: BotaoIcone(Ic.fechar, tr('Fechar'), sobreImagem: true, aoTocar: () => Navigator.of(context).maybePop()))),
              Expanded(
                child: Transform.translate(
                  offset: Offset(0, _desce),
                  child: GestureDetector(
                    onDoubleTapDown: (d) => _toque = d.localPosition,
                    onDoubleTap: _doisToques,
                    child: InteractiveViewer(
                      transformationController: _zoom,
                      maxScale: 6,
                      onInteractionStart: (d) {
                        _a.stop();
                        _sozinho = d.pointerCount == 1;
                      },
                      onInteractionUpdate: (d) {
                        if (d.pointerCount > 1) _sozinho = false;
                        if (!_perto && _sozinho) setState(() => _desce = (_desce + d.focalPointDelta.dy).clamp(0, 400));
                      },
                      onInteractionEnd: _largou,
                      child: SizedBox.expand(
                        child: Image(
                          image: ImagemNuvem(widget.url),
                          fit: BoxFit.contain,
                          semanticLabel: widget.nome == null ? tr('Imagem') : tr('Imagem de {0}', [widget.nome]),
                          frameBuilder: (_, x, quadro, ja) => ja || quadro != null ? x : const Center(child: Carregando()),
                          errorBuilder: (_, __, ___) => Center(child: Text(tr('A imagem não abriu.'), style: const TextStyle(color: Color(0xFFB4BED4)))),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (tem)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (widget.nome != null) Text(widget.nome!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
                        if (widget.texto != null) Text(widget.texto!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, color: Color(0xFFB4BED4))),
                      ]),
                    ),
                    if (widget.acao != null) ...[const SizedBox(width: 12), Botao(widget.acao!, principal: false, altura: 42, aoTocar: widget.aoTocar)],
                  ]),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
