import 'dart:async';

import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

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
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final l = await Nuvem.i.notificacoes();
      final ids = {for (final n in l) if (n['alvo_tipo'] == 'post' && _id.hasMatch('${n['alvo_id']}')) '${n['alvo_id']}'};
      final (_, posts) = await (Posts.i.buscarFotos({for (final n in l) _quem(n)}), ids.isEmpty ? Future.value(const <Post>[]) : Posts.i.buscar('id=in.(${ids.join(',')})')).wait;
      _posts.addAll({for (final p in posts) p.id: p});
      if (mounted) setState(() => _lista = l);
      if (l.any((n) => n['lida'] != true)) await Nuvem.i.marcarTodasLidas();
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?)> catch (e) {
      final x = (e.errors.$1 ?? e.errors.$2)?.error;
      if (mounted && _lista == null) setState(() => _erro = x is ErroNuvem ? x.msg : 'Algo deu errado.');
    } on ErroNuvem catch (e) {
      if (mounted && _lista == null) setState(() => _erro = e.msg);
    }
  }

  static final _id = RegExp(r'^[0-9a-f-]{36}$');

  static String _quem(Map<String, dynamic> n) => ((n['perfis'] as Map?)?['usuario'] as String?) ?? '?';

  static String _oque(Map<String, dynamic> n) => switch (n['tipo']) {
        'curtida' => 'curtiu o seu post',
        'comentario' => 'comentou no seu post',
        'resposta' => 'respondeu ao seu comentário',
        _ => 'começou a seguir você',
      };

  Future<void> _abrir(Map<String, dynamic> n) async {
    final id = n['alvo_id'] as String?;
    if (id == null || n['alvo_tipo'] != 'post') return abrirPerfil(context, _quem(n));
    final p = _posts[id];
    p == null ? aviso(context, 'Esse post foi apagado.') : abrirPost(context, p);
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
    final outros = mais == 0 ? '' : (mais == 1 ? 'e mais 1 pessoa ' : 'e mais $mais pessoas ');
    final oque = mais > 0 ? 'curtiram o seu post' : _oque(n);
    return Toque(
      aoTocar: () => _abrir(n),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        color: n['lida'] == true ? null : Cores.cartao,
        child: Row(children: [
          Foto(q, Posts.i.fotoDe(q), tamanho: 46),
          const SizedBox(width: 13),
          Expanded(
            child: Text.rich(TextSpan(text: '@$q ', style: forte, children: [
              TextSpan(text: '$outros$oque  ', style: const TextStyle(fontWeight: FontWeight.w400)),
              TextSpan(text: haQuanto(DateTime.tryParse('${n['criado_em']}') ?? DateTime.now()), style: TextStyle(fontWeight: FontWeight.w400, fontSize: 14, color: Cores.texto2)),
            ])),
          ),
          if (p != null && p.midia != null) Padding(padding: const EdgeInsets.only(left: 12), child: ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox.square(dimension: 46, child: CapaPost(p, largura: 150, sinal: 20)))),
        ]),
      ),
    );
  }

  Widget _corpo() {
    if (_erro != null) return Falhou(_erro!, deNovo: _carregar);
    final l = _lista;
    if (l == null) return const Center(child: Carregando());
    if (l.isEmpty) return const Vazio(titulo_: 'Nada novo', texto: 'Curtidas, comentários e novos seguidores aparecem aqui.');
    final semana = DateTime.now().subtract(const Duration(days: 7));
    bool recente(Map<String, dynamic> n) => (DateTime.tryParse('${n['criado_em']}') ?? DateTime.now()).isAfter(semana);
    final partes = {
      'Novas': [for (final n in l) if (n['lida'] != true) n],
      'Esta semana': [for (final n in l) if (n['lida'] == true && recente(n)) n],
      'Antes': [for (final n in l) if (n['lida'] == true && !recente(n)) n],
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
          Padding(padding: const EdgeInsets.only(left: 18), child: Text('Notificações', style: titulo(32))),
          Expanded(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 740), child: _corpo())),
        ]),
      );
    }
    return widget.naCasca ? SafeArea(child: _corpo()) : Pagina(nome: 'Notificações', largura: 680, child: _corpo());
  }
}
