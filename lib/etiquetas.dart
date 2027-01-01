import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'icones.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

/// As categorias de um jogo: uma so, sempre desta lista. O servidor tem a mesma.
const categorias = <String, String>{'aventura': 'Aventura', 'terror': 'Terror', 'acao': 'Ação', 'plataforma': 'Plataforma', 'puzzle': 'Quebra-cabeça', 'corrida': 'Corrida', 'esporte': 'Esporte', 'simulacao': 'Simulação', 'historia': 'História', 'outro': 'Outro'};

/// Uma linha de pilulas para escolher. Nulo = todas.
class Pilulas extends StatelessWidget {
  const Pilulas(this.nomes, this.atual, this.mudar, {super.key, this.fila = false, this.margem = 0});
  final Map<String?, String> nomes;
  final String? atual;
  final void Function(String?) mudar;

  /// Numa so linha que rola, em vez de varias.
  final bool fila;
  final double margem;

  @override
  Widget build(BuildContext context) {
    final l = [
      for (final e in nomes.entries)
        Semantics(
          selected: e.key == atual,
          child: Toque(
            aoTocar: () => mudar(e.key),
            raio: 12,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
              decoration: BoxDecoration(color: e.key == atual ? Cores.mentaFundo : Cores.cartao, borderRadius: BorderRadius.circular(12)),
              child: Text(tr(e.value), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: e.key == atual ? Cores.menta : Cores.texto)),
            ),
          ),
        ),
    ];
    if (!fila) return Wrap(spacing: 9, runSpacing: 9, children: l);
    return SingleChildScrollView(scrollDirection: Axis.horizontal, padding: EdgeInsets.symmetric(horizontal: margem), child: Row(children: [for (final (i, x) in l.indexed) Padding(padding: EdgeInsets.only(left: i == 0 ? 0 : 9), child: x)]));
  }
}

final reEtiqueta = RegExp(r'#([\p{L}\p{N}_]{2,24})', unicode: true);

void abrirEtiqueta(BuildContext c, String e) => abrir<void>(c, EtiquetaTela(e.toLowerCase()));

/// Um texto em que cada hashtag abre tudo o que a usa.
class TextoComEtiquetas extends StatefulWidget {
  const TextoComEtiquetas(this.texto, {super.key, required this.estilo, this.linhas});
  final String texto;
  final TextStyle estilo;

  /// Com um limite o texto corta-se, e deixa de se poder selecionar.
  final int? linhas;

  @override
  State<TextoComEtiquetas> createState() => _TextoComEtiquetasState();
}

class _TextoComEtiquetasState extends State<TextoComEtiquetas> {
  final _toques = <String, TapGestureRecognizer>{};

  @override
  void dispose() {
    for (final t in _toques.values) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.texto, p = <TextSpan>[];
    var i = 0;
    for (final m in reEtiqueta.allMatches(t)) {
      if (m.start > i) p.add(TextSpan(text: t.substring(i, m.start)));
      final e = m.group(1)!;
      p.add(TextSpan(text: m.group(0), style: TextStyle(color: Cores.menta, fontWeight: FontWeight.w700), recognizer: _toques.putIfAbsent(e, () => TapGestureRecognizer()..onTap = () => abrirEtiqueta(context, e))));
      i = m.end;
    }
    if (p.isEmpty) return widget.linhas == null ? SelectableText(t, style: widget.estilo) : Text(t, maxLines: widget.linhas, overflow: TextOverflow.ellipsis, style: widget.estilo);
    if (i < t.length) p.add(TextSpan(text: t.substring(i)));
    final s = TextSpan(style: widget.estilo, children: p);
    return widget.linhas == null ? SelectableText.rich(s) : Text.rich(s, maxLines: widget.linhas, overflow: TextOverflow.ellipsis);
  }
}

/// Sugere as que ja existem, para a mesma coisa nao ter dez nomes. Some quando nao ha nenhuma.
class SugereEtiquetas extends StatefulWidget {
  const SugereEtiquetas(this.campo, {super.key});
  final TextEditingController campo;

  @override
  State<SugereEtiquetas> createState() => _SugereEtiquetasState();
}

class _SugereEtiquetasState extends State<SugereEtiquetas> {
  List<String> _l = [];

