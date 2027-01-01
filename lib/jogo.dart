import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'carregar_jogo.dart';
import 'cartoes.dart';
import 'comentarios.dart';
import 'etiquetas.dart';
import 'icones.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'motor.dart';
import 'nuvem.dart';
import 'pacote.dart';
import 'partida.dart';
import 'pecas.dart';
import 'plumas.dart';
import 'posts.dart';
import 'privacidade.dart';
import 'publicar.dart';
import 'rankings.dart';
import 'regras.dart';
import 'tema.dart';
import 'ver_imagem.dart';
import 'visual.dart';

void abrirJogo(BuildContext c, Jogo j) => abrir<void>(c, JogoTela(j));

/// Um post ou um jogo, cada um na sua tela.
void abrirPublicacao(BuildContext c, Post p) => p is Jogo ? abrirJogo(c, p) : abrirPost(c, p);

/// Botao Jogar: abre o jogo, com a tela de carregamento a frente.
class BotaoJogar extends StatefulWidget {
  const BotaoJogar(this.j, {super.key, this.altura = 54, this.sobreImagem = false, this.aoVoltar});
  final Jogo j;
  final double altura;
  final bool sobreImagem;
  final VoidCallback? aoVoltar;

  @override
  State<BotaoJogar> createState() => _BotaoJogarState();
}

class _BotaoJogarState extends State<BotaoJogar> {
  bool _aberto = false;

  Future<void> _jogar() async {
    if (_aberto) return; // dois toques seguidos abrem um jogo so
    _aberto = true;
    await jogar(context, widget.j);
    _aberto = false;
    if (mounted) widget.aoVoltar?.call();
  }

  @override
  Widget build(BuildContext context) => Botao(tr('Jogar'), icone: Ic.tocar, altura: widget.altura, sobreImagem: widget.sobreImagem, aoTocar: _jogar);
}

Future<void> enviarConvite(BuildContext c, Jogo j) async {
  final abriu = await Motor.compartilhar(j.convite);
  if (!abriu && c.mounted) aviso(c, tr('Convite copiado. É só colar numa conversa.'));
}

/// A pagina de um jogo.
class JogoTela extends StatefulWidget {
  const JogoTela(this.j, {super.key});
  final Jogo j;

  @override
  State<JogoTela> createState() => _JogoTelaState();
}

class _JogoTelaState extends State<JogoTela> {
  late Jogo _j = widget.j;
  bool _saiu = false;
  AoVivoDoJogo? _agora;
  final _comentarios = GlobalKey();

