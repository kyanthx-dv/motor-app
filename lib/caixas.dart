import 'dart:math';

import 'package:flutter/material.dart';

import 'icones.dart';
import 'lingua.dart';
import 'pecas.dart';
import 'prefs.dart';
import 'sons.dart';
import 'tema.dart';

/// As cores dos paineis do editor: tres niveis de cinza (fundo, caixa, valor). Cor forte so no jogo e nos blocos.
class Cx {
  static const fundo = Color(0xFF1A1B1E), cabeca = Color(0xFF2B2D32), linha = Color(0xFF212327), valor = Color(0xFF34373E), escolhido = Color(0xFF3D4149), buraco = Color(0xFF17181B), chao = Color(0xFF2E3035);
  static const texto = Color(0xFFE9EAEC), fraco = Color(0xFF9A9DA5);

  /// A cor de cada assunto, que so aparece no icone.
  static const azul = Color(0xFF7FA6D6), roxo = Color(0xFFA596D3), laranja = Color(0xFFD0A06A), barro = Color(0xFFC08A6C), rosa = Color(0xFFC58BB0), agua = Color(0xFF6FAFC0), verde = Color(0xFF7CC79A), ocre = Color(0xFFC0A85C), anil = Color(0xFF8E98DC);
}

const _letra = TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, height: 1.22, color: Cx.texto);

/// Folha do editor: sobe de baixo, com a pega e o titulo.
Future<T?> folhaEd<T>(BuildContext c, String nome, Widget Function(BuildContext) corpo) {
  Widget dentro(BuildContext d) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(12, 9, 12, 18 + baseTapada(d)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Center(child: Container(width: 46, height: 5, decoration: BoxDecoration(color: const Color(0xFF5F636C), borderRadius: BorderRadius.circular(3)))),
          const SizedBox(height: 8),
          Row(children: [
            const SizedBox(width: 5),
            Expanded(child: Text(nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: titulo(20))),
            DecoratedBox(decoration: BoxDecoration(color: Cx.cabeca, borderRadius: BorderRadius.circular(9)), child: BotaoIcone(Ic.fechar, tr('Fechar'), aoTocar: () => Navigator.pop(d))),
          ]),
          const SizedBox(height: 12),
          corpo(d),
        ]),
      );
  if (telaLarga(c)) return showDialog<T>(context: c, builder: (d) => Dialog(backgroundColor: Cx.fundo, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: dentro(d))));
  return showModalBottomSheet<T>(
    context: c,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Cx.fundo,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
    builder: dentro,
  );
}

/// Uma caixa com a forma de um bloco que abraca o que tem dentro. Fechada, diz so o resumo; lembra-se de como ficou.
class Secao extends StatefulWidget {
  const Secao(this.icone, this.cor, this.nome, this.linhas, {super.key, this.resumo, this.aberta = true, this.fixa = false});
  final String icone, nome;
  final Color cor;
  final List<Widget> linhas;
  final String? resumo;

  /// Como aparece a primeira vez.
  final bool aberta;

  /// Nao se fecha.
  final bool fixa;

  static final _ficou = <String, bool>{};

  @override
  State<Secao> createState() => _SecaoState();
}

class _SecaoState extends State<Secao> with SingleTickerProviderStateMixin {
  late bool _aberta = widget.fixa || (Secao._ficou[widget.nome] ?? widget.aberta);

