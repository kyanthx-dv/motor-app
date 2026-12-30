import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cartoes.dart';
import 'comentarios.dart';
import 'icones.dart';
import 'jogos.dart';
import 'motor.dart';
import 'nuvem.dart';
import 'pacote.dart';
import 'pecas.dart';
import 'posts.dart';
import 'privacidade.dart';
import 'publicar.dart';
import 'regras.dart';
import 'tema.dart';

void abrirJogo(BuildContext c, Jogo j) => abrir<void>(c, JogoTela(j));

/// Um post ou um jogo, cada um na sua tela.
void abrirPublicacao(BuildContext c, Post p) => p is Jogo ? abrirJogo(c, p) : abrirPost(c, p);

/// Botao Jogar: descarrega o que faltar, com a percentagem, e abre o jogo.
class BotaoJogar extends StatefulWidget {
  const BotaoJogar(this.j, {super.key, this.altura = 54, this.principal = true, this.sobreImagem = false});
  final Jogo j;
  final double altura;
  final bool principal, sobreImagem;

  @override
  State<BotaoJogar> createState() => _BotaoJogarState();
}

class _BotaoJogarState extends State<BotaoJogar> {
  int? _por;
  bool _aberto = false;

  Future<void> _jogar() async {
    final j = widget.j;
    setState(() => _por = 0);
    await tentar(context, () async {
      final f = await Motor.obter(j.arquivo, (x) {
        final p = (x * 100).floor().clamp(0, 100);
        if (mounted && p != _por) setState(() => _por = p);
      });
      if (!mounted) return; // saiu da tela enquanto descarregava: o jogo nao salta para a frente
      setState(() => _aberto = true);
      unawaited(Jogos.i.joguei(j));
      unawaited(Nuvem.i.contar('joguei', j.id));
      await Motor.abrir(arquivo: f, nome: j.titulo, id: j.id, vertical: j.vertical, convite: j.convite);
    });
    if (mounted) {
      setState(() {
        _por = null;
        _aberto = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Botao(
        _aberto ? 'Aberto' : (_por == null ? 'Jogar' : 'Baixando $_por%'),
        icone: Ic.tocar,
        altura: widget.altura,
        principal: widget.principal,
        sobreImagem: widget.sobreImagem,
        aoTocar: _por == null ? _jogar : null,
      );
}

Future<void> enviarConvite(BuildContext c, Jogo j) async {
  final abriu = await Motor.compartilhar(j.convite);
  if (!abriu && c.mounted) aviso(c, 'Convite copiado. É só colar numa conversa.');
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

  @override
  void initState() {
    super.initState();
    _atualizar();
    if (!_meu) unawaited(Nuvem.i.contar('visitei', _j.id));
  }

  /// Quem abriu pode ter uma versao antiga guardada. Sem internet fica essa mesma.
  Future<void> _atualizar() async {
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

  Future<void> _semInternet() async {
    if (await Motor.baixado(_j.arquivo)) {
      if (mounted) aviso(context, 'Este jogo já está no aparelho. Abre sem internet.');
      return;
    }
    if (!mounted) return;
    aviso(context, 'Baixando ${_j.megas}…');
    if (await tentar(context, () => Motor.obter(_j.arquivo, (_) {})) && mounted) {
      unawaited(Jogos.i.lembrar(_j));
      aviso(context, 'Pronto. ${_j.titulo} abre sem internet.');
    }
  }

  Future<void> _apagarDados() async {
    if (!await Motor.temProgresso(_j.id)) {
      if (mounted) aviso(context, 'Este jogo ainda não salvou nada neste aparelho.');
      return;
    }
    if (!mounted || !await confirmar(context, 'Apagar os dados salvos?', 'O seu progresso em ${_j.titulo}, neste aparelho, volta ao zero. Não dá para desfazer.', 'Apagar')) return;
    await Motor.apagarProgresso(_j.id);
    if (mounted) aviso(context, 'Dados apagados. O jogo começa do zero.');
  }

  Future<void> _tirar() async {
    if (!await confirmar(context, 'Apagar este jogo?', 'Ele some para todos, com os comentários e as curtidas. Não dá para desfazer.', 'Apagar') || !mounted) return;
    if (await tentar(context, () => Nuvem.i.apagarJogo(_j.id, _j.arquivo, _j.midia)) && mounted) {
      Navigator.of(context).pop();
      unawaited(Jogos.i.esquecer(_j.id));
      unawaited(Jogos.i.carregar());
    }
  }

  Future<void> _noAr(bool liga) async {
    if (!liga && !await confirmar(context, 'Tirar do ar?', 'Ninguém consegue abrir nem baixar o jogo. As curtidas, os comentários e o código ficam, e você pode voltar a pôr no ar quando quiser.', 'Tirar do ar')) return;
    if (!mounted || !await tentar(context, () => Nuvem.i.mudarJogo(_j.id, noAr: liga))) return;
    unawaited(Jogos.i.carregar());
    await _atualizar();
    if (mounted) aviso(context, liga ? 'O jogo está no ar outra vez.' : 'O jogo saiu do ar.');
  }

  void _opcoes() {
    folha<void>(context, _j.titulo, (d) {
      Widget o(String icone, String nome, VoidCallback f, {String? valor, bool perigo = false}) => LinhaMenu(icone, nome, valor: valor, margem: 2, cor: perigo ? Cores.erro : null, aoTocar: () {
            Navigator.pop(d);
            f();
          });
      return Column(children: [
        if (_meu) o(Ic.lapis, 'Mudar ou enviar versão nova', () => abrir<void>(context, Publicar(jogo: _j)).then((_) => _atualizar())),
        o(Ic.elo, 'Copiar o código', () {
          Clipboard.setData(ClipboardData(text: _j.codigo));
          aviso(context, 'Código ${_j.codigo} copiado.');
        }, valor: _j.codigo),
        o(Ic.baixar, 'Jogar sem internet', _semInternet, valor: _j.megas),
        if (_j.modelo) o(Ic.cubo, 'Usar como modelo', () => usarModelo(context, _j)),
        o(Ic.lixo, 'Apagar dados salvos', _apagarDados),
        if (_meu) ...[
          if (!_j.retirado) o(_j.noAr ? Ic.olhoFechado : Ic.olho, _j.noAr ? 'Tirar do ar' : 'Pôr no ar outra vez', () => _noAr(!_j.noAr)),
          o(Ic.fechar, 'Apagar o jogo', _tirar, perigo: true),
        ] else ...[
          o(Ic.bloquear, 'Bloquear @${_j.autor}', () async {
            if (await bloquearPessoa(context, _j.autorId, _j.autor) && mounted) {
              unawaited(Jogos.i.carregar());
              Navigator.of(context).pop();
            }
          }),
          o(Ic.bandeira, 'Denunciar', () => denunciar(context, 'jogo', _j.id, 'este jogo'), perigo: true),
        ],
      ]);
    });
  }

  Widget _acao(String icone, String texto, String nome, VoidCallback? f, {bool ligado = false}) => Expanded(
        child: Toque(
          aoTocar: f,
          nome: nome,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                Icone(icone, cor: ligado ? Cores.menta : Cores.texto, cheio: ligado),
                const SizedBox(height: 5),
                Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ligado ? Cores.menta : Cores.texto)),
              ]),
            ),
          ),
        ),
      );

  Widget _dado(String a, String b) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 130, child: Text(a, style: apagado)), Expanded(child: Text(b, style: const TextStyle(fontWeight: FontWeight.w700)))]),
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
                nome: 'Perfil de @${_j.autor}',
                child: Row(mainAxisSize: MainAxisSize.min, children: [Foto(_j.autor, Posts.i.fotoDe(_j.autor), tamanho: 30), const SizedBox(width: 9), Flexible(child: Text('@${_j.autor}', overflow: TextOverflow.ellipsis, style: forte))]),
              ),
            ),
            const SizedBox(width: 12),
            BotaoSeguir(id: _j.autorId, usuario: _j.autor, altura: 40),
          ]),
          const SizedBox(height: 10),
          Text('${_j.jogadas == 1 ? '1 pessoa jogou' : '${curto(_j.jogadas)} jogaram'}, ${_j.visitas == 1 ? '1 visita' : '${curto(_j.visitas)} visitas'}', style: apagado),
          const SizedBox(height: 18),
          if (_saiu || _j.retirado)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [const Icone(Ic.aviso, cor: Cores.ambar), const SizedBox(width: 12), Expanded(child: Text(_j.retirado ? 'Este jogo foi retirado pela moderação.' : 'Este jogo já não está na Veyra.'))]),
            )
          else ...[
            if (!_j.noAr) Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(children: [const Icone(Ic.olhoFechado, cor: Cores.ambar), const SizedBox(width: 12), const Expanded(child: Text('Fora do ar. Só você consegue abrir.'))])),
            BotaoJogar(_j, key: ValueKey(_j.arquivo)),
            if (_j.modelo) ...[const SizedBox(height: 12), Botao('Usar este modelo', icone: Ic.cubo, principal: false, aoTocar: () => usarModelo(context, _j))],
          ],
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: Posts.i,
            builder: (_, __) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _acao(Ic.coracao, curto(_j.curtidas), _j.curti ? 'Descurtir, ${_j.curtidas}' : 'Curtir, ${_j.curtidas}', () => curtir(context, _j), ligado: _j.curti),
              _acao(Ic.guardar, _j.guardei ? 'Guardado' : 'Guardar', _j.guardei ? 'Tirar dos guardados' : 'Guardar', () => guardar(context, _j), ligado: _j.guardei),
              _acao(Ic.comentar, curto(_j.comentarios), '${_j.comentarios} comentários', null),
              _acao(Ic.compartilhar, 'Enviar', 'Enviar o jogo a alguém', () => enviarConvite(context, _j)),
            ]),
          ),
          if (_j.texto.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: SelectableText(_j.texto, style: const TextStyle(fontSize: 16, height: 1.5))),
          if (_j.novidades.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 18),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('O que há de novo', style: titulo(17)),
                Text('Versão ${_j.versao}, ${haQuanto(_j.atualizado)}', style: TextStyle(fontSize: 14, color: Cores.texto2)),
                const SizedBox(height: 8),
                SelectableText(_j.novidades, style: const TextStyle(height: 1.45)),
              ]),
            ),
          if (_j.base != null) ...[const SizedBox(height: 18), _Origem(_j)],
          const SizedBox(height: 20),
          _dado('Funciona em', 'PC e celular, ${_j.vertical ? 'em pé' : 'deitado'}'),
          _dado('Tamanho', _j.megas),
          _dado('Versão', '${_j.versao}, ${haQuanto(_j.atualizado)}'),
          const SizedBox(height: 10),
          Text('Comentários', style: titulo(20)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context), alto = MediaQuery.paddingOf(context).top;
    final voltar = BotaoIcone(Ic.voltar, 'Voltar', sobreImagem: true, aoTocar: () => Navigator.of(context).maybePop());
    final mais = BotaoIcone(Ic.pontos, 'Mais opções', sobreImagem: true, aoTocar: _opcoes);
    if (largo) {
      return Scaffold(
        body: Row(children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              CapaPost(_j, largura: 1400),
              Positioned(left: 18, top: 18, child: voltar),
              Positioned(right: 18, top: 18, child: mais),
            ]),
          ),
          SizedBox(width: 480, child: Comentarios(_j, key: ValueKey(_j.id), cabeca: _corpo(), topo: 0)),
        ]),
      );
    }
    return Scaffold(
      body: SafeArea(
        top: false,
        child: Stack(children: [
          Comentarios(
            _j,
            key: ValueKey(_j.id),
            topo: 0,
            cabeca: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(height: 250 + alto, child: CapaPost(_j, largura: 900)),
              Transform.translate(offset: const Offset(0, -22), child: DecoratedBox(decoration: BoxDecoration(color: Cores.fundo, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))), child: _corpo())),
            ]),
          ),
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
                b == null ? aviso(context, 'Este modelo já não está na Veyra.') : abrirJogo(context, b);
              }),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icone(Ic.cubo, cor: Cores.menta),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Feito a partir de', style: TextStyle(fontSize: 14, color: Cores.texto2)),
              Text(sabe ? '${j.baseTitulo}${j.baseAutor == null ? '' : ', de @${j.baseAutor}'}' : 'Um modelo que já não está na Veyra', style: forte),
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
    if (!comConta(c, 'guardar modelos')) return;
    if (!j.guardei && !await tentar(c, () => Posts.i.guardar(j))) return;
    if (c.mounted) aviso(c, 'Guardado no seu perfil. O jogo faz-se no PC: abra lá a Veyra e toque em Usar este modelo.');
    return;
  }
  final ok = await folha<bool>(
    c,
    'Usar ${j.titulo}',
    (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('A Veyra cria uma pasta de projeto para você abrir no editor e mudar o que quiser.\n\nO nome de @${j.autor} aparece no seu jogo. Ele pode ser publicado na Veyra, mas não exportado em APK ou .exe.', style: const TextStyle(height: 1.45)),
      const SizedBox(height: 18),
      Botao('Escolher onde guardar', aoTocar: () => Navigator.pop(d, true)),
    ]),
  );
  if (ok != true || !c.mounted) return;
  final onde = await getDirectoryPath(confirmButtonText: 'Guardar aqui');
  if (onde == null || !c.mounted) return;
  aviso(c, 'Preparando o projeto…');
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
      throw ErroNuvem('Não deu para gravar nessa pasta. Escolha outra.');
    }
  });
  if (deu && c.mounted) {
    await showDialog<void>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text('Projeto pronto', style: titulo(20)),
        content: Text('No editor da Veyra, escolha Abrir projeto e aponte para:\n\n$pasta'),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Certo'))],
      ),
    );
  }
}