  void _irAosComentarios() {
    final c = _comentarios.currentContext;
    if (c != null) Scrollable.ensureVisible(c, alignment: 0.15, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  void initState() {
    super.initState();
    _atualizar();
    Partida.acabou.addListener(_verAgora);
    if (!_meu) unawaited(Nuvem.i.contar('visitei', _j.id));
  }

  @override
  void dispose() {
    Partida.acabou.removeListener(_verAgora);
    super.dispose();
  }

  /// Rankings e quem joga agora. Sem internet nao aparecem.
  Future<void> _verAgora() async {
    try {
      final a = await Nuvem.i.aoVivoDoJogo(_j.id);
      if (mounted) setState(() => _agora = a);
    } on ErroNuvem {
      // fica o que ja se via
    }
  }

  /// Quem abriu pode ter uma versao antiga guardada. Sem internet fica essa mesma.
  Future<void> _atualizar() async {
    unawaited(_verAgora());
    try {
      final j = await Jogos.i.porCodigo(_j.codigo);
      if (mounted) {
        setState(() {
          if (j != null) _j = j;
          _saiu = j == null;
        });
      }
    } on ErroNuvem {
      // continua com o que tem
    }
  }

  bool get _meu => _j.autorId == Nuvem.i.usuarioId;

  void _doar() => doar(context, jogo: _j, pessoaId: _j.autorId, usuario: _j.autor, aoDoar: _verAgora);
  void _quemDoou() => quemDoou(context, jogo: _j.id, doar_: _meu || !_podeDoar ? null : _doar);
  bool get _podeDoar => !_saiu && !_j.retirado && _j.noAr;

  Widget _capaQueAbre(int largura) => GestureDetector(
        onTap: _j.midia == null ? null : () => verImagem(context, _j.midia!, nome: _j.titulo, texto: _j.autor),
        child: CapaGrande(_j, largura: largura),
      );

  /// Os que mais doaram, por cima da capa.
  Widget _flutuantes() => _agora == null || _agora!.doadores.postos.isEmpty ? const SizedBox.shrink() : DoadoresFlutuantes(_agora!.doadores, aoTocar: _quemDoou);

  Future<void> _semInternet() async {
    if (await Motor.baixado(_j.arquivo)) {
      if (mounted) aviso(context, tr('Este jogo já está no aparelho. Abre sem internet.'));
      return;
    }
    if (!mounted) return;
    aviso(context, tr('Baixando {0}…', [_j.megas]));
    if (await tentar(context, () => Motor.obter(_j.arquivo, (_) {})) && mounted) {
      unawaited(Jogos.i.lembrar(_j));
      aviso(context, tr('Pronto. {0} abre sem internet.', [_j.titulo]));
    }
  }

  Future<void> _apagarDados() async {
    if (!await Motor.temProgresso(_j.id) && !await Partida.temNuvem(_j.id)) {
      if (mounted) aviso(context, tr('Este jogo ainda não salvou nada.'));
      return;
    }
    if (!mounted || !await confirmar(context, tr('Apagar os dados salvos?'), tr('O seu progresso em {0} volta ao zero, neste aparelho e na nuvem. Não dá para desfazer.', [_j.titulo]), tr('Apagar'))) return;
    if (!mounted || !await tentar(context, () => Partida.apagar(_j.id))) return;
    if (mounted) aviso(context, tr('Dados apagados. O jogo começa do zero.'));
  }

  Future<void> _tirar() async {
    if (!await confirmar(context, tr('Apagar este jogo?'), tr('Ele some para todos, com os comentários e as curtidas. Não dá para desfazer.'), tr('Apagar')) || !mounted) return;
    if (await tentar(context, () => Nuvem.i.apagarJogo(_j.id, _j.arquivo, _j.midia)) && mounted) {
      Navigator.of(context).pop();
      unawaited(Jogos.i.esquecer(_j.id));
      unawaited(Jogos.i.carregar());
    }
  }

  Future<void> _noAr(bool liga) async {
    if (!liga && !await confirmar(context, tr('Tirar do ar?'), tr('Ninguém consegue abrir nem baixar o jogo. As curtidas, os comentários e o código ficam, e você pode voltar a pôr no ar quando quiser.'), tr('Tirar do ar'))) return;
    if (!mounted || !await tentar(context, () => Nuvem.i.mudarJogo(_j.id, noAr: liga))) return;
    unawaited(Jogos.i.carregar());
    await _atualizar();
    if (mounted) aviso(context, liga ? tr('O jogo está no ar outra vez.') : tr('O jogo saiu do ar.'));
  }

  void _opcoes() {
    folha<void>(context, _j.titulo, (d) {
      Widget o(String icone, String nome, VoidCallback f, {String? valor, bool perigo = false}) => LinhaMenu(icone, nome, valor: valor, margem: 2, cor: perigo ? Cores.erro : null, aoTocar: () {
            Navigator.pop(d);
            f();
          });
      return Column(children: [
        if (_meu) o(Ic.lapis, tr('Mudar ou enviar versão nova'), () => abrir<void>(context, Publicar(jogo: _j)).then((_) => _atualizar())),
        if (_meu) o(Ic.podio, tr('Rankings'), () => abrir<void>(context, CuidarRankings(_j)).then((_) => _verAgora())),
        o(Ic.elo, tr('Copiar o código'), () {
          Clipboard.setData(ClipboardData(text: _j.codigo));
          aviso(context, tr('Código {0} copiado.', [_j.codigo]));
        }, valor: _j.codigo),
        o(Ic.baixar, tr('Jogar sem internet'), _semInternet, valor: _j.megas),
        if (_j.modelo) o(Ic.cubo, tr('Usar como modelo'), () => usarModelo(context, _j)),
        o(Ic.lixo, tr('Apagar dados salvos'), _apagarDados),
        if (_meu) ...[
          if (!_j.retirado) o(_j.noAr ? Ic.olhoFechado : Ic.olho, _j.noAr ? tr('Tirar do ar') : tr('Pôr no ar outra vez'), () => _noAr(!_j.noAr)),
          o(Ic.fechar, tr('Apagar o jogo'), _tirar, perigo: true),
        ] else ...[
          o(Ic.bloquear, tr('Bloquear {0}', [_j.autor]), () async {
            if (await bloquearPessoa(context, _j.autorId, _j.autor) && mounted) {
              unawaited(Jogos.i.carregar());
              Navigator.of(context).pop();
            }
          }),
          o(Ic.bandeira, tr('Denunciar'), () => denunciar(context, 'jogo', _j.id, tr('este jogo')), perigo: true),
        ],
      ]);
    });
  }

  Widget _acao(String icone, String texto, String nome, VoidCallback? f, {bool ligado = false, bool moeda = false}) => Expanded(
        child: Toque(
          aoTocar: f,
          nome: nome,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                moeda ? const Pluma() : Icone(icone, cor: ligado ? Cores.menta : Cores.texto, cheio: ligado),
                const SizedBox(height: 5),
                Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: moeda ? ouro : (ligado ? Cores.menta : Cores.texto))),
              ]),
            ),
          ),
        ),
      );

  Widget _dado(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(9)),
        child: Text(t, style: TextStyle(fontSize: 14, color: Cores.texto2)),
      );

  Widget _corpo() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_j.titulo, style: titulo(30)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Toque(
                aoTocar: () => abrirPerfil(context, _j.autor),
                nome: tr('Perfil de {0}', [_j.autor]),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Foto(_j.autor, Posts.i.fotoDe(_j.autor), tamanho: 42),
                  const SizedBox(width: 11),
                  Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [NomeDe(_j.autor, estilo: forte), Text(tr('Atualizado {0}', [haQuanto(_j.atualizado)]), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))])),
                ]),
              ),
            ),
            const SizedBox(width: 12),
            BotaoSeguir(id: _j.autorId, usuario: _j.autor, altura: 40),
          ]),
          const SizedBox(height: 10),
          if ((_agora?.jogando ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Container(width: 9, height: 9, decoration: BoxDecoration(color: Cores.menta, shape: BoxShape.circle)),
                const SizedBox(width: 9),
                Text(_agora!.jogando == 1 ? tr('1 pessoa jogando agora') : tr('{0} jogando agora', [curto(_agora!.jogando)]), style: forte),
              ]),
            ),
          Text('${_j.jogadas == 1 ? tr('1 pessoa jogou') : tr('{0} jogaram', [curto(_j.jogadas)])}, ${_j.visitas == 1 ? tr('1 visita') : tr('{0} visitas', [curto(_j.visitas)])}', style: apagado),
          const SizedBox(height: 18),
          if (_saiu || _j.retirado)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [const Icone(Ic.aviso, cor: Cores.ambar), const SizedBox(width: 12), Expanded(child: Text(_j.retirado ? tr('Este jogo foi retirado pela moderação.') : tr('Este jogo já não está na Veyra.')))]),
            )
          else ...[
            if (!_j.noAr) Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(children: [const Icone(Ic.olhoFechado, cor: Cores.ambar), const SizedBox(width: 12), Expanded(child: Text(tr('Fora do ar. Só você consegue abrir.')))])),
            BotaoJogar(_j, key: ValueKey(_j.arquivo), aoVoltar: _atualizar),
            if (_j.modelo) ...[const SizedBox(height: 12), Botao(tr('Usar este modelo'), icone: Ic.cubo, principal: false, aoTocar: () => usarModelo(context, _j))],
          ],
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: Posts.i,
            builder: (_, __) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _acao(Ic.coracao, curto(_j.curtidas), _j.curti ? tr('Descurtir, {0}', [_j.curtidas]) : tr('Curtir, {0}', [_j.curtidas]), () => curtir(context, _j), ligado: _j.curti),
              _acao(Ic.guardar, _j.guardei ? tr('Guardado') : tr('Guardar'), _j.guardei ? tr('Tirar dos guardados') : tr('Guardar'), () => guardar(context, _j), ligado: _j.guardei),
              if (_meu) _acao(Ic.pluma, curto(_agora?.doadores.total ?? 0), tr('Quem doou'), _quemDoou, moeda: true) else if (_podeDoar) _acao(Ic.pluma, tr('Doar'), tr('Doar a este jogo'), _doar, moeda: true),
              _acao(Ic.comentar, curto(_j.comentarios), tr('{0} comentários', [_j.comentarios]), _irAosComentarios),
              _acao(Ic.compartilhar, tr('Enviar'), tr('Enviar o jogo a alguém'), () => enviarConvite(context, _j)),
            ]),
          ),
          if (_j.texto.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: TextoQueAbre(_j.texto)),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Wrap(spacing: 8, runSpacing: 8, children: [if (_j.categoria != null) _dado(tr(categorias[_j.categoria]!)), _dado(tr('PC e celular, {0}', [_j.vertical ? tr('em pé') : tr('deitado')])), _dado(_j.megas), _dado(tr('Versão {0}', [_j.versao]))]),
          ),
          if (_j.novidades.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 18),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('O que há de novo'), style: titulo(17)),
                Text(tr('Versão {0}, {1}', [_j.versao, haQuanto(_j.atualizado)]), style: TextStyle(fontSize: 14, color: Cores.texto2)),
                const SizedBox(height: 8),
                TextoQueAbre(_j.novidades, estilo: const TextStyle(height: 1.45)),
              ]),
            ),
          if (_agora case final a? when a.rankings.isNotEmpty) ...[const SizedBox(height: 22), SecaoRankings(_j, a.rankings)],
          if (_j.base != null) ...[const SizedBox(height: 18), _Origem(_j)],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context), alto = MediaQuery.paddingOf(context).top;
    final voltar = BotaoIcone(Ic.voltar, tr('Voltar'), sobreImagem: true, aoTocar: () => Navigator.of(context).maybePop());
    final mais = BotaoIcone(Ic.pontos, tr('Mais opções'), sobreImagem: true, aoTocar: _opcoes);
    if (largo) {
      return Scaffold(
        body: Row(children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              _capaQueAbre(1400),
              _flutuantes(),
              Positioned(left: 18, top: 18, child: voltar),
              Positioned(right: 18, top: 18, child: mais),
            ]),
          ),
          SizedBox(width: 480, child: Comentarios(_j, key: ValueKey(_j.id), titulo_: _comentarios, cabeca: _corpo(), topo: 0)),
        ]),
      );
    }
    return Scaffold(
      body: SafeArea(
        top: false,
        child: Stack(children: [
          BarraAoRolar(
            nome: _j.titulo,
            desde: 250,
            child: Comentarios(
            _j,
            key: ValueKey(_j.id),
            titulo_: _comentarios,
            topo: 0,
            cabeca: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(height: 250 + alto, child: Stack(fit: StackFit.expand, children: [_capaQueAbre(900), Padding(padding: EdgeInsets.only(top: alto), child: _flutuantes())])),
              Transform.translate(offset: const Offset(0, -22), child: DecoratedBox(decoration: BoxDecoration(color: Cores.fundo, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))), child: _corpo())),
            ]),
          )),
          Positioned(left: 12, top: alto + 10, child: voltar),
          Positioned(right: 12, top: alto + 10, child: mais),
        ]),
      ),
    );
  }
}

