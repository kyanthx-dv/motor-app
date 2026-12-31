import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'cartoes.dart';
import 'comentarios.dart';
import 'icones.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'novo_post.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';
import 'visual.dart';

/// Toca um video. Um toque pausa. Se o aparelho nao souber abrir o formato, oferece o navegador.
class TocaVideo extends StatefulWidget {
  const TocaVideo(this.url, {super.key, this.encher = false, this.tocando = true, this.aoDuplo});

  /// Dois toques seguidos. Um so continua a pausar.
  final VoidCallback? aoDuplo;
  final String url;
  final bool encher, tocando;

  @override
  State<TocaVideo> createState() => _TocaVideoState();
}

class _TocaVideoState extends State<TocaVideo> {
  VideoPlayerController? _c;
  bool _falhou = false;
  int _gostos = 0;

  void _duplo() {
    HapticFeedback.lightImpact();
    setState(() => _gostos++);
    widget.aoDuplo!();
  }

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid || Platform.isIOS || Platform.isWindows) _abrir();
  }

  Future<void> _abrir() async {
    final c = _c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    try {
      await c.initialize();
      if (!mounted) return;
      await c.setLooping(true);
      if (mounted && widget.tocando) await c.play();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _falhou = true);
    }
  }

  @override
  void didUpdateWidget(TocaVideo antigo) {
    super.didUpdateWidget(antigo);
    final c = _c;
    if (c == null || !c.value.isInitialized || widget.tocando == antigo.tocando) return;
    widget.tocando ? c.play() : c.pause();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null || _falhou || c.value.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('Este vídeo não toca aqui.'), textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            Botao(tr('Ver no navegador'), principal: false, icone: Ic.abrir, aoTocar: () => launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication)),
          ]),
        ),
      );
    }
    if (!c.value.isInitialized) return const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3));
    return ValueListenableBuilder(
      valueListenable: c,
      builder: (_, v, __) {
        // So os videos em pe enchem a tela; um deitado perdia os lados.
        final cobre = widget.encher && v.aspectRatio < 0.8;
        return Toque(
          aoTocar: () => v.isPlaying ? c.pause() : c.play(),
          raio: 0,
          nome: v.isPlaying ? tr('Pausar') : tr('Tocar'),
          child: Stack(fit: StackFit.expand, children: [
            GestureDetector(behavior: HitTestBehavior.opaque, onDoubleTap: widget.aoDuplo == null ? null : _duplo, child: const SizedBox.expand()),
            IgnorePointer(child: ClipRect(child: FittedBox(fit: cobre ? BoxFit.cover : BoxFit.contain, child: SizedBox(width: v.size.width, height: v.size.height, child: VideoPlayer(c))))),
            if (_gostos > 0) IgnorePointer(child: _Gostei(key: ValueKey(_gostos))),
            if (!v.isPlaying)
              const Center(child: DecoratedBox(decoration: BoxDecoration(color: Cores.vidro, shape: BoxShape.circle), child: Padding(padding: EdgeInsets.fromLTRB(19, 16, 13, 16), child: Icone(Ic.tocar, tamanho: 34, cor: Colors.white, cheio: true)))),
            Positioned(left: 0, right: 0, bottom: 0, child: VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.only(top: 14), colors: const VideoProgressColors(playedColor: Colors.white, backgroundColor: Color(0x40FFFFFF), bufferedColor: Color(0x55FFFFFF)))),
          ]),
        );
      },
    );
  }
}

/// Um coracao que cresce e sobe, ao curtir com dois toques.
class _Gostei extends StatelessWidget {
  const _Gostei({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 760),
          builder: (_, t, filho) => Center(
            child: Opacity(
              opacity: (t < 0.12 ? t / 0.12 : (t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4)).clamp(0.0, 1.0),
              child: Transform.translate(offset: Offset(0, t < 0.6 ? 0 : -70 * (t - 0.6)), child: Transform.scale(scale: 0.5 + 0.6 * Curves.easeOutBack.transform((t / 0.4).clamp(0.0, 1.0)), child: filho)),
            ),
          ),
          child: const Icone(Ic.coracao, tamanho: 104, cor: Color(0xFF6BE8BB), cheio: true),
        ),
      );
}

