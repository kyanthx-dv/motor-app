import 'package:flutter/material.dart';

import 'blocos_folhas.dart';
import 'caixas.dart';
import 'frases.dart';
import 'icones.dart';
import 'lingua.dart';
import 'mesa.dart';
import 'momentos.dart';
import 'nucleo/blocos.dart';
import 'pecas.dart';
import 'prefs.dart';
import 'sons.dart';
import 'tema.dart';

/// Como a pessoa gosta do editor. Aberta dos blocos ([r]), mostra tambem o Lua deles.
class OpcoesDoEditor extends StatelessWidget {
  const OpcoesDoEditor(this.m, {super.key, this.r});
  final Mesa m;
  final Roteiro? r;

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Opções do editor'),
        child: ListenableBuilder(
          listenable: Listenable.merge([Prefs.i, m]),
          builder: (context, _) {
            final p = Prefs.i, jeito = CoresDosBlocos.atual;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 30),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Secao(Ch.blocos, Cx.anil, tr('Blocos'), fixa: true, [
                  Linha(
                    tr('Aparência'),
                    texto: '${tr(CoresDosBlocos.formatos[jeito.formato] ?? '')}, ${jeito.tema == 'minhas' ? tr('As minhas cores') : tr(CoresDosBlocos.temas[jeito.tema]?.$1 ?? '')}',
                    aoTocar: () => abrir<void>(context, const AparenciaDosBlocos(), inteira: true),
                    fim: Row(mainAxisSize: MainAxisSize.min, children: [_Quadro(jeito, 74, 50), const SizedBox(width: 9), const Icone(Ic.seta, tamanho: 18, cor: Cx.fraco)]),
                  ),
                  Escolhas({false: tr('Modo simples'), true: tr('Avançado')}, p.blocosTodos, (v) => p.mudar(() => p.blocosTodos = v)),
                  if (p.blocosTodos && r != null) Linha(tr('Ver em Lua'), texto: tr('O código que estes blocos fazem'), aoTocar: () => folhaLua(context, gerarLua(r!.raizes).texto), fim: const Icone(Ic.seta, tamanho: 18, cor: Cx.fraco)),
                ]),
                Secao(Ch.fundo, Cx.agua, tr('Mapa'), fixa: true, [
                  LinhaSim(tr('Prender à grade'), m.ima, (v) {
                    m.ima = v;
                    m.escolher(m.sel);
                  }),
                  LinhaSim(tr('Mostrar o fundo'), m.verFundo, (v) {
                    m.verFundo = v;
                    m.escolher(m.sel);
                  }, texto: tr('Sem ele veem-se melhor os objetos')),
                ]),
                Secao(Ch.som, Cx.rosa, tr('Sons'), fixa: true, [
                  LinhaSim(tr('Sons do editor'), p.sonsEditor, (v) {
                    p.mudar(() => p.sonsEditor = v);
                    Sons.tocar(Som.encaixar);
                  }, texto: tr('Ao encaixar, apagar e ligar')),
                  if (p.sonsEditor) ...[
                    Escolhas({for (final e in Sons.jeitos.entries) e.key: tr(e.value.$1)}, p.somJeito, (v) {
                      p.mudar(() => p.somJeito = v);
                      Sons.amostra();
                    }),
                    Linha(
                      tr('Volume'),
                      texto: tr(Sons.jeitos[p.somJeito]!.$2),
                      largo: true,
                      fim: SizedBox(
                        width: 170,
                        child: Slider(value: p.somVolume, activeColor: Cores.menta, label: '${(p.somVolume * 100).round()}%', semanticFormatterCallback: (v) => '${(v * 100).round()}%', onChanged: (v) => p.mudar(() => p.somVolume = v), onChangeEnd: (_) => Sons.tocar(Som.encaixar)),
                      ),
                    ),
                  ],
                ]),
                Secao(Ch.lugar, Cx.azul, tr('Painéis'), fixa: true, [
                  Linha(tr('Voltar ao tamanho normal'), texto: tr('Para mudar um painel, puxe a barrinha dele'), aoTocar: p.paineis.isEmpty ? null : () => p.mudar(() => p.paineis = {}), fim: p.paineis.isEmpty ? null : const Icone(Ic.girar, tamanho: 19, cor: Cx.fraco)),
                ]),
              ]),
            );
          },
        ),
      );
}

/// A amostra em pequeno, sobre a cor da mesa dela.
class _Quadro extends StatelessWidget {
  const _Quadro(this.jeito, this.w, this.h);
  final CoresDosBlocos jeito;
  final double w, h;