/// O credito de quem fez o modelo. Fica sempre, mesmo que o modelo saia do ar.
class _Origem extends StatelessWidget {
  const _Origem(this.j);
  final Jogo j;

  @override
  Widget build(BuildContext context) {
    final sabe = j.baseTitulo != null;
    return Toque(
      raio: 14,
      aoTocar: !sabe
          ? null
          : () => tentar(context, () async {
                final b = await Jogos.i.porId(j.base!);
                if (!context.mounted) return;
                b == null ? aviso(context, tr('Este modelo já não está na Veyra.')) : abrirJogo(context, b);
              }),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icone(Ic.cubo, cor: Cores.menta),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Feito a partir de'), style: TextStyle(fontSize: 14, color: Cores.texto2)),
              Text(sabe ? '${j.baseTitulo}${j.baseAutor == null ? '' : tr(', de {0}', [j.baseAutor])}' : tr('Um modelo que já não está na Veyra'), style: forte),
            ]),
          ),
          if (sabe) Icone(Ic.seta, tamanho: 20, cor: Cores.texto2),
        ]),
      ),
    );
  }
}

/// No PC faz uma pasta de projeto para o editor abrir. No celular nao ha editor: guarda o modelo para depois.
Future<void> usarModelo(BuildContext c, Jogo j) async {
  if (!Platform.isWindows) {
    if (!comConta(c, tr('guardar modelos'))) return;
    if (!j.guardei && !await tentar(c, () => Posts.i.guardar(j))) return;
    if (c.mounted) aviso(c, tr('Guardado no seu perfil. O jogo faz-se no PC: abra lá a Veyra e toque em Usar este modelo.'));
    return;
  }
  final ok = await folha<bool>(
    c,
    tr('Usar {0}', [j.titulo]),
    (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr('A Veyra cria uma pasta de projeto para você abrir no editor e mudar o que quiser.\n\nO nome de {0} aparece no seu jogo. Ele pode ser publicado na Veyra, mas não exportado em APK ou .exe.', [j.autor]), style: const TextStyle(height: 1.45)),
      const SizedBox(height: 18),
      Botao(tr('Escolher onde guardar'), aoTocar: () => Navigator.pop(d, true)),
    ]),
  );
  if (ok != true || !c.mounted) return;
  final onde = await getDirectoryPath(confirmButtonText: tr('Guardar aqui'));
  if (onde == null || !c.mounted) return;
  aviso(c, tr('Preparando o projeto…'));
  String? pasta;
  final deu = await tentar(c, () async {
    final f = await Motor.obter(j.arquivo, (_) {});
    try {
      final nome = nomeDePasta(j.titulo);
      pasta = '$onde${Platform.pathSeparator}$nome';
      gravarPasta(Directory(pasta!), projetoDoModelo(abrirPacote(await f.readAsBytes()), nome: j.titulo, id: j.id, titulo: j.titulo, autor: j.autor));
    } on ErroPacote catch (e) {
      throw ErroNuvem(e.msg);
    } on FileSystemException {
      throw ErroNuvem(tr('Não deu para gravar nessa pasta. Escolha outra.'));
    }
  });
  if (deu && c.mounted) {
    await showDialog<void>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(tr('Projeto pronto'), style: titulo(20)),
        content: Text(tr('No editor da Veyra, escolha Abrir projeto e aponte para:\n\n{0}', [pasta])),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('Certo')))],
      ),
    );
  }
}

