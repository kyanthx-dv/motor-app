import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'cartoes.dart';
import 'config.dart';
import 'icones.dart';
import 'novo_post.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

/// A secao Perfil: o meu, ou o convite para entrar.
class MeuPerfil extends StatelessWidget {
  const MeuPerfil({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Nuvem.i,
        builder: (context, _) => Nuvem.i.logado && Nuvem.i.usuario != null
            ? _Corpo(Nuvem.i.usuario!, key: ValueKey(Nuvem.i.usuario), meu: true)
            : Stack(children: [
                Vazio(titulo_: 'Você está sem conta', texto: 'Entre para ter um perfil, publicar, comentar e seguir pessoas.', acao: 'Entrar ou criar conta', aoTocar: () => entrarNaConta(context)),
                if (!telaLarga(context)) Positioned(right: 8, top: MediaQuery.paddingOf(context).top + 8, child: BotaoIcone(Ic.config, 'Configurações', aoTocar: () => abrir<void>(context, const Config()))),
              ]),
      );
}

class PerfilTela extends StatelessWidget {
  const PerfilTela(this.usuario, {super.key});
  final String usuario;

  @override
  Widget build(BuildContext context) => Scaffold(body: _Corpo(usuario, meu: usuario == Nuvem.i.usuario, solto: true));
}

class _Corpo extends StatefulWidget {
  const _Corpo(this.usuario, {super.key, required this.meu, this.solto = false});
  final String usuario;
  /// [solto]: aberto por cima, com o botao de voltar.
  final bool meu, solto;

  @override
  State<_Corpo> createState() => _CorpoState();
}

class _CorpoState extends State<_Corpo> {
  Map<String, dynamic>? _p;
  List<Post> _posts = [];
  List<Post>? _guardados;
  int _aba = 0;
  int _seguidores = 0, _seguindo = 0;
  bool _carregando = true;
  String? _erro;
  List<Post>? _visto;

  @override
  void initState() {
    super.initState();
    _carregar();
    Posts.i.addListener(_mudou);
  }

  @override
  void dispose() {
    Posts.i.removeListener(_mudou);
    super.dispose();
  }

  // Publiquei ou apaguei: a lista geral foi trocada, e a minha tambem tem de ser.
  void _mudou() {
    if (!widget.meu || Posts.i.carregando || identical(_visto, Posts.i.lista)) return;
    final antes = _visto;
    _visto = Posts.i.lista;
    if (antes != null) _carregar();
  }

  Future<void> _carregar() async {
    try {
      final p = await Nuvem.i.perfil(widget.usuario);
      if (p == null) throw ErroNuvem('Este perfil não existe mais.');
      final id = p['id'] as String;
      final ((a, b), l) = await (Nuvem.i.contarSeguidores(id), Posts.i.buscar('autor=eq.$id')).wait;
      if (!mounted) return;
      setState(() {
        _p = p;
        _seguidores = a;
        _seguindo = b;
        _posts = l;
        _erro = null;
        _carregando = false;
      });
      if (Posts.i.fotos[widget.usuario] != p['avatar'] || !Posts.i.fotos.containsKey(widget.usuario)) Posts.i.trocouFoto(widget.usuario, p['avatar'] as String?);
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?)> catch (e) {
      final x = (e.errors.$1 ?? e.errors.$2)?.error;
      _falhar(x is ErroNuvem ? x.msg : 'Algo deu errado.');
    } on ErroNuvem catch (e) {
      _falhar(e.msg);
    }
  }

  void _falhar(String m) {
      if (mounted) {
        setState(() {
          _erro = m;
          _carregando = false;
        });
      }
  }

  void _deNovo() {
    setState(() => _carregando = true);
    _carregar();
  }

  Future<void> _abrirGuardados() async {
    if (!await tentar(context, () async {
      final l = await Posts.i.guardados();
      if (mounted) setState(() => _guardados = l);
    })) {
      if (mounted) setState(() => _aba = 0);
    }
  }

