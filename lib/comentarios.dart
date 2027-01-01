import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'etiquetas.dart';
import 'icones.dart';
import 'lingua.dart';
import 'regras.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'privacidade.dart';
import 'tema.dart';
import 'visual.dart';

class _Comentario {
  _Comentario(this.id, this.autor, this.texto, this.quando, {this.meu = false});
  final String id, autor, texto;
  final bool meu;
  final DateTime quando;
  final respostas = <_Comentario>[];
  int curtidas = 0;
  bool curti = false, doDono = false;
}

/// Os comentarios de um post com o campo para escrever em baixo. [cabeca] rola junto com eles.
class Comentarios extends StatefulWidget {
  const Comentarios(this.p, {super.key, this.cabeca, this.margem = 18, this.topo = 14, this.titulo_});
  final Post p;
  final Widget? cabeca;
  final double margem, topo;

  /// Para quem quer rolar ate aqui.
  final GlobalKey? titulo_;

  @override
  State<Comentarios> createState() => _ComentariosState();
}

class _ComentariosState extends State<Comentarios> {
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
      final l = await Nuvem.i.comentarios(widget.p.tipo, widget.p.id);
      final raiz = <String, _Comentario>{};
      _lista.clear();
      for (final r in l) {
        final c = _Comentario(r['id'] as String, ((r['perfis'] as Map?)?['usuario'] as String?) ?? '?', r['texto'] as String, DateTime.tryParse('${r['criado_em']}') ?? DateTime.now(), meu: r['autor'] == Nuvem.i.usuarioId);
        final pai = raiz[r['pai']];
        pai == null ? _lista.add(c) : pai.respostas.add(c);
        raiz[c.id] = pai ?? c; // so um nivel: responder a uma resposta fica na mesma conversa
      }
      await _lerCurtidas(raiz.keys);
      await Posts.i.buscarFotos({for (final r in l) ((r['perfis'] as Map?)?['usuario'] as String?) ?? ''});
    } on ErroNuvem catch (e) {
      _erro = e.msg;
    }
    if (mounted) setState(() => _carregando = false);
  }

  /// Sem isto os comentarios aparecem na mesma, so sem os coracoes.
  Future<void> _lerCurtidas(Iterable<String> ids) async {
    if (ids.isEmpty) return;
    try {
      final m = await Nuvem.i.curtidasDosComentarios(widget.p.tipo, widget.p.id);
      for (final c in [for (final x in _lista) ...[x, ...x.respostas]]) {
        if (m[c.id] case final Map x) {
          c.curtidas = (x['n'] as num?)?.toInt() ?? 0;
          c.curti = x['eu'] == true;
          c.doDono = x['dono'] == true;
        }
      }
    } on ErroNuvem {
      // fica sem eles
    }
  }

  Future<void> _curtir(_Comentario c) async {
    if (!comConta(context, tr('curtir'))) return;
    void virar() => setState(() {
          c.curti = !c.curti;
          c.curtidas = (c.curtidas + (c.curti ? 1 : -1)).clamp(0, 1 << 30);
          if (widget.p.autorId == Nuvem.i.usuarioId) c.doDono = c.curti;
        });
    virar();
    if (!await tentar(context, () => Nuvem.i.marcar('comentario', c.id, 'curtida', c.curti)) && mounted) virar();
  }

  Future<void> _enviar() async {
    final t = _campo.text.trim();
    if (t.isEmpty || _enviando || !comConta(context, tr('comentar'))) return;
    final a = _alvo;
    final raiz = a == null ? null : _lista.firstWhere((c) => c == a || c.respostas.contains(a));
    final texto = a != null && a != raiz ? '@${a.autor} $t' : t;
    setState(() => _enviando = true);
    final deu = await tentar(context, () async {
      final id = await Nuvem.i.comentar(widget.p.tipo, widget.p.id, texto, raiz?.id);
      (raiz?.respostas ?? _lista).add(_Comentario(id, Nuvem.i.usuario ?? '?', texto, DateTime.now(), meu: true));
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

  /// Apaga quem escreveu ou o dono do post ou do jogo.
  Future<void> _apagar(_Comentario c) async {
    final leva = c.respostas.length;
    if (!await confirmar(context, tr('Apagar este comentário?'), leva == 0 ? tr('Não dá para desfazer.') : tr('As respostas a ele ({0}) também somem. Não dá para desfazer.', [leva]), tr('Apagar')) || !mounted) return;
    if (!await tentar(context, () => Nuvem.i.apagarComentario(c.id)) || !mounted) return;
    setState(() {
      _lista.remove(c);
      for (final x in _lista) {
        x.respostas.remove(c);
      }
      if (_alvo == c || c.respostas.contains(_alvo)) _alvo = null;
    });
    Posts.i.comentou(widget.p, -1 - leva);
  }

  Widget _acao(String texto, String nome, VoidCallback f) => Toque(
        aoTocar: f,
        nome: nome,
        child: Padding(padding: const EdgeInsets.fromLTRB(0, 7, 16, 7), child: Text(texto, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Cores.texto2))),
      );

  void _opcoes(_Comentario c) => folha<void>(context, tr('Comentário'), (d) {
        Widget o(String icone, String nome, VoidCallback f) => LinhaMenu(icone, nome, margem: 2, cor: Cores.erro, aoTocar: () {
              Navigator.pop(d);
              f();
            });
        return Column(children: [
          if (c.meu || widget.p.autorId == Nuvem.i.usuarioId) o(Ic.lixo, tr('Apagar'), () => _apagar(c)),
          if (!c.meu) o(Ic.bandeira, tr('Denunciar'), () => denunciar(context, 'comentario', c.id, tr('este comentário'))),
        ]);
      });

  Widget _linha(_Comentario c, {bool resposta = false}) => Padding(
        padding: EdgeInsets.fromLTRB(widget.margem + (resposta ? 46 : 0), 14, widget.margem, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Toque(aoTocar: () => abrirPerfil(context, c.autor), nome: tr('Perfil de {0}', [c.autor]), child: Foto(c.autor, Posts.i.fotoDe(c.autor), tamanho: resposta ? 30 : 36)),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(style: forte, children: [
                WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: const EdgeInsets.only(right: 8), child: NomeDe(c.autor, estilo: DefaultTextStyle.of(context).style.merge(forte)))),
                if (c.autor == widget.p.autor)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Container(margin: const EdgeInsets.only(right: 8), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: Cores.mentaFundo, borderRadius: BorderRadius.circular(6)), child: Text(tr('Autor'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Cores.menta))),
                  ),
                TextSpan(text: haQuanto(c.quando), style: TextStyle(fontWeight: FontWeight.w400, fontSize: 13, color: Cores.texto2)),
              ])),
              Text(c.texto, style: const TextStyle(height: 1.4)),
              Row(children: [
                _acao(tr('Responder'), tr('Responder a {0}', [c.autor]), () {
                  setState(() => _alvo = c);
                  _foco.requestFocus();
                }),
                Toque(aoTocar: () => _opcoes(c), nome: tr('Mais opções do comentário de {0}', [c.autor]), child: Padding(padding: const EdgeInsets.fromLTRB(6, 5, 12, 5), child: Icone(Ic.pontos, tamanho: 20, cor: Cores.texto2))),
                // O coracao de quem fez o post ou o jogo.
                if (c.doDono && c.autor != widget.p.autor)
                  Tooltip(
                    message: tr('{0} curtiu', [widget.p.autor]),
                    child: Stack(clipBehavior: Clip.none, children: [
                      Foto(widget.p.autor, Posts.i.fotoDe(widget.p.autor), tamanho: 22, semMoldura: true),
                      Positioned(right: -6, bottom: -3, child: Icone(Ic.coracao, tamanho: 13, cor: Cores.menta, cheio: true)),
                    ]),
                  ),
                const Spacer(),
                CurtirComentario(n: c.curtidas, eu: c.curti, autor: c.autor, aoTocar: () => _curtir(c)),
              ]),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final eu = Nuvem.i.usuario;
    return Column(children: [
      Expanded(
        child: ListView(padding: EdgeInsets.only(top: widget.topo, bottom: 24), children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.cabeca != null) widget.cabeca!,
            Padding(
              key: widget.titulo_,
              padding: EdgeInsets.symmetric(horizontal: widget.margem),
              child: Row(children: [
                Text(tr('Comentários'), style: titulo(19)),
                if (_lista.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 9), child: Text(curto(_lista.fold(0, (a, c) => a + 1 + c.respostas.length)), style: titulo(19).copyWith(color: Cores.texto2))),
              ]),
            ),
          ]),
          if (_carregando)
            const Carregando()
          else if (_erro != null)
            Falhou(_erro!, deNovo: _carregar)
          else if (_lista.isEmpty)
            Padding(padding: EdgeInsets.symmetric(vertical: 20, horizontal: widget.margem), child: Text(tr('Ninguém comentou ainda.'), style: apagado))
          else
            for (final c in _lista) ...[_linha(c), for (final r in c.respostas) _linha(r, resposta: true)],
        ]),
      ),
      DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: Cores.linha))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_alvo != null)
              Row(children: [
                Expanded(child: Text(tr('Respondendo a {0}', [_alvo!.autor]), style: apagado)),
                BotaoIcone(Ic.fechar, tr('Cancelar resposta'), aoTocar: () => setState(() => _alvo = null)),
              ]),
            Row(children: [
              if (eu != null) ...[Foto(eu, Posts.i.fotoDe(eu), tamanho: 36), const SizedBox(width: 10)],
              Expanded(child: TextField(controller: _campo, focusNode: _foco, maxLength: 500, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: tr('Escreva um comentário'), counterText: ''))),
              const SizedBox(width: 10),
              Semantics(
                button: true,
                label: tr('Enviar comentário'),
                child: Toque(
                  aoTocar: _enviando ? null : _enviar,
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Cores.menta, borderRadius: BorderRadius.circular(12)),
                    child: _enviando ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Cores.sobreMenta)) : Icone(Ic.enviar, cor: Cores.sobreMenta),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    ]);
  }
}