/// Um nome que o Windows aceita como pasta.
String nomeDePasta(String t) {
  final n = t.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim().replaceAll(RegExp(r'[. ]+$'), '');
  final reservado = RegExp(r'^(con|prn|aux|nul|com\d|lpt\d)$', caseSensitive: false).hasMatch(n);
  return n.isEmpty || reservado ? 'Jogo $n'.trim() : n;
}

// ------------------------------------------------------------------ cartoes e listas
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
        nome: 'Jogo ${j.titulo}, de @${j.autor}',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: 16 / 9.4, child: CapaPost(j))),
          const SizedBox(height: 9),
          Text(j.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
          Text(linha ?? '@${j.autor}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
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
  const LinhaJogo(this.j, {super.key, this.usos = false});
  final Jogo j;
  final bool usos;

  @override
  Widget build(BuildContext context) => Toque(
        aoTocar: () => abrirJogo(context, j),
        nome: 'Jogo ${j.titulo}, de @${j.autor}',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 132, height: 84, child: CapaPost(j, largura: 400))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(j.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(17)),
                if (j.texto.isNotEmpty) Text(j.texto.replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('@${j.autor}, ${usos ? (j.usos == 1 ? '1 uso' : '${curto(j.usos)} usos') : (j.jogadas == 1 ? '1 pessoa jogou' : '${curto(j.jogadas)} jogaram')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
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
      nome: widget.modelos ? 'Modelos' : 'Jogos',
      largura: widget.modelos ? 760 : 1200,
      child: Column(children: [
        SizedBox(
          width: double.infinity,
          child: Abas(widget.modelos ? const ['Mais usados', 'Novos'] : const ['Novos', 'Mais jogados'], _aba, (n) {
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
                      ? Vazio(titulo_: widget.modelos ? 'Ainda não há modelos' : 'Ainda não há jogos', texto: widget.modelos ? 'Um jogo aparece aqui quando quem o fez deixa usá-lo como modelo.' : 'O primeiro pode ser o seu.')
                      : ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 32), children: [if (widget.modelos) for (final j in l) LinhaJogo(j, usos: true) else GradeJogos(l)]),
        ),
      ]),
    );
  }
}
