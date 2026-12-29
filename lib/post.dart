import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'comentarios.dart';
import 'icones.dart';
import 'imagem.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';
import 'video.dart';

/// Um post aberto. No celular a imagem vai ate ao topo; no PC fica ao lado dos comentarios.
class PostTela extends StatelessWidget {
  const PostTela(this.p, {super.key});
  final Post p;

  Future<void> _apagar(BuildContext context) async {
    final sim = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Apagar este post?', style: titulo(20)),
        content: const Text('Ele some para todos, com os comentários. Não dá para desfazer.'),
        actions: [
          TextButton(style: TextButton.styleFrom(foregroundColor: Cores.texto2), onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          TextButton(style: TextButton.styleFrom(foregroundColor: Cores.erro), onPressed: () => Navigator.pop(d, true), child: const Text('Apagar')),
        ],
      ),
    );
    if (sim != true || !context.mounted) return;
    if (await tentar(context, () => Nuvem.i.apagarPublicacao(p.id, p.midia)) && context.mounted) {
      Navigator.of(context).pop();
      Posts.i.carregar();
    }
  }

  Widget _midia(BuildContext context, {bool largo = false}) => p.video
      ? ColoredBox(color: const Color(0xFF05080F), child: TocaVideo(p.midia!))
      : Image(
          image: ImagemNuvem(p.midia!),
          fit: BoxFit.contain,
          semanticLabel: 'Imagem de ${p.titulo}',
          errorBuilder: (_, __, ___) => SizedBox(height: 200, child: Center(child: Text('A imagem não abriu.', style: apagado))),
        );

  @override
  Widget build(BuildContext context) {
    final meu = p.autorId == Nuvem.i.usuarioId, tem = p.midia != null, largo = telaLarga(context);
    Widget mais(bool sobre) => BotaoIcone(Ic.lixo, 'Apagar post', sobreImagem: sobre, aoTocar: () => _apagar(context));
    final cabeca = Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Expanded(child: AutorPost(p)), BotaoSeguir(id: p.autorId, usuario: p.autor)]),
        const SizedBox(height: 14),
        Text(p.titulo, style: titulo(24)),
        if (p.texto.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: SelectableText(p.texto, style: const TextStyle(fontSize: 16, height: 1.5))),
        const SizedBox(height: 14),
        DecoratedBox(decoration: BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: Cores.linha))), child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: AcoesPost(p, texto: true))),
      ]),
    );
    if (!tem) return Pagina(nome: 'Post', largura: 680, acao: meu ? mais(false) : null, child: Comentarios(p, cabeca: cabeca, topo: 8));
    if (largo) {
      return Scaffold(
        body: Row(children: [
          Expanded(
            child: ColoredBox(
              color: Cores.claro ? Cores.cartao2 : const Color(0xFF05080F),
              child: Stack(fit: StackFit.expand, children: [
                Padding(padding: p.video ? EdgeInsets.zero : const EdgeInsets.all(24), child: _midia(context, largo: true)),
                Positioned(left: 18, top: 18, child: BotaoIcone(Ic.voltar, 'Voltar', sobreImagem: true, aoTocar: () => Navigator.of(context).maybePop())),
                if (meu) Positioned(right: 18, top: 18, child: mais(true)),
              ]),
            ),
          ),
          SizedBox(width: 440, child: Comentarios(p, cabeca: cabeca, topo: 22)),
        ]),
      );
    }
    final alto = MediaQuery.paddingOf(context).top, tam = MediaQuery.sizeOf(context);
    return Scaffold(
      body: SafeArea(
        top: false,
        child: Stack(children: [
          Comentarios(
            p,
            topo: 0,
            cabeca: Column(children: [
              p.video
                  ? Padding(padding: EdgeInsets.only(top: alto), child: SizedBox(width: double.infinity, height: tam.height * 0.46, child: _midia(context)))
                  : Container(
                      width: double.infinity,
                      color: Cores.cartao,
                      constraints: BoxConstraints(minHeight: 200, maxHeight: tam.height * 0.62),
                      child: _midia(context),
                    ),
              const SizedBox(height: 14),
              cabeca,
            ]),
          ),
          Positioned(left: 12, top: alto + 10, child: BotaoIcone(Ic.voltar, 'Voltar', sobreImagem: true, aoTocar: () => Navigator.of(context).maybePop())),
          if (meu) Positioned(right: 12, top: alto + 10, child: mais(true)),
        ]),
      ),
    );
  }
}
