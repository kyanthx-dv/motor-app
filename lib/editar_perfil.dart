import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'cartoes.dart';
import 'conversas.dart';
import 'criar.dart';
import 'desenhos.dart';
import 'icones.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'marcas.dart';
import 'ninho.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'perfil.dart';
import 'posts.dart';
import 'regras.dart';
import 'tema.dart';

/// Editar o perfil. Nada muda para os outros antes de Guardar; no PC ve-se ao lado como fica.
class EditarPerfil extends StatefulWidget {
  const EditarPerfil(this.p, {super.key, this.destaque, this.favoritos = const []});
  final Map<String, dynamic> p;
  final Jogo? destaque;
  final List<Jogo> favoritos;

  @override
  State<EditarPerfil> createState() => _EditarPerfilState();
}

class _EditarPerfilState extends State<EditarPerfil> {
  late final _nome = TextEditingController(text: widget.p['nome'] as String? ?? '')..addListener(_escreveu);
  late final _bio = TextEditingController(text: widget.p['bio'] as String? ?? '')..addListener(_escreveu);
  late String? _foto = widget.p['avatar'] as String?;
  late String? _capa = widget.p['banner'] as String?;

  /// Escolhidas e ainda por enviar.
  File? _novaFoto, _novaCapa;
  late final _antes = redesDe(widget.p);

  /// So as que a pessoa usa, pela ordem em que as juntou.
  late final _redes = {for (final e in _antes.entries) e.key: _campoDaRede(e.value)};
  final _focos = <String, FocusNode>{};
  late Jogo? _destaque = widget.destaque;
  late List<Jogo> _favoritos = widget.favoritos;
  bool _ocupado = false;

  String get _usuario => widget.p['usuario'] as String;
  TextEditingController _campoDaRede(String t) => TextEditingController(text: t)..addListener(_escreveu);
  void _escreveu() => setState(() {});

  Map<String, String> get _escritas => {for (final e in _redes.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()};

  bool get _mudou {
    final r = _escritas;
    return _novaFoto != null || _novaCapa != null || _capa != widget.p['banner'] || _nome.text.trim() != (widget.p['nome'] as String? ?? '').trim() || _bio.text.trim() != (widget.p['bio'] as String? ?? '').trim() || r.length != _antes.length || r.entries.any((e) => _antes[e.key] != e.value);
  }

  @override
  void dispose() {
    for (final c in [_nome, _bio, ..._redes.values]) {
      c.dispose();
    }
    for (final f in _focos.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<File?> _daGaleria(double lado) async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: lado, maxHeight: lado);
      return x == null ? null : File(x.path);
    } on Exception {
      if (mounted) aviso(context, tr('Não deu para abrir esse arquivo.'));
      return null;
    }
  }

  Future<void> _fotoDaGaleria() async {
    final f = await _daGaleria(512);
    if (f != null && mounted) setState(() => _novaFoto = f);
  }

  Future<void> _fotoDeDesenho() async {
    final d = await abrir<Desenho>(context, const MeusDesenhos(escolher: true));
    if (d == null || !mounted) return;
    try {
      final f = await fotoDoDesenho(await Desenhos.i.abrir(d.id));
      if (mounted) setState(() => _novaFoto = f);
    } on Exception {
      if (mounted) aviso(context, tr('Não deu para abrir este desenho.'));
    }
  }

  Future<void> _capaDaGaleria() async {
    final f = await _daGaleria(1600);
    if (f != null && mounted) setState(() => _novaCapa = f);
  }

  Future<void> _capaDeJogo() async {
    final j = await folha<Jogo>(context, tr('Capa de um jogo'), (_) => const EscolherJogo(soMeus: true));
    if (j?.midia == null || !mounted) return;
    _porCapa(j!.midia!);
  }

  void _porCapa(String c) => setState(() => (_capa = c, _novaCapa = null));