  /// Abre e fecha devagarinho: o que esta em baixo acompanha em vez de saltar.
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 230), reverseDuration: const Duration(milliseconds: 180), value: _aberta ? 1 : 0);
  late final _curva = CurvedAnimation(parent: _a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);

  void _trocar() {
    setState(() => Secao._ficou[widget.nome] = _aberta = !_aberta);
    Prefs.i.menosAnimacoes ? _a.value = _aberta ? 1 : 0 : (_aberta ? _a.forward() : _a.reverse());
  }

  @override
  void dispose() {
    _curva.dispose();
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(7);
    final cabeca = Container(
      height: 45,
      padding: const EdgeInsets.fromLTRB(13, 0, 12, 0),
      decoration: BoxDecoration(color: Cx.cabeca, borderRadius: _aberta ? const BorderRadius.only(topLeft: r, topRight: r, bottomRight: r) : const BorderRadius.all(r)),
      child: Row(children: [
        IconeCheio(widget.icone, cor: widget.cor),
        const SizedBox(width: 11),
        Expanded(child: Text(widget.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Fredoka', fontWeight: FontWeight.w500, fontSize: 16.5, color: Cx.texto))),
        if (widget.resumo != null) ...[const SizedBox(width: 8), Flexible(flex: 0, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 140), child: Text(widget.resumo!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Cx.fraco))))],
        if (!widget.fixa) ...[const SizedBox(width: 8), RotationTransition(turns: Tween(begin: -0.25, end: 0.0).animate(_curva), child: const Icone(Ic.baixo, tamanho: 18, cor: Cx.fraco))],
      ]),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (widget.fixa)
          cabeca
        else
          Semantics(
            expanded: _aberta,
            child: Toque(raio: 7, nome: widget.nome, aoTocar: _trocar, child: ExcludeSemantics(child: cabeca)),
          ),
        AnimatedBuilder(
          animation: _a,
          builder: (_, filho) => _a.isDismissed ? const SizedBox.shrink() : SizeTransition(sizeFactor: _curva, alignment: Alignment.topCenter, child: FadeTransition(opacity: _curva, child: IgnorePointer(ignoring: !_aberta, child: filho))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Container(
            decoration: const BoxDecoration(border: Border(left: BorderSide(color: Cx.cabeca, width: 12))),
            padding: const EdgeInsets.fromLTRB(3, 3, 0, 3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, l) in widget.linhas.indexed) ...[if (i > 0) const SizedBox(height: 3), l],
            ]),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(width: 146, height: 11, decoration: const BoxDecoration(color: Cx.cabeca, borderRadius: BorderRadius.only(topRight: r, bottomLeft: r, bottomRight: r))),
          ),
          ]),
        ),
      ]),
    );
  }
}

/// A caixa de uma linha: o nome a esquerda, o que se muda a direita.
class Linha extends StatelessWidget {
  const Linha(this.nome, {super.key, this.texto, this.fim, this.inicio, this.aoTocar, this.escolhida = false, this.largo = false});
  final String nome;
  final String? texto;
  final Widget? fim, inicio;

  /// O que esta a direita e comprido: num painel estreito passa para baixo.
  final bool largo;
  final VoidCallback? aoTocar;
  final bool escolhida;

  @override
  Widget build(BuildContext context) {
    Widget caixa(bool baixo) => Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: EdgeInsets.fromLTRB(inicio == null ? 13 : 10, 6, 9, baixo ? 9 : 6),
          decoration: BoxDecoration(color: Cx.linha, borderRadius: BorderRadius.circular(7), border: Border.all(width: 2, color: escolhida ? Cores.menta : Cx.linha)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              if (inicio != null) ...[inicio!, const SizedBox(width: 11)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(nome, style: _letra),
                  if (texto != null) Text(texto!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.25, color: Cx.fraco)),
                ]),
              ),
              if (fim != null && !baixo) ...[const SizedBox(width: 9), fim!],
            ]),
            if (baixo) ...[const SizedBox(height: 6), Align(alignment: Alignment.centerLeft, child: fim)],
          ]),
        );
    final corpo = largo ? LayoutBuilder(builder: (_, c) => caixa(c.maxWidth < 270)) : caixa(false);
    return aoTocar == null ? corpo : Toque(aoTocar: aoTocar, raio: 7, child: corpo);
  }
}

/// Uma caixa solta dentro de uma secao, sem nome.
class LinhaLivre extends StatelessWidget {
  const LinhaLivre(this.filho, {super.key});
  final Widget filho;

  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: Cx.linha, borderRadius: BorderRadius.circular(7)), child: filho);
}

/// Um valor que se toca.
class Valor extends StatelessWidget {
  const Valor(this.texto, this.aoTocar, {super.key, this.icone, this.imagem, this.seta = false, this.expandido = false});
  final String texto;
  final String? icone;
  final Widget? imagem;
  final bool seta, expandido;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Toque(
        aoTocar: aoTocar,
        raio: 9,
        child: Container(
          height: 42,
          constraints: const BoxConstraints(minWidth: 58),
          padding: EdgeInsets.symmetric(horizontal: expandido ? 8 : 13),
          decoration: BoxDecoration(color: Cx.valor, borderRadius: BorderRadius.circular(9)),
          child: Row(mainAxisSize: expandido ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (imagem != null) ...[imagem!, const SizedBox(width: 8)],
            if (icone != null) ...[Icone(icone!, tamanho: 19, cor: Cores.menta), const SizedBox(width: 8)],
            Flexible(child: expandido ? FittedBox(fit: BoxFit.scaleDown, child: Text(texto, maxLines: 1, style: _letra.copyWith(fontWeight: FontWeight.w800))) : Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: _letra.copyWith(fontWeight: FontWeight.w800))),
            if (seta) ...[const SizedBox(width: 6), const Icone(Ic.baixo, tamanho: 15, cor: Cx.fraco)],
          ]),
        ),
      );
}