/// Os videos, um de cada vez, a tela toda. No PC os comentarios ficam ao lado.
class Videos extends StatefulWidget {
  const Videos({super.key, this.primeiro});

  /// O que foi tocado: comeca nele.
  final String? primeiro;

  @override
  State<Videos> createState() => _VideosState();
}

class _VideosState extends State<Videos> {
  int _aba = 1;

  /// Os que havia ao abrir, por esta ordem: um video novo nao empurra o que esta a tocar. Os que forem apagados saem.
  late List<String> _ids = _achar();
  late int _pagina = widget.primeiro == null ? 0 : _ids.indexOf(widget.primeiro!).clamp(0, 1 << 20);
  late final _folhas = PageController(initialPage: _pagina);

  List<String> _achar() => [for (final x in Posts.i.lista) if (x.video && x.midia != null && (_aba == 1 || Posts.i.sigo.contains(x.autorId))) x.id];

  @override
  void dispose() {
    _folhas.dispose();
    super.dispose();
  }

  void _mudarAba(int n) {
    if (_folhas.hasClients) _folhas.jumpToPage(0);
    setState(() {
      _aba = n;
      _ids = _achar();
      _pagina = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context), alto = MediaQuery.paddingOf(context).top;
    // Escondida, a secao para o video.
    final visivel = TickerMode.valuesOf(context).enabled && (ModalRoute.of(context)?.isCurrent ?? true);
    return ListenableBuilder(
      listenable: Posts.i,
      builder: (context, _) {
        final p = Posts.i;
        if (_ids.isEmpty) _ids = _achar();
        final porId = {for (final x in p.lista) x.id: x}, l = [for (final i in _ids) if (porId[i] case final x?) x];
        if (_pagina >= l.length) _pagina = l.isEmpty ? 0 : l.length - 1;
        final Widget meio;
        if (p.carregando && !p.carregou) {
          meio = const Center(child: Carregando());
        } else if (p.erro != null && !p.carregou) {
          meio = Falhou(p.erro!, deNovo: p.carregar);
        } else if (l.isEmpty) {
          meio = _aba == 0
              ? Vazio(titulo_: tr('Nenhum vídeo de quem você segue'), texto: tr('Quando publicarem um vídeo, ele aparece aqui.'), acao: tr('Ver todos'), aoTocar: () => _mudarAba(1))
              : Vazio(titulo_: tr('Ainda não há vídeos'), texto: tr('Mostre um pedaço do seu jogo em vídeo.'), acao: tr('Publicar'), aoTocar: () => novoPost(context));
        } else {
          final folhas = PageView.builder(
            controller: _folhas,
            scrollDirection: Axis.vertical,
            itemCount: l.length,
            onPageChanged: (n) => setState(() => _pagina = n),
            itemBuilder: (_, i) => _Folha(l[i], key: ValueKey(l[i].id), ativo: i == _pagina && visivel, largo: largo),
          );
          meio = !largo
              ? folhas
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(flex: 5, child: AspectRatio(aspectRatio: 0.6, child: ClipRRect(borderRadius: BorderRadius.circular(24), child: folhas))),
                    const SizedBox(width: 32),
                    Flexible(flex: 4, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Comentarios(l[_pagina], key: ValueKey(l[_pagina].id), cabeca: Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 18), child: AcoesPost(l[_pagina]))))),
                  ]),
                );
        }
        final escuro = !largo && l.isNotEmpty;
        return Scaffold(
          backgroundColor: escuro ? const Color(0xFF05080F) : Cores.fundo,
          body: Stack(fit: StackFit.expand, children: [
            Padding(padding: EdgeInsets.only(top: largo && l.isNotEmpty ? 0 : (escuro ? 0 : alto + 50)), child: meio),
            if (!largo || l.isEmpty)
              Positioned(
                top: alto + 6,
                left: 0,
                right: 0,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final (i, n) in [tr('Seguindo'), tr('Para você')].indexed)
                    Semantics(
                      selected: i == _aba,
                      child: Toque(
                        aoTocar: () => _mudarAba(i),
                        child: Container(
                          height: 44,
                          margin: const EdgeInsets.symmetric(horizontal: 13),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: i == _aba ? (escuro ? Colors.white : Cores.menta) : Colors.transparent))),
                          child: Text(n, style: TextStyle(fontWeight: FontWeight.w800, color: (escuro ? Colors.white : Cores.texto).withValues(alpha: i == _aba ? 1 : 0.75), shadows: escuro ? _sombra : null)),
                        ),
                      ),
                    ),
                ]),
              ),
            Positioned(left: 12, top: alto + 8, child: BotaoIcone(Ic.voltar, tr('Voltar'), sobreImagem: escuro, aoTocar: () => Navigator.of(context).maybePop())),
          ]),
        );
      },
    );
  }
}

