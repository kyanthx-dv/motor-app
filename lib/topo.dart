import 'package:flutter/material.dart';

import 'avisos.dart';
import 'busca.dart';
import 'icones.dart';
import 'lingua.dart';
import 'menu_app.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'plumas.dart';
import 'rankings.dart';
import 'tema.dart';

/// O saldo, a um toque da carteira. So aparece quando se sabe.
class Saldo extends StatelessWidget {
  const Saldo({super.key, this.sobreImagem = false});
  final bool sobreImagem;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int?>(
        valueListenable: Nuvem.i.plumas,
        builder: (context, n, _) => n == null
            ? const SizedBox.shrink()
            : Toque(
                aoTocar: () => abrirCarteira(context),
                raio: 22,
                nome: tr('Carteira, {0} plumas', [pontosBonitos(n)]),
                child: ExcludeSemantics(
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.fromLTRB(9, 0, 14, 0),
                    decoration: BoxDecoration(color: sobreImagem || !Cores.claro ? const Color(0xFF2A1C08) : const Color(0xFFFFF0D2), borderRadius: BorderRadius.circular(21)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Pluma(tamanho: 24),
                      const SizedBox(width: 9),
                      Text(n < 100000 ? pontosBonitos(n) : curto(n), maxLines: 1, style: titulo(17).copyWith(color: sobreImagem ? Cores.ambar : ouro)),
                    ]),
                  ),
                ),
              ),
      );
}

/// Buscar e notificacoes, sempre os dois no mesmo canto.
class BuscarESino extends StatelessWidget {
  const BuscarESino({super.key, this.sobreImagem = false});
  final bool sobreImagem;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        BotaoIcone(Ic.buscar, tr('Buscar'), sobreImagem: sobreImagem, aoTocar: () => abrir<void>(context, const Busca())),
        if (sobreImagem) const SizedBox(width: 8),
        ValueListenableBuilder<int>(
          valueListenable: Nuvem.i.naoLidas,
          builder: (_, n, __) => BotaoIcone(Ic.sino, n == 0 ? tr('Notificações') : tr('Notificações, {0} por ler', [n]), sobreImagem: sobreImagem, conta: n, aoTocar: () => abrir<void>(context, const Avisos())),
        ),
      ]);
}

/// O topo das secoes no celular: o nome, o saldo, buscar e notificacoes.
class Topo extends StatelessWidget {
  const Topo(this.nome, {super.key, this.margem = 18});
  final String nome;
  final double margem;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(margem, 8 + MediaQuery.paddingOf(context).top, 8, 2),
        // A linha tem de caber com a letra grande: aqui cresce so um pouco.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: Row(children: [
            Expanded(child: Semantics(header: true, child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(nome, maxLines: 1, style: titulo(25)))))),
            const SizedBox(width: 8),
            const Saldo(),
            const SizedBox(width: 2),
            const BuscarESino(),
          ]),
        ),
      );
}

/// O topo do meu perfil: por cima da capa, com o menu.
class TopoPerfil extends StatelessWidget {
  const TopoPerfil({super.key});

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: Row(children: [
          const Expanded(child: Align(alignment: Alignment.centerLeft, child: Saldo(sobreImagem: true))),
          const BuscarESino(sobreImagem: true),
          const SizedBox(width: 8),
          BotaoIcone(Ic.menu, tr('Menu'), sobreImagem: true, aoTocar: () => abrirMenu(context)),
        ]),
      );
}