/// Ligado ou desligado: a mesma pilula de sim e nao dos blocos.
class SimNao extends StatelessWidget {
  const SimNao(this.sim, this.f, {super.key, this.nome});
  final bool sim;
  final String? nome;
  final void Function(bool) f;

  @override
  Widget build(BuildContext context) => Semantics(
        toggled: sim,
        label: nome,
        child: Toque(
          aoTocar: () {
            Sons.tocar(sim ? Som.desligar : Som.ligar);
            f(!sim);
          },
          raio: 9,
          child: Container(
            height: 42,
            width: 74,
            decoration: BoxDecoration(color: Cx.valor, borderRadius: BorderRadius.circular(9)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: sim ? Cores.menta : const Color(0xFF5A5D65))),
              const SizedBox(width: 8),
              ExcludeSemantics(child: Text(tr(sim ? 'sim' : 'não'), style: _letra.copyWith(fontWeight: FontWeight.w800, color: sim ? Cx.texto : Cx.fraco))),
            ]),
          ),
        ),
      );
}

/// Linha com sim ou nao.
class LinhaSim extends StatelessWidget {
  const LinhaSim(this.nome, this.sim, this.f, {super.key, this.texto});
  final String nome;
  final String? texto;
  final bool sim;
  final void Function(bool) f;

  @override
  Widget build(BuildContext context) => Linha(nome, texto: texto, fim: SimNao(sim, f, nome: nome));
}

/// Duas ou mais escolhas lado a lado; vale uma.
class Escolhas<T> extends StatelessWidget {
  const Escolhas(this.opcoes, this.atual, this.f, {super.key});
  final Map<T, String> opcoes;
  final T? atual;
  final void Function(T) f;

  @override
  Widget build(BuildContext context) => LinhaLivre(Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Cx.buraco, borderRadius: BorderRadius.circular(9)),
        child: Row(children: [
          for (final (i, o) in opcoes.entries.indexed) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                selected: o.key == atual,
                child: Toque(
                  aoTocar: o.key == atual ? null : () => f(o.key),
                  raio: 7,
                  child: Container(
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: o.key == atual ? Cx.escolhido : null, borderRadius: BorderRadius.circular(7)),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(o.value, maxLines: 1, style: _letra.copyWith(fontWeight: FontWeight.w800, color: o.key == atual ? Colors.white : Cx.fraco))),
                  ),
                ),
              ),
            ),
          ],
        ]),
      ));
}

/// Um numero para escrever, numa pilula: vale ao sair do campo ou no Certo do teclado.
class Numero extends StatefulWidget {
  const Numero(this.valor, this.aoMudar, {super.key, this.nome = '', this.letra, this.unidade = '', this.min = -100000, this.max = 100000, this.largura = 86});

  /// Para quem ouve a tela; [letra] e o que se ve antes do numero (x, y, L, A).
  final String nome, unidade;
  final String? letra;
  final double valor, min, max, largura;
  final void Function(double) aoMudar;

  @override
  State<Numero> createState() => _NumeroState();
}

class _NumeroState extends State<Numero> {
  late final _c = TextEditingController(text: _t(widget.valor));
  late final _f = FocusNode()..addListener(_foco);

  static String _t(double v) => v == v.roundToDouble() ? '${v.round()}' : double.parse(v.toStringAsFixed(2)).toString();

  @override
  void didUpdateWidget(Numero o) {
    super.didUpdateWidget(o);
    if (o.valor != widget.valor && !_f.hasFocus) _c.text = _t(widget.valor);
  }

  void _foco() {
    setState(() {});
    if (_f.hasFocus) {
      _c.selection = TextSelection(baseOffset: 0, extentOffset: _c.text.length);
      return;
    }
    final v = double.tryParse(_c.text.trim().replaceAll(',', '.'))?.clamp(widget.min, widget.max).toDouble();
    if (v == null || _t(v) == _t(widget.valor)) {
      _c.text = _t(widget.valor);
      return;
    }
    _c.text = _t(v);
    widget.aoMudar(v);
  }

