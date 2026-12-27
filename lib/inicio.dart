import 'package:flutter/material.dart';

import 'avisos.dart';
import 'busca.dart';
import 'cartoes.dart';
import 'casca.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

/// Inicio: novidades reais da comunidade. Os jogos entram aqui assim que der para publicar um.
class Inicio extends StatelessWidget {
  const Inicio({super.key});

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context);
    return ListenableBuilder(
      listenable: Posts.i,
      builder: (context, _) {
        final p = Posts.i;
        final seguindo = p.lista.where((x) => p.sigo.contains(x.autorId)).take(largo ? 8 : 4).toList();
        final resto = p.lista.where((x) => !seguindo.contains(x)).toList();
        return RefreshIndicator(
          onRefresh: p.carregar,
          child: ListView(padding: EdgeInsets.fromLTRB(largo ? 40 : 16, largo ? 24 : 12, largo ? 40 : 16, 40), children: [
            Entra(child: _Topo(largo: largo)),
            const SizedBox(height: 24),
            if (p.carregando && !p.carregou)
              const Carregando()
            else if (p.erro != null && !p.carregou)
              Falhou(p.erro!, deNovo: p.carregar)
            else ...[
              if (seguindo.isNotEmpty) ...[
                _Titulo('De quem você segue', ordem: 1),
                GradePosts(seguindo),
                const SizedBox(height: 32),
              ],
              if (seguindo.isEmpty || resto.isNotEmpty) _Titulo('Novidades', ordem: 2, acao: p.lista.isEmpty ? null : 'Ver tudo', aoTocar: () => Casca.irPara(context, 1)),
              if (p.lista.isEmpty)
                Vazio(
                    icone: Icons.forum_outlined,
                    titulo_: 'Ainda não há nada por aqui',
                    texto: 'Os posts da comunidade aparecem aqui. O primeiro pode ser o seu.',
                    acao: 'Ir para a Comunidade',
                    aoTocar: () => Casca.irPara(context, 1))
              else
                GradePosts(resto.take(largo ? 12 : 8).toList()),
            ],
          ]),
        );
      },
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto, {this.ordem = 0, this.acao, this.aoTocar});
  final String texto;
  final int ordem;
  final String? acao;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Entra(
          ordem: ordem,
          child: SizedBox(
            height: 44,
            child: Row(children: [
              Expanded(child: Semantics(header: true, child: Text(texto, style: titulo(21)))),
              if (acao != null) TextButton(onPressed: aoTocar, child: Text(acao!)),
            ]),
          ),
        ),
      );
}

class _Topo extends StatelessWidget {
  const _Topo({required this.largo});
  final bool largo;

  @override
  Widget build(BuildContext context) {
    void buscar() => abrir<void>(context, const Busca());
    final sino = ValueListenableBuilder<int>(
      valueListenable: Nuvem.i.naoLidas,
      builder: (_, n, __) => IconButton(
        tooltip: n == 0 ? 'Notificações' : 'Notificações, $n por ler',
        style: IconButton.styleFrom(backgroundColor: largo ? Cores.cartao : null, minimumSize: const Size(46, 46)),
        icon: Badge(isLabelVisible: n > 0, backgroundColor: Cores.menta, textColor: Cores.sobreMenta, label: Text(n > 99 ? '99+' : '$n'), child: const Icon(Icons.notifications_none_rounded)),
        onPressed: () {
          if (comConta(context, 'ver as notificações')) abrir<void>(context, const Avisos());
        },
      ),
    );
    if (!largo) {
      return Row(children: [
        Image.asset('assets/logo.png', width: 46),
        const SizedBox(width: 10),
        Expanded(child: Text.rich(TextSpan(text: 'vey', style: titulo(25), children: const [TextSpan(text: 'ra', style: TextStyle(color: Cores.menta))]))),
        IconButton(tooltip: 'Buscar', icon: const Icon(Icons.search_rounded), onPressed: buscar),
        sino,
      ]);
    }
    return Row(children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Toque(
              aoTocar: buscar,
              nome: 'Buscar pessoas e posts',
              child: Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(12)),
                child: const Row(children: [Icon(Icons.search_rounded, color: Cores.texto2), SizedBox(width: 12), Expanded(child: Text('Buscar pessoas e posts', style: apagado))]),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 16),
      sino,
    ]);
  }
}
