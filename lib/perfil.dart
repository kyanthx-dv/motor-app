import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cartoes.dart';
import 'casca.dart';
import 'conversas.dart';
import 'lingua.dart';
import 'marcas.dart';
import 'motor.dart';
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
  List<Jogo> _jogos = [], _favoritos = [];
  Doadores? _doadores;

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
      final favs = [for (final x in p['favoritos'] as List? ?? const []) if (RegExp(r'^[0-9a-f-]{36}$').hasMatch('$x')) '$x'];
      final ld = favs.isEmpty ? const <Jogo>[] : await Jogos.i.buscar('id=in.(${favs.join(',')})&publico=is.true&no_ar=is.true&retirado=is.false');
      if (!mounted) return;
      if (widget.meu) unawaited(Nuvem.i.fotoDaConta(p['avatar'] as String?));
      Nuvem.i.doadores(pessoa: id).then((d) {
        if (mounted) setState(() => _doadores = d);
      }, onError: (Object _) {});
      setState(() {
        _favoritos = [for (final x in favs) ...ld.where((j) => j.id == x)];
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
      BotaoIcone(Ic.compartilhar, tr('Partilhar o perfil'), sobreImagem: true, aoTocar: _partilhar),
      const SizedBox(width: 8),
      if (widget.meu)
        if (telaLarga(context)) const SizedBox.shrink() else BotaoIcone(Ic.pontos, tr('Menu'), sobreImagem: true, aoTocar: () => abrirMenu(context))
      else if (id != null)
        BotaoOpcoes(sobreImagem: true, [
          (Ic.bandeira, tr('Denunciar perfil'), () => denunciar(context, 'perfil', id, tr('este perfil')), false),
          (Ic.bloquear, _bloqueado ? tr('Desbloquear') : tr('Bloquear'), () => _bloquear(id), !_bloqueado),
        ]),
    ]);
  }

  Future<void> _partilhar() async {
    final abriu = await Motor.compartilhar(tr('Veja o perfil de @{0} na Veyra! Na app, toque em Buscar e escreva o ID {1}', [widget.usuario, _p?['numero'] ?? '']));
    if (!abriu && mounted) aviso(context, tr('Convite copiado. É só colar numa conversa.'));
  }

  Future<void> _abrirRede(MapEntry<String, String> e) async {
    if (!await launchUrl(Uri.parse('${redes[e.key]!.$2}${Uri.encodeComponent(e.value)}'), mode: LaunchMode.externalApplication) && mounted) aviso(context, tr('Não deu para abrir o navegador.'));
  }

  /// As redes sociais que a pessoa pos: abrem no navegador, sempre no endereco da propria rede.
  Widget _redes(Map<String, String> r) => Wrap(spacing: 9, runSpacing: 9, children: [
        for (final e in r.entries)
          Tooltip(
            message: redes[e.key]!.$1,
            child: Toque(
              aoTocar: () => _abrirRede(e),
              raio: 22,
              nome: tr('Abrir {0} de {1}', [redes[e.key]!.$1, e.value]),
              child: Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.cartao, shape: BoxShape.circle), child: Marca(e.key, tamanho: 21)),
            ),
          ),
      ]);

  Widget _tit(String t, {String? acao, VoidCallback? f}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SizedBox(height: 40, child: Row(children: [Expanded(child: Semantics(header: true, child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(20)))), if (acao != null) TextButton(onPressed: f, child: Text(acao))])),
      );

  /// O jogo escolhido, ou o mais jogado.
  Jogo? get _destaque {
    if (_jogos.isEmpty) return null;
    return _jogos.where((j) => j.id == _p?['destaque']).firstOrNull ?? _jogos.reduce((a, b) => b.jogadas > a.jogadas ? b : a);
  }

  Future<void> _escolherDestaques() async {
    if (await abrir<bool>(context, EscolherDestaques(_p?['destaque'] as String?, _favoritos)) == true) _carregar();
  }

  Widget _emDestaque(Jogo j, bool largo) => Toque(
        aoTocar: () => abrirJogo(context, j),
        raio: 18,
        sobe: true,
        nome: tr('Jogo {0}, de @{1}', [j.titulo, j.autor]),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: largo ? 260 : 172, child: CapaGrande(j, largura: 1100)),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 12, 15, 15),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(j.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(18)),
                    Text(j.jogadas == 1 ? tr('1 pessoa jogou') : tr('{0} jogaram', [curto(j.jogadas)]), style: TextStyle(fontSize: 14, color: Cores.texto2)),
                  ]),
                ),
                const SizedBox(width: 12),
                BotaoJogar(j, altura: 42),
              ]),
            ),
          ]),
        ),
      );

  Widget _fila(List<Jogo> l, double m) => SizedBox(
        height: 142 + 46 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 2),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: l.length,
          separatorBuilder: (_, __) => const SizedBox(width: 13),
          itemBuilder: (_, i) => SizedBox(width: 156, child: CartaoJogo(l[i], linha: l[i].autorId == _p?['id'] ? (l[i].jogadas == 1 ? tr('1 pessoa jogou') : tr('{0} jogaram', [curto(l[i].jogadas)])) : null)),
        ),
      );

  Widget _sobre(Map<String, dynamic> p, String bio, Map<String, String> r) {
    final desde = DateTime.tryParse('${p['criado_em']}')?.toLocal(), d = _doadores;
    Widget linha(String a, String b, {VoidCallback? f}) => Toque(
          aoTocar: f,
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Cores.linha))),
            child: Row(children: [Expanded(child: Text(a)), Text(b, style: forte)]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (bio.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 22), child: SelectableText(bio, style: const TextStyle(fontSize: 16, height: 1.5))),
      if (r.isNotEmpty) ...[
        _tit(tr('Redes')),
        for (final e in r.entries)
          Toque(
            aoTocar: () => _abrirRede(e),
            nome: tr('Abrir {0} de {1}', [redes[e.key]!.$1, e.value]),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Cores.linha))),
              child: Row(children: [
                Marca(e.key, tamanho: 23),
                const SizedBox(width: 14),
                Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(redes[e.key]!.$1, style: forte), Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))])),
                Icone(Ic.abrir, tamanho: 18, cor: Cores.texto2),
              ]),
            ),
          ),
        const SizedBox(height: 22),
      ],
      _tit(tr('Conta')),
      if (p['numero'] != null) linha(tr('ID'), '${p['numero']}', f: () => _copiarId(p)),
      if (desde != null) linha(tr('Na Veyra desde'), '${desde.month.toString().padLeft(2, '0')}/${desde.year}'),
      linha(tr('Jogos publicados'), '${_jogos.length}'),
      const SizedBox(height: 22),
      Toque(
        aoTocar: () => quemDoou(context, pessoa: p['id'] as String),
        raio: 16,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            const Pluma(tamanho: 30),
            const SizedBox(width: 13),
            Expanded(child: Text(tr('Quem doou'), style: forte)),
            if (d != null) for (final x in d.postos.take(3)) Padding(padding: const EdgeInsets.only(left: 4), child: Foto(x.nome, x.avatar, tamanho: 28)),
            const SizedBox(width: 8),
            Icone(Ic.seta, tamanho: 20, cor: Cores.texto2),
          ]),
        ),
      ),
    ]);
  }

  void _copiarId(Map<String, dynamic> p) {
    Clipboard.setData(ClipboardData(text: '${p['numero']}'));
    aviso(context, tr('ID {0} copiado.', [p['numero']]));
  }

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
    final m = largo ? 36.0 : 18.0, foto = largo ? 136.0 : 100.0, capa = largo ? 250.0 : 172.0 + alto;
    final jogaram = _jogos.fold<int>(0, (a, j) => a + j.jogadas), id = p['id'] as String;
    final numeros = Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        for (final (i, (n, t)) in [(jogaram, jogaram == 1 ? tr('jogou') : tr('jogaram')), (_seguidores, _seguidores == 1 ? tr('seguidor') : tr('seguidores')), (_seguindo, tr('seguindo'))].indexed) ...[
          if (i > 0) Container(width: 1, height: 38, color: Cores.linha),
          Expanded(child: Column(children: [Text(curto(n), maxLines: 1, style: titulo(20)), FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: TextStyle(fontSize: 13.5, color: Cores.texto2)))])),
        ],
      ]),
    );
    Widget quadrado(Widget x, String nome, VoidCallback f) => Tooltip(message: nome, child: Toque(aoTocar: f, nome: nome, child: Container(width: 52, height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(12)), child: x)));
    Widget ocupa(Widget x) => largo ? x : Expanded(child: x);
    final botoes = Row(mainAxisSize: largo ? MainAxisSize.min : MainAxisSize.max, children: [
      if (widget.meu) ...[
        ocupa(Botao(tr('Editar perfil'), icone: Ic.lapis, principal: false, altura: 48, aoTocar: () async {
          if (await abrir<bool>(context, EditarPerfil(p)) == true) _carregar();
        })),
        const SizedBox(width: 10),
        ocupa(Botao(tr('Destaques'), icone: Ic.estrela, principal: false, altura: 48, aoTocar: _escolherDestaques)),
      ] else if (_bloqueado)
        ocupa(Botao(tr('Desbloquear'), principal: false, altura: 48, aoTocar: () => _bloquear(id)))
      else ...[
        ocupa(BotaoSeguir(id: id, usuario: widget.usuario, principal: true, altura: 48, aoMudar: (v) => setState(() => _seguidores += v ? 1 : -1))),
        const SizedBox(width: 10),
        quadrado(const Icone(Ic.conversa), tr('Mandar mensagem'), () => abrirConversa(context, id, widget.usuario)),
        const SizedBox(width: 10),
        quadrado(const Pluma(tamanho: 26), tr('Doar'), () => doar(context, pessoaId: id, usuario: widget.usuario)),
      ],
    ]);
    final identidade = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(nome.isEmpty ? '@${widget.usuario}' : nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: titulo(largo ? 34 : 26)),
      Wrap(spacing: 9, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (nome.isNotEmpty) Text('@${widget.usuario}', maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
        if (p['numero'] != null) Toque(aoTocar: () => _copiarId(p), nome: tr('Copiar o ID {0}', [p['numero']]), child: Text(tr('ID {0}', [p['numero']]), style: TextStyle(fontSize: 13, color: Cores.texto2))),
      ]),
    ]);
    final desenhos = Desenhos.i.lista.length;
    final apresentacao = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (bio.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(bio, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.45))),
      if (asRedes.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: _redes(asRedes)),
      numeros,
    ]);
    final atalhos = widget.meu && largo
        ? Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(children: [
              Row(children: [
                _atalho(Ic.guardar, tr('Guardados'), _guardados == null ? tr('Só você vê') : (_guardados == 1 ? tr('1 guardado') : tr('{0} guardados', [_guardados])), () async {
                  await abrir<void>(context, const Guardados());
                  _contarGuardados();
                }),
              ]),
              if (!widget.solto) ...[const SizedBox(height: 12), Row(children: [_atalho(Ic.lapis, tr('Desenhos'), desenhos == 1 ? tr('1 desenho') : tr('{0} desenhos', [desenhos]), () => Casca.irPara(context, Casca.criar))])],
            ]),
          )
        : const SizedBox.shrink();
    final jogaMuito = _favoritos.isEmpty ? const SizedBox.shrink() : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const SizedBox(height: 20), _tit(tr('Joga muito'), acao: widget.meu ? tr('Trocar') : null, f: _escolherDestaques), _fila(_favoritos, m)]);
    final d = _destaque, outros = [for (final j in _jogos) if (j != d) j];
    final vazio = widget.meu
        ? Vazio(titulo_: _aba <= 1 ? tr('Você ainda não publicou') : tr('Nada por aqui'), texto: tr('Mostre o que está criando.'), acao: _aba <= 1 ? tr('Publicar um jogo') : tr('Publicar'), aoTocar: () => _aba <= 1 ? meusJogos(context) : novoPost(context))
        : Vazio(titulo_: tr('Nada por aqui'), texto: tr('Esta pessoa ainda não publicou nada disto.'));
    final conteudo = _bloqueado
        ? Vazio(titulo_: tr('Você bloqueou esta pessoa'), texto: tr('O que ela publica não aparece para você.'))
        : switch (_aba) {
            1 => _jogos.isEmpty ? vazio : GradeJogos(_jogos),
            2 => _posts.isEmpty ? vazio : Mural(_posts),
            3 => _sobre(p, bio, asRedes),
            _ => d == null && _posts.isEmpty && _favoritos.isEmpty
                ? vazio
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (d != null) ...[_tit(tr('Em destaque'), acao: widget.meu ? tr('Trocar') : null, f: _escolherDestaques), _emDestaque(d, largo)],
                    if (outros.isNotEmpty) ...[const SizedBox(height: 20), _tit(tr('Jogos')), _fila(outros, m)],
                    if (!largo) jogaMuito,
                    if (_posts.isNotEmpty) ...[const SizedBox(height: 20), _tit(tr('Posts')), Mural(_posts.take(6).toList())],
                  ]),
          };
    final abas = Abas([tr('Início'), tr('Jogos'), tr('Posts'), tr('Sobre')], _aba, (n) => setState(() => _aba = n), margem: largo ? 0 : m);
    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        Stack(children: [
          SizedBox(
            height: capa,
            child: Stack(fit: StackFit.expand, children: [
              Banner_(p['banner'] as String?),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Color(0x00060B18), Color(0x99060B18)]))),
              Positioned(left: 12, right: 12, top: alto + 10, child: _botoes(context)),
            ]),
          ),
          // A foto sai da capa e o nome fica por baixo dela, sempre sobre o fundo da app.
          Padding(
            padding: EdgeInsets.fromLTRB(m, capa - foto * 0.52, m, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: Cores.fundo, shape: BoxShape.circle), child: Foto(widget.usuario, p['avatar'] as String?, tamanho: foto - 8)),
              SizedBox(width: largo ? 20 : 13),
              Expanded(child: Padding(padding: EdgeInsets.only(top: foto * 0.52 + 6), child: identidade)),
              if (largo) Padding(padding: const EdgeInsets.only(left: 20, bottom: 4), child: botoes),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        if (largo)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: m),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 312, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [apresentacao, atalhos, jogaMuito])),
              const SizedBox(width: 34),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [abas, const SizedBox(height: 16), conteudo])),
            ]),
          )
        else ...[
          Padding(padding: EdgeInsets.fromLTRB(m, 0, m, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [apresentacao, const SizedBox(height: 14), botoes])),
          abas,
          Padding(padding: EdgeInsets.fromLTRB(m, 14, m, 0), child: conteudo),
        ],
      ]),
    );
  }
}

