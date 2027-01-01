import 'dart:async';

import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'ninho.dart';
import 'nuvem.dart';
import 'oficial.dart';
import 'pecas.dart';
import 'plumas.dart';
import 'rankings.dart';
import 'posts.dart';
import 'subabas.dart';
import 'tema.dart';
import 'visual.dart';

/// O sino: quem curtiu, comentou, respondeu ou comecou a seguir.
class Avisos extends StatefulWidget {
  const Avisos({super.key, this.naCasca = false});
  final bool naCasca;

  @override
  State<Avisos> createState() => _AvisosState();
}

class _AvisosState extends State<Avisos> {
  List<Map<String, dynamic>>? _lista;
  final _posts = <String, Post>{};
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
    Nuvem.i.naoLidas.addListener(_chegou);
  }

  @override
  void dispose() {
    Nuvem.i.naoLidas.removeListener(_chegou);
    super.dispose();
  }

  /// Chegou um aviso com a pagina aberta: aparece sem ter de sair e voltar.
  void _chegou() {
    if (Nuvem.i.naoLidas.value > 0) _carregar();
  }

  int _aba = 0;
  static const _tipos = <Set<String>>[{}, {'curtida', 'coracao'}, {'comentario', 'resposta'}, {'seguir'}, {'doacao', 'plumas'}];

  Future<void> _carregar() async {
    if (!Nuvem.i.logado) return;
    setState(() => _erro = null);
    try {
      final l = await Nuvem.i.notificacoes();
      Set<String> de(String tipo) => {for (final n in l) if (n['alvo_tipo'] == tipo && _id.hasMatch('${n['alvo_id']}')) '${n['alvo_id']}'};
      final ids = de('post'), idsJogos = de('jogo');
      final (_, posts, jogos) = await (
        Posts.i.buscarFotos({for (final n in l) _quem(n)}),
        ids.isEmpty ? Future.value(const <Post>[]) : Posts.i.buscar('id=in.(${ids.join(',')})'),
        idsJogos.isEmpty ? Future.value(const <Jogo>[]) : Jogos.i.buscar('id=in.(${idsJogos.join(',')})'), //
      ).wait;
      _posts.addAll({for (final p in [...posts, ...jogos]) p.id: p});
      if (mounted) setState(() => _lista = l);
      if (l.any((n) => n['lida'] != true)) await Nuvem.i.marcarTodasLidas();
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?, AsyncError?)> catch (e) {
      final x = (e.errors.$1 ?? e.errors.$2 ?? e.errors.$3)?.error;
      if (mounted && _lista == null) setState(() => _erro = x is ErroNuvem ? x.msg : tr('Algo deu errado.'));
    } on ErroNuvem catch (e) {
      if (mounted && _lista == null) setState(() => _erro = e.msg);
    }
  }

  static final _id = RegExp(r'^[0-9a-f-]{36}$');

  static String _quem(Map<String, dynamic> n) => ((n['perfis'] as Map?)?['usuario'] as String?) ?? '?';

  static String _oque(Map<String, dynamic> n) => switch (n['tipo']) {
        'curtida' => tr('curtiu o seu {0}', [n['alvo_tipo'] == 'jogo' ? tr('jogo') : tr('post')]),
        'comentario' => tr('comentou no seu {0}', [n['alvo_tipo'] == 'jogo' ? tr('jogo') : tr('post')]),
        'coracao' => tr('curtiu o seu comentário'),
        'resposta' => tr('respondeu ao seu comentário'),
        'doacao' => n['alvo_tipo'] == 'jogo' ? tr('doou {0} plumas ao seu jogo', [pontosBonitos((n['quanto'] as num?) ?? 0)]) : tr('doou {0} plumas a você', [pontosBonitos((n['quanto'] as num?) ?? 0)]),
        'removido' => tr('removeu {0} por quebrar as regras. Toque para ver ou contestar', [_doque(n['alvo_tipo'])]),
        'suspenso' => tr('removeu {0} e suspendeu a sua conta. Toque para ver ou contestar', [_doque(n['alvo_tipo'])]),
        'plumas' => tr('deu {0} plumas a você', [pontosBonitos((n['quanto'] as num?) ?? 0)]),
        'item' => tr('deu um presente a você. Está no Ninho'),
        _ => tr('começou a seguir você'),
      };

  static String _doque(Object? t) => switch (t) { 'post' => tr('um post seu'), 'jogo' => tr('um jogo seu'), 'comentario' => tr('um comentário seu'), 'conversa' => tr('mensagens suas'), _ => tr('coisas do seu perfil') };

  Future<void> _abrir(Map<String, dynamic> n) async {
    if (n['tipo'] == 'removido' || n['tipo'] == 'suspenso') return abrir<void>(context, const RecadosTela());
    if (n['tipo'] == 'item') return abrirNinho(context, meus: true);
    final id = n['alvo_id'] as String?;
    final jogo = n['alvo_tipo'] == 'jogo';
    if (n['tipo'] == 'plumas') return abrirCarteira(context);
    if (id == null || (n['alvo_tipo'] != 'post' && !jogo)) return abrirPerfil(context, _quem(n));
    final p = _posts[id];
    p == null ? aviso(context, jogo ? tr('Esse jogo já não está na Veyra.') : tr('Esse post foi apagado.')) : abrirPublicacao(context, p);
  }

  /// Curtidas seguidas no mesmo post viram uma linha so.
  static List<(Map<String, dynamic>, int)> _juntar(List<Map<String, dynamic>> l) {
    final r = <(Map<String, dynamic>, int)>[];
    for (final n in l) {
      final u = r.isEmpty ? null : r.last.$1;
      if (u != null && n['tipo'] == 'curtida' && u['tipo'] == 'curtida' && u['alvo_id'] == n['alvo_id'] && u['lida'] == n['lida']) {
        r.last = (u, r.last.$2 + 1);
      } else {
        r.add((n, 0));
      }
    }
    return r;
  }

  Widget _linha(Map<String, dynamic> n, int mais) {
    final q = _quem(n), p = _posts[n['alvo_id']];
    final outros = mais == 0 ? '' : (mais == 1 ? tr('e mais 1 pessoa ') : tr('e mais {0} pessoas ', [mais]));
    final oque = mais > 0 ? tr('curtiram o seu {0}', [n['alvo_tipo'] == 'jogo' ? tr('jogo') : tr('post')]) : _oque(n);
    return Toque(
      aoTocar: () => _abrir(n),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        color: n['lida'] == true ? null : Cores.cartao,
        child: Row(children: [
          Foto(q, Posts.i.fotoDe(q), tamanho: 46),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Align(alignment: Alignment.centerLeft, child: NomeDe(q, estilo: forte))),
                const SizedBox(width: 10),
                Text(haQuanto(DateTime.tryParse('${n['criado_em']}') ?? DateTime.now()), style: TextStyle(fontSize: 13, color: Cores.texto2)),
              ]),
              Text('$outros$oque'),
            ]),
          ),
          if (n['tipo'] == 'doacao' || n['tipo'] == 'plumas') const Padding(padding: EdgeInsets.only(left: 12), child: Pluma(tamanho: 34)) else if (p != null && p.midia != null) Padding(padding: const EdgeInsets.only(left: 12), child: ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox.square(dimension: 46, child: CapaPost(p, largura: 150, sinal: 20)))),
        ]),
      ),
    );
  }

  Widget _corpo() {
    if (!Nuvem.i.logado) return Vazio(titulo_: tr('Entre para ver o que há de novo'), texto: tr('Curtidas, comentários e novos seguidores aparecem aqui.'), acao: tr('Entrar ou criar conta'), aoTocar: () => entrarNaConta(context));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Abas([tr('Tudo'), tr('Curtidas'), tr('Comentários'), tr('Seguidores'), tr('Plumas')], _aba, (n) => setState(() => _aba = n), junto: true),
      Expanded(child: Deslizavel(total: 5, atual: _aba, mudar: (n) => setState(() => _aba = n), child: _avisos())),
    ]);
  }

  Widget _avisos() {
    if (_erro != null) return Falhou(_erro!, deNovo: _carregar);
    final todas = _lista;
    if (todas == null) return const Center(child: Carregando());
    final l = _aba == 0 ? todas : [for (final n in todas) if (_tipos[_aba].contains(n['tipo'])) n];
    if (l.isEmpty) {
      return switch (_aba) {
        1 => Vazio(titulo_: tr('Nenhuma curtida ainda'), texto: tr('Quando alguém curtir um post ou jogo seu, aparece aqui.')),
        2 => Vazio(titulo_: tr('Nenhum comentário ainda'), texto: tr('O que escreverem nos seus posts e jogos, e as respostas, aparece aqui.')),
        3 => Vazio(titulo_: tr('Ninguém novo ainda'), texto: tr('Quem começar a seguir você aparece aqui.')),
        4 => Vazio(titulo_: tr('Nenhuma pluma ainda'), texto: tr('Quando alguém doar a você ou a um jogo seu, aparece aqui.')),
        _ => Vazio(titulo_: tr('Nada novo'), texto: tr('Curtidas, comentários e novos seguidores aparecem aqui.')),
      };
    }
    final semana = DateTime.now().subtract(const Duration(days: 7));
    bool recente(Map<String, dynamic> n) => (DateTime.tryParse('${n['criado_em']}') ?? DateTime.now()).isAfter(semana);
    final partes = {
      tr('Novas'): [for (final n in l) if (n['lida'] != true) n],
      tr('Esta semana'): [for (final n in l) if (n['lida'] == true && recente(n)) n],
      tr('Antes'): [for (final n in l) if (n['lida'] == true && !recente(n)) n],
    };
    return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
      for (final e in partes.entries)
        if (e.value.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 8), child: Text(e.key, style: titulo(17))),
          for (final (n, mais) in _juntar(e.value)) _linha(n, mais),
        ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.naCasca && telaLarga(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 30, 36, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(left: 18), child: Text(tr('Notificações'), style: titulo(32))),
          Expanded(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 740), child: _corpo())),
        ]),
      );
    }
    return widget.naCasca ? SafeArea(child: _corpo()) : Pagina(nome: tr('Notificações'), largura: 680, child: _corpo());
  }
}