  @override
  Widget build(BuildContext context) => Container(
        width: w,
        height: h,
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(color: jeito.mesa, borderRadius: BorderRadius.circular(8)),
        child: FittedBox(alignment: Alignment.centerLeft, child: AmostraDeBlocos(jeito)),
      );
}

class AparenciaDosBlocos extends StatelessWidget {
  const AparenciaDosBlocos({super.key});

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Aparência dos blocos'),
        child: ListenableBuilder(
          listenable: Prefs.i,
          builder: (context, _) {
            final p = Prefs.i, jeito = CoresDosBlocos.atual;
            Widget tema(String k, String nome, String texto) {
              final c = CoresDosBlocos(jeito.formato, k, p.corDeCada);
              return Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Semantics(
                  selected: jeito.tema == k,
                  child: Linha(
                    tr(nome),
                    texto: tr(texto),
                    escolhida: jeito.tema == k,
                    aoTocar: () => p.mudar(() => p.coresBlocos = k),
                    inicio: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(color: c.mesa, borderRadius: BorderRadius.circular(8)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        for (final (i, x) in const ['quando', 'mover', 'variaveis', 'controle', 'objeto'].indexed) ...[if (i > 0) const SizedBox(width: 4), Container(width: 13, height: 25, decoration: BoxDecoration(color: c.categoria(x), borderRadius: BorderRadius.circular(4)))],
                      ]),
                    ),
                    fim: jeito.tema == k ? Icone(Ic.certo, tamanho: 21, cor: Cores.menta) : null,
                  ),
                ),
              );
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 30),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: CustomPaint(painter: Pontos(jeito), child: Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 20), child: Align(alignment: Alignment.centerLeft, child: FittedBox(child: AmostraDeBlocos(jeito))))),
                ),
                const SizedBox(height: 16),
                Secao(Ch.blocos, Cx.anil, tr('Formato'), fixa: true, [
                  Row(children: [
                    for (final (i, f) in CoresDosBlocos.formatos.entries.indexed) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: Semantics(
                          selected: jeito.formato == f.key,
                          child: Toque(
                            raio: 7,
                            aoTocar: () => p.mudar(() => p.formatoBlocos = f.key),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(5, 5, 5, 8),
                              decoration: BoxDecoration(color: Cx.linha, borderRadius: BorderRadius.circular(7), border: Border.all(width: 2, color: jeito.formato == f.key ? Cores.menta : Cx.linha)),
                              child: Column(children: [_Quadro(CoresDosBlocos(f.key, jeito.tema, p.corDeCada), double.infinity, 84), const SizedBox(height: 7), FittedBox(fit: BoxFit.scaleDown, child: Text(tr(f.value), style: forte.copyWith(fontSize: 14.5)))]),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ]),
                ]),
                Secao(Ch.paleta, Cx.roxo, tr('Cores'), fixa: true, [
                  for (final t in CoresDosBlocos.temas.entries) tema(t.key, t.value.$1, t.value.$2),
                  if (p.corDeCada.isNotEmpty) tema('minhas', 'As minhas cores', 'Escolhidas uma a uma'),
                  Linha(tr('Escolher cada cor'), aoTocar: () => _cadaCor(context), inicio: const Icone(Ic.gotas, tamanho: 21, cor: Cx.fraco), fim: const Icone(Ic.seta, tamanho: 18, cor: Cx.fraco)),
                ]),
              ]),
            );
          },
        ),
      );

  Future<void> _cadaCor(BuildContext context) => folhaEd<void>(
        context,
        tr('Escolher cada cor'),
        (d) => ListenableBuilder(
          listenable: Prefs.i,
          builder: (_, __) {
            final jeito = CoresDosBlocos.atual, p = Prefs.i;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final c in categorias.entries)
                if (c.key != 'valores' && c.key != 'prontos')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Linha(
                      tr(c.value.$1),
                      fim: Container(width: 58, height: 34, decoration: BoxDecoration(color: jeito.categoria(c.key), borderRadius: BorderRadius.circular(9))),
                      aoTocar: () async {
                        String hex(Color x) => '#${(x.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
                        final n = await folhaCor(d, hex(jeito.categoria(c.key)));
                        if (n == null) return;
                        // Comeca das cores que ela estava a usar.
                        final todas = {for (final x in categorias.keys) x: jeito.categoria(x).toARGB32()};
                        p.mudar(() {
                          p.corDeCada = {...todas, c.key: corDeHex(n).toARGB32()};
                          p.coresBlocos = 'minhas';
                        });
                      },
                    ),
                  ),
            ]);
          },
        ),
      );
}
