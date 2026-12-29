import 'package:flutter/material.dart';

import 'entrar.dart';
import 'imagem.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'perfil.dart';
import 'post.dart';
import 'posts.dart';
import 'tema.dart';

/// Pede para entrar antes de uma acao que precisa de conta. true = ja tem conta.
bool comConta(BuildContext c, String para) {
  if (Nuvem.i.logado) return true;
  showDialog<void>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text('Entre para $para', style: titulo(20)),
      content: const Text('Você precisa de uma conta Veyra. É grátis e serve no PC e no celular.'),
      actions: [
        TextButton(style: TextButton.styleFrom(foregroundColor: Cores.texto2), onPressed: () => Navigator.pop(d), child: const Text('Agora não')),
        TextButton(
          onPressed: () {
            Navigator.pop(d);
            abrir<void>(c, const Entrar());
          },
          child: const Text('Entrar'),
        ),
      ],
    ),
  );
  return false;
}

void abrirPost(BuildContext c, Post p) => abrir<void>(c, PostTela(p));
void abrirPerfil(BuildContext c, String usuario) => abrir<void>(c, PerfilTela(usuario));

/// Coracao que salta ao curtir.
class Curtir extends StatefulWidget {
  const Curtir(this.p, {super.key, this.grande = false});
  final Post p;
  final bool grande;

  @override
  State<Curtir> createState() => _CurtirState();
}

class _CurtirState extends State<Curtir> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  late final _t = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.5), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 1.5, end: 0.88), weight: 30),
    TweenSequenceItem(tween: Tween(begin: 0.88, end: 1.0), weight: 35),
  ]).animate(_c);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _tocar() {
    if (!comConta(context, 'curtir')) return;
    if (!widget.p.curti && !semMovimento(context)) _c.forward(from: 0);
    tentar(context, () => Posts.i.curtir(widget.p));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Posts.i,
        builder: (_, __) {
          final p = widget.p;
          final cor = p.curti ? Cores.menta : Cores.texto2;
          return Toque(
            aoTocar: _tocar,
            nome: p.curti ? 'Descurtir, ${p.curtidas}' : 'Curtir, ${p.curtidas}',
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ScaleTransition(scale: _t, child: Icon(p.curti ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: widget.grande ? 25 : 20, color: cor)),
                const SizedBox(width: 7),
                Text(curto(p.curtidas), style: TextStyle(fontWeight: FontWeight.w700, color: p.curti ? Cores.menta : Cores.texto2)),
              ]),
            ),
          );
        },
      );
}

/// Imagem do post. Video mostra o sinal de tocar; sem nada, o titulo vira a capa.
class CapaPost extends StatelessWidget {
  const CapaPost(this.p, {super.key, this.tituloNaCapa = true});
  final Post p;
  final bool tituloNaCapa;

  // Fundos dos posts so de texto; o tom depende do post, para nao mudar entre aberturas.
  static const _tons = [Color(0xFF17453A), Color(0xFF24407A), Color(0xFF4A2F6E), Color(0xFF6B3A34), Color(0xFF5C4718), Color(0xFF1C4F63)];

  @override
  Widget build(BuildContext context) {
    if (p.midia != null && !p.video) {
      return Image(
        image: ResizeImage(ImagemNuvem(p.midia!), width: 900),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        semanticLabel: 'Imagem de ${p.titulo}',
        errorBuilder: (_, __, ___) => const ColoredBox(color: Cores.cartao2, child: Center(child: Icon(Icons.broken_image_outlined, color: Cores.texto2, size: 32))),
        frameBuilder: (c, child, quadro, ja) => ja ? child : AnimatedOpacity(opacity: quadro == null ? 0 : 1, duration: const Duration(milliseconds: 250), child: child),
      );
    }
    if (p.video) {
      return ColoredBox(
        color: Cores.cartao2,
        child: Center(
          child: Container(width: 58, height: 58, decoration: BoxDecoration(color: Cores.fundo, borderRadius: BorderRadius.circular(17)), child: const Icon(Icons.play_arrow_rounded, size: 36, color: Cores.menta)),
        ),
      );
    }
    return Container(
      color: _tons[p.id.codeUnits.fold<int>(0, (a, b) => a + b) % _tons.length],
      padding: const EdgeInsets.all(16),
      alignment: Alignment.bottomLeft,
      child: tituloNaCapa ? Text(p.titulo, maxLines: 4, overflow: TextOverflow.ellipsis, style: titulo(18)) : null,
    );
  }
}

/// Cartao pequeno (grade): so o titulo, o autor e as curtidas.
class CartaoPost extends StatelessWidget {
  const CartaoPost(this.p, {super.key});
  final Post p;

  @override
  Widget build(BuildContext context) {
    final soTexto = p.midia == null && !p.video;
    return Toque(
      aoTocar: () => abrirPost(context, p),
      sobe: true,
      raio: 16,
      nome: '${p.titulo}, de @${p.autor}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ColoredBox(
          color: Cores.cartao,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: CapaPost(p)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (!soTexto) Text(p.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: forte.copyWith(height: 1.25)),
                Row(children: [
                  Foto(p.autor, Posts.i.fotoDe(p.autor), tamanho: 22),
                  const SizedBox(width: 7),
                  Expanded(child: Text('@${p.autor}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Cores.texto2))),
                  Curtir(p),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Grade de posts: 2 por linha no celular, mais no PC.
class GradePosts extends StatelessWidget {
  const GradePosts(this.posts, {super.key});
  final List<Post> posts;

  @override
  Widget build(BuildContext context) => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: telaLarga(context) ? 270 : 240, mainAxisExtent: telaLarga(context) ? 270 : 252, crossAxisSpacing: telaLarga(context) ? 20 : 12, mainAxisSpacing: telaLarga(context) ? 20 : 12),
        itemCount: posts.length,
        itemBuilder: (_, i) => Entra(ordem: i, child: CartaoPost(posts[i])),
      );
}

/// Linha de uma pessoa, com o botao de seguir.
class LinhaPessoa extends StatelessWidget {
  const LinhaPessoa({super.key, required this.id, required this.usuario, this.nome, this.foto});
  final String id, usuario;
  final String? nome, foto;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Toque(
            aoTocar: () => abrirPerfil(context, usuario),
            nome: 'Perfil de @$usuario',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Foto(usuario, foto, tamanho: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('@$usuario', overflow: TextOverflow.ellipsis, style: forte),
                    if (nome != null && nome!.isNotEmpty) Text(nome!, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: Cores.texto2)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 10),
        BotaoSeguir(id: id, usuario: usuario),
      ]);
}

class BotaoSeguir extends StatelessWidget {
  const BotaoSeguir({super.key, required this.id, required this.usuario, this.aoMudar});
  final String id, usuario;
  final void Function(bool)? aoMudar;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Posts.i,
        builder: (_, __) {
          if (id == Nuvem.i.usuarioId) return const SizedBox.shrink();
          final sigo = Posts.i.sigo.contains(id);
          return Botao(
            sigo ? 'Seguindo' : 'Seguir',
            principal: false,
            altura: 44,
            icone: sigo ? Icons.check_rounded : null,
            aoTocar: () async {
              if (!comConta(context, 'seguir pessoas')) return;
              if (await tentar(context, () => Posts.i.seguir(usuario, id, !sigo))) aoMudar?.call(!sigo);
            },
          );
        },
      );
}