  @override
  void initState() {
    super.initState();
    widget.campo.addListener(_mudou);
    Nuvem.i.etiquetasUsadas().then((l) {
      if (mounted) setState(() => _l = l);
    }, onError: (Object _) {});
  }

  void _mudou() => setState(() {});

  @override
  void dispose() {
    widget.campo.removeListener(_mudou);
    super.dispose();
  }

  void _por(String e, String meio) {
    final t = widget.campo.text, base = meio.isEmpty ? t : t.substring(0, t.length - meio.length);
    final novo = '$base${base.isEmpty || base.endsWith(' ') || base.endsWith('\n') ? '' : ' '}#$e ';
    widget.campo.value = TextEditingValue(text: novo, selection: TextSelection.collapsed(offset: novo.length));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.campo.text, usadas = {for (final m in reEtiqueta.allMatches(t)) m.group(1)!.toLowerCase()};
    // A que se esta a escrever, no fim do texto.
    final meio = RegExp(r'#[\p{L}\p{N}_]*$', unicode: true).firstMatch(t)?.group(0) ?? '', comeco = meio.isEmpty ? '' : meio.substring(1).toLowerCase();
    final l = usadas.length >= 5 && meio.isEmpty ? const <String>[] : [for (final e in _l) if (e.startsWith(comeco) && e != comeco && !usadas.contains(e)) e].take(6).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Ponha até 5 hashtags, como {0}, para mais gente encontrar.', ['#${tr('Terror').toLowerCase()}']), style: TextStyle(fontSize: 14, color: Cores.texto2)),
        if (l.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in l)
                Toque(
                  aoTocar: () => _por(e, meio),
                  raio: 10,
                  child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(10)), child: Text('#$e', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Cores.menta))),
                ),
            ]),
          ),
      ]),
    );
  }
}

/// Tudo o que usa uma hashtag: jogos e posts.
class EtiquetaTela extends StatefulWidget {
  const EtiquetaTela(this.e, {super.key});
  final String e;

  @override
  State<EtiquetaTela> createState() => _EtiquetaTelaState();
}

class _EtiquetaTelaState extends State<EtiquetaTela> {
  List<Jogo>? _jogos;
  List<Post> _posts = [];
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final f = 'etiquetas=cs.${Uri.encodeQueryComponent('{${widget.e}}')}';
      final (j, p) = await (Jogos.i.buscar('publico=is.true&no_ar=is.true&retirado=is.false&$f', ordem: 'jogadas.desc'), Posts.i.buscar(f)).wait;
      if (mounted) setState(() => (_jogos = j, _posts = p, _erro = null));
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?)> catch (e) {
      final x = (e.errors.$1 ?? e.errors.$2)?.error;
      if (mounted) setState(() => _erro = x is ErroNuvem ? x.msg : tr('A busca falhou.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = _jogos;
    return Pagina(
      nome: '#${widget.e}',
      largura: 940,
      child: _erro != null
          ? Falhou(_erro!, deNovo: _ler)
          : j == null
              ? const Center(child: Carregando())
              : j.isEmpty && _posts.isEmpty
                  ? Vazio(titulo_: tr('Nada com "{0}"', ['#${widget.e}']), texto: tr('Seja a primeira pessoa a usar esta hashtag.'))
                  : ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 32), children: [
                      if (j.isNotEmpty) ...[Text(tr('Jogos'), style: titulo(20)), const SizedBox(height: 10), GradeJogos(j), const SizedBox(height: 24)],
                      if (_posts.isNotEmpty) ...[Text(tr('Posts'), style: titulo(20)), const SizedBox(height: 10), Mural(_posts)],
                    ]),
    );
  }
}

/// Coracao de um comentario.
class CurtirComentario extends StatelessWidget {
  const CurtirComentario({super.key, required this.n, required this.eu, required this.autor, required this.aoTocar});
  final int n;
  final bool eu;
  final String autor;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => Toque(
        aoTocar: aoTocar,
        nome: eu ? tr('Descurtir o comentário de {0}, {1}', [autor, n]) : tr('Curtir o comentário de {0}, {1}', [autor, n]),
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 5, 4, 5),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (n > 0) Padding(padding: const EdgeInsets.only(right: 5), child: Text(curto(n), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: eu ? Cores.menta : Cores.texto2))),
              Icone(Ic.coracao, tamanho: 19, cor: eu ? Cores.menta : Cores.texto2, cheio: eu),
            ]),
          ),
        ),
      );
}