  Future<void> _folhaDaFoto() async {
    final f = await folha<VoidCallback>(context, tr('Foto'), (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 6),
          Center(child: _aFoto(132)),
          const SizedBox(height: 22),
          _duas(d, (Ic.imagem, tr('Galeria'), _fotoDaGaleria), (Ic.lapis, tr('Meus desenhos'), _fotoDeDesenho)),
        ]));
    f?.call();
  }

  Future<void> _folhaDaCapa() async {
    final f = await folha<VoidCallback>(context, tr('Capa'), (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final par in const [('dia', 'amanhecer'), ('entardecer', 'noite')])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(children: [
                Expanded(child: _pronta(par.$1, 88, () => Navigator.pop(d, () => _porCapa(par.$1)))),
                const SizedBox(width: 14),
                Expanded(child: _pronta(par.$2, 88, () => Navigator.pop(d, () => _porCapa(par.$2)))),
              ]),
            ),
          _duas(d, (Ic.imagem, tr('Galeria'), _capaDaGaleria), (Ic.controle, tr('De um jogo'), _capaDeJogo)),
        ]));
    f?.call();
  }

  Widget _duas(BuildContext d, (String, String, VoidCallback) a, (String, String, VoidCallback) b) => Row(children: [
        for (final (i, (ic, n, f)) in [a, b].indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: Botao(n, icone: ic, principal: false, altura: 52, aoTocar: () => Navigator.pop(d, f))),
        ],
      ]);

  Future<void> _verDestaques() async {
    final r = await abrir<(Jogo?, List<Jogo>)>(context, EscolherDestaques(_destaque?.id, _favoritos));
    if (r != null && mounted) setState(() => (_destaque = r.$1, _favoritos = r.$2));
  }

  Future<void> _guardar() async {
    final r = <String, String>{};
    for (final e in _escritas.entries) {
      final n = nomeNaRede(e.key, e.value);
      if (n == null) return aviso(context, tr('{0}: escreva só o seu nome, como @kyan.', [redes[e.key]!.$1]));
      r[e.key] = n;
    }
    FocusScope.of(context).unfocus();
    setState(() => _ocupado = true);
    final deu = await tentar(context, () async {
      if (_novaCapa case final f?) {
        _capa = await Nuvem.i.enviarMidia(f);
        _novaCapa = null;
      }
      await Nuvem.i.atualizarPerfil(_nome.text, _bio.text, _capa, r);
      if (_novaFoto case final f?) {
        _foto = await Nuvem.i.definirAvatar(f);
        _novaFoto = null;
        Posts.i.trocouFoto(_usuario, _foto);
      }
    });
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (deu) Navigator.of(context).pop(true);
  }

  Future<void> _sair() async {
    if (_ocupado) return;
    if (await confirmar(context, tr('Sair sem guardar?'), tr('O que mudou no perfil vai se perder.'), tr('Sair')) && mounted) Navigator.of(context).pop();
  }

  // ------------------------------------------------------------ pecas
  Widget _aFoto(double t) => _novaFoto == null ? Foto(_usuario, _foto, tamanho: t) : ClipOval(child: Image.file(_novaFoto!, width: t, height: t, fit: BoxFit.cover, cacheWidth: (t * 3).round(), excludeFromSemantics: true));
  Widget _aCapa() => _novaCapa == null ? Banner_(_capa) : Image.file(_novaCapa!, fit: BoxFit.cover, width: double.infinity, height: double.infinity, cacheWidth: 1400, excludeFromSemantics: true);

  Widget _pronta(String chave, double alto, VoidCallback f, {bool nome = true}) {
    final sim = _novaCapa == null && (_capa ?? 'noite') == chave;
    return Semantics(
      selected: sim,
      child: Toque(
        aoTocar: _ocupado ? null : f,
        nome: tr(Banner_.prontos[chave]!),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            height: alto,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(width: 3, color: sim ? Cores.menta : Colors.transparent)),
            child: Banner_(chave, largura: 500),
          ),
          if (nome) Padding(padding: const EdgeInsets.only(top: 7), child: Text(tr(Banner_.prontos[chave]!), style: TextStyle(fontWeight: FontWeight.w700, color: sim ? Cores.menta : null))),
        ]),
      ),
    );
  }

  Widget _campo(String nome, TextEditingController c, int max, {int linhas = 1, required TextCapitalization letras}) => Container(
        padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16), border: Border.all(color: Cores.linha)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ExcludeSemantics(
            child: Row(children: [
              Expanded(child: Text(nome, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Cores.texto2))),
              Text('${c.text.characters.length}/$max', style: TextStyle(fontSize: 13.5, color: Cores.texto2)),
            ]),
          ),
          const SizedBox(height: 4),
          Semantics(label: nome, child: TextField(controller: c, maxLength: max, minLines: linhas, maxLines: linhas == 1 ? 1 : 6, textCapitalization: letras, style: const TextStyle(fontSize: 16.5, height: 1.4), decoration: _liso)),
        ]),
      );

  static const _liso = InputDecoration(isCollapsed: true, filled: false, counterText: '', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.zero);

  Widget _caixa(List<Widget> l) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16), border: Border.all(color: Cores.linha)),
        child: Column(children: [for (final (i, x) in l.indexed) ...[if (i > 0) Divider(height: 1, color: Cores.linha), x]]),
      );

  Widget _tit(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 8, 0, 10), child: Semantics(header: true, child: Text(t, style: titulo(19))));

  void _juntar(String k) {
    setState(() => (_redes[k] = _campoDaRede(''), _focos[k] = FocusNode()));
    WidgetsBinding.instance.addPostFrameCallback((_) => _focos[k]?.requestFocus());
  }

  void _tirar(String k) {
    final c = _redes[k], f = _focos[k];
    setState(() => (_redes.remove(k), _focos.remove(k)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      c?.dispose();
      f?.dispose();
    });
  }

  Widget _asRedes() {
    final faltam = [for (final k in redes.keys) if (!_redes.containsKey(k)) k];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _tit(tr('Redes')),
      if (_redes.isNotEmpty)
        _caixa([
          for (final e in _redes.entries)
            Padding(
              key: ValueKey(e.key),
              padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
              child: Row(children: [
                Marca(e.key, tamanho: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    ExcludeSemantics(child: Text(redes[e.key]!.$1, style: TextStyle(fontSize: 12.5, color: Cores.texto2))),
                    Semantics(label: redes[e.key]!.$1, child: TextField(controller: e.value, focusNode: _focos[e.key], autocorrect: false, enableSuggestions: false, style: forte.copyWith(fontSize: 16), decoration: _liso.copyWith(hintText: tr('nome')))),
                  ]),
                ),
                BotaoIcone(Ic.fechar, tr('Tirar {0}', [redes[e.key]!.$1]), cor: Cores.texto2, aoTocar: () => _tirar(e.key)),
              ]),
            ),
        ]),
      if (faltam.isNotEmpty)
        Padding(
          padding: EdgeInsets.only(top: _redes.isEmpty ? 0 : 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(2, 11, 14, 0), child: Text(tr('Juntar'), style: TextStyle(fontWeight: FontWeight.w700, color: Cores.texto2))),
            Expanded(
              child: Wrap(alignment: WrapAlignment.end, spacing: 9, runSpacing: 9, children: [
                for (final k in faltam)
                  Tooltip(message: tr('Juntar {0}', [redes[k]!.$1]), child: Toque(aoTocar: () => _juntar(k), raio: 22, nome: tr('Juntar {0}', [redes[k]!.$1]), child: Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.cartao, shape: BoxShape.circle), child: Marca(k, tamanho: 21)))),
              ]),
            ),
          ]),
        ),
    ]);
  }

  Widget _osDestaques() {
    Widget linha(Jogo? j, String t, String s) => Toque(
          aoTocar: _verDestaques,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 76, height: 48, child: j == null ? ColoredBox(color: Cores.cartao2, child: Center(child: Icone(Ic.estrela, tamanho: 20, cor: Cores.texto2))) : CapaPost(j, largura: 240, sinal: 18))),
              const SizedBox(width: 13),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte), Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))])),
              Icone(Ic.seta, tamanho: 20, cor: Cores.texto2),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _tit(tr('Enfeites')),
      _caixa([LinhaMenu(Ic.presente, tr('Moldura, tema e efeito'), texto: tr('Escolha no Ninho'), aoTocar: () => abrirNinho(context, meus: true))]),
      const SizedBox(height: 14),
      _tit(tr('Destaques')),
      _caixa([
        linha(_destaque, _destaque?.titulo ?? tr('Em destaque'), tr('O jogo no topo do perfil')),
        linha(_favoritos.firstOrNull, tr('Joga muito'), _favoritos.isEmpty ? tr('Até 3 jogos de que você gosta') : [for (final j in _favoritos) j.titulo].join(', ')),
      ]),
    ]);
  }

  List<Widget> _textos() => [
        _campo(tr('Nome'), _nome, 40, letras: TextCapitalization.words),
        Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 0), child: Text(tr('Dá para mudar o nome 2 vezes a cada 14 dias.'), style: TextStyle(fontSize: 13.5, color: Cores.texto2))),
        const SizedBox(height: 14),
        _campo(tr('Sobre você'), _bio, 280, linhas: 3, letras: TextCapitalization.sentences),
      ];

  Widget _celular() => ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        SizedBox(
          height: 216,
          child: Stack(children: [
            Positioned(left: 0, right: 0, top: 0, height: 170, child: _aCapa()),
            Positioned(right: 12, top: 12, child: TextButton.icon(style: TextButton.styleFrom(backgroundColor: Cores.vidro, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: _ocupado ? null : _folhaDaCapa, icon: const Icone(Ic.imagem, tamanho: 20, cor: Colors.white), label: Text(tr('Capa')))),
            Positioned(
              left: 18,
              bottom: 0,
              child: Toque(
                aoTocar: _ocupado ? null : _folhaDaFoto,
                raio: 54,
                nome: tr('Trocar foto'),
                child: SizedBox(
                  width: 116,
                  height: 108,
                  child: Stack(children: [
                    Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: Cores.fundo, shape: BoxShape.circle), child: _aFoto(100)),
                    Positioned(right: 0, bottom: 0, child: Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.menta, shape: BoxShape.circle, border: Border.all(width: 4, color: Cores.fundo)), child: Icone(Ic.lapis, tamanho: 19, cor: Cores.sobreMenta))),
                  ]),
                ),
              ),
            ),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [..._textos(), const SizedBox(height: 14), _asRedes(), const SizedBox(height: 14), _osDestaques()])),
      ]);

  Widget _pc() => LayoutBuilder(builder: (context, c) {
        final previa = c.maxWidth >= 980, lado = previa && c.maxWidth >= 1130;
        final form = ListView(padding: const EdgeInsets.fromLTRB(32, 24, 32, 40), children: [
          Row(children: [
            _aFoto(92),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Foto'), style: forte.copyWith(fontSize: 17)),
                const SizedBox(height: 9),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  Botao(tr('Galeria'), icone: Ic.imagem, principal: false, altura: 44, aoTocar: _ocupado ? null : _fotoDaGaleria),
                  Botao(tr('Meus desenhos'), icone: Ic.lapis, principal: false, altura: 44, aoTocar: _ocupado ? null : _fotoDeDesenho),
                ]),
              ]),
            ),
          ]),
          const SizedBox(height: 24),
          Text(tr('Capa'), style: forte.copyWith(fontSize: 17)),
          const SizedBox(height: 10),
          Row(children: [for (final (i, k) in Banner_.prontos.keys.indexed) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: _pronta(k, 70, () => _porCapa(k), nome: false))]]),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 10, children: [
            Botao(tr('Galeria'), icone: Ic.imagem, principal: false, altura: 44, aoTocar: _ocupado ? null : _capaDaGaleria),
            Botao(tr('Capa de um jogo'), icone: Ic.controle, principal: false, altura: 44, aoTocar: _ocupado ? null : _capaDeJogo),
          ]),
          const SizedBox(height: 24),
          if (lado)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Column(children: _textos())), const SizedBox(width: 24), Expanded(child: _asRedes())])
          else ...[..._textos(), const SizedBox(height: 14), _asRedes()],
          const SizedBox(height: 14),
          _osDestaques(),
        ]);
        if (!previa) return Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: form));
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: form),
          Container(
            width: 412,
            decoration: BoxDecoration(border: Border(left: BorderSide(color: Cores.linha))),
            child: ListView(padding: const EdgeInsets.fromLTRB(28, 24, 28, 40), children: [
              Row(children: [Icone(Ic.olho, tamanho: 20, cor: Cores.texto2), const SizedBox(width: 9), Expanded(child: Text(tr('Como os outros veem'), style: TextStyle(fontWeight: FontWeight.w700, color: Cores.texto2)))]),
              const SizedBox(height: 14),
              ExcludeSemantics(child: _previa()),
            ]),
          ),
        ]);
      });

  Widget _previa() {
    final nome = _nome.text.trim(), bio = _bio.text.trim(), r = _escritas;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: Cores.linha)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 186,
          child: Stack(children: [
            Positioned(left: 0, right: 0, top: 0, height: 140, child: _aCapa()),
            Positioned(left: 16, bottom: 0, child: Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: Cores.fundo, shape: BoxShape.circle), child: _aFoto(84))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nome.isEmpty ? '$_usuario' : nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: titulo(26)),
            Wrap(spacing: 9, crossAxisAlignment: WrapCrossAlignment.center, children: [if (nome.isNotEmpty) Text('$_usuario', style: forte), if (widget.p['numero'] != null) Text(tr('ID {0}', [widget.p['numero']]), style: TextStyle(fontSize: 13, color: Cores.texto2))]),
            if (bio.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(bio, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.45))),
            if (r.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Wrap(spacing: 9, runSpacing: 9, children: [for (final k in r.keys) Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.cartao, shape: BoxShape.circle), child: Marca(k, tamanho: 21))])),
            if (_destaque case final j?) ...[
              const SizedBox(height: 18),
              Text(tr('Em destaque'), style: titulo(19)),
              const SizedBox(height: 9),
              ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(height: 168, width: double.infinity, child: CapaPost(j, largura: 700))),
              const SizedBox(height: 9),
              Text(j.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(18)),
            ],
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_ocupado && !_mudou,
        onPopInvokedWithResult: (saiu, _) {
          if (!saiu) _sair();
        },
        child: Pagina(
          nome: tr('Editar perfil'),
          largura: telaLarga(context) ? double.infinity : 620,
          acao: Botao(tr('Guardar'), aoTocar: _guardar, ocupado: _ocupado, altura: 42),
          child: telaLarga(context) ? _pc() : _celular(),
        ),
      );
}
