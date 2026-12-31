import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cartoes.dart';
import 'icones.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'plumas.dart';
import 'posts.dart';
import 'tema.dart';

class Posto {
  Posto(Map j)
      : n = (j['n'] as num).toInt(),
        usuarioId = '${j['usuario']}',
        nome = '${j['nome']}',
        avatar = j['avatar'] as String?,
        pontos = j['pontos'] as num,
        eu = j['eu'] == true;
  final int n;
  final String usuarioId, nome;
  final String? avatar;
  final num pontos;
  final bool eu;
}

class Ranking {
  Ranking(Map j)
      : id = '${j['id']}',
        nome = '${j['nome']}',
        maior = j['maior'] != false,
        limite = j['limite'] as num?,
        postos = [for (final x in j['linhas'] as List? ?? const []) Posto(x as Map)],
        lugar = ((j['eu'] as Map?)?['n'] as num?)?.toInt(),
        meus = (j['eu'] as Map?)?['pontos'] as num?;
  final String id, nome;
  final bool maior;
  final num? limite, meus;
  final int? lugar;
  final List<Posto> postos;
}

/// O que muda a toda a hora na pagina de um jogo.
class AoVivoDoJogo {
  AoVivoDoJogo(Map j)
      : jogando = (j['jogando'] as num?)?.toInt() ?? 0,
        rankings = [for (final r in j['rankings'] as List? ?? const []) Ranking(r as Map)],
        doadores = Doadores(j['doadores'] as Map? ?? const {});
  final int jogando;
  final List<Ranking> rankings;
  final Doadores doadores;
}

/// 1840 -> "1 840"; 8.25 -> "8,25".
String pontosBonitos(num n) {
  final p = n.abs().toStringAsFixed(3).split('.');
  final i = p[0].replaceAllMapped(RegExp(r'(?<=\d)(?=(\d{3})+$)'), (_) => ' ');
  final d = p[1].replaceAll(RegExp(r'0+$'), '');
  return '${n < 0 ? '-' : ''}$i${d.isEmpty ? '' : '.$d'.decimal}';
}

const _medalhas = [Color(0xFFFFC857), Color(0xFFC9D3E3), Color(0xFFE0A070)];

class LinhaPosto extends StatelessWidget {
  const LinhaPosto({super.key, required this.n, required this.usuario, this.avatar, required this.pontos, this.eu = false, this.fim});
  LinhaPosto.de(Posto p, {super.key, this.fim})
      : n = p.n,
        usuario = p.nome,
        avatar = p.avatar,
        pontos = p.pontos,
        eu = p.eu;
  final int? n;
  final String usuario;
  final String? avatar;
  final num pontos;
  final bool eu;
  final Widget? fim;

  @override
  Widget build(BuildContext context) {
    final i = n, medalha = i != null && i <= 3 ? _medalhas[i - 1] : null;
    return Toque(
      aoTocar: eu ? null : () => abrirPerfil(context, usuario),
      raio: 14,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: eu ? Cores.mentaFundo : null, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Container(
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            alignment: Alignment.center,
            width: medalha == null ? null : 30,
            decoration: BoxDecoration(color: medalha, shape: BoxShape.circle),
            child: Text(i == null ? '-' : '$i', style: TextStyle(fontWeight: FontWeight.w800, color: medalha == null ? Cores.texto2 : const Color(0xFF14203A))),
          ),
          const SizedBox(width: 12),
          Foto(usuario, avatar, tamanho: 34),
          const SizedBox(width: 12),
          Expanded(child: Text(eu ? tr('Você') : '@$usuario', maxLines: 1, overflow: TextOverflow.ellipsis, style: forte)),
          const SizedBox(width: 8),
          Text(pontosBonitos(pontos), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
          if (fim != null) fim!,
        ]),
      ),
    );
  }
}

/// Os primeiros de um ranking e o meu lugar, se nao estiver entre eles.
List<Widget> _linhas(Ranking r, int quantos) => [
      for (final p in r.postos.take(quantos)) LinhaPosto.de(p),
      if (r.meus != null && !r.postos.take(quantos).any((p) => p.eu)) ...[
        Divider(height: 13, indent: 10, endIndent: 10, color: Cores.linha),
        LinhaPosto(n: r.lugar, usuario: Nuvem.i.usuario ?? '', avatar: Posts.i.fotoDe(Nuvem.i.usuario ?? ''), pontos: r.meus!, eu: true),
      ],
      if (r.postos.isEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12), child: Text(tr('Ainda ninguém. O primeiro lugar está livre.'), style: apagado)),
    ];

/// A secao da pagina do jogo.
class SecaoRankings extends StatefulWidget {
  const SecaoRankings(this.j, this.l, {super.key});
  final Jogo j;
  final List<Ranking> l;

  @override
  State<SecaoRankings> createState() => _SecaoRankingsState();
}

class _SecaoRankingsState extends State<SecaoRankings> {
  int _qual = 0;

  @override
  Widget build(BuildContext context) {
    final l = widget.l, r = l[_qual.clamp(0, l.length - 1)];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr('Ranking'), style: titulo(20)),
      const SizedBox(height: 8),
      if (l.length > 1)
        Abas([for (final x in l) x.nome], _qual.clamp(0, l.length - 1), (n) => setState(() => _qual = n), margem: 0)
      else
        Text(r.nome, style: apagado),
      const SizedBox(height: 6),
      ..._linhas(r, 5),
      if (r.postos.length > 5)
        Align(
          alignment: Alignment.centerLeft,
          child: Toque(
            aoTocar: () => abrir<void>(context, RankingTela(widget.j, r)),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12), child: Text(tr('Ver os 100 primeiros'), style: TextStyle(color: Cores.menta, fontWeight: FontWeight.w800))),
          ),
        ),
    ]);
  }
}

