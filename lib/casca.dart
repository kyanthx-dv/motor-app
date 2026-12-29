import 'package:flutter/material.dart';

import 'comunidade.dart';
import 'entrar.dart';
import 'inicio.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'perfil.dart';
import 'posts.dart';
import 'tema.dart';

/// A moldura da app: barra lateral no PC, barra de baixo no celular.
/// So entram aqui secoes que ja funcionam; a de criar jogos chega com o editor.
class Casca extends StatefulWidget {
  const Casca({super.key, this.aba = 0});
  final int aba;

  static void irPara(BuildContext c, int aba) => c.findAncestorStateOfType<_CascaState>()?._ir(aba);

  @override
  State<Casca> createState() => _CascaState();
}

class _CascaState extends State<Casca> {
  late int _aba = widget.aba;
  late final Set<int> _abertas = {_aba};

  static const _secoes = <(String, IconData, IconData)>[
    ('Início', Icons.home_outlined, Icons.home_rounded),
    ('Comunidade', Icons.forum_outlined, Icons.forum_rounded),
    ('Perfil', Icons.person_outline_rounded, Icons.person_rounded),
  ];

  @override
  void initState() {
    super.initState();
    // Depois deste quadro: a lista avisa as telas, e nao pode avisar enquanto elas se montam.
    // Se a abertura ja comecou a carregar, aproveita-se esse pedido.
    Future<void>.microtask(() => Posts.i.carregando || Posts.i.carregou ? null : Posts.i.abrir());
  }

  void _ir(int n) => setState(() {
        _aba = n;
        _abertas.add(n);
      });

  Widget _tela(int i) => switch (i) { 0 => const Inicio(), 1 => const Comunidade(), _ => const MeuPerfil() };

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context);
    // Cada secao so e montada quando se abre, e depois guarda o lugar onde estava.
    final corpo = IndexedStack(index: _aba, sizing: StackFit.expand, children: [
      for (var i = 0; i < _secoes.length; i++) _abertas.contains(i) ? TickerMode(enabled: i == _aba, child: _tela(i)) : const SizedBox.shrink(),
    ]);
    if (largo) {
      return Scaffold(body: Row(children: [_Lateral(aba: _aba, secoes: _secoes, ir: _ir), Expanded(child: corpo)]));
    }
    return Scaffold(
      body: SafeArea(bottom: false, child: corpo),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(color: Cores.cartao, border: Border(top: BorderSide(color: Cores.linha))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(children: [
              for (final (i, (nome, icone, cheio)) in _secoes.indexed)
                Expanded(
                  child: Toque(
                    aoTocar: () => _ir(i),
                    nome: nome,
                    child: Column(children: [
                      AnimatedContainer(duration: const Duration(milliseconds: 200), curve: Curves.easeOutCubic, width: i == _aba ? 28 : 0, height: 4, decoration: const BoxDecoration(color: Cores.menta, borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)))),
                      const SizedBox(height: 7),
                      Icon(i == _aba ? cheio : icone, size: 25, color: i == _aba ? Cores.menta : Cores.texto2),
                      const SizedBox(height: 2),
                      ExcludeSemantics(child: Text(nome, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: i == _aba ? Cores.menta : Cores.texto2))),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Lateral extends StatelessWidget {
  const _Lateral({required this.aba, required this.secoes, required this.ir});
  final int aba;
  final List<(String, IconData, IconData)> secoes;
  final void Function(int) ir;

  @override
  Widget build(BuildContext context) => Container(
        width: 224,
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        decoration: const BoxDecoration(border: Border(right: BorderSide(color: Cores.linha))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Entra(
            deLado: true,
            child: Row(children: [
              const SizedBox(width: 8),
              Image.asset('assets/logo.png', width: 56),
              const SizedBox(width: 12),
              Flexible(child: Text.rich(maxLines: 1, overflow: TextOverflow.clip, TextSpan(text: 'vey', style: titulo(28), children: const [TextSpan(text: 'ra', style: TextStyle(color: Cores.menta))]))),
            ]),
          ),
          const SizedBox(height: 26),
          for (final (i, (nome, icone, cheio)) in secoes.indexed)
            if (i < 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Entra(deLado: true, ordem: i + 1, child: _Item(nome: nome, icone: i == aba ? cheio : icone, ligado: i == aba, aoTocar: () => ir(i))),
              ),
          const Spacer(),
          ListenableBuilder(
            listenable: Listenable.merge([Nuvem.i, Posts.i]),
            builder: (context, _) {
              final u = Nuvem.i.usuario;
              if (!Nuvem.i.logado || u == null) return Botao('Entrar', principal: false, aoTocar: () => abrir<void>(context, const Entrar()));
              return Toque(
                aoTocar: () => ir(2),
                nome: 'Ver o seu perfil',
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: aba == 2 ? Cores.mentaFundo : null, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Foto(u, Posts.i.fotoDe(u)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('@$u', overflow: TextOverflow.ellipsis, style: forte), const Text('Ver perfil', style: TextStyle(color: Cores.texto2, fontSize: 13))])),
                  ]),
                ),
              );
            },
          ),
        ]),
      );
}

class _Item extends StatefulWidget {
  const _Item({required this.nome, required this.icone, required this.ligado, required this.aoTocar});
  final String nome;
  final IconData icone;
  final bool ligado;
  final VoidCallback aoTocar;

  @override
  State<_Item> createState() => _ItemState();
}

class _ItemState extends State<_Item> {
  bool _sobre = false;

  @override
  Widget build(BuildContext context) {
    final cor = widget.ligado ? Cores.menta : (_sobre ? Cores.texto : Cores.texto2);
    return MouseRegion(
      onEnter: (_) => setState(() => _sobre = true),
      onExit: (_) => setState(() => _sobre = false),
      child: Toque(
        aoTocar: widget.aoTocar,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: widget.ligado ? Cores.mentaFundo : (_sobre ? Cores.cartao : Colors.transparent), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            AnimatedScale(scale: _sobre && !semMovimento(context) ? 1.16 : 1, duration: const Duration(milliseconds: 200), curve: Curves.easeOutBack, child: Icon(widget.icone, size: 23, color: cor)),
            const SizedBox(width: 14),
            Expanded(child: Text(widget.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: cor))),
          ]),
        ),
      ),
    );
  }
}
