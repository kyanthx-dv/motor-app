import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import 'entrar.dart';
import 'icones.dart';
import 'imagem.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'perfil.dart';
import 'post.dart';
import 'posts.dart';
import 'tema.dart';
import 'visual.dart';

/// Pede para entrar antes de uma acao que precisa de conta. true = ja tem conta.
bool comConta(BuildContext c, String para) {
  if (Nuvem.i.logado) return true;
  showDialog<void>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(tr('Entre para {0}', [para]), style: titulo(20)),
      content: Text(tr('Você precisa de uma conta Veyra. É grátis e serve no PC e no celular.')),
      actions: [
        TextButton(style: TextButton.styleFrom(foregroundColor: Cores.texto2), onPressed: () => Navigator.pop(d), child: Text(tr('Agora não'))),
        TextButton(
          onPressed: () {
            Navigator.pop(d);
            abrir<void>(c, const Entrar(), inteira: true);
          },
          child: Text(tr('Entrar')),
        ),
      ],
    ),
  );
  return false;
}

void entrarNaConta(BuildContext c) => abrir<void>(c, const Entrar(), inteira: true);

void abrirPost(BuildContext c, Post p) => abrir<void>(c, PostTela(p));
void abrirPerfil(BuildContext c, String usuario) => abrir<void>(c, PerfilTela(usuario));

void curtir(BuildContext c, Post p) {
  if (comConta(c, tr('curtir'))) tentar(c, () => Posts.i.curtir(p));
}

void guardar(BuildContext c, Post p) {
  if (comConta(c, tr('guardar posts'))) tentar(c, () => Posts.i.guardar(p));
}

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
    if (Nuvem.i.logado && !widget.p.curti && !semMovimento(context)) _c.forward(from: 0);
    curtir(context, widget.p);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Posts.i,
        builder: (_, __) {
          final p = widget.p;
          final cor = p.curti ? Cores.menta : Cores.texto2;
          return Toque(
            aoTocar: _tocar,
            nome: p.curti ? tr('Descurtir, {0}', [p.curtidas]) : tr('Curtir, {0}', [p.curtidas]),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.end, children: [
                ScaleTransition(scale: _t, child: Icone(Ic.coracao, tamanho: widget.grande ? 24 : 18, cor: cor, cheio: p.curti)),
                SizedBox(width: widget.grande ? 8 : 5),
                Text(curto(p.curtidas), style: TextStyle(fontWeight: FontWeight.w700, fontSize: widget.grande ? 15 : 14, color: cor)),
              ]),
            ),
          );
        },
      );
}

/// Curtir, comentarios e guardar, numa linha.
class AcoesPost extends StatelessWidget {
  const AcoesPost(this.p, {super.key, this.texto = false});
  final Post p;
  final bool texto;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Posts.i,
        builder: (_, __) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Curtir(p, grande: true),
          Semantics(
            label: tr('{0} comentários', [p.comentarios]),
            excludeSemantics: true,
            child: Row(mainAxisSize: MainAxisSize.min, children: [Icone(Ic.comentar, cor: Cores.texto2), const SizedBox(width: 8), Text(curto(p.comentarios), style: TextStyle(fontWeight: FontWeight.w700, color: Cores.texto2))]),
          ),
          Toque(
            aoTocar: () => guardar(context, p),
            nome: p.guardei ? tr('Tirar dos guardados') : tr('Guardar'),
            child: SizedBox(
              height: 44,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icone(Ic.guardar, cor: p.guardei ? Cores.menta : Cores.texto2, cheio: p.guardei),
                const SizedBox(width: 8),
                Text(p.guardei ? tr('Guardado') : tr('Guardar'), style: TextStyle(fontWeight: FontWeight.w700, color: p.guardei ? Cores.menta : Cores.texto2)),
              ]),
            ),
          ),
        ]),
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
          nome: tr('Perfil de @{0}', [p.autor]),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Foto(p.autor, Posts.i.fotoDe(p.autor), tamanho: 44),
            const SizedBox(width: 12),
            Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [NomeDe(p.autor, estilo: forte), Text(haQuanto(p.quando), style: TextStyle(fontSize: 14, color: Cores.texto2))])),
          ]),
        ),
      );
}

/// Cantos redondos e um fio a volta: uma capa escura nao se perde no fundo escuro da app.
class Moldada extends StatelessWidget {
  const Moldada({super.key, required this.child, this.raio = 14});
  final Widget child;
  final double raio;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(raio)),
        foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(raio), border: Border.all(color: Cores.claro ? const Color(0x1A060B18) : const Color(0x24FFFFFF))),
        child: child,
      );
}