class RankingTela extends StatelessWidget {
  const RankingTela(this.j, this.r, {super.key});
  final Jogo j;
  final Ranking r;

  @override
  Widget build(BuildContext context) => Pagina(
        nome: r.nome,
        largura: 620,
        child: ListView(padding: const EdgeInsets.fromLTRB(10, 8, 10, 32), children: [
          Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 10), child: Text(j.titulo, style: apagado)),
          ..._linhas(r, 100),
        ]),
      );
}

/// O dono cuida dos rankings do seu jogo.
class CuidarRankings extends StatefulWidget {
  const CuidarRankings(this.j, {super.key});
  final Jogo j;

  @override
  State<CuidarRankings> createState() => _CuidarRankingsState();
}

class _CuidarRankingsState extends State<CuidarRankings> {
  List<Ranking>? _l;
  String? _erro;
  int _qual = 0;
  final _limite = TextEditingController();

  @override
  void initState() {
    super.initState();
    _ler();
  }

  @override
  void dispose() {
    _limite.dispose();
    super.dispose();
  }

  Future<void> _ler() async {
    try {
      final v = await Nuvem.i.aoVivoDoJogo(widget.j.id);
      if (!mounted) return;
      setState(() {
        _erro = null;
        _l = v?.rankings ?? const [];
        _escolher(_qual.clamp(0, _l!.isEmpty ? 0 : _l!.length - 1));
      });
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  void _escolher(int n) {
    _qual = n;
    final x = _l!.isEmpty ? null : _l![n].limite;
    _limite.text = x == null ? '' : pontosBonitos(x).replaceAll(' ', '');
  }

  Future<void> _guardarLimite(Ranking r) async {
    final t = _limite.text.trim().replaceAll(' ', '').replaceAll(',', '.');
    final n = num.tryParse(t);
    if (t.isNotEmpty && n == null) return aviso(context, tr('Escreva só um número.'));
    final fora = n == null ? 0 : r.postos.where((p) => r.maior ? p.pontos > n : p.pontos < n).length;
    if (fora > 0 && !await confirmar(context, tr('Apagar os que passam disso?'), tr('Há {0} nesse caso. Eles somem do ranking.', [fora]), tr('Apagar'))) return;
    if (!mounted || !await tentar(context, () => Nuvem.i.limiteDoRanking(r.id, n))) return;
    if (mounted) aviso(context, tr('Guardado.'));
    await _ler();
  }

  Future<void> _tirar(Ranking r, Posto? p) async {
    final sim = p == null
        ? await confirmar(context, tr('Recomeçar “{0}”?', [r.nome]), tr('Todos os resultados somem. Não dá para desfazer.'), tr('Recomeçar'))
        : await confirmar(context, tr('Apagar o resultado de @{0}?', [p.nome]), tr('Esta pessoa só volta a este ranking se você o recomeçar do zero.'), tr('Apagar'));
    if (!sim || !mounted) return;
    if (await tentar(context, () => Nuvem.i.apagarPontos(r.id, p?.usuarioId))) await _ler();
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return Pagina(
      nome: tr('Rankings'),
      largura: 620,
      child: _erro != null
          ? Falhou(_erro!, deNovo: _ler)
          : l == null
              ? const Align(alignment: Alignment.topCenter, child: Carregando())
              : l.isEmpty
                  ? Vazio(titulo_: tr('Este jogo não tem rankings'), texto: tr('No editor, abra ☰, Jogo, Rankings, crie um e use os blocos da categoria App. Depois publique a versão nova.'))
                  : _corpo(l[_qual], l),
    );
  }

  Widget _corpo(Ranking r, List<Ranking> l) => ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 32), children: [
        if (l.length > 1) Abas([for (final x in l) x.nome], _qual, (n) => setState(() => _escolher(n)), margem: 0) else Text(r.nome, style: titulo(20)),
        const SizedBox(height: 14),
        Text(r.maior ? tr('Ganha o maior número. Isto muda-se no editor, com o jogo.') : tr('Ganha o menor número. Isto muda-se no editor, com o jogo.'), style: apagado),
        const SizedBox(height: 20),
        Text(r.maior ? tr('O máximo possível no jogo') : tr('O mínimo possível no jogo'), style: forte),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              key: const ValueKey('limite'),
              controller: _limite,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              inputFormatters: [LengthLimitingTextInputFormatter(16)],
              decoration: InputDecoration(hintText: tr('Sem limite')),
              onSubmitted: (_) => _guardarLimite(r),
            ),
          ),
          const SizedBox(width: 10),
          Botao(tr('Guardar'), principal: false, aoTocar: () => _guardarLimite(r)),
        ]),
        const SizedBox(height: 8),
        Text(tr('Quem mandar um resultado melhor do que este é recusado. Ajuda contra trapaças, mas não apanha todas.'), style: apagado),
        const SizedBox(height: 26),
        Text(tr('Resultados'), style: titulo(20)),
        const SizedBox(height: 6),
        if (r.postos.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(tr('Ainda ninguém. O primeiro lugar está livre.'), style: apagado)),
        for (final p in r.postos) LinhaPosto.de(p, fim: BotaoIcone(Ic.lixo, tr('Apagar o resultado de @{0}', [p.nome]), aoTocar: () => _tirar(r, p))),
        if (r.postos.isNotEmpty) ...[
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: Toque(aoTocar: () => _tirar(r, null), child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(tr('Recomeçar o ranking do zero'), style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w800)))),
          ),
        ],
      ]);
}
