import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

class NovoPost extends StatefulWidget {
  const NovoPost({super.key});

  @override
  State<NovoPost> createState() => _NovoPostState();
}

class _NovoPostState extends State<NovoPost> {
  final _titulo = TextEditingController(), _texto = TextEditingController();
  File? _arquivo;
  bool _video = false, _enviando = false;

  @override
  void dispose() {
    _titulo.dispose();
    _texto.dispose();
    super.dispose();
  }

  Future<void> _escolher(bool video) async {
    try {
      final x = video ? await ImagePicker().pickVideo(source: ImageSource.gallery) : await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1920, maxHeight: 1920, imageQuality: 88);
      if (x == null || !mounted) return;
      setState(() {
        _arquivo = File(x.path);
        _video = video;
      });
    } on Exception {
      if (mounted) aviso(context, 'Não deu para abrir esse arquivo.');
    }
  }

  Future<void> _publicar() async {
    if (_titulo.text.trim().isEmpty) return aviso(context, 'Dê um título ao post.');
    setState(() => _enviando = true);
    final deu = await tentar(context, () async {
      final url = _arquivo == null ? null : await Nuvem.i.enviarMidia(_arquivo!);
      await Nuvem.i.publicar(tipo: 'post', titulo: _titulo.text, descricao: _texto.text, video: _video && url != null, extras: {if (url != null) 'm': url});
    });
    if (!mounted) return;
    setState(() => _enviando = false);
    if (deu) {
      Navigator.of(context).pop();
      Posts.i.carregar();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_enviando,
        child: Pagina(
          nome: 'Novo post',
          largura: 620,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            if (_arquivo != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      height: 240,
                      width: double.infinity,
                      child: _video
                          ? ColoredBox(color: Cores.cartao, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.movie_outlined, size: 40, color: Cores.menta), const SizedBox(height: 8), Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text(_arquivo!.uri.pathSegments.last, maxLines: 1, overflow: TextOverflow.ellipsis, style: apagado))]))
                          : Image.file(_arquivo!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Cores.cartao, child: Center(child: Text('Não deu para mostrar esta imagem.', style: apagado)))),
                    ),
                  ),
                  Positioned(right: 8, top: 8, child: IconButton.filled(tooltip: 'Tirar o arquivo', style: IconButton.styleFrom(backgroundColor: Cores.fundo, foregroundColor: Cores.texto), icon: const Icon(Icons.close_rounded), onPressed: _enviando ? null : () => setState(() => _arquivo = null))),
                ]),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Row(children: [
                  Expanded(child: Botao('Imagem', principal: false, icone: Icons.image_outlined, aoTocar: () => _escolher(false))),
                  const SizedBox(width: 12),
                  Expanded(child: Botao('Vídeo', principal: false, icone: Icons.videocam_outlined, aoTocar: () => _escolher(true))),
                ]),
              ),
            const Text('Título', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _titulo, maxLength: 80, textCapitalization: TextCapitalization.sentences),
            const SizedBox(height: 8),
            const Text('Texto (opcional)', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _texto, maxLength: 2000, minLines: 4, maxLines: 10, textCapitalization: TextCapitalization.sentences),
            const SizedBox(height: 14),
            Botao('Publicar', aoTocar: _publicar, ocupado: _enviando, altura: 54),
            const SizedBox(height: 12),
            const Text('Todos podem ver o que você publica. Imagens e vídeos até 50 MB.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: Cores.texto2)),
          ]),
        ),
      );
}