/// O jogo grande do perfil e ate tres de que gosto.
class EscolherDestaques extends StatefulWidget {
  const EscolherDestaques(this.destaque, this.favoritos, {super.key});
  final String? destaque;
  final List<Jogo> favoritos;

  @override
  State<EscolherDestaques> createState() => _EscolherDestaquesState();
}

class _EscolherDestaquesState extends State<EscolherDestaques> {
  Jogo? _jogo;
  late final _favoritos = [...widget.favoritos];
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    if (widget.destaque case final id?) {
      Jogos.i.porId(id).then((j) {
        if (mounted) setState(() => _jogo ??= j);
      }, onError: (Object _) {});
    }
  }

  Future<void> _guardar() async {
    setState(() => _ocupado = true);
    final deu = await tentar(context, () => Nuvem.i.mudarDestaques(_jogo?.id, [for (final j in _favoritos) j.id]));
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (deu) Navigator.of(context).pop(true);
  }

  Widget _linha(Jogo j, VoidCallback tirar) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(11), child: SizedBox(width: 104, height: 64, child: CapaPost(j, largura: 320, sinal: 22))),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(j.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte), Text('@${j.autor}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))])),
          BotaoIcone(Ic.fechar, tr('Tirar {0}', [j.titulo]), cor: Cores.texto2, aoTocar: tirar),
        ]),
      );

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Destaques'),
        largura: 620,
        acao: Botao(tr('Guardar'), altura: 42, ocupado: _ocupado, aoTocar: _guardar),
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 32), children: [
          Text(tr('Em destaque'), style: titulo(20)),
          Text(tr('O jogo grande no topo do seu perfil. Sem escolha, fica o mais jogado.'), style: apagado),
          const SizedBox(height: 10),
          if (_jogo case final j?) _linha(j, () => setState(() => _jogo = null)),
          Botao(_jogo == null ? tr('Escolher um jogo seu') : tr('Trocar'), principal: false, aoTocar: () async {
            final j = await folha<Jogo>(context, tr('Escolher um jogo seu'), (_) => const EscolherJogo(soMeus: true));
            if (j != null && mounted) setState(() => _jogo = j);
          }),
          const SizedBox(height: 30),
          Text(tr('Joga muito'), style: titulo(20)),
          Text(tr('Até 3 jogos de que você gosta, seus ou de outras pessoas.'), style: apagado),
          const SizedBox(height: 10),
          for (final j in _favoritos) _linha(j, () => setState(() => _favoritos.remove(j))),
          if (_favoritos.length < 3)
            Botao(tr('Juntar um jogo'), icone: Ic.mais, principal: false, aoTocar: () async {
              final j = await folha<Jogo>(context, tr('Juntar um jogo'), (_) => const EscolherJogo());
              if (j == null || !mounted) return;
              if (!j.publico) return aviso(context, tr('Só jogos públicos podem aparecer no perfil.'));
              if (!_favoritos.any((x) => x.id == j.id)) setState(() => _favoritos.add(j));
            }),
        ]),
      );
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
