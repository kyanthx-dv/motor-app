import 'dart:async';

import 'package:flutter/material.dart';

import 'busca.dart';
import 'cartoes.dart';
import 'conversas.dart';
import 'casca.dart';
import 'etiquetas.dart';
import 'icones.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'paisagem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'prefs.dart';
import 'publicar.dart';
import 'subabas.dart';
import 'tema.dart';
import 'visual.dart';
import 'topo.dart';

/// Inicio: so jogos. O que esta em alta ocupa o topo; sem nenhum jogo, fica a paisagem.
class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  /// Para voce, Em alta, Novos.
  int _aba = 0;

  /// A categoria escolhida em Em alta e Novos. Nula = todas.
  String? _cat;

  static const _sombra = [Shadow(color: Color(0xCC060B18), blurRadius: 12, offset: Offset(0, 1))];

  Widget _topo(BuildContext context, bool largo, Jogo? j) {
    final h = DateTime.now().hour;
    final ola = h >= 5 && h < 12 ? tr('Bom dia') : (h >= 12 && h < 18 ? tr('Boa tarde') : tr('Boa noite'));
    final u = Nuvem.i.usuario;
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
        if (j == null) Paisagem(key: ValueKey(Prefs.i.hora)) else GestureDetector(onTap: () => abrirJogo(context, j), child: CapaGrande(j, largura: largo ? 1600 : 900)),
        const Align(alignment: Alignment.bottomCenter, child: FractionallySizedBox(heightFactor: 0.7, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x000B1220), Color(0xB30B1220)])), child: SizedBox.expand())))),
        Positioned(
          left: largo ? 36 : 16,
          right: largo ? 36 : 16,
          bottom: largo ? 54 : 16,
          child: Entra(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [IgnorePointer(child: textos), const SizedBox(height: 14), botao]),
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
        // O do topo nao se repete em baixo.
        // O que mais joguei neste aparelho diz do que gosto; depois, quem eu sigo vem a frente.
        final jogo = {for (final x in g.novos) x.id: x}, conta = <String, int>{};
        for (final c in g.continuar) {
          if ((jogo[c.id]?.categoria ?? c.categoria) case final k? when k != 'outro') conta[k] = (conta[k] ?? 0) + 1;
        }
        final gosto = conta.isEmpty ? null : conta.entries.reduce((a, b) => b.value > a.value ? b : a).key;
        final resto = [for (final x in g.novos) if (x != destaque && !g.continuar.any((c) => c.id == x.id)) x];
        final porque = gosto == null ? const <Jogo>[] : [for (final x in resto) if (x.categoria == gosto) x].take(10).toList();
        final sigo = Posts.i.sigo;
        final novos = ([for (final x in resto) if (!porque.contains(x) && sigo.contains(x.autorId)) x] + [for (final x in resto) if (!porque.contains(x) && !sigo.contains(x.autorId)) x]).take(largo ? 8 : 6).toList();
        final modelos = g.modelos.take(largo ? 3 : 4).toList();
        Widget tit(String t, {VoidCallback? tudo}) => Padding(
              padding: EdgeInsets.fromLTRB(m, 0, m - 8, 6),
              child: SizedBox(
                height: 44,
                child: Row(children: [
                  Expanded(child: Semantics(header: true, child: Text(t, style: titulo(largo ? 22 : 20)))),
                  if (tudo != null) TextButton(onPressed: tudo, child: Text(tr('Ver todos'))),
                ]),
              ),
            );
        Widget fila(List<Jogo> l, String Function(Jogo) linha) => SizedBox(
              height: (largo ? 210 : 176) + 46 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 2),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: m),
                itemCount: l.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (_, i) => SizedBox(width: largo ? 250 : 200, child: Entra(ordem: i, child: CartaoJogo(l[i], linha: linha(l[i])))),
              ),
            );
        final lista = RefreshIndicator(
          onRefresh: g.carregar,
          child: ListView(padding: EdgeInsets.only(bottom: largo ? 0 : 24 + MediaQuery.paddingOf(context).bottom), children: [
            if (largo)
              _topo(context, largo, destaque)
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                child: destaque == null ? ClipRRect(borderRadius: BorderRadius.circular(18), child: _topo(context, largo, null)) : Entra(child: CartaoDestaque(destaque)),
              ),
            Transform.translate(
              offset: Offset(0, largo ? -24 : 0),
              child: Container(
                decoration: BoxDecoration(color: Cores.fundo, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
                padding: const EdgeInsets.only(top: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // Fica mesmo sem internet: sao os que ja estao no aparelho.
                  if (g.continuar.isNotEmpty) ...[
                    tit(tr('Continuar jogando')),
                    fila(g.continuar, _jogou),
                    const SizedBox(height: 18),
                  ],
                  FilaAmigos(margem: m, titulo_: (t) => tit(t)),
                  if (g.carregando && !g.carregou)
                    Padding(padding: EdgeInsets.fromLTRB(m, 10, m, 0), child: const MuralVazio())
                  else if (g.erro != null && !g.carregou)
                    Falhou(g.erro!, deNovo: g.carregar)
                  else if (g.novos.isEmpty)
                    Vazio(titulo_: tr('Ainda não há jogos por aqui'), texto: tr('O primeiro pode ser o seu. Crie no editor, no PC ou no celular, e publique aqui.'), acao: tr('Ir para a Comunidade'), aoTocar: () => Casca.irPara(context, Casca.comunidade))
                  else ...[
                    if (porque.isNotEmpty) ...[
                      tit(tr('Porque você joga {0}', [tr(categorias[gosto]!)])),
                      fila(porque, (j) => j.jogadas == 1 ? tr('1 pessoa jogou') : tr('{0} jogaram', [curto(j.jogadas)])),
                      const SizedBox(height: 18),
                    ],
                    if (novos.isNotEmpty) ...[
                      tit(tr('Descubra'), tudo: () => setState(() => _aba = 2)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: m),
                        // Um ou dois numa grade deixavam meia tela vazia.
                        child: largo || novos.length > 2 ? GradeJogos(novos) : Column(children: [for (final j in novos) LinhaJogo(j)]),
                      ),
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
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr('O próximo pode ser o seu'), style: titulo(18)), Text(tr('Crie no editor, no PC ou no celular, e publique aqui.'), style: apagado)])),
                            const SizedBox(width: 10),
                            BotaoIcone(Ic.mais, tr('Publicar um jogo'), aoTocar: () => meusJogos(context)),
                          ]),
                        ),
                      ),
                    if (modelos.isNotEmpty) ...[
                      tit(tr('Comece de um modelo'), tudo: () => abrir<void>(context, const ListaJogos(modelos: true))),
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
        final corpo = Deslizavel(total: 3, atual: _aba, mudar: (n) => setState(() => _aba = n), child: _aba == 0 ? lista : _ordem(context, g, m, largo));
        final abas = Abas([tr('Para você'), tr('Em alta'), tr('Novos')], _aba, (n) => setState(() => _aba = n), margem: largo ? 0 : m);
        // O topo fica preso: a lista nao passa por tras das horas.
        if (!largo) return Column(children: [const Topo('veyra'), SizedBox(width: double.infinity, child: abas), Expanded(child: corpo)]);
        return Column(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(m, 16, m, 14),
            child: Row(children: [
              Expanded(child: abas),
              const SizedBox(width: 24),
              SizedBox(
                width: 300,
                child: Toque(
                  aoTocar: () => abrir<void>(context, const Busca()),
                  nome: tr('Buscar jogos e pessoas'),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [Icone(Ic.buscar, cor: Cores.texto2), const SizedBox(width: 12), Expanded(child: Text(tr('Buscar jogos e pessoas'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Cores.texto2)))]),
                  ),
                ),
              ),
            ]),
          ),
          Expanded(child: corpo),
        ]);
      },
    );
  }

  /// Em alta, com o lugar de cada um, ou os mais novos.
  Widget _ordem(BuildContext context, Jogos g, double m, bool largo) {
    final ha = {for (final j in g.novos) if (j.categoria != null) j.categoria!};
    final l = [for (final j in g.novos) if (_cat == null || j.categoria == _cat) j];
    _aba == 1 ? l.sort((a, b) => _peso(b).compareTo(_peso(a))) : l.sort((a, b) => b.quando.compareTo(a.quando));
    final base = EdgeInsets.fromLTRB(m, 16, m, 28 + MediaQuery.paddingOf(context).bottom);
    return RefreshIndicator(
      onRefresh: g.carregar,
      child: ListView(key: PageStorageKey('inicio $_aba'), padding: base, children: [
        if (ha.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 16), child: Pilulas({null: 'Todas#cat', for (final e in categorias.entries) if (ha.contains(e.key) || e.key == _cat) e.key: e.value}, _cat, (c) => setState(() => _cat = c))),
        if (g.carregando && !g.carregou)
          const MuralVazio()
        else if (g.erro != null && !g.carregou)
          Falhou(g.erro!, deNovo: g.carregar)
        else if (l.isEmpty)
          Vazio(titulo_: tr('Ainda não há jogos por aqui'), texto: tr('O primeiro pode ser o seu. Crie no editor, no PC ou no celular, e publique aqui.'))
        else if (_aba == 2)
          GradeJogos(l)
        else
          for (final (i, j) in l.take(50).indexed)
            Row(children: [
              SizedBox(width: 34, child: Text('${i + 1}', style: titulo(20).copyWith(color: i == 0 ? Cores.ambar : Cores.texto2))),
              Expanded(child: LinhaJogo(j)),
            ]),
      ]),
    );
  }

  static String _jogou(Jogo j) => j.jogado == null ? tr('Pronto para jogar') : tr('Jogou {0}', [haQuanto(j.jogado!)]);

  // Curtidas e quem jogou contam, mas um jogo perde lugar com os dias.
  static double _peso(Jogo j) => (j.curtidas * 3 + j.jogadas + 4) / (1 + DateTime.now().difference(j.atualizado).inHours / 72);
}

