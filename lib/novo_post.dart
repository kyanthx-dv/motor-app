import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'cartoes.dart';
import 'criar.dart';
import 'desenhos.dart';
import 'icones.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

void novoPost(BuildContext c, {File? arquivo, String? titulo}) {
  if (comConta(c, tr('publicar'))) abrir<void>(c, NovoPost(arquivo: arquivo, titulo: titulo));
}

class NovoPost extends StatefulWidget {
  const NovoPost({super.key, this.arquivo, this.titulo});
  final File? arquivo;
  final String? titulo;

  @override
  State<NovoPost> createState() => _NovoPostState();
}

class _NovoPostState extends State<NovoPost> {
  late final _titulo = TextEditingController(text: widget.titulo);
  final _texto = TextEditingController();
  late File? _arquivo = widget.arquivo;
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
      if (mounted) aviso(context, tr('Não deu para abrir esse arquivo.'));
    }
  }

  Future<void> _desenho() async {
    final d = await abrir<Desenho>(context, const MeusDesenhos(escolher: true));
    if (d == null) return;
    try {
      final f = await arquivoParaPost(await Desenhos.i.abrir(d.id));
      if (!mounted) return;
      setState(() {
        _arquivo = f;
        _video = false;
        if (_titulo.text.isEmpty) _titulo.text = d.nome;
      });
    } catch (_) {
      if (mounted) aviso(context, tr('Não deu para usar este desenho.'));
    }
  }

  /// O tamanho vai com o post, para o mural guardar o lugar certo antes de a imagem chegar.
  Future<Map<String, int>> _medidas() async {
    if (_video || _arquivo == null) return const {};
    try {
      final d = await ui.ImageDescriptor.encoded(await ui.ImmutableBuffer.fromUint8List(await _arquivo!.readAsBytes()));
      final m = {'w': d.width, 'h': d.height};
      d.dispose();
      return m;
    } catch (_) {
      return const {};
    }
  }

  Future<void> _publicar() async {
    if (_titulo.text.trim().isEmpty) return aviso(context, tr('Dê um título ao post.'));
    setState(() => _enviando = true);
    final deu = await tentar(context, () async {
      final url = _arquivo == null ? null : await Nuvem.i.enviarMidia(_arquivo!);
      await Nuvem.i.publicar(tipo: 'post', titulo: _titulo.text, descricao: _texto.text, video: _video && url != null, extras: {if (url != null) ...{'m': url, ...await _medidas()}});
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
          nome: tr('Novo post'),
          largura: 620,
          acao: Botao(tr('Publicar'), aoTocar: _publicar, ocupado: _enviando, altura: 42),
          rodape: DecoratedBox(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: Cores.linha))),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              child: Row(children: [
                Expanded(child: Botao(tr('Imagem'), compacto: true, principal: false, icone: Ic.imagem, aoTocar: _enviando ? null : () => _escolher(false))),
                const SizedBox(width: 10),
                Expanded(child: Botao(tr('Vídeo'), compacto: true, principal: false, icone: Ic.videos, aoTocar: _enviando ? null : () => _escolher(true))),
                const SizedBox(width: 10),
                Expanded(child: Botao(tr('Desenho'), compacto: true, principal: false, icone: Ic.lapis, aoTocar: _enviando ? null : _desenho)),
              ]),
            ),
          ),
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 24), children: [
            if (_arquivo != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      color: Cores.cartao,
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 160, maxHeight: 340),
                      child: _video
                          ? Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [const SizedBox(height: 54), Icone(Ic.videos, tamanho: 42, cor: Cores.menta), const SizedBox(height: 10), Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 50), child: Text(_arquivo!.uri.pathSegments.last, maxLines: 1, overflow: TextOverflow.ellipsis, style: apagado))])
                          : Image.file(_arquivo!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Center(child: Text(tr('Não deu para mostrar esta imagem.'), style: apagado))),
                    ),
                  ),
                  Positioned(right: 10, top: 10, child: BotaoIcone(Ic.fechar, tr('Tirar o arquivo'), sobreImagem: true, aoTocar: _enviando ? null : () => setState(() => _arquivo = null))),
                ]),
              ),
            Text(tr('Título'), style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _titulo, maxLength: 80, textCapitalization: TextCapitalization.sentences),
            const SizedBox(height: 8),
            Text(tr('Texto (opcional)'), style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _texto, maxLength: 2000, minLines: 5, maxLines: 12, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: tr('Conte como fez'))),
            const SizedBox(height: 8),
            Text(tr('Todos podem ver o que você publica. Imagens e vídeos até 50 MB.'), style: TextStyle(fontSize: 14, color: Cores.texto2)),
          ]),
        ),
      );
}