/// A imagem do post, ou o fundo escuro com o sinal de tocar se for video.
class CapaPost extends StatelessWidget {
  const CapaPost(this.p, {super.key, this.largura = 620, this.sinal = 52});
  final Post p;
  final int largura;
  final double sinal;

  @override
  Widget build(BuildContext context) {
    if (p.video || p.midia == null) {
      return DecoratedBox(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B2F6B), Color(0xFF14203F)])),
        child: Stack(fit: StackFit.expand, children: [
          // So o Android sabe tirar uma imagem do video; nos outros fica o fundo.
          if (p.video && p.midia != null && Platform.isAndroid)
            Image(
              image: ResizeImage(QuadroNuvem(p.midia!), width: largura > 640 ? 640 : largura),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              frameBuilder: (c, child, quadro, ja) => ja ? child : AnimatedOpacity(opacity: quadro == null ? 0 : 1, duration: const Duration(milliseconds: 250), child: child),
            ),
          Center(
            child: p.video
                ? Container(width: sinal, height: sinal, alignment: Alignment.center, decoration: const BoxDecoration(color: Color(0x99060B18), shape: BoxShape.circle), child: Icone(Ic.tocar, tamanho: sinal * 0.48, cor: Colors.white, cheio: true))
                : Icone(Ic.comentar, tamanho: sinal, cor: Colors.white),
          ),
        ]),
      );
    }
    return Image(
      image: ResizeImage(ImagemNuvem(p.midia!), width: largura),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      semanticLabel: tr('Imagem de {0}', [p.titulo]),
      errorBuilder: (_, __, ___) => ColoredBox(color: Cores.cartao2, child: Center(child: Icone(Ic.imagem, cor: Cores.texto2, tamanho: 30))),
      frameBuilder: (c, child, quadro, ja) => ja ? child : ColoredBox(color: Cores.cartao, child: AnimatedOpacity(opacity: quadro == null ? 0 : 1, duration: const Duration(milliseconds: 250), child: child)),
    );
  }
}

/// A capa numa area grande. Uma imagem pequena nao se estica: fica do seu tamanho, sobre ela propria desfocada.
class CapaGrande extends StatefulWidget {
  const CapaGrande(this.p, {super.key, required this.largura});
  final Post p;
  final int largura;

  @override
  State<CapaGrande> createState() => _CapaGrandeState();
}

class _CapaGrandeState extends State<CapaGrande> {
  Size? _tam;
  ImageStream? _s;
  late final _ouve = ImageStreamListener((i, _) {
    final t = Size(i.image.width.toDouble(), i.image.height.toDouble());
    i.dispose();
    if (mounted && t != _tam) setState(() => _tam = t);
  }, onError: (_, __) {});

  void _medir() {
    _s?.removeListener(_ouve);
    final m = widget.p.midia;
    _s = m == null ? null : ResizeImage(ImagemNuvem(m), width: widget.largura).resolve(ImageConfiguration.empty);
    _s?.addListener(_ouve);
  }

  @override
  void initState() {
    super.initState();
    _medir();
  }

  @override
  void didUpdateWidget(CapaGrande a) {
    super.didUpdateWidget(a);
    if (a.p.midia != widget.p.midia) _medir();
  }

  @override
  void dispose() {
    _s?.removeListener(_ouve);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final capa = CapaPost(widget.p, largura: widget.largura), t = _tam;
    if (t == null || widget.p.video) return capa;
    return LayoutBuilder(builder: (_, c) {
      if (math.max(c.maxWidth / t.width, c.maxHeight / t.height) <= 1.8) return capa;
      // Cabe na area, e no maximo ao dobro do tamanho dela.
      final k = math.min(2.0, math.min(c.maxWidth * 0.8 / t.width, c.maxHeight * 0.8 / t.height));
      return Stack(fit: StackFit.expand, children: [
        ExcludeSemantics(child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30, tileMode: TileMode.clamp), child: capa)),
        const ColoredBox(color: Color(0x73080D18)),
        Center(child: ClipRRect(borderRadius: BorderRadius.circular(18), child: SizedBox(width: t.width * k, height: t.height * k, child: capa))),
      ]);
    });
  }
}

/// Cartao do mural. Com imagem: a imagem e o titulo por baixo. So texto: um cartao baixo.
class CartaoPost extends StatelessWidget {
  const CartaoPost(this.p, {super.key, this.aoTocar});
  final Post p;

  /// Em vez de abrir o post.
  final void Function(Post)? aoTocar;

  /// Altura aproximada para uma coluna de largura 1; serve para equilibrar o mural.
  static double peso(Post p) => p.midia == null ? 0.72 : 1 / p.proporcao + 0.42;