/// Os amigos, numa fila: um toque abre a conversa. Primeiro quem escreveu, depois quem esta na app.
class FilaAmigos extends StatefulWidget {
  const FilaAmigos({super.key, required this.margem, required this.titulo_});
  final Widget Function(String) titulo_;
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

  Widget _cartao({required String nome, required VoidCallback f, required Widget foto, required Widget titulo_, required String estado, bool vivo = false, required String acao, bool forte_ = false}) => SizedBox(
        width: 142,
        child: Toque(
          aoTocar: f,
          raio: 16,
          sobe: true,
          nome: nome,
          child: ExcludeSemantics(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 13, 12, 12),
              decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
              child: Column(children: [
                SizedBox(height: 54, child: foto),
                const SizedBox(height: 8),
                titulo_,
                const SizedBox(height: 1),
                Text(estado, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: vivo ? FontWeight.w700 : FontWeight.w400, color: vivo ? Cores.menta : Cores.texto2)),
                const Spacer(),
                Container(
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: forte_ ? Cores.menta : Cores.cartao2, borderRadius: BorderRadius.circular(10)),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(acao, maxLines: 1, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: forte_ ? Cores.sobreMenta : Cores.texto))),
                ),
              ]),
            ),
          ),
        ),
      );

  Future<void> _jogarTambem(String id) => tentar(context, () async {
        final j = await Jogos.i.porId(id);
        if (!mounted) return;
        j == null ? aviso(context, tr('Este jogo já não está na Veyra.')) : abrirJogo(context, j);
      });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<ResumoConversa>>(
        valueListenable: Nuvem.i.amigos,
        builder: (context, todos, _) {
          if (todos.isEmpty) return const SizedBox.shrink();
          int peso(ResumoConversa c) => c.jogando != null ? 0 : (c.novas > 0 && !c.silenciada ? 1 : (c.naApp ? 2 : 3));
          // Quem joga vem primeiro. A ordem de antes desempata.
          final l = [for (final (i, c) in todos.indexed) (i, c)]..sort((a, b) => peso(a.$2) != peso(b.$2) ? peso(a.$2).compareTo(peso(b.$2)) : a.$1.compareTo(b.$1));
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            widget.titulo_(tr('Amigos')),
            SizedBox(
              height: 122 + 46 * MediaQuery.textScalerOf(context).scale(1),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: widget.margem),
                itemCount: l.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 11),
                itemBuilder: (_, i) {
                  if (i == l.length) {
                    return _cartao(
                      nome: tr('Encontrar pessoas'),
                      f: () => abrir<void>(context, const Busca()),
                      foto: Container(width: 54, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.cartao2, shape: BoxShape.circle), child: Icone(Ic.mais, cor: Cores.texto2)),
                      titulo_: Text(tr('Mais amigos'), maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
                      estado: tr('Pelo nome ou ID'),
                      acao: tr('Achar'),
                    );
                  }
                  final c = l[i].$2, n = c.silenciada ? 0 : c.novas, joga = c.jogando != null && c.jogandoId != null;
                  Future<void> conversar() async {
                    await abrir<void>(context, ConversaTela(c.id, c.usuario));
                    await _ler();
                  }

                  return _cartao(
                    nome: joga
                        ? tr('Jogar {0} com {1}', [c.jogando, c.usuario])
                        : [n > 0 ? tr('Conversa com {0}, {1} por ler', [c.usuario, n]) : tr('Conversa com {0}', [c.usuario]), if (c.naApp) tr('Na app agora')].join(', '),
                    f: joga ? () => _jogarTambem(c.jogandoId!) : conversar,
                    foto: Stack(clipBehavior: Clip.none, children: [
                      Foto(c.usuario, c.avatar, tamanho: 54),
                      if (c.naApp || joga) const Positioned(right: 0, bottom: 0, child: Bolinha()),
                      if (n > 0) Positioned(right: -6, top: -4, child: Conta(n)),
                    ]),
                    titulo_: NomeDe(c.usuario, texto: c.usuario, estilo: forte),
                    estado: joga ? c.jogando! : (n > 0 ? (n == 1 ? tr('1 nova') : tr('{0} novas', [n])) : (c.naApp ? tr('Na app agora') : tr('Fora da app'))),
                    vivo: joga || c.naApp || n > 0,
                    acao: joga ? tr('Jogar também') : tr('Conversar'),
                    forte_: joga,
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
          ]);
        },
      );
}