  @override
  void dispose() {
    _f
      ..removeListener(_foco)
      ..dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _f.requestFocus,
        child: Container(
          width: widget.largura,
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(color: Cx.valor, borderRadius: BorderRadius.circular(21), border: _f.hasFocus ? Border.all(color: Cores.menta, width: 2) : null),
          child: Row(children: [
            if (widget.letra != null) ExcludeSemantics(child: Text(widget.letra!, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Cx.fraco))),
            Expanded(
              child: Semantics(
                label: widget.nome,
                child: TextField(
                  controller: _c,
                  focusNode: _f,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _f.unfocus(),
                  style: _letra.copyWith(fontWeight: FontWeight.w800, fontSize: 16),
                  decoration: const InputDecoration(isCollapsed: true, filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.zero),
                ),
              ),
            ),
            if (widget.unidade.isNotEmpty) ExcludeSemantics(child: Text(widget.unidade, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Cx.fraco))),
          ]),
        ),
      );
}

/// Um painel que se puxa pela pega: em baixo muda a altura, ao lado a largura. Fica como a pessoa o deixou;
/// dois toques na pega voltam ao tamanho do comeco.
class Puxavel extends StatefulWidget {
  const Puxavel(this.chave, {super.key, required this.total, required this.child, this.inicial = 0.4, this.min = 0.2, this.max = 0.75, this.deLado = false});
  final String chave;
  final double total, inicial, min, max;
  final bool deLado;
  final Widget child;

  @override
  State<Puxavel> createState() => _PuxavelState();
}

class _PuxavelState extends State<Puxavel> {
  /// Enquanto se puxa; o que fica esta nas preferencias.
  double? _vivo;
  double get _parte => (_vivo ?? Prefs.i.paineis[widget.chave] ?? widget.inicial).clamp(widget.min, widget.max);

  void _mover(double d) => setState(() => _vivo = (_parte - d / widget.total).clamp(widget.min, widget.max));

  void _largar() {
    final v = _parte;
    _vivo = null;
    Prefs.i.mudar(() => Prefs.i.paineis = {...Prefs.i.paineis, widget.chave: v});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Prefs.i, builder: (_, __) => _painel());

  Widget _painel() {
    final lado = widget.deLado, cor = _vivo != null ? Cores.menta : const Color(0xFF5F636C);
    final pega = Semantics(
      label: tr('Puxar para mudar o tamanho do painel'),
      child: GestureDetector(
        key: ValueKey('pega-${widget.chave}'),
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: lado ? null : (d) => _mover(d.delta.dy),
        onVerticalDragEnd: lado ? null : (_) => _largar(),
        onHorizontalDragUpdate: lado ? (d) => _mover(d.delta.dx) : null,
        onHorizontalDragEnd: lado ? (_) => _largar() : null,
        onDoubleTap: () => Prefs.i.mudar(() => Prefs.i.paineis = {...Prefs.i.paineis}..remove(widget.chave)),
        child: SizedBox(
          width: lado ? 22 : double.infinity,
          height: lado ? double.infinity : 24,
          child: Center(child: Container(width: lado ? 5 : 46, height: lado ? 46 : 5, decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(3)))),
        ),
      ),
    );
    final t = lado ? widget.total * _parte : max(170.0, widget.total * _parte);
    return Container(
      width: lado ? t : null,
      height: lado ? null : t,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Cx.fundo, borderRadius: lado ? null : const BorderRadius.vertical(top: Radius.circular(12))),
      child: lado ? Row(children: [pega, Expanded(child: widget.child)]) : Column(children: [pega, Expanded(child: widget.child)]),
    );
  }
}

/// O campo de procurar.
class Procura extends StatelessWidget {
  const Procura(this.dica, this.aoMudar, {super.key, this.foco = false});
  final String dica;
  final void Function(String) aoMudar;
  final bool foco;

  @override
  Widget build(BuildContext context) => TextField(autofocus: foco, onChanged: aoMudar, decoration: InputDecoration(hintText: dica, fillColor: Cx.valor, prefixIcon: const Center(widthFactor: 1, child: Icone(Ic.buscar, tamanho: 20, cor: Cx.fraco))));
}

/// Um titulo pequeno com o que e dele, numa caixa.
class Grupo extends StatelessWidget {
  const Grupo(this.nome, this.filhos, {super.key, this.espaco = 8, this.linha = 8});
  final String? nome;
  final List<Widget> filhos;
  final double espaco, linha;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 13),
        decoration: BoxDecoration(color: Cx.linha, borderRadius: BorderRadius.circular(7)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (nome != null) ...[Text(nome!, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Cx.fraco)), const SizedBox(height: 9)],
          Wrap(spacing: espaco, runSpacing: linha, crossAxisAlignment: WrapCrossAlignment.center, children: filhos),
        ]),
      );
}
