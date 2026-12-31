import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cartoes.dart';
import 'casca.dart';
import 'lingua.dart';
import 'menu_app.dart';
import 'desenhos.dart';
import 'icones.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'novo_post.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'plumas.dart';
import 'posts.dart';
import 'publicar.dart';
import 'privacidade.dart';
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
                Vazio(titulo_: tr('Você está sem conta'), texto: tr('Entre para ter um perfil, publicar, comentar e seguir pessoas.'), acao: tr('Entrar ou criar conta'), aoTocar: () => entrarNaConta(context)),
                if (!telaLarga(context)) Positioned(right: 8, top: MediaQuery.paddingOf(context).top + 8, child: BotaoIcone(Ic.pontos, tr('Menu'), aoTocar: () => abrirMenu(context))),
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
  int? _guardados;
  bool _bloqueado = false;
  int _aba = 0;
  int _seguidores = 0, _seguindo = 0;
  bool _carregando = true;
  String? _erro;
  List<Post>? _visto;
  List<Jogo> _jogos = [];

  @override
  void initState() {
    super.initState();
    _carregar();
    _contarGuardados();
    if (widget.meu) {
      Desenhos.i.addListener(_redesenhar);
      Desenhos.i.carregar();
    }
    Posts.i.addListener(_mudou);
  }

  @override
  void dispose() {
    Posts.i.removeListener(_mudou);
    Desenhos.i.removeListener(_redesenhar);
    super.dispose();
  }

  void _redesenhar() => setState(() {});

  Future<void> _contarGuardados() async {
    if (!widget.meu) return;
    try {
      final (a, b) = await (Nuvem.i.guardados(), Nuvem.i.guardados('jogo')).wait;
      final n = a.length + b.length;
      if (mounted) setState(() => _guardados = n);
    } catch (_) {
      // sem internet fica sem o numero
    }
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
      if (p == null) throw ErroNuvem(tr('Este perfil não existe mais.'));
      final id = p['id'] as String;
      final ((a, b), l, bloq, jogos) = await (Nuvem.i.contarSeguidores(id), Posts.i.buscar('autor=eq.$id'), widget.meu ? Future.value(const <Map<String, dynamic>>[]) : Nuvem.i.bloqueados(), Jogos.i.buscar('autor=eq.$id&publico=is.true&no_ar=is.true&retirado=is.false')).wait;
      if (!mounted) return;
      setState(() {
        _p = p;
        _seguidores = a;
        _seguindo = b;
        _bloqueado = bloq.any((x) => x['id'] == id);
        _posts = l;
        _jogos = jogos;
        _erro = null;
        _carregando = false;
      });
      if (Posts.i.fotos[widget.usuario] != p['avatar'] || !Posts.i.fotos.containsKey(widget.usuario)) Posts.i.trocouFoto(widget.usuario, p['avatar'] as String?);
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?, AsyncError?, AsyncError?)> catch (e) {
      final x = (e.errors.$1 ?? e.errors.$2 ?? e.errors.$3 ?? e.errors.$4)?.error;
      _falhar(x is ErroNuvem ? x.msg : tr('Algo deu errado.'));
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

  Future<void> _bloquear(String id) async {
    if (_bloqueado) {
      if (await tentar(context, () => Nuvem.i.bloquear(id, false))) _carregar();
      Posts.i.carregar();
    } else if (await bloquearPessoa(context, id, widget.usuario)) {
      _carregar();
    }
  }

  Widget _botoes(BuildContext context) {
    final id = _p?['id'] as String?;
    return Row(children: [
      if (widget.solto) BotaoIcone(Ic.voltar, tr('Voltar'), sobreImagem: true, aoTocar: () => Navigator.of(context).maybePop()),
      const Spacer(),
      if (widget.meu)
        if (telaLarga(context)) const SizedBox.shrink() else BotaoIcone(Ic.pontos, tr('Menu'), sobreImagem: true, aoTocar: () => abrirMenu(context))
      else if (id != null)
        BotaoOpcoes(sobreImagem: true, [
          (Ic.podio, tr('Quem doou'), () => quemDoou(context, pessoa: id), false),
          (Ic.bandeira, tr('Denunciar perfil'), () => denunciar(context, 'perfil', id, tr('este perfil')), false),
          (Ic.bloquear, _bloqueado ? tr('Desbloquear') : tr('Bloquear'), () => _bloquear(id), !_bloqueado),
        ]),
    ]);
  }

  /// As redes sociais que a pessoa pos: abrem no navegador, sempre no endereco da propria rede.
  Widget _redes(Map<String, String> r) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in r.entries)
          Toque(
            aoTocar: () async {
              if (!await launchUrl(Uri.parse('${redes[e.key]!.$2}${Uri.encodeComponent(e.value)}'), mode: LaunchMode.externalApplication) && mounted) aviso(context, tr('Não deu para abrir o navegador.'));
            },
            nome: tr('Abrir {0} de {1}', [redes[e.key]!.$1, e.value]),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(redes[e.key]!.$1, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                const SizedBox(width: 7),
                ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))),
                const SizedBox(width: 6),
                Icone(Ic.abrir, tamanho: 16, cor: Cores.texto2),
              ]),
            ),
          ),
      ]);

  Widget _atalho(String icone, String nome, String texto, VoidCallback f) => Expanded(
        child: Toque(
          aoTocar: f,
          raio: 16,
          nome: '$nome, $texto',
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Icone(icone, cor: Cores.menta),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte), Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))])),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.paddingOf(context).top;
    if (_carregando || (_erro != null && _p == null)) {
      return Stack(children: [
        Center(child: _carregando ? const Carregando() : Falhou(_erro!, deNovo: _deNovo)),
        if (widget.solto) Positioned(left: 12, top: alto + 10, child: BotaoIcone(Ic.voltar, tr('Voltar'), aoTocar: () => Navigator.of(context).maybePop())),
      ]);
    }
    final largo = telaLarga(context);
    final p = _p!;
    final nome = (p['nome'] as String?)?.trim() ?? '', bio = (p['bio'] as String?)?.trim() ?? '';
    final asRedes = redesDe(p);
    Widget numero(int n, String t) => Padding(
          padding: const EdgeInsets.only(right: 30),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(curto(n), style: titulo(21)), Text(t, style: TextStyle(fontSize: 14, color: Cores.texto2))]),
        );
    final m = largo ? 36.0 : 18.0, foto = largo ? 128.0 : 96.0, capa = largo ? 280.0 : 226.0 + alto;
    final l = switch (_aba) { 1 => const <Post>[], 2 => _posts.where((x) => !x.video && x.midia != null).toList(), 3 => _posts.where((x) => x.video).toList(), _ => _posts };
    final botao = widget.meu
        ? Botao(tr('Editar perfil'), icone: Ic.lapis, principal: false, altura: 48, aoTocar: () async {
            if (await abrir<bool>(context, EditarPerfil(p)) == true) _carregar();
          })
        : _bloqueado
            ? Botao(tr('Desbloquear'), principal: false, altura: 48, aoTocar: () => _bloquear(p['id'] as String))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(flex: largo ? 0 : 1, fit: largo ? FlexFit.loose : FlexFit.tight, child: BotaoSeguir(id: p['id'] as String, usuario: widget.usuario, principal: true, altura: 48, aoMudar: (v) => setState(() => _seguidores += v ? 1 : -1))),
                const SizedBox(width: 12),
                Botao(tr('Doar'), principal: false, altura: 48, enfeite: const Pluma(), aoTocar: () => doar(context, pessoaId: p['id'] as String, usuario: widget.usuario)),
              ]);
    final numeros = Row(mainAxisSize: MainAxisSize.min, children: [numero(_posts.length, _posts.length == 1 ? tr('post') : tr('posts')), numero(_seguidores, _seguidores == 1 ? tr('seguidor') : tr('seguidores')), numero(_seguindo, tr('seguindo'))]);
    final desenhos = Desenhos.i.lista.length;
    const branco = [Shadow(color: Color(0xAA060B18), blurRadius: 12, offset: Offset(0, 1))];
    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        SizedBox(
          height: capa,
          child: Stack(fit: StackFit.expand, children: [
            Banner_(p['banner'] as String?),
            // Qualquer banner escurece em baixo, para o nome se ler sempre.
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Color(0x00060B18), Color(0xB3060B18)]))),
            Positioned(left: 12, right: 12, top: alto + 10, child: _botoes(context)),
            Positioned(
              left: m,
              right: m,
              bottom: largo ? 34 : 32,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Container(padding: const EdgeInsets.all(4), decoration: const BoxDecoration(color: Color(0xFFF1F4F9), shape: BoxShape.circle), child: Foto(widget.usuario, p['avatar'] as String?, tamanho: foto - 8)),
                SizedBox(width: largo ? 20 : 13),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(nome.isEmpty ? '@${widget.usuario}' : nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: titulo(largo ? 34 : 27).copyWith(color: Colors.white, shadows: branco)),
                    if (nome.isNotEmpty) Text('@${widget.usuario}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, shadows: branco)),
                    const SizedBox(height: 6),
                  ]),
                ),
                if (largo) botao,
              ]),
            ),
            Positioned(left: 0, right: 0, bottom: -1, height: 21, child: DecoratedBox(decoration: BoxDecoration(color: Cores.fundo, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))))),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(m, 0, m, 12),
          child: Entra(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (bio.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 620), child: Text(bio, style: const TextStyle(fontSize: 16, height: 1.45)))),
              if (asRedes.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 16), child: _redes(asRedes)),
              // Com a letra muito grande os tres numeros encolhem em vez de sair da tela.
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: numeros),
              const SizedBox(height: 16),
              if (!largo) ...[SizedBox(width: double.infinity, child: botao), const SizedBox(height: 12)],
              // No celular isto esta no menu dos tres pontinhos.
              if (widget.meu && telaLarga(context))
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Row(children: [
                    _atalho(Ic.guardar, tr('Guardados'), _guardados == null ? tr('Só você vê') : (_guardados == 1 ? tr('1 guardado') : tr('{0} guardados', [_guardados])), () async {
                      await abrir<void>(context, const Guardados());
                      _contarGuardados();
                    }),
                    if (!widget.solto) ...[const SizedBox(width: 12), _atalho(Ic.lapis, tr('Desenhos'), desenhos == 1 ? tr('1 desenho') : tr('{0} desenhos', [desenhos]), () => Casca.irPara(context, Casca.criar))],
                  ]),
                ),
            ]),
          ),
        ),
        Abas([tr('Tudo'), tr('Jogos'), tr('Imagens'), tr('Vídeos')], _aba, (n) => setState(() => _aba = n), margem: m),
        Padding(
          padding: EdgeInsets.fromLTRB(m, 18, m, 0),
          child: _bloqueado
              ? Vazio(titulo_: tr('Você bloqueou esta pessoa'), texto: tr('O que ela publica não aparece para você.'))
              : _aba <= 1 && _jogos.isNotEmpty
                  ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      GradeJogos(_jogos),
                      if (l.isNotEmpty) ...[const SizedBox(height: 26), Text(tr('Posts'), style: titulo(20)), const SizedBox(height: 12), Mural(l)],
                    ])
              : l.isNotEmpty
                  ? Mural(l)
                  : widget.meu
                      ? Vazio(titulo_: _aba == 0 ? tr('Você ainda não publicou') : tr('Nada por aqui'), texto: tr('Mostre o que está criando.'), acao: _aba == 1 ? tr('Publicar um jogo') : tr('Publicar'), aoTocar: () => _aba == 1 ? meusJogos(context) : novoPost(context))
                      : Vazio(titulo_: tr('Nada por aqui'), texto: tr('Esta pessoa ainda não publicou nada disto.')),
        ),
      ]),
    );
  }
}

