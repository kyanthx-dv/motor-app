import 'dart:async';

import 'package:flutter/material.dart';

import 'avisos.dart';
import 'cartoes.dart';
import 'config.dart';
import 'contas.dart';
import 'conversas.dart';
import 'criar.dart';
import 'icones.dart';
import 'lingua.dart';
import 'moderar.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'perfil.dart';
import 'plumas.dart';
import 'posts.dart';
import 'publicar.dart';
import 'rankings.dart';
import 'regras.dart';
import 'tema.dart';

/// O menu do Perfil, no celular: entra pela direita com o que e da pessoa, e as configuracoes ficam numa tela sua.
/// O que vier depois (plumas, amigos, estatisticas) entra aqui, e o Perfil continua limpo.
Future<void> abrirMenu(BuildContext c) {
  // O saldo aparece assim que chega; sem internet fica o ultimo.
  if (Nuvem.i.logado) unawaited(Nuvem.i.carteira().then((_) {}, onError: (Object _) {}));
  return showGeneralDialog<void>(
      context: c,
      barrierDismissible: true,
      barrierLabel: tr('Fechar o menu'),
      barrierColor: const Color(0x99000000),
      transitionDuration: Duration(milliseconds: semMovimento(c) ? 0 : 240),
      transitionBuilder: (_, a, __, filho) => SlideTransition(position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)), child: filho),
      pageBuilder: (d, _, __) => Align(alignment: Alignment.centerRight, child: _Menu(c)),
    );
}

class _Menu extends StatelessWidget {
  const _Menu(this.fora);

  /// A tela por baixo: e nela que as paginas abrem, depois de o menu fechar.
  final BuildContext fora;

  @override
  Widget build(BuildContext context) {
    final u = Nuvem.i.usuario;
    void ir(void Function(BuildContext) f) {
      Navigator.of(context).pop();
      f(fora);
    }

    Widget quadro(String icone, String nome, void Function(BuildContext) f, {int ponto = 0}) => Toque(
          aoTocar: () => ir(f),
          raio: 16,
          nome: ponto == 0 ? nome : tr('{0}, {1} por ler', [nome, ponto]),
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 88),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Row(children: [
                  Icone(icone, cor: Cores.menta),
                  const Spacer(),
                  if (ponto > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1), decoration: BoxDecoration(color: Cores.ambar, borderRadius: BorderRadius.circular(9)), child: Text(ponto > 99 ? '99+' : '$ponto', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF2B1D00)))),
                ]),
                const SizedBox(height: 12),
                Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
              ]),
            ),
          ),
        );
    Widget par(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]);
    return SizedBox(
      width: (MediaQuery.sizeOf(context).width * 0.86).clamp(0, 380),
      height: double.infinity,
      child: Material(
        color: Cores.cartao,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(left: Radius.circular(24))),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 20), children: [
            Row(children: [
              Expanded(
                child: u == null
                    ? Text(tr('Menu'), style: titulo(20))
                    : Toque(
                        aoTocar: () => ir(trocarDeConta),
                        nome: tr('@{0}, trocar de conta', [u]),
                        child: ExcludeSemantics(
                          child: Row(children: [
                            Foto(u, Posts.i.fotoDe(u), tamanho: 40),
                            const SizedBox(width: 12),
                            Flexible(child: Text('@$u', maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(20))),
                            const SizedBox(width: 6),
                            Icone(Ic.trocar, tamanho: 20, cor: Cores.texto2),
                          ]),
                        ),
                      ),
              ),
              BotaoIcone(Ic.fechar, tr('Fechar o menu'), aoTocar: () => Navigator.of(context).pop()),
            ]),
            const SizedBox(height: 14),
            if (u != null) ...[
              Toque(
                aoTocar: () => ir(abrirCarteira),
                raio: 16,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 64),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    const Pluma(tamanho: 34),
                    const SizedBox(width: 13),
                    Expanded(child: Text(tr('Carteira'), style: forte)),
                    ValueListenableBuilder<int?>(valueListenable: Nuvem.i.plumas, builder: (_, n, __) => Text(n == null ? '' : pontosBonitos(n), style: titulo(20).copyWith(color: ouro))),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              par(quadro(Ic.controle, tr('Os seus jogos'), meusJogos), quadro(Ic.guardar, tr('Guardados'), (c) => abrir<void>(c, const Guardados()))),
              const SizedBox(height: 12),
              par(
                quadro(Ic.lapis, tr('Desenhos'), (c) => abrir<void>(c, const MeusDesenhos())),
                ValueListenableBuilder<int>(valueListenable: Nuvem.i.naoLidas, builder: (_, n, __) => quadro(Ic.sino, tr('Notificações'), (c) => abrir<void>(c, const Avisos()), ponto: n)),
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<int>(valueListenable: Nuvem.i.mensagens, builder: (_, n, __) => quadro(Ic.conversa, tr('Conversas'), (c) => abrir<void>(c, const ConversasTela()), ponto: n)),
              const SizedBox(height: 16),
            ] else ...[
              Botao(tr('Entrar ou criar conta'), aoTocar: () => ir(entrarNaConta)),
              const SizedBox(height: 16),
            ],
            if (Nuvem.i.moderador.value case final n?) LinhaMenu(Ic.escudo, tr('Moderação'), valor: n == 0 ? null : '$n', margem: 2, aoTocar: () => ir(abrirModeracao)),
            LinhaMenu(Ic.config, tr('Configurações'), margem: 2, aoTocar: () => ir((c) => abrir<void>(c, const Config()))),
            if (u != null) LinhaMenu(Ic.escudo, tr('Regras e dados'), margem: 2, aoTocar: () => ir((c) => abrir<void>(c, const Config(parte: 2)))),
            LinhaMenu(Ic.comunidade, tr('Discord da Veyra'), margem: 2, aoTocar: () => ir(abrirDiscord)),
            LinhaMenu(Ic.ajuda, tr('Ajuda'), margem: 2, aoTocar: () => ir((c) => abrir<void>(c, const Config(parte: 4)))),
            if (u != null) LinhaMenu(Ic.sair, tr('Sair da conta'), cor: Cores.erro, margem: 2, fim: const SizedBox.shrink(), aoTocar: () => ir(sairDaConta)),
          ]),
        ),
      ),
    );
  }
}