/// Um nome que o Windows aceita como pasta.
String nomeDePasta(String t) {
  final n = t.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim().replaceAll(RegExp(r'[. ]+$'), '');
  final reservado = RegExp(r'^(con|prn|aux|nul|com\d|lpt\d)$', caseSensitive: false).hasMatch(n);
  return n.isEmpty || reservado ? tr('Jogo {0}', [n]).trim() : n;
}

// ------------------------------------------------------------------ cartoes e listas
/// O jogo escolhido, em grande: a capa sem nada por cima, e por baixo o nome inteiro e o botao. No PC, lado a lado.
class CartaoDestaque extends StatelessWidget {
  const CartaoDestaque(this.j, {super.key, this.largo = false, this.autor = true});
  final Jogo j;
  final bool largo, autor;

  @override
  Widget build(BuildContext context) {
    final conta = j.jogadas == 1 ? tr('1 pessoa jogou') : tr('{0} jogaram', [curto(j.jogadas)]);
    final textos = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(j.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: titulo(largo ? 26 : 19).copyWith(height: 1.2)),
      const SizedBox(height: 2),
      autor ? AutorLinha(j.autor, resto: conta) : Text(conta, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
      if (largo && j.texto.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(j.texto, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.45))),
    ]);
    final jogar = BotaoJogar(j, key: ValueKey('jogar ${j.id}'), altura: largo ? 50 : 46);
    return Toque(
      aoTocar: () => abrirJogo(context, j),
      raio: 18,
      sobe: true,
      nome: tr('Jogo {0}, de {1}', [j.titulo, j.autor]),
      child: Moldada(
        raio: 18,
        child: ColoredBox(
          color: Cores.cartao,
          child: largo
              ? SizedBox(
                  height: 280 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(flex: 6, child: CapaGrande(j, largura: 1100)),
                    Expanded(flex: 5, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [textos, const SizedBox(height: 20), jogar]))),
                  ]),
                )
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  AspectRatio(aspectRatio: 16 / 9, child: CapaGrande(j, largura: 900)),
                  Padding(padding: const EdgeInsets.fromLTRB(15, 13, 15, 15), child: Row(children: [Expanded(child: textos), const SizedBox(width: 12), jogar])),
                ]),
        ),
      ),
    );
  }
}