const _sombra = [Shadow(color: Color(0xB3060B18), blurRadius: 8)];

class _Folha extends StatelessWidget {
  const _Folha(this.p, {super.key, required this.ativo, required this.largo});
  final Post p;
  final bool ativo, largo;

  @override
  Widget build(BuildContext context) {
    Widget lado(String ic, String nome, String texto, VoidCallback f, {bool cheio = false}) => Toque(
          aoTocar: f,
          nome: nome,
          child: SizedBox(
            width: 58,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: ExcludeSemantics(
                child: Column(children: [
                  Icone(ic, tamanho: 30, cor: cheio ? const Color(0xFF6BE8BB) : Colors.white, cheio: cheio),
                  const SizedBox(height: 3),
                  Text(texto, maxLines: 1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white, shadows: _sombra)),
                ]),
              ),
            ),
          ),
        );
    return ColoredBox(
      color: const Color(0xFF05080F),
      child: Stack(fit: StackFit.expand, children: [
        TocaVideo(p.midia!, encher: true, tocando: ativo, aoDuplo: () {
          if (!p.curti) curtir(context, p);
        }),
        const Positioned(left: 0, right: 0, bottom: 0, height: 260, child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x000B1220), Color(0xD90B1220)]))))),
        Positioned(
          left: 18,
          right: largo ? 18 : 84,
          bottom: 30,
          child: ListenableBuilder(
            listenable: Posts.i,
            builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Toque(
                    aoTocar: () => abrirPerfil(context, p.autor),
                    nome: tr('Perfil de @{0}', [p.autor]),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Foto(p.autor, Posts.i.fotoDe(p.autor)),
                      const SizedBox(width: 10),
                      Flexible(child: NomeDe(p.autor, estilo: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white, shadows: _sombra))),
                    ]),
                  ),
                ),
                const SizedBox(width: 12),
                if (p.autorId != Nuvem.i.usuarioId && !Posts.i.sigo.contains(p.autorId))
                  Toque(
                    aoTocar: () {
                      if (comConta(context, tr('seguir pessoas'))) tentar(context, () => Posts.i.seguir(p.autor, p.autorId, true));
                    },
                    raio: 10,
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 1.5), borderRadius: BorderRadius.circular(10)),
                      child: Text(tr('Seguir'), style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
              ]),
              const SizedBox(height: 9),
              Text(p.titulo, maxLines: 3, overflow: TextOverflow.ellipsis, style: titulo(19).copyWith(color: Colors.white, shadows: _sombra)),
            ]),
          ),
        ),
        if (!largo)
          Positioned(
            right: 8,
            bottom: 24,
            child: ListenableBuilder(
              listenable: Posts.i,
              builder: (context, _) => Column(children: [
                lado(Ic.coracao, p.curti ? tr('Descurtir') : tr('Curtir'), curto(p.curtidas), () => curtir(context, p), cheio: p.curti),
                lado(Ic.comentar, tr('Comentários, {0}', [p.comentarios]), curto(p.comentarios), () => _comentarios(context)),
                lado(Ic.guardar, p.guardei ? tr('Tirar dos guardados') : tr('Guardar'), p.guardei ? tr('Guardado') : tr('Guardar'), () => guardar(context, p), cheio: p.guardei),
              ]),
            ),
          ),
      ]),
    );
  }

  void _comentarios(BuildContext context) => showModalBottomSheet<void>(
        useRootNavigator: true,
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Cores.fundo,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (c) => Padding(padding: EdgeInsets.only(bottom: baseTapada(c)), child: SizedBox(height: MediaQuery.sizeOf(c).height * 0.66, child: Comentarios(p))),
      );
}
