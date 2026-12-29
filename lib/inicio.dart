import 'package:flutter/material.dart';

import 'avisos.dart';
import 'busca.dart';
import 'cartoes.dart';
import 'casca.dart';
import 'config.dart';
import 'icones.dart';
import 'novo_post.dart';
import 'nuvem.dart';
import 'paisagem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'prefs.dart';
import 'tema.dart';

/// Inicio: a paisagem no topo e o que ha de novo. Os jogos entram aqui assim que der para publicar um.
class Inicio extends StatelessWidget {
  const Inicio({super.key});

  static const _sombra = [Shadow(color: Color(0xCC060B18), blurRadius: 12, offset: Offset(0, 1))];

  Widget _topo(BuildContext context, bool largo) {
    final alto = MediaQuery.paddingOf(context).top, h = DateTime.now().hour;
    final ola = h >= 5 && h < 12 ? 'Bom dia' : (h >= 12 && h < 18 ? 'Boa tarde' : 'Boa noite');
    final u = Nuvem.i.usuario;
    void buscar() => abrir<void>(context, const Busca());
    return SizedBox(
      height: largo ? 360 : 330 + alto,
      child: Stack(fit: StackFit.expand, children: [
        Paisagem(key: ValueKey(Prefs.i.hora)),
        const Align(alignment: Alignment.bottomCenter, child: FractionallySizedBox(heightFactor: 0.7, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x000B1220), Color(0xB30B1220)])), child: SizedBox.expand())))),
        if (largo)
          Positioned(
            top: 22,
            left: 36,
            right: 36,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Toque(
                  aoTocar: buscar,
                  nome: 'Buscar pessoas e posts',
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: Cores.vidro, borderRadius: BorderRadius.circular(12)),
                    child: const Row(children: [Icone(Ic.buscar, cor: Colors.white), SizedBox(width: 12), Expanded(child: Text('Buscar pessoas e posts', overflow: TextOverflow.ellipsis, style: TextStyle(color: Color(0xFFC3CCDC))))]),
                  ),
                ),
              ),
            ),
          )
        else
          Positioned(
            top: alto + 10,
            left: 18,
            right: 8,
            child: Row(children: [
              Expanded(child: Text('veyra', style: titulo(26).copyWith(color: Colors.white, shadows: _sombra))),
              BotaoIcone(Ic.buscar, 'Buscar', cor: Colors.white, aoTocar: buscar),
              ValueListenableBuilder<int>(
                valueListenable: Nuvem.i.naoLidas,
                builder: (_, n, __) => BotaoIcone(Ic.sino, n == 0 ? 'Notificações' : 'Notificações, $n por ler', cor: Colors.white, ponto: n > 0, aoTocar: () {
                  if (comContaParaVer(context)) abrir<void>(context, const Avisos());
                }),
              ),
              BotaoIcone(Ic.config, 'Configurações', cor: Colors.white, aoTocar: () => abrir<void>(context, const Config())),
            ]),
          ),
        Positioned(
          left: largo ? 36 : 18,
          right: largo ? 36 : 18,
          bottom: largo ? 54 : 46,
          child: Entra(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(u == null ? ola : '$ola, $u', maxLines: 2, overflow: TextOverflow.ellipsis, style: titulo(largo ? 42 : 32).copyWith(color: Colors.white, shadows: _sombra)),
              Text(u == null ? 'Crie a sua conta para publicar e seguir pessoas.' : 'O que você está criando hoje?', style: TextStyle(fontSize: largo ? 18 : 16, fontWeight: FontWeight.w700, color: Colors.white, shadows: _sombra)),
              const SizedBox(height: 14),
              Botao(u == null ? 'Entrar ou criar conta' : 'Publicar', sobreImagem: true, icone: u == null ? null : Ic.mais, aoTocar: () => u == null ? entrarNaConta(context) : novoPost(context)),
            ]),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context), m = largo ? 36.0 : 18.0;
    return ListenableBuilder(
      listenable: Listenable.merge([Posts.i, Nuvem.i]),
      builder: (context, _) {
        final p = Posts.i;
        final comImagem = p.lista.where((x) => x.midia != null).toList()..sort((a, b) => _peso(b).compareTo(_peso(a)));
        final destaque = comImagem.take(8).toList();
        final resto = p.lista.where((x) => !destaque.contains(x)).toList();
        final novos = (resto.isEmpty ? p.lista : resto).take(largo ? 9 : 6).toList();
        Widget tit(String t, {bool tudo = false}) => Padding(
              padding: EdgeInsets.fromLTRB(m, 0, m - 8, 6),
              child: SizedBox(
                height: 44,
                child: Row(children: [
                  Expanded(child: Semantics(header: true, child: Text(t, style: titulo(largo ? 22 : 20)))),
                  if (tudo) TextButton(onPressed: () => Casca.irPara(context, Casca.comunidade), child: const Text('Ver tudo')),
                ]),
              ),
            );
        return RefreshIndicator(
          onRefresh: p.carregar,
          child: ListView(padding: EdgeInsets.zero, children: [
            _topo(context, largo),
            Transform.translate(
              offset: const Offset(0, -24),
              child: Container(
                decoration: BoxDecoration(color: Cores.fundo, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
                padding: const EdgeInsets.only(top: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (p.carregando && !p.carregou)
                    Padding(padding: EdgeInsets.fromLTRB(m, 10, m, 0), child: const MuralVazio())
                  else if (p.erro != null && !p.carregou)
                    Falhou(p.erro!, deNovo: p.carregar)
                  else if (p.lista.isEmpty)
                    Vazio(titulo_: 'Ainda não há nada por aqui', texto: 'Os posts da comunidade aparecem aqui. O primeiro pode ser o seu.', acao: 'Ir para a Comunidade', aoTocar: () => Casca.irPara(context, Casca.comunidade))
                  else ...[
                    if (destaque.isNotEmpty) ...[
                      tit('Em destaque', tudo: true),
                      SizedBox(
                        height: (largo ? 216 : 190) + 46 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 2),
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.symmetric(horizontal: m),
                          itemCount: destaque.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 14),
                          itemBuilder: (_, i) => Entra(ordem: i, child: _Quadro(destaque[i], largura: largo ? 260 : 224, altura: largo ? 150 : 126)),
                        ),
                      ),
                      const SizedBox(height: 22),
                    ],
                    if (novos.isNotEmpty && !(resto.isEmpty && destaque.length <= 2)) ...[
                      tit('Novidades', tudo: destaque.isEmpty),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: m),
                        child: LayoutBuilder(builder: (_, c) {
                          final n = largo ? (c.maxWidth / 330).floor().clamp(1, 3) : 1;
                          return Wrap(spacing: 28, children: [for (final (i, x) in novos.indexed) SizedBox(width: (c.maxWidth - 28 * (n - 1)) / n - 0.01, child: Entra(ordem: i + 2, child: LinhaPost(x)))]);
                        }),
                      ),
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

  // Curtidas contam, mas um post perde lugar com os dias.
  static double _peso(Post p) => (p.curtidas + 2) / (1 + DateTime.now().difference(p.quando).inHours / 48);
}

class _Quadro extends StatelessWidget {
  const _Quadro(this.p, {required this.largura, required this.altura});
  final Post p;
  final double largura, altura;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: largura,
        child: Toque(
          aoTocar: () => abrirPost(context, p),
          sobe: true,
          raio: 14,
          nome: '${p.titulo}, de @${p.autor}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: largura, height: altura, child: CapaPost(p, sinal: 44))),
            const SizedBox(height: 9),
            Text(p.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
            Text('@${p.autor}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
          ]),
        ),
      );
}
