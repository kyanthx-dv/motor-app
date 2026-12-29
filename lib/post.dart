import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'cartoes.dart';
import 'comunidade.dart';
import 'imagem.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

class _Comentario {
  _Comentario(this.id, this.autor, this.texto, this.quando);
  final String id, autor, texto;
  final DateTime quando;
  final respostas = <_Comentario>[];
}

/// Um post aberto, com a imagem ou o video inteiro e os comentarios.
class PostTela extends StatefulWidget {
  const PostTela(this.p, {super.key});
  final Post p;

  @override
  State<PostTela> createState() => _PostTelaState();
}

class _PostTelaState extends State<PostTela> {
  final _campo = TextEditingController();
  final _foco = FocusNode();
  final _lista = <_Comentario>[];
  _Comentario? _alvo;
  bool _carregando = true, _enviando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _campo.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final l = await Nuvem.i.comentarios('post', widget.p.id);
      final raiz = <String, _Comentario>{};
      _lista.clear();
      for (final r in l) {
        final c = _Comentario(r['id'] as String, ((r['perfis'] as Map?)?['usuario'] as String?) ?? '?', r['texto'] as String, DateTime.tryParse('${r['criado_em']}') ?? DateTime.now());
        final pai = raiz[r['pai']];
        pai == null ? _lista.add(c) : pai.respostas.add(c);
        raiz[c.id] = pai ?? c; // so um nivel: responder a uma resposta fica na mesma conversa
      }
      await Posts.i.buscarFotos({for (final r in l) ((r['perfis'] as Map?)?['usuario'] as String?) ?? ''});
    } on ErroNuvem catch (e) {
      _erro = e.msg;
    }
    if (mounted) setState(() => _carregando = false);
  }

  Future<void> _enviar() async {
    final t = _campo.text.trim();
    if (t.isEmpty || _enviando || !comConta(context, 'comentar')) return;
    final a = _alvo;
    final raiz = a == null ? null : _lista.firstWhere((c) => c == a || c.respostas.contains(a));
    final texto = a != null && a != raiz ? '@${a.autor} $t' : t;
    setState(() => _enviando = true);
    final deu = await tentar(context, () async {
      final id = await Nuvem.i.comentar('post', widget.p.id, texto, raiz?.id);
      (raiz?.respostas ?? _lista).add(_Comentario(id, Nuvem.i.usuario ?? '?', texto, DateTime.now()));
      Posts.i.comentou(widget.p);
    });
    if (!mounted) return;
    setState(() {
      _enviando = false;
      if (deu) {
        _campo.clear();
        _alvo = null;
      }
    });
  }

  Future<void> _apagar() async {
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
    if (sim != true || !mounted) return;
    if (await tentar(context, () => Nuvem.i.apagarPublicacao(widget.p.id, widget.p.midia)) && mounted) {
      Navigator.of(context).pop();
      Posts.i.carregar();
    }
  }

  Widget _linha(_Comentario c, {bool resposta = false}) => Padding(
        padding: EdgeInsets.only(left: resposta ? 46 : 0, top: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Toque(aoTocar: () => abrirPerfil(context, c.autor), nome: 'Perfil de @${c.autor}', child: Foto(c.autor, Posts.i.fotoDe(c.autor), tamanho: resposta ? 30 : 36)),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(text: '@${c.autor}  ', style: forte, children: [TextSpan(text: haQuanto(c.quando), style: const TextStyle(fontWeight: FontWeight.w400, fontSize: 13, color: Cores.texto2))])),
              Text(c.texto, style: const TextStyle(height: 1.4)),
              Toque(
                aoTocar: () {
                  setState(() => _alvo = c);
                  _foco.requestFocus();
                },
                nome: 'Responder a @${c.autor}',
                child: const Padding(padding: EdgeInsets.fromLTRB(0, 7, 14, 7), child: Text('Responder', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Cores.texto2))),
              ),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return Pagina(
      nome: 'Post',
      acao: p.autorId == Nuvem.i.usuarioId ? IconButton(tooltip: 'Apagar post', icon: const Icon(Icons.delete_outline_rounded), onPressed: _apagar) : null,
      rodape: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_alvo != null)
            Row(children: [
              Expanded(child: Text('Respondendo a @${_alvo!.autor}', style: apagado)),
              IconButton(tooltip: 'Cancelar resposta', icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => setState(() => _alvo = null)),
            ]),
          Row(children: [
            Expanded(child: TextField(controller: _campo, focusNode: _foco, maxLength: 500, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'Escreva um comentário', counterText: ''))),
            const SizedBox(width: 10),
            Botao('Enviar', altura: 48, ocupado: _enviando, aoTocar: _enviar),
          ]),
        ]),
      ),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        AutorPost(p),
        const SizedBox(height: 14),
        if (p.midia != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: p.video
                ? _Video(p.midia!)
                : ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.62), child: Image(image: ImagemNuvem(p.midia!), fit: BoxFit.contain, semanticLabel: 'Imagem de ${p.titulo}', errorBuilder: (_, __, ___) => const SizedBox(height: 160, child: Center(child: Text('A imagem não abriu.', style: apagado))))),
          ),
        const SizedBox(height: 14),
        Text(p.titulo, style: titulo(24)),
        if (p.texto.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: SelectableText(p.texto, style: const TextStyle(fontSize: 16, height: 1.5, color: Color(0xFFC9D3E4)))),
        Align(alignment: Alignment.centerLeft, child: Curtir(p, grande: true)),
        const Divider(height: 24),
        Text('Comentários', style: titulo(19)),
        if (_carregando)
          const Carregando()
        else if (_erro != null)
          Falhou(_erro!, deNovo: _carregar)
        else if (_lista.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 22), child: Text('Ninguém comentou ainda.', style: apagado))
        else
          for (final c in _lista) ...[_linha(c), for (final r in c.respostas) _linha(r, resposta: true)],
      ]),
    );
  }
}

