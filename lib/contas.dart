import 'dart:async';

import 'package:flutter/material.dart';

import 'casca.dart';
import 'entrar.dart';
import 'icones.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

/// As contas deste aparelho: um toque troca, segurar tira.
Future<void> trocarDeConta(BuildContext c) async {
  final x = await folha<Object>(c, tr('Trocar de conta'), (_) => const _Contas());
  if (!c.mounted || x == null) return;
  if (x is ContaGuardada) {
    if (!await tentar(c, () => Nuvem.i.trocarPara(x)) || !c.mounted) return;
    Posts.i.limpar();
    unawaited(Jogos.i.carregar());
    Navigator.of(c, rootNavigator: true).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const Casca()), (_) => false);
  } else {
    await abrir<void>(c, const Entrar(), inteira: true);
  }
}

class _Contas extends StatefulWidget {
  const _Contas();

  @override
  State<_Contas> createState() => _ContasState();
}

class _ContasState extends State<_Contas> {
  final _avisos = <String, int>{};

  @override
  void initState() {
    super.initState();
    for (final c in Nuvem.i.contas) {
      if (c.id == Nuvem.i.usuarioId) continue;
      Nuvem.i.avisosDe(c).then((n) {
        if (mounted && n != null && n > 0) setState(() => _avisos[c.id] = n);
      });
    }
  }

  Future<void> _tirar(ContaGuardada c) async {
    if (!await confirmar(context, tr('Tirar @{0} deste aparelho?', [c.usuario]), tr('A conta não se apaga. Para voltar a usá-la aqui, entre outra vez com a senha.'), tr('Tirar'))) return;
    await Nuvem.i.esquecerConta(c);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = Nuvem.i.contas;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final c in l)
        Builder(builder: (_) {
          final eu = Nuvem.i.logado && c.id == Nuvem.i.usuarioId, n = _avisos[c.id] ?? 0;
          return Semantics(
            selected: eu,
            child: GestureDetector(
              onLongPress: eu ? null : () => _tirar(c),
              child: Toque(
                aoTocar: () => Navigator.of(context).pop(eu ? null : c),
                raio: 14,
                nome: '@${c.usuario}',
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
                  decoration: BoxDecoration(color: eu ? Cores.mentaFundo : null, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    Foto(c.usuario, c.foto ?? Posts.i.fotoDe(c.usuario), tamanho: 46),
                    const SizedBox(width: 13),
                    Expanded(child: Text('@${c.usuario}', maxLines: 1, overflow: TextOverflow.ellipsis, style: forte.copyWith(fontSize: 16))),
                    if (n > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1), decoration: BoxDecoration(color: Cores.ambar, borderRadius: BorderRadius.circular(9)), child: Text(n > 99 ? '99+' : '$n', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF2B1D00)))),
                    if (eu) Padding(padding: const EdgeInsets.all(10), child: Icone(Ic.certo, tamanho: 22, cor: Cores.menta)) else BotaoIcone(Ic.fechar, tr('Tirar @{0} deste aparelho', [c.usuario]), cor: Cores.texto2, aoTocar: () => _tirar(c)),
                  ]),
                ),
              ),
            ),
          );
        }),
      if (l.length < Nuvem.maxContas)
        Toque(
          aoTocar: () => Navigator.of(context).pop(true),
          raio: 14,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
            child: Row(children: [
              Container(width: 46, height: 46, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.cartao2, shape: BoxShape.circle), child: const Icone(Ic.mais)),
              const SizedBox(width: 13),
              Expanded(child: Text(tr('Juntar outra conta'), style: forte)),
            ]),
          ),
        ),
      Padding(padding: const EdgeInsets.fromLTRB(10, 12, 10, 0), child: Text(tr('Até {0} contas neste aparelho. As senhas não ficam guardadas.', [Nuvem.maxContas]), style: apagado.copyWith(fontSize: 14))),
    ]);
  }
}