/// So as redes que a app conhece e com um nome que serve.
Map<String, String> redesDe(Map<String, dynamic> p) {
  final r = p['redes'];
  return {
    for (final k in redes.keys)
      if (r is Map && r[k] is String && nomeNaRede(k, r[k] as String) == r[k]) k: r[k] as String,
  };
}

class Guardados extends StatefulWidget {
  const Guardados({super.key});

  @override
  State<Guardados> createState() => _GuardadosState();
}

class _GuardadosState extends State<Guardados> {
  List<Post>? _l;
  List<Jogo> _jogos = [];
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    setState(() => _erro = null);
    try {
      final j = await Jogos.i.guardados(), l = await Posts.i.guardados();
      if (mounted) setState(() {
          _l = l;
          _jogos = j;
        });
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Guardados'),
        largura: 1100,
        child: _erro != null
            ? Falhou(_erro!, deNovo: _ler)
            : _l != null && _l!.isEmpty && _jogos.isEmpty
                ? Vazio(titulo_: tr('Nada guardado'), texto: tr('Toque em Guardar num post ou num jogo para o ver aqui. Só você vê esta lista.'))
                : ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 32), children: [if (_jogos.isNotEmpty) ...[Text(tr('Jogos'), style: titulo(20)), const SizedBox(height: 12), GradeJogos(_jogos), const SizedBox(height: 28), if (_l!.isNotEmpty) ...[Text(tr('Posts'), style: titulo(20)), const SizedBox(height: 12)]], _l == null ? const MuralVazio() : Mural(_l!)]),
      );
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
  late final _redes = {for (final k in redes.keys) k: TextEditingController(text: redesDe(widget.p)[k] ?? '')};
  bool _ocupado = false, _mudou = false;

  @override
  void dispose() {
    _nome.dispose();
    _bio.dispose();
    for (final c in _redes.values) {
      c.dispose();
    }
    super.dispose();
  }

  String get _usuario => widget.p['usuario'] as String;

  Future<File?> _escolher(double w, double h) async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: w, maxHeight: h);
      return x == null ? null : File(x.path);
    } on Exception {
      if (mounted) aviso(context, tr('Não deu para abrir esse arquivo.'));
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

  Future<void> _guardarFoto(File f) async {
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
    final r = <String, String>{};
    for (final e in _redes.entries) {
      if (e.value.text.trim().isEmpty) continue;
      final n = nomeNaRede(e.key, e.value.text);
      if (n == null) return aviso(context, tr('{0}: escreva só o seu nome, como @kyan.', [redes[e.key]!.$1]));
      r[e.key] = n;
    }
    setState(() => _ocupado = true);
    final deu = await tentar(context, () => Nuvem.i.atualizarPerfil(_nome.text, _bio.text, _banner, r));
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
          nome: tr('Editar perfil'),
          largura: 620,
          acao: Botao(tr('Guardar'), aoTocar: _guardar, ocupado: _ocupado, altura: 42),
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 32), children: [
            SizedBox(
              height: 206,
              child: Stack(children: [
                Positioned(left: 0, right: 0, top: 0, height: 158, child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Banner_(_banner))),
                Positioned(right: 10, top: 10, child: TextButton.icon(style: TextButton.styleFrom(backgroundColor: Cores.vidro, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: _ocupado ? null : _enviarBanner, icon: const Icone(Ic.imagem, tamanho: 20, cor: Colors.white), label: Text(tr('Trocar banner')))),
                Positioned(left: 14, bottom: 0, child: Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: Cores.fundo, shape: BoxShape.circle), child: Foto(_usuario, _foto, tamanho: 88))),
                Positioned(left: 122, bottom: 0, child: TextButton(onPressed: _ocupado ? null : _trocarFoto, child: Text(tr('Trocar foto')))),
              ]),
            ),
            _nomeDe(tr('Banners prontos')),
            Row(children: [
              for (final (i, e) in Banner_.prontos.entries.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    selected: _banner == e.key,
                    child: Toque(
                      aoTocar: _ocupado ? null : () => setState(() => _banner = e.key),
                      nome: tr(e.value),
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
            _nomeDe(tr('Ou use o pássaro')),
            Row(children: [
              for (final (i, c) in Passaro.fundos.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Toque(aoTocar: _ocupado ? null : () => _passaro(c), nome: tr('Pássaro, cor {0}', [i + 1]), child: ClipOval(child: CustomPaint(size: const Size.square(46), painter: PintaPassaro(c)))),
              ],
            ]),
            _nomeDe(tr('Nome')),
            TextField(controller: _nome, maxLength: 40, textCapitalization: TextCapitalization.words),
            const SizedBox(height: 2),
            _nomeDe(tr('Sobre você'), topo: 4),
            TextField(controller: _bio, maxLength: 280, minLines: 3, maxLines: 6, textCapitalization: TextCapitalization.sentences),
            _nomeDe(tr('Redes sociais'), topo: 4),
            Text(tr('Só o nome. Quem tocar vai direto para a rede.'), style: apagado),
            const SizedBox(height: 12),
            for (final k in redes.keys)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: _redes[k],
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(hintText: tr('@nome'), prefixIcon: Padding(padding: const EdgeInsets.only(left: 16, right: 8), child: SizedBox(width: 82, child: Align(widthFactor: 1, alignment: Alignment.centerLeft, child: Text(redes[k]!.$1, style: const TextStyle(fontWeight: FontWeight.w700)))))),
                ),
              ),
          ]),
        ),
      );

  Widget _nomeDe(String t, {double topo = 22}) => Padding(padding: EdgeInsets.fromLTRB(2, topo, 0, 9), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)));
}