  @override
  Widget build(BuildContext context) {
    final soTexto = p.midia == null;
    final linha = Row(children: [
      Foto(p.autor, Posts.i.fotoDe(p.autor), tamanho: 20),
      const SizedBox(width: 7),
      Expanded(child: Text('@${p.autor}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))),
      Curtir(p),
    ]);
    return Toque(
      aoTocar: () => aoTocar == null ? abrirPost(context, p) : aoTocar!(p),
      sobe: true,
      raio: 16,
      nome: tr('{0}, de @{1}', [p.titulo, p.autor]),
      child: soTexto
          ? Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 4),
              decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.titulo, maxLines: 5, overflow: TextOverflow.ellipsis, style: titulo(17)), linha]),
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Moldada(raio: 16, child: AspectRatio(aspectRatio: p.proporcao, child: CapaPost(p))),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 9, 0, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: forte.copyWith(height: 1.3)), linha]),
              ),
            ]),
    );
  }
}

/// Mural de posts com alturas diferentes: cada um vai para a coluna mais curta.
class Mural extends StatelessWidget {
  const Mural(this.posts, {super.key, this.aoTocar});
  final List<Post> posts;
  final void Function(Post)? aoTocar;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final n = (c.maxWidth / 280).round().clamp(2, 5);
        final colunas = List.generate(n, (_) => <Widget>[]), alturas = List.filled(n, 0.0);
        for (final (i, p) in posts.indexed) {
          var menor = 0;
          for (var k = 1; k < n; k++) {
            if (alturas[k] < alturas[menor] - 0.01) menor = k;
          }
          alturas[menor] += CartaoPost.peso(p);
          colunas[menor].add(Padding(key: ValueKey(p.id), padding: const EdgeInsets.only(bottom: 14), child: Entra(ordem: i, child: CartaoPost(p, aoTocar: aoTocar))));
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, l) in colunas.indexed) ...[if (i > 0) SizedBox(width: n > 2 ? 20 : 14), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l))],
        ]);
      });
}

/// O mural enquanto carrega: os cartoes vazios no lugar.
class MuralVazio extends StatelessWidget {
  const MuralVazio({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('Carregando'),
        child: LayoutBuilder(builder: (context, c) {
          final n = (c.maxWidth / 280).round().clamp(2, 5);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < n; i++) ...[
              if (i > 0) SizedBox(width: n > 2 ? 20 : 14),
              Expanded(child: Column(children: [for (final h in i.isEven ? const [200.0, 120.0, 180.0] : const [140.0, 210.0, 110.0]) Container(height: h, margin: const EdgeInsets.only(bottom: 18), decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)))])),
            ],
          ]);
        }),
      );
}

/// Um post numa linha: miniatura, titulo e quem publicou.
class LinhaPost extends StatelessWidget {
  const LinhaPost(this.p, {super.key});
  final Post p;

  @override
  Widget build(BuildContext context) => Toque(
        aoTocar: () => abrirPost(context, p),
        nome: tr('{0}, de @{1}', [p.titulo, p.autor]),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            p.midia == null ? Foto(p.autor, Posts.i.fotoDe(p.autor), tamanho: 64) : Moldada(child: SizedBox.square(dimension: 64, child: CapaPost(p, largura: 200, sinal: 30))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: forte.copyWith(height: 1.3)),
                Text('@${p.autor}, ${haQuanto(p.quando)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
              ]),
            ),
          ]),
        ),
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
            nome: tr('Perfil de @{0}', [usuario]),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Foto(usuario, foto, tamanho: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('@$usuario', overflow: TextOverflow.ellipsis, style: forte),
                    if (nome != null && nome!.isNotEmpty) Text(nome!, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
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
  const BotaoSeguir({super.key, required this.id, required this.usuario, this.aoMudar, this.principal = false, this.altura = 44});
  final double altura;
  final String id, usuario;
  final void Function(bool)? aoMudar;
  final bool principal;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Posts.i,
        builder: (_, __) {
          if (id == Nuvem.i.usuarioId) return const SizedBox.shrink();
          final sigo = Posts.i.sigo.contains(id);
          return Botao(
            sigo ? tr('Seguindo') : tr('Seguir'),
            principal: principal && !sigo,
            altura: altura,
            icone: sigo ? Ic.certo : null,
            aoTocar: () async {
              if (!comConta(context, tr('seguir pessoas'))) return;
              if (await tentar(context, () => Posts.i.seguir(usuario, id, !sigo))) aoMudar?.call(!sigo);
            },
          );
        },
      );
}