  Widget _botoes(BuildContext context) => Row(children: [
        if (widget.solto) BotaoIcone(Ic.voltar, 'Voltar', sobreImagem: true, aoTocar: () => Navigator.of(context).maybePop()),
        const Spacer(),
        if (widget.meu && !telaLarga(context)) BotaoIcone(Ic.config, 'Configurações', sobreImagem: true, aoTocar: () => abrir<void>(context, const Config())),
      ]);

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.paddingOf(context).top;
    if (_carregando || (_erro != null && _p == null)) {
      return Stack(children: [
        Center(child: _carregando ? const Carregando() : Falhou(_erro!, deNovo: _deNovo)),
        if (widget.solto) Positioned(left: 12, top: alto + 10, child: BotaoIcone(Ic.voltar, 'Voltar', aoTocar: () => Navigator.of(context).maybePop())),
      ]);
    }
    final largo = telaLarga(context);
    final p = _p!;
    final nome = (p['nome'] as String?)?.trim() ?? '', bio = (p['bio'] as String?)?.trim() ?? '';
    Widget numero(int n, String t) => Text.rich(TextSpan(text: curto(n), style: forte.copyWith(fontSize: 18), children: [TextSpan(text: ' $t', style: TextStyle(fontWeight: FontWeight.w400, fontSize: 15, color: Cores.texto2))]));
    final m = largo ? 36.0 : 18.0, foto = largo ? 132.0 : 96.0, capa = largo ? 240.0 : 176.0 + alto;
    final abas = ['Posts', 'Imagens', 'Vídeos', if (widget.meu) 'Guardados'];
    final l = switch (_aba) { 1 => _posts.where((x) => !x.video && x.midia != null).toList(), 2 => _posts.where((x) => x.video).toList(), 3 => _guardados, _ => _posts };
    final botao = widget.meu
        ? Botao('Editar perfil', icone: largo ? Ic.lapis : null, principal: false, altura: 44, aoTocar: () async {
            if (await abrir<bool>(context, EditarPerfil(p)) == true) _carregar();
          })
        : BotaoSeguir(id: p['id'] as String, usuario: widget.usuario, principal: true, aoMudar: (v) => setState(() => _seguidores += v ? 1 : -1));
    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        SizedBox(
          height: capa + foto * 0.5,
          child: Stack(children: [
            Positioned(left: 0, right: 0, top: 0, height: capa, child: Banner_(p['banner'] as String?)),
            Positioned(left: 12, right: 12, top: alto + 10, child: _botoes(context)),
            Positioned(
              left: m - 4,
              bottom: 0,
              child: Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: Cores.fundo, borderRadius: BorderRadius.circular(foto * 0.28 + 4)), child: Foto(widget.usuario, p['avatar'] as String?, tamanho: foto - 8)),
            ),
            Positioned(right: m, bottom: 0, child: botao),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(m, 14, m, 14),
          child: Entra(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nome.isEmpty ? '@${widget.usuario}' : nome, style: titulo(largo ? 32 : 25)),
              if (nome.isNotEmpty) Text('@${widget.usuario}', style: apagado),
              if (bio.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 620), child: Text(bio, style: const TextStyle(fontSize: 16, height: 1.45)))),
              const SizedBox(height: 12),
              Wrap(spacing: 20, runSpacing: 4, children: [numero(_posts.length, _posts.length == 1 ? 'post' : 'posts'), numero(_seguidores, _seguidores == 1 ? 'seguidor' : 'seguidores'), numero(_seguindo, 'seguindo')]),
            ]),
          ),
        ),
        Abas(abas, _aba, (n) {
          setState(() => _aba = n);
          if (n == 3) _abrirGuardados();
        }, margem: m),
        Padding(
          padding: EdgeInsets.fromLTRB(m, 18, m, 0),
          child: l == null
              ? const MuralVazio()
              : l.isNotEmpty
                  ? Mural(l)
                  : _aba == 3
                      ? const Vazio(titulo_: 'Nada guardado', texto: 'Toque em Guardar num post para o ver aqui. Só você vê esta lista.')
                      : widget.meu
                          ? Vazio(titulo_: _aba == 0 ? 'Você ainda não publicou' : 'Nada por aqui', texto: 'Mostre o que está criando.', acao: 'Publicar', aoTocar: () => novoPost(context))
                          : const Vazio(titulo_: 'Nada por aqui', texto: 'Esta pessoa ainda não publicou nada disto.'),
        ),
      ]),
    );
  }
}

class EditarPerfil extends StatefulWidget {
  const EditarPerfil(this.p, {super.key});
  final Map<String, dynamic> p;

  @override
  State<EditarPerfil> createState() => _EditarPerfilState();
}

class _EditarPerfilState extends State<EditarPerfil> {
  late final _nome = TextEditingController(text: widget.p['nome'] as String? ?? '');
  late final _bio = TextEditingController(text: widget.p['bio'] as String? ?? '');
  late String? _foto = widget.p['avatar'] as String?;
  late String? _banner = widget.p['banner'] as String?;
  bool _ocupado = false, _mudou = false;