/// Capa com o nome por baixo.
class CartaoJogo extends StatelessWidget {
  const CartaoJogo(this.j, {super.key, this.linha});
  final Jogo j;
  final String? linha;

  @override
  Widget build(BuildContext context) => Toque(
        aoTocar: () => abrirJogo(context, j),
        sobe: true,
        raio: 14,
        nome: tr('Jogo {0}, de {1}', [j.titulo, j.autor]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Moldada(child: AspectRatio(aspectRatio: 16 / 9.4, child: CapaPost(j))),
          const SizedBox(height: 9),
          Text(j.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
          linha == null ? AutorLinha(j.autor) : Text(linha!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
        ]),
      );
}

class GradeJogos extends StatelessWidget {
  const GradeJogos(this.l, {super.key});
  final List<Jogo> l;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final n = (c.maxWidth / 280).round().clamp(2, 5), w = (c.maxWidth - 16 * (n - 1)) / n - 0.01;
        return Wrap(spacing: 16, runSpacing: 20, children: [for (final (i, j) in l.indexed) SizedBox(key: ValueKey(j.id), width: w, child: Entra(ordem: i, child: CartaoJogo(j)))]);
      });
}

/// Um jogo numa linha, com a primeira frase do texto.
class LinhaJogo extends StatelessWidget {
  const LinhaJogo(this.j, {super.key, this.usos = false, this.agora = 0});
  final Jogo j;

