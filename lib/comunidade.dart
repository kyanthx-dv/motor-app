import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'novo_post.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

class Comunidade extends StatefulWidget {
  const Comunidade({super.key});

  @override
  State<Comunidade> createState() => _ComunidadeState();
}

class _ComunidadeState extends State<Comunidade> {
  int _filtro = 0;
  static const _nomes = ['Para você', 'Seguindo', 'Vídeos', 'Imagens'];
  List<Map<String, dynamic>>? _pessoas;

  @override
  void initState() {
    super.initState();
    _buscarPessoas();
  }

  Future<void> _buscarPessoas() async {
    try {
      final l = await Nuvem.i.pessoasNovas();
      if (mounted) setState(() => _pessoas = l);
    } on ErroNuvem {
      // A coluna do lado some; o erro principal ja aparece nos posts.
    }
  }

  void _novo() {
    if (comConta(context, 'publicar')) abrir<void>(context, const NovoPost());
  }

  bool _passa(Post p) => switch (_filtro) {
        1 => Posts.i.sigo.contains(p.autorId),
        2 => p.video,
        3 => !p.video && p.midia != null,
        _ => true,
      };

  Widget _lista(bool largo) {
    final p = Posts.i;
    if (p.carregando && !p.carregou) return const Carregando();
    if (p.erro != null && !p.carregou) return Falhou(p.erro!, deNovo: p.carregar);
    final l = p.lista.where(_passa).toList();
    if (l.isEmpty) {
      return switch (_filtro) {
        1 => const Vazio(icone: Icons.group_outlined, titulo_: 'Nenhum post de quem você segue', texto: 'Siga pessoas pelo perfil delas e o que publicarem aparece aqui.'),
        2 => Vazio(icone: Icons.videocam_outlined, titulo_: 'Ainda não há vídeos', texto: 'Mostre um pedaço do seu jogo em vídeo.', acao: 'Novo post', aoTocar: _novo),
        3 => Vazio(icone: Icons.image_outlined, titulo_: 'Ainda não há imagens', texto: 'Mostre uma foto do que você está fazendo.', acao: 'Novo post', aoTocar: _novo),
        _ => Vazio(icone: Icons.forum_outlined, titulo_: 'A comunidade está começando', texto: 'Seja a primeira pessoa a publicar.', acao: 'Novo post', aoTocar: _novo),
      };
    }
    if (!largo) return GradePosts(l);
    return Column(children: [
      for (final (i, x) in l.indexed) Padding(key: ValueKey(x.id), padding: const EdgeInsets.only(bottom: 24), child: Entra(ordem: i, child: _Grande(x))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context);
    return ListenableBuilder(
      listenable: Posts.i,
      builder: (context, _) {
        final gente = [for (final g in _pessoas ?? const <Map<String, dynamic>>[]) if (g['id'] != Nuvem.i.usuarioId) g].take(5).toList();
        return RefreshIndicator(
          onRefresh: () async {
            await Posts.i.carregar();
            await _buscarPessoas();
          },
          child: ListView(padding: EdgeInsets.fromLTRB(largo ? 40 : 16, largo ? 24 : 12, largo ? 40 : 16, 40), children: [
            Row(children: [
              Expanded(child: Semantics(header: true, child: Text('Comunidade', style: titulo(largo ? 32 : 25)))),
              Botao('Novo post', icone: Icons.add_rounded, altura: largo ? 50 : 44, aoTocar: _novo),
            ]),
            const SizedBox(height: 16),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _nomes.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) => Semantics(
                  selected: i == _filtro,
                  child: Toque(
                    aoTocar: () => setState(() => _filtro = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: i == _filtro ? Cores.mentaFundo : Cores.cartao, borderRadius: BorderRadius.circular(12)),
                      child: Text(_nomes[i], style: TextStyle(fontWeight: FontWeight.w700, color: i == _filtro ? Cores.menta : Cores.texto)),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (!largo)
              _lista(false)
            else
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 5, child: Align(alignment: Alignment.topLeft, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: _lista(true)))),
                if (gente.isNotEmpty) ...[
                  const SizedBox(width: 32),
                  Expanded(
                    flex: 3,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Chegaram há pouco', style: titulo(19)),
                      const SizedBox(height: 10),
                      for (final g in gente) LinhaPessoa(id: g['id'] as String, usuario: g['usuario'] as String, nome: g['nome'] as String?, foto: g['avatar'] as String?),
                    ]),
                  ),
                ],
              ]),
          ]),
        );
      },
    );
  }
}

/// Post inteiro na coluna do PC.
class _Grande extends StatelessWidget {
  const _Grande(this.p);
  final Post p;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: ColoredBox(
          color: Cores.cartao,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 14), child: AutorPost(p)),
            if (p.midia != null) SizedBox(height: 320, child: Toque(aoTocar: () => abrirPost(context, p), raio: 0, nome: 'Abrir ${p.titulo}', child: CapaPost(p, tituloNaCapa: false))),
            Padding(
              padding: EdgeInsets.fromLTRB(20, p.midia == null ? 0 : 16, 20, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.titulo, style: titulo(20)),
                if (p.texto.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(p.texto, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFC9D3E4), height: 1.45))),
                Row(children: [
                  Curtir(p, grande: true),
                  const SizedBox(width: 18),
                  Toque(
                    aoTocar: () => abrirPost(context, p),
                    nome: 'Comentários, ${p.comentarios}',
                    child: SizedBox(
                      height: 44,
                      child: Row(children: [const Icon(Icons.chat_bubble_outline_rounded, size: 22, color: Cores.texto2), const SizedBox(width: 7), Text(curto(p.comentarios), style: const TextStyle(fontWeight: FontWeight.w700, color: Cores.texto2))]),
                    ),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      );
}

class AutorPost extends StatelessWidget {
  const AutorPost(this.p, {super.key});
  final Post p;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Toque(
          aoTocar: () => abrirPerfil(context, p.autor),
          nome: 'Perfil de @${p.autor}',
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Foto(p.autor, Posts.i.fotoDe(p.autor), tamanho: 42),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('@${p.autor}', style: forte), Text(haQuanto(p.quando), style: const TextStyle(fontSize: 14, color: Cores.texto2))]),
          ]),
        ),
      );
}