  @override
  void dispose() {
    _nome.dispose();
    _bio.dispose();
    super.dispose();
  }

  String get _usuario => widget.p['usuario'] as String;

  Future<File?> _escolher(double w, double h) async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: w, maxHeight: h);
      return x == null ? null : File(x.path);
    } on Exception {
      if (mounted) aviso(context, 'Não deu para abrir esse arquivo.');
      return null;
    }
  }

  Future<void> _trocarFoto() async {
    final f = await _escolher(512, 512);
    if (f != null) await _guardarFoto(f);
  }

  /// O passaro na cor escolhida vira uma imagem, como qualquer outra foto.
  Future<void> _passaro(Color fundo) async {
    final g = ui.PictureRecorder();
    Passaro.pintar(Canvas(g), 384, fundo);
    final img = await g.endRecording().toImage(384, 384);
    final b = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('${(await getTemporaryDirectory()).path}/passaro.png');
    await f.writeAsBytes(b!.buffer.asUint8List());
    await _guardarFoto(f);
  }

  Future<void> _enviarBanner() async {
    final f = await _escolher(1600, 1600);
    if (f == null || !mounted) return;
    setState(() => _ocupado = true);
    await tentar(context, () async => _banner = await Nuvem.i.enviarMidia(f));
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _guardarFoto(File? f) async {
    if (!mounted) return;
    setState(() => _ocupado = true);
    await tentar(context, () async {
      _foto = await Nuvem.i.definirAvatar(f);
      _mudou = true;
      Posts.i.trocouFoto(_usuario, _foto);
    });
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _guardar() async {
    setState(() => _ocupado = true);
    final deu = await tentar(context, () => Nuvem.i.atualizarPerfil(_nome.text, _bio.text, _banner));
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (deu) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (saiu, _) {
          if (!saiu && !_ocupado) Navigator.of(context).pop(_mudou);
        },
        child: Pagina(
          nome: 'Editar perfil',
          largura: 620,
          acao: Botao('Guardar', aoTocar: _guardar, ocupado: _ocupado, altura: 42),
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 32), children: [
            SizedBox(
              height: 206,
              child: Stack(children: [
                Positioned(left: 0, right: 0, top: 0, height: 158, child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Banner_(_banner))),
                Positioned(right: 10, top: 10, child: TextButton.icon(style: TextButton.styleFrom(backgroundColor: Cores.vidro, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: _ocupado ? null : _enviarBanner, icon: const Icone(Ic.imagem, tamanho: 20, cor: Colors.white), label: const Text('Trocar banner'))),
                Positioned(left: 14, bottom: 0, child: Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: Cores.fundo, borderRadius: BorderRadius.circular(29)), child: Foto(_usuario, _foto, tamanho: 88))),
                Positioned(left: 122, bottom: 0, child: TextButton(onPressed: _ocupado ? null : _trocarFoto, child: const Text('Trocar foto'))),
              ]),
            ),
            _nomeDe('Banners prontos'),
            Row(children: [
              for (final (i, e) in Banner_.prontos.entries.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    selected: _banner == e.key,
                    child: Toque(
                      aoTocar: _ocupado ? null : () => setState(() => _banner = e.key),
                      nome: e.value,
                      child: Container(
                        height: 58,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
                        foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(width: 3, color: _banner == e.key ? Cores.menta : Colors.transparent)),
                        child: Banner_(e.key),
                      ),
                    ),
                  ),
                ),
              ],
            ]),
            _nomeDe('Ou use o pássaro'),
            Row(children: [
              for (final (i, c) in Passaro.fundos.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Toque(aoTocar: _ocupado ? null : () => _passaro(c), nome: 'Pássaro, cor ${i + 1}', child: ClipRRect(borderRadius: BorderRadius.circular(13), child: CustomPaint(size: const Size.square(46), painter: PintaPassaro(c)))),
              ],
            ]),
            _nomeDe('Nome'),
            TextField(controller: _nome, maxLength: 40, textCapitalization: TextCapitalization.words),
            const SizedBox(height: 2),
            _nomeDe('Sobre você', topo: 4),
            TextField(controller: _bio, maxLength: 280, minLines: 3, maxLines: 6, textCapitalization: TextCapitalization.sentences),
          ]),
        ),
      );

  Widget _nomeDe(String t, {double topo = 22}) => Padding(padding: EdgeInsets.fromLTRB(2, topo, 0, 9), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)));
}