  /// Quantas pessoas estao a jogar; 0 mostra quantas ja jogaram.
  final int agora;
  final bool usos;

  @override
  Widget build(BuildContext context) => Toque(
        aoTocar: () => abrirJogo(context, j),
        nome: tr('Jogo {0}, de {1}', [j.titulo, j.autor]),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(children: [
            Moldada(raio: 12, child: SizedBox(width: 132, height: 84, child: CapaPost(j, largura: 400))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(j.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(17)),
                if (j.texto.isNotEmpty) Text(j.texto.replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (agora > 0)
                  Row(children: [Container(width: 9, height: 9, decoration: BoxDecoration(color: Cores.menta, shape: BoxShape.circle)), const SizedBox(width: 8), Expanded(child: Text(agora == 1 ? tr('1 pessoa jogando agora') : tr('{0} jogando agora', [curto(agora)]), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Cores.menta)))])
                else AutorLinha(j.autor, resto: usos ? (j.usos == 1 ? tr('1 uso') : tr('{0} usos', [curto(j.usos)])) : (j.jogadas == 1 ? tr('1 pessoa jogou') : tr('{0} jogaram', [curto(j.jogadas)]))),
              ]),
            ),
          ]),
        ),
      );
}

/// Lista de jogos com abas; serve para "Ver todos" e para os modelos.
class ListaJogos extends StatefulWidget {
  const ListaJogos({super.key, required this.modelos});
  final bool modelos;

  @override
  State<ListaJogos> createState() => _ListaJogosState();
}

class _ListaJogosState extends State<ListaJogos> {
  int _aba = 0, _vez = 0;
  List<Jogo>? _l;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    final vez = ++_vez;
    setState(() {
      _l = null;
      _erro = null;
    });
    try {
      final l = widget.modelos ? await Jogos.i.osModelos(usados: _aba == 0) : await Jogos.i.buscar('publico=is.true&no_ar=is.true&retirado=is.false', ordem: _aba == 0 ? 'atualizado_em.desc' : 'jogadas.desc');
      if (mounted && vez == _vez) setState(() => _l = l);
    } on ErroNuvem catch (e) {
      if (mounted && vez == _vez) setState(() => _erro = e.msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return Pagina(
      nome: widget.modelos ? tr('Modelos') : tr('Jogos'),
      largura: widget.modelos ? 760 : 1200,
      child: Column(children: [
        SizedBox(
          width: double.infinity,
          child: Abas(widget.modelos ? [tr('Mais usados'), tr('Novos')] : [tr('Novos'), tr('Mais jogados')], _aba, (n) {
            _aba = n;
            _ler();
          }),
        ),
        Expanded(
          child: _erro != null
              ? Falhou(_erro!, deNovo: _ler)
              : l == null
                  ? const Align(alignment: Alignment.topCenter, child: Carregando())
                  : l.isEmpty
                      ? Vazio(titulo_: widget.modelos ? tr('Ainda não há modelos') : tr('Ainda não há jogos'), texto: widget.modelos ? tr('Um jogo aparece aqui quando quem o fez deixa usá-lo como modelo.') : tr('O primeiro pode ser o seu.'))
                      : ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 32), children: [if (widget.modelos) for (final j in l) LinhaJogo(j, usos: true) else GradeJogos(l)]),
        ),
      ]),
    );
  }
}
