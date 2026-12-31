import 'dart:async';

import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'config.dart';
import 'contas.dart';
import 'criar.dart';
import 'icones.dart';
import 'lingua.dart';
import 'equipe.dart';
import 'ninho.dart';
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

    Widget numero(int n) => Padding(padding: const EdgeInsets.only(left: 10), child: Row(mainAxisSize: MainAxisSize.min, children: [Conta(n), const SizedBox(width: 6), Icone(Ic.seta, tamanho: 20, cor: Cores.texto2)]));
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
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('@$u', maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(19)), Text(tr('Trocar de conta'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))])),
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
                  constraints: const BoxConstraints(minHeight: 68),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: Cores.claro ? const Color(0xFFFFF0D2) : const Color(0xFF2A1C08), borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    const Pluma(tamanho: 34),
                    const SizedBox(width: 13),
                    Expanded(child: Text(tr('Carteira'), style: forte)),
                    ValueListenableBuilder<int?>(valueListenable: Nuvem.i.plumas, builder: (_, n, __) => Text(n == null ? '' : pontosBonitos(n), style: titulo(20).copyWith(color: ouro))),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              CaixaLinhas(sobreCartao: true, [LinhaMenu(Ic.presente, tr('Ninho'), texto: tr('Molduras, temas, efeitos e letras'), aoTocar: () => ir(abrirNinho))]),
              TituloCaixa(tr('O que é seu')),
              CaixaLinhas(sobreCartao: true, [
                LinhaMenu(Ic.controle, tr('Jogos'), aoTocar: () => ir(meusJogos)),
                LinhaMenu(Ic.lapis, tr('Desenhos'), aoTocar: () => ir((c) => abrir<void>(c, const MeusDesenhos()))),
                LinhaMenu(Ic.guardar, tr('Guardados'), aoTocar: () => ir((c) => abrir<void>(c, const Guardados()))),
              ]),
            ] else
              Botao(tr('Entrar ou criar conta'), aoTocar: () => ir(entrarNaConta)),
            ValueListenableBuilder<int?>(
              valueListenable: Nuvem.i.moderador,
              builder: (_, n, __) => n == null
                  ? const SizedBox.shrink()
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      TituloCaixa(tr('Equipe da Veyra')),
                      CaixaLinhas(sobreCartao: true, [LinhaMenu(Ic.escudo, tr('Painel da equipe'), fim: n == 0 ? null : numero(n), aoTocar: () => ir(abrirPainel))]),
                    ]),
            ),
            TituloCaixa(tr('App')),
            CaixaLinhas(sobreCartao: true, [
              LinhaMenu(Ic.config, tr('Configurações'), aoTocar: () => ir((c) => abrir<void>(c, const Config()))),
              LinhaMenu(Ic.ajuda, tr('Ajuda e Discord'), aoTocar: () => ir((c) => abrir<void>(c, const Config(parte: 4)))),
            ]),
            const SizedBox(height: 18),
            Text(tr('Veyra {0}', [versaoApp]), style: TextStyle(fontSize: 14, color: Cores.texto2)),
          ]),
        ),
      ),
    );
  }
}