/// No celular toca aqui. No Windows abre no navegador: o tocador da app ainda nao existe para la.
class _Video extends StatefulWidget {
  const _Video(this.url);
  final String url;

  @override
  State<_Video> createState() => _VideoState();
}

class _VideoState extends State<_Video> {
  VideoPlayerController? _c;
  bool _falhou = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid || Platform.isIOS) {
      final c = _c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      c.initialize().then((_) {
        if (!mounted) return;
        setState(() {});
        c.setLooping(true);
        c.play();
      }, onError: (Object _) {
        if (mounted) setState(() => _falhou = true);
      });
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null || _falhou) {
      return Container(
        height: 220,
        color: Cores.cartao,
        alignment: Alignment.center,
        child: Botao('Ver o vídeo no navegador', principal: false, icone: Icons.open_in_new_rounded, aoTocar: () => launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication)),
      );
    }
    if (!c.value.isInitialized) return const ColoredBox(color: Cores.cartao, child: SizedBox(height: 220, child: Carregando()));
    return ValueListenableBuilder(
      valueListenable: c,
      builder: (_, v, __) => Toque(
        aoTocar: () => v.isPlaying ? c.pause() : c.play(),
        raio: 16,
        nome: v.isPlaying ? 'Pausar' : 'Tocar',
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.62),
          child: AspectRatio(
            aspectRatio: v.aspectRatio,
            child: Stack(alignment: Alignment.center, children: [
              VideoPlayer(c),
              if (!v.isPlaying) const Icon(Icons.play_circle_fill_rounded, size: 72, color: Colors.white),
              Positioned(left: 0, right: 0, bottom: 0, child: VideoProgressIndicator(c, allowScrubbing: true, colors: const VideoProgressColors(playedColor: Cores.menta, backgroundColor: Cores.cartao2, bufferedColor: Cores.borda))),
            ]),
          ),
        ),
      ),
    );
  }
}
