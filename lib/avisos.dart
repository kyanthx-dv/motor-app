import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

/// O sino: quem curtiu, comentou, respondeu ou comecou a seguir.
class Avisos extends StatefulWidget {
  const Avisos({super.key});

  @override
  State<Avisos> createState() => _AvisosState();
}

class _AvisosState extends State<Avisos> {
  List<Map<String, dynamic>>? _lista;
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
      await Posts.i.buscarFotos({for (final n in l) _quem(n)});
      if (mounted) setState(() => _lista = l);
      if (l.any((n) => n['lida'] != true)) await Nuvem.i.marcarTodasLidas();
    } on ErroNuvem catch (e) {
      if (mounted && _lista == null) setState(() => _erro = e.msg);
    }
  }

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
    await tentar(context, () async {
      final l = await Posts.i.buscar('id=eq.${Uri.encodeQueryComponent(id)}');
      if (l.isEmpty) throw ErroNuvem('Esse post foi apagado.');
      if (mounted) abrirPost(context, l.first);
    });
  }

  @override
  Widget build(BuildContext context) => Pagina(
        nome: 'Notificações',
        largura: 640,
        child: _erro != null
            ? Falhou(_erro!, deNovo: _carregar)
            : _lista == null
                ? const Center(child: Carregando())
                : _lista!.isEmpty
                    ? const Vazio(icone: Icons.notifications_none_rounded, titulo_: 'Nada novo', texto: 'Curtidas, comentários e novos seguidores aparecem aqui.')
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                        itemCount: _lista!.length,
                        itemBuilder: (_, i) {
                          final n = _lista![i];
                          final q = _quem(n);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Entra(
                              ordem: i,
                              child: Toque(
                                aoTocar: () => _abrir(n),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(color: n['lida'] == true ? null : Cores.cartao, borderRadius: BorderRadius.circular(12)),
                                  child: Row(children: [
                                    Foto(q, Posts.i.fotoDe(q), tamanho: 42),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text.rich(TextSpan(text: '@$q ', style: forte, children: [TextSpan(text: _oque(n), style: const TextStyle(fontWeight: FontWeight.w400))]))),
                                    const SizedBox(width: 10),
                                    Text(haQuanto(DateTime.tryParse('${n['criado_em']}') ?? DateTime.now()), style: const TextStyle(fontSize: 13, color: Cores.texto2)),
                                  ]),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
      );
}
