import 'dart:async';

import 'package:flutter/material.dart';

import 'busca.dart';
import 'cartoes.dart';
import 'conversas.dart';
import 'casca.dart';
import 'icones.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'paisagem.dart';
import 'pecas.dart';
import 'prefs.dart';
import 'publicar.dart';
import 'tema.dart';
import 'topo.dart';

/// Inicio: so jogos. O que esta em alta ocupa o topo; sem nenhum jogo, fica a paisagem.
class Inicio extends StatelessWidget {
  const Inicio({super.key});

  static const _sombra = [Shadow(color: Color(0xCC060B18), blurRadius: 12, offset: Offset(0, 1))];

  Widget _topo(BuildContext context, bool largo, Jogo? j) {
    final h = DateTime.now().hour;
    final ola = h >= 5 && h < 12 ? tr('Bom dia') : (h >= 12 && h < 18 ? tr('Boa tarde') : tr('Boa noite'));
    final u = Nuvem.i.usuario;
    void buscar() => abrir<void>(context, const Busca());
    final nome = j?.titulo ?? (u == null ? ola : '$ola, $u');
    final frase = j == null ? (u == null ? tr('Crie a sua conta para publicar e seguir pessoas.') : tr('O que você está criando hoje?')) : j.texto.split('\n').first.trim();
    final textos = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: titulo(largo ? 42 : 25).copyWith(color: Colors.white, shadows: _sombra)),
      if (frase.isNotEmpty) Text(frase, maxLines: j == null ? 2 : 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: largo ? 18 : 15, fontWeight: FontWeight.w700, color: Colors.white, shadows: _sombra)),
    ]);
    final botao = j == null ? Botao(u == null ? tr('Entrar ou criar conta') : tr('Publicar um jogo'), sobreImagem: true, icone: u == null ? null : Ic.mais, altura: largo ? 50 : 46, aoTocar: () => u == null ? entrarNaConta(context) : meusJogos(context)) : BotaoJogar(j, key: ValueKey('jogar ${j.id}'), sobreImagem: true, altura: largo ? 50 : 46);
    return SizedBox(
      height: largo ? 360 : 214 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.2),
      child: Stack(fit: StackFit.expand, children: [
        if (j == null) Paisagem(key: ValueKey(Prefs.i.hora)) else GestureDetector(onTap: () => abrirJogo(context, j), child: CapaPost(j, largura: largo ? 1600 : 900)),
        const Align(alignment: Alignment.bottomCenter, child: FractionallySizedBox(heightFactor: 0.7, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x000B1220), Color(0xB30B1220)])), child: SizedBox.expand())))),
        if (largo)
          Positioned(
            top: 22,
            left: 36,
            right: 36,
            child: Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Toque(
                  aoTocar: buscar,
                  nome: tr('Buscar jogos e pessoas'),
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: Cores.vidro, borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [Icone(Ic.buscar, cor: Colors.white), SizedBox(width: 12), Expanded(child: Text(tr('Buscar jogos e pessoas'), overflow: TextOverflow.ellipsis, style: TextStyle(color: Color(0xFFC3CCDC))))]),
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: largo ? 36 : 16,
          right: largo ? 36 : 16,
          bottom: largo ? 54 : 16,
          child: Entra(
            child: j != null
                ? Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: IgnorePointer(child: textos)), SizedBox(width: largo ? 24 : 12), botao])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [IgnorePointer(child: textos), const SizedBox(height: 14), botao]),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context), m = largo ? 36.0 : 18.0;
    return ListenableBuilder(
      listenable: Listenable.merge([Jogos.i, Nuvem.i]),
      builder: (context, _) {
        final g = Jogos.i;
        final destaque = g.novos.isEmpty ? null : g.novos.reduce((a, b) => _peso(b) > _peso(a) ? b : a);
        // Com poucos jogos o do topo aparece tambem na lista: sem isso o Inicio ficava vazio por baixo.
        final novos = (g.novos.length > 4 ? g.novos.where((x) => x != destaque) : g.novos).take(largo ? 8 : 6).toList();
        final modelos = g.modelos.take(largo ? 3 : 4).toList();
        Widget tit(String t, {Widget? tudo}) => Padding(
              padding: EdgeInsets.fromLTRB(m, 0, m - 8, 6),
              child: SizedBox(
                height: 44,
                child: Row(children: [
                  Expanded(child: Semantics(header: true, child: Text(t, style: titulo(largo ? 22 : 20)))),
                  if (tudo != null) TextButton(onPressed: () => abrir<void>(context, tudo), child: Text(tr('Ver todos'))),
                ]),
              ),
            );
        return RefreshIndicator(
          onRefresh: g.carregar,
          child: ListView(padding: EdgeInsets.only(bottom: largo ? 0 : 24), children: [
            if (largo)
              _topo(context, largo, destaque)
            else ...[
              const Topo('veyra'),
              Padding(padding: const EdgeInsets.fromLTRB(18, 8, 18, 0), child: ClipRRect(borderRadius: BorderRadius.circular(18), child: _topo(context, largo, destaque))),
            ],
            Transform.translate(
              offset: Offset(0, largo ? -24 : 0),
              child: Container(
                decoration: BoxDecoration(color: Cores.fundo, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
                padding: const EdgeInsets.only(top: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  FilaAmigos(margem: m),
                  // Fica mesmo sem internet: sao os que ja estao no aparelho.
                  if (g.continuar.isNotEmpty) ...[
                    tit(tr('Continuar jogando')),
                    SizedBox(
                      height: (largo ? 210 : 176) + 46 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 2),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(horizontal: m),
                        itemCount: g.continuar.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 14),
                        itemBuilder: (_, i) => SizedBox(width: largo ? 250 : 200, child: Entra(ordem: i, child: CartaoJogo(g.continuar[i], linha: _jogou(g.continuar[i])))),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (g.carregando && !g.carregou)
                    Padding(padding: EdgeInsets.fromLTRB(m, 10, m, 0), child: const MuralVazio())
                  else if (g.erro != null && !g.carregou)
                    Falhou(g.erro!, deNovo: g.carregar)
                  else if (g.novos.isEmpty)
                    Vazio(titulo_: tr('Ainda não há jogos por aqui'), texto: tr('O primeiro pode ser o seu. Exporte no editor e publique aqui.'), acao: tr('Ir para a Comunidade'), aoTocar: () => Casca.irPara(context, Casca.comunidade))
                  else ...[
                    if (novos.isNotEmpty) ...[
                      tit(tr('Novos'), tudo: const ListaJogos(modelos: false)),
                      Padding(padding: EdgeInsets.symmetric(horizontal: m), child: GradeJogos(novos)),
                      const SizedBox(height: 26),
                    ],
                    if (g.novos.length <= 4)
                      Padding(
                        padding: EdgeInsets.fromLTRB(m, 0, m, 26),
                        child: Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
                          child: Row(children: [
                            Image.asset('assets/voo.png', width: 64, excludeFromSemantics: true),
                            const SizedBox(width: 16),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr('O próximo pode ser o seu'), style: titulo(18)), Text(tr('Exporte no editor e publique aqui.'), style: apagado)])),
                            const SizedBox(width: 10),
                            BotaoIcone(Ic.mais, tr('Publicar um jogo'), aoTocar: () => meusJogos(context)),
                          ]),
                        ),
                      ),
                    if (modelos.isNotEmpty) ...[
                      tit(tr('Comece de um modelo'), tudo: const ListaJogos(modelos: true)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: m),
                        child: LayoutBuilder(builder: (_, c) {
                          final n = largo ? (c.maxWidth / 330).floor().clamp(1, 3) : 1;
                          return Wrap(spacing: 28, children: [for (final (i, x) in modelos.indexed) SizedBox(width: (c.maxWidth - 28 * (n - 1)) / n - 0.01, child: Entra(ordem: i + 2, child: LinhaJogo(x, usos: true)))]);
                        }),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ],
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }

  static String _jogou(Jogo j) => j.jogado == null ? tr('Pronto para jogar') : tr('Jogou {0}', [haQuanto(j.jogado!)]);

  // Curtidas e quem jogou contam, mas um jogo perde lugar com os dias.
  static double _peso(Jogo j) => (j.curtidas * 3 + j.jogadas + 4) / (1 + DateTime.now().difference(j.atualizado).inHours / 72);
}

/// Os amigos, numa fila: um toque abre a conversa. Primeiro quem escreveu, depois quem esta na app.
class FilaAmigos extends StatefulWidget {
  const FilaAmigos({super.key, required this.margem});
  final double margem;

  @override
  State<FilaAmigos> createState() => _FilaAmigosState();
}

class _FilaAmigosState extends State<FilaAmigos> {
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _ler();
    Nuvem.i.mensagemDe.addListener(_ler);
    _relogio = Timer.periodic(const Duration(seconds: 45), (_) {
      if (TickerMode.of(context) && (ModalRoute.of(context)?.isCurrent ?? true)) _ler();
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    Nuvem.i.mensagemDe.removeListener(_ler);
    super.dispose();
  }

  Future<void> _ler() async {
    if (!Nuvem.i.logado) return;
    try {
      await Nuvem.i.conversas();
    } on ErroNuvem {
      // fica a fila que ja la estava
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<ResumoConversa>>(
        valueListenable: Nuvem.i.amigos,
        builder: (context, l, _) => l.isEmpty
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: SizedBox(
                  height: 78 + 20 * MediaQuery.textScalerOf(context).scale(1),
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: widget.margem - 5),
                    itemCount: l.length,
                    itemBuilder: (_, i) {
                      final c = l[i], n = c.silenciada ? 0 : c.novas;
                      return Toque(
                        aoTocar: () async {
                          await abrir<void>(context, ConversaTela(c.id, c.usuario));
                          await _ler();
                        },
                        raio: 14,
                        nome: [n > 0 ? tr('Conversa com @{0}, {1} por ler', [c.usuario, n]) : tr('Conversa com @{0}', [c.usuario]), if (c.naApp) tr('Na app agora')].join(', '),
                        child: ExcludeSemantics(
                          child: SizedBox(
                            width: 74,
                            child: Column(children: [
                              const SizedBox(height: 6),
                              Stack(clipBehavior: Clip.none, children: [
                                Foto(c.usuario, c.avatar, tamanho: 58),
                                if (c.naApp) const Positioned(right: 0, bottom: 0, child: Bolinha()),
                                if (n > 0) Positioned(right: -5, top: -4, child: Conta(n)),
                              ]),
                              const SizedBox(height: 6),
                              Text(c.usuario, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: n > 0 ? FontWeight.w800 : FontWeight.w600)),
                            ]),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
      );
}
