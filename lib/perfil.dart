import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'cartoes.dart';
import 'entrar.dart';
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
            : Vazio(icone: Icons.person_outline_rounded, titulo_: 'Você está sem conta', texto: 'Entre para ter um perfil, publicar, comentar e seguir pessoas.', acao: 'Entrar ou criar conta', aoTocar: () => abrir<void>(context, const Entrar())),
      );
}

class PerfilTela extends StatelessWidget {
  const PerfilTela(this.usuario, {super.key});
  final String usuario;

  @override
  Widget build(BuildContext context) => Pagina(nome: '@$usuario', largura: 980, child: _Corpo(usuario, meu: usuario == Nuvem.i.usuario));
}

class _Corpo extends StatefulWidget {
  const _Corpo(this.usuario, {super.key, required this.meu});
  final String usuario;
  final bool meu;

  @override
  State<_Corpo> createState() => _CorpoState();
}

class _CorpoState extends State<_Corpo> {
  Map<String, dynamic>? _p;
  List<Post> _posts = [];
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
      final (a, b) = await Nuvem.i.contarSeguidores(id);
      final l = await Posts.i.buscar('autor=eq.$id');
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
    } on ErroNuvem catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.msg;
          _carregando = false;
        });
      }
    }
  }

  void _deNovo() {
    setState(() => _carregando = true);
    _carregar();
  }

  Future<void> _sair() async {
    await Nuvem.i.sair();
    Posts.i.limpar();
    if (mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const Entrar()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) return const Center(child: Carregando());
    if (_erro != null && _p == null) return Center(child: Falhou(_erro!, deNovo: _deNovo));
    final largo = telaLarga(context);
    final p = _p!;
    final nome = (p['nome'] as String?)?.trim() ?? '', bio = (p['bio'] as String?)?.trim() ?? '';
    Widget numero(int n, String t) => Text.rich(TextSpan(text: curto(n), style: forte.copyWith(fontSize: 17), children: [TextSpan(text: ' $t', style: const TextStyle(fontWeight: FontWeight.w400, fontSize: 15, color: Cores.texto2))]));
    final margem = largo && widget.meu ? 40.0 : 16.0;
    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView(padding: EdgeInsets.fromLTRB(margem, largo ? 24 : 12, margem, 40), children: [
        if (widget.meu && !largo) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text('Perfil', style: titulo(25))),
        Entra(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Foto(widget.usuario, p['avatar'] as String?, tamanho: largo ? 116 : 84),
            SizedBox(width: largo ? 24 : 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(nome.isEmpty ? '@${widget.usuario}' : nome, style: titulo(largo ? 30 : 23)),
                if (nome.isNotEmpty) Text('@${widget.usuario}', style: apagado),
                const SizedBox(height: 8),
                Wrap(spacing: 20, runSpacing: 4, children: [numero(_posts.length, _posts.length == 1 ? 'post' : 'posts'), numero(_seguidores, _seguidores == 1 ? 'seguidor' : 'seguidores'), numero(_seguindo, 'seguindo')]),
              ]),
            ),
          ]),
        ),
        if (bio.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text(bio, style: const TextStyle(fontSize: 16, height: 1.45))),
        const SizedBox(height: 18),
        Entra(
          ordem: 1,
          child: Align(
            alignment: Alignment.centerLeft,
            child: widget.meu
                ? Wrap(spacing: 12, runSpacing: 10, children: [
                    Botao('Editar perfil', icone: Icons.edit_outlined, principal: false, altura: 46, aoTocar: () async {
                      if (await abrir<bool>(context, EditarPerfil(p)) == true) _carregar();
                    }),
                    Botao('Sair da conta', icone: Icons.logout_rounded, principal: false, altura: 46, aoTocar: _sair),
                  ])
                : BotaoSeguir(id: p['id'] as String, usuario: widget.usuario, aoMudar: (v) => setState(() => _seguidores += v ? 1 : -1)),
          ),
        ),
        const SizedBox(height: 28),
        Text('Posts', style: titulo(20)),
        const SizedBox(height: 12),
        if (_posts.isEmpty)
          widget.meu
              ? Vazio(icone: Icons.edit_note_rounded, titulo_: 'Você ainda não publicou', texto: 'Conte o que está criando.', acao: 'Novo post', aoTocar: () => abrir<void>(context, const NovoPost()))
              : const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Text('Ainda não publicou nada.', style: apagado))
        else
          GradePosts(_posts),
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
  bool _ocupado = false, _mudou = false;

  @override
  void dispose() {
    _nome.dispose();
    _bio.dispose();
    super.dispose();
  }

  String get _usuario => widget.p['usuario'] as String;

  Future<void> _trocarFoto() async {
    File? f;
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512, maxHeight: 512);
      if (x != null) f = File(x.path);
    } on Exception {
      if (mounted) aviso(context, 'Não deu para abrir esse arquivo.');
    }
    if (f != null) await _guardarFoto(f);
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
    final deu = await tentar(context, () => Nuvem.i.atualizarPerfil(_nome.text, _bio.text));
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
          largura: 560,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
            Row(children: [
              Foto(_usuario, _foto, tamanho: 92),
              const SizedBox(width: 18),
              Expanded(
                child: Wrap(spacing: 10, runSpacing: 8, children: [
                  Botao('Trocar foto', principal: false, altura: 44, aoTocar: _ocupado ? null : _trocarFoto),
                  if (_foto != null) TextButton(onPressed: _ocupado ? null : () => _guardarFoto(null), child: const Text('Tirar')),
                ]),
              ),
            ]),
            const SizedBox(height: 24),
            const Text('Nome', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _nome, maxLength: 40, textCapitalization: TextCapitalization.words),
            const SizedBox(height: 8),
            const Text('Sobre você', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _bio, maxLength: 280, minLines: 3, maxLines: 6, textCapitalization: TextCapitalization.sentences),
            const SizedBox(height: 14),
            Botao('Guardar', aoTocar: _guardar, ocupado: _ocupado, altura: 54),
          ]),
        ),
      );
}
