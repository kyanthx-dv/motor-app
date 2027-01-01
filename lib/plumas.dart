import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cartoes.dart';
import 'conversas.dart';
import 'icones.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'ninho.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'prefs.dart';
import 'privacidade.dart';
import 'rankings.dart';
import 'tema.dart';

/// O dourado das plumas, que tambem se le no tema claro.
Color get ouro => Cores.claro ? const Color(0xFF8A5200) : Cores.ambar;

/// A moeda da Veyra.
class Pluma extends StatelessWidget {
  const Pluma({super.key, this.tamanho = 24});
  final double tamanho;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(tamanho), painter: const _PintaPluma());
}

final _folha = caminhoSvg('M6.2 15.7C4.7 9.2 9.7 3.6 20.9 2.7ZM21.3 3.8C21 8.3 19.6 11.4 17.5 13.6L14.5 13.2L15.2 15.5C13.2 17 10.6 17.8 7.7 17.5Z');

void _pintarFolha(Canvas c, Color cor) {
  c.drawPath(_folha, Paint()..color = cor);
  c.drawLine(const Offset(3.3, 20.8), const Offset(7.3, 16.8), Paint()..color = cor..strokeWidth = 2.3..strokeCap = StrokeCap.round);
}

class _PintaPluma extends CustomPainter {
  const _PintaPluma();

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 64);
    void bloco(double x, double y, double w, double h, double r, int cor) => c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), Paint()..color = Color(cor));
    bloco(4, 8, 56, 54, 20, 0xFFB9781F);
    bloco(4, 2, 56, 54, 20, 0xFFFFC857);
    bloco(9, 7, 46, 44, 15.5, 0xFFF2AE3B);
    c.translate(12.5, 9.5);
    c.scale(1.64);
    _pintarFolha(c, const Color(0xFF6B3E0C));
  }

  @override
  bool shouldRepaint(_PintaPluma o) => false;
}

// ------------------------------------------------------------------ dados
class Doadores {
  Doadores(Map j)
      : pessoas = (j['pessoas'] as num?)?.toInt() ?? 0,
        total = (j['total'] as num?)?.toInt() ?? 0,
        postos = [for (final x in j['linhas'] as List? ?? const []) Posto(x as Map)],
        lugar = ((j['eu'] as Map?)?['n'] as num?)?.toInt(),
        meu = (j['eu'] as Map?)?['pontos'] as num?;
  final int pessoas, total;
  final List<Posto> postos;
  final int? lugar;
  final num? meu;
}

class Agradecimento {
  const Agradecimento(this.texto, this.cor, this.efeito);
  Agradecimento.de(Map? j)
      : texto = '${j?['texto'] ?? ''}'.trim(),
        cor = cores.containsKey(j?['cor']) ? j!['cor'] as String : 'ouro',
        efeito = efeitos.containsKey(j?['efeito']) ? j!['efeito'] as String : 'plumas';
  final String texto, cor, efeito;

  /// nome: (como se diz, fundo, letra)
  static const cores = {
    'ouro': ('Dourado', Color(0xFF2A1C08), Color(0xFFFFC857)),
    'menta': ('Verde', Color(0xFF0F3329), Color(0xFF6BE8BB)),
    'azul': ('Azul', Color(0xFF10264A), Color(0xFF8CC4FF)),
    'rosa': ('Rosa', Color(0xFF3D1630), Color(0xFFFF9CCB)),
    'roxo': ('Roxo', Color(0xFF2A1B4D), Color(0xFFC3A6FF)),
  };
  static const efeitos = {'plumas': 'Plumas', 'confetes': 'Confetes', 'coracoes': 'Corações', 'estrelas': 'Estrelas', 'nenhum': 'Nenhum'};
}

class Movimento {
  Movimento(Map j)
      : motivo = '${j['motivo']}',
        quanto = (j['quanto'] as num).toInt(),
        texto = '${j['texto'] ?? ''}',
        em = DateTime.tryParse('${j['em']}') ?? DateTime.now(),
        nome = j['nome'] as String?,
        avatar = j['avatar'] as String?,
        jogo = j['jogo_titulo'] as String?;
  final String motivo, texto;
  final int quanto;
  final DateTime em;
  final String? nome, avatar, jogo;

  String get _quem => nome == null ? tr('Alguém') : '$nome';
  String get titulo_ => switch (motivo) {
        'recebeu' => jogo == null ? tr('{0} doou a você', [_quem]) : tr('{0} doou ao seu jogo', [_quem]),
        'doou' => tr('Você doou a {0}', [jogo ?? _quem]),
        'deu' => tr('Você deu a {0}', [_quem]),
        'comprou' => nome == null ? tr('Comprou no Ninho') : tr('Presente para {0}', [_quem]),
        _ => tr('Presente da Veyra'),
      };
  String get detalhe => [if (motivo == 'recebeu' && jogo != null) jogo!, if (motivo != 'comprou' && texto.isNotEmpty) texto, haQuanto(em)].join(', ');
}

class DadosCarteira {
  DadosCarteira(Map j)
      : total = (j['total'] as num?)?.toInt() ?? 0,
        doar = (j['doar'] as num?)?.toInt() ?? 0,
        hoje = (j['hoje'] as num?)?.toInt() ?? 1000,
        doaEm = DateTime.tryParse('${j['doa_em']}'),
        oficial = j['oficial'] == true,
        taxas = (j['taxas'] as num?)?.toInt() ?? 0,
        agradecimento = Agradecimento.de(j['agradecimento'] as Map?),
        movimentos = [for (final m in j['movimentos'] as List? ?? const []) Movimento(m as Map)];

  /// [doar]: o que se pode passar a outra pessoa. O resto e so para gastar.
  final int total, doar, hoje, taxas;
  final DateTime? doaEm;
  final bool oficial;
  final Agradecimento agradecimento;
  final List<Movimento> movimentos;
}

int taxaDe(int quanto) => quanto ~/ 10;

// ------------------------------------------------------------------ carteira
void abrirCarteira(BuildContext c) => abrir<void>(c, const CarteiraTela());

class CarteiraTela extends StatefulWidget {
  const CarteiraTela({super.key});

  @override
  State<CarteiraTela> createState() => _CarteiraTelaState();
}

class _CarteiraTelaState extends State<CarteiraTela> {
  DadosCarteira? _d;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
    Nuvem.i.chegou.addListener(_ler);
  }

  @override
  void dispose() {
    Nuvem.i.chegou.removeListener(_ler);
    super.dispose();
  }

  Future<void> _ler() async {
    try {
      final d = await Nuvem.i.carteira();
      if (mounted) setState(() => (_d = d, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted && _d == null) setState(() => _erro = e.msg);
    }
  }

  Widget _linha(Movimento m) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          m.motivo == 'comprou' && m.nome == null ? SizedBox.square(dimension: 46, child: Center(child: Icone(Ic.presente, tamanho: 26, cor: ouro))) : m.nome == null || m.motivo == 'presente' ? const Pluma(tamanho: 46) : Foto(m.nome!, m.avatar, tamanho: 46),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.titulo_, maxLines: 2, overflow: TextOverflow.ellipsis, style: forte),
              Text(m.detalhe, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
            ]),
          ),
          const SizedBox(width: 10),
          Text('${m.quanto > 0 ? '+' : '−'}${pontosBonitos(m.quanto.abs())}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: m.quanto > 0 ? Cores.menta : Cores.texto)),
        ]),
      );

  Widget _corpo(DadosCarteira d) => RefreshIndicator(
        onRefresh: _ler,
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 36), children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: const Color(0xFF2A1C08), borderRadius: BorderRadius.circular(24)),
            child: Row(children: [
              const Pluma(tamanho: 76),
              const SizedBox(width: 18),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(d.oficial ? tr('Sem limite') : pontosBonitos(d.total), style: titulo(d.oficial ? 30 : 40).copyWith(color: Cores.ambar))),
                  Text(d.oficial ? tr('Conta oficial. Taxas recebidas: {0}', [pontosBonitos(d.taxas)]) : (d.total == 1 ? tr('pluma') : tr('plumas')), style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFFFE3A6))),
                ]),
              ),
            ]),
          ),
          if (!d.oficial && d.doar < d.total) Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 0), child: Text(tr('Você pode doar {0}. As que vêm de anúncios são só para gastar.', [pontosBonitos(d.doar)]), style: apagado)),
          const SizedBox(height: 18),
          DecoratedBox(
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              if (d.oficial) _opcao(Ic.enviar, tr('Dar plumas'), () => abrir<void>(context, const DarPlumas()).then((_) => _ler())),
              if (telaLarga(context)) _opcao(Ic.presente, tr('Ninho'), () => abrirNinho(context)),
              _opcao(Ic.coracao, tr('O seu agradecimento'), () => abrir<void>(context, AgradecimentoTela(d.agradecimento)).then((_) => _ler())),
              _opcao(Ic.podio, tr('Quem doou a você'), () => quemDoou(context, pessoa: Nuvem.i.usuarioId)),
            ]),
          ),
          const SizedBox(height: 24),
          Text(tr('Movimentos'), style: titulo(20)),
          const SizedBox(height: 6),
          if (d.movimentos.isEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(tr('Ainda nada. Por enquanto as plumas vêm dos eventos da Veyra e de quem doa a você.'), style: apagado.copyWith(height: 1.4))),
          for (final m in d.movimentos) _linha(m),
        ]),
      );

  Widget _opcao(String icone, String nome, VoidCallback f) => Toque(
        aoTocar: f,
        raio: 18,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [Icone(icone, cor: Cores.menta), const SizedBox(width: 14), Expanded(child: Text(nome, style: forte)), Icone(Ic.seta, tamanho: 20, cor: Cores.texto2)]),
        ),
      );

  @override
  Widget build(BuildContext context) => Pagina(nome: tr('Carteira'), largura: 620, child: _erro != null ? Falhou(_erro!, deNovo: _ler) : (_d == null ? const Align(alignment: Alignment.topCenter, child: Carregando()) : _corpo(_d!)));
}

// ------------------------------------------------------------------ doar
/// Doar a um jogo ([jogo]) ou a uma pessoa. [aoDoar] corre depois de dar certo.
Future<void> doar(BuildContext c, {Jogo? jogo, required String pessoaId, required String usuario, VoidCallback? aoDoar}) async {
  if (!comConta(c, tr('doar'))) return;
  final r = await folha<(int, int, Agradecimento)>(c, tr('Doar a {0}', [jogo?.titulo ?? '$usuario']), (_) => _Doar(jogo: jogo?.id, pessoaId: pessoaId, usuario: usuario));
  if (r == null) return;
  aoDoar?.call();
  if (c.mounted) await agradecer(c, r.$3, usuario: usuario, pessoaId: pessoaId, quanto: r.$1);
}

class _Doar extends StatefulWidget {
  const _Doar({required this.jogo, required this.pessoaId, required this.usuario});
  final String? jogo;
  final String pessoaId, usuario;

  @override
  State<_Doar> createState() => _DoarState();
}

class _DoarState extends State<_Doar> {
  static const _prontos = [10, 50, 100];
  final _outro = TextEditingController();
  DadosCarteira? _d;
  int _qual = 1;
  bool _ocupado = false;
  String? _erro;

  /// O mesmo pedido repetido (a rede falhou e a pessoa tentou de novo) nao doa duas vezes.
  String _pedido = novoId();

  @override
  void initState() {
    super.initState();
    _ler();
  }

  @override
  void dispose() {
    _outro.dispose();
    super.dispose();
  }

  Future<void> _ler() async {
    try {
      final d = await Nuvem.i.carteira();
      if (mounted) setState(() => _d = d);
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  int get _quanto => _qual < 3 ? _prontos[_qual] : int.tryParse(_outro.text) ?? 0;

  void _escolher(int n) => setState(() {
        _qual = n;
        _pedido = novoId();
        _erro = null;
      });

  /// Porque nao da para doar; nulo = da.
  String? get _porque {
    final d = _d, q = _quanto;
    if (d == null || d.oficial) return null;
    if (d.doaEm case final x? when x.isAfter(DateTime.now())) {
      final h = x.difference(DateTime.now()).inHours + 1;
      return h > 24 ? tr('Contas novas podem doar depois de 3 dias. Faltam {0} dias.', [(h / 24).ceil()]) : tr('Contas novas podem doar depois de 3 dias. Faltam {0} h.', [h]);
    }
    if (d.doar < 10) return tr('Ainda não tem plumas para doar. Por enquanto elas vêm dos eventos da Veyra e de quem doa a você.');
    if (q > 0 && q < 10) return tr('O mínimo é 10.');
    if (q > d.doar) return tr('Você pode doar até {0}.', [pontosBonitos(d.doar)]);
    if (q > d.hoje) return tr('Hoje ainda pode doar {0}.', [pontosBonitos(d.hoje)]);
    return null;
  }

  Future<void> _vai() async {
    final q = _quanto;
    setState(() => (_ocupado = true, _erro = null));
    try {
      final r = await Nuvem.i.doar(_pedido, jogo: widget.jogo, pessoa: widget.jogo == null ? widget.pessoaId : null, quanto: q);
      if (mounted) Navigator.of(context).pop(((r['quanto'] as num).toInt(), (r['recebe'] as num).toInt(), Agradecimento.de(r['agradecimento'] as Map?)));
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => (_ocupado = false, _erro = e.msg));
    }
  }

  Widget _quadro(int i) {
    final sim = _qual == i;
    return Expanded(
      child: Semantics(
        selected: sim,
        child: Toque(
          aoTocar: _ocupado ? null : () => _escolher(i),
          raio: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            decoration: BoxDecoration(color: sim ? Cores.mentaFundo : Cores.cartao2, borderRadius: BorderRadius.circular(16), border: Border.all(width: 2, color: sim ? Cores.menta : Colors.transparent)),
            child: Column(children: [
              const Pluma(tamanho: 26),
              const SizedBox(height: 7),
              FittedBox(fit: BoxFit.scaleDown, child: Text(i < 3 ? '${_prontos[i]}' : tr('Outro#valor'), maxLines: 1, style: titulo(18).copyWith(color: sim ? Cores.menta : Cores.texto))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _conta(String a, int n, {bool f = false, bool leve = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(children: [
          Expanded(child: Text(a, style: TextStyle(fontWeight: f ? FontWeight.w800 : FontWeight.w400, fontSize: f ? 16.5 : 15.5, color: leve ? Cores.texto2 : null))),
          Text(pontosBonitos(n), style: TextStyle(fontWeight: f ? FontWeight.w800 : FontWeight.w400, fontSize: f ? 16.5 : 15.5, color: leve ? Cores.texto2 : null)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final q = _quanto, d = _d, porque = _porque;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 6),
      Row(children: [for (var i = 0; i < 4; i++) ...[if (i > 0) const SizedBox(width: 10), _quadro(i)]]),
      if (_qual == 3) ...[
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('quanto'),
          controller: _outro,
          autofocus: true,
          enabled: !_ocupado,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(d?.oficial == true ? 6 : 4)],
          decoration: InputDecoration(fillColor: Cores.fundo, hintText: tr('Quantas plumas?')),
          onChanged: (_) => _escolher(3),
        ),
      ],
      const SizedBox(height: 18),
      _conta(tr('Você dá'), q),
      _conta(tr('Taxa da Veyra, 10%'), taxaDe(q), leve: true),
      _conta(tr('{0} recebe', [widget.usuario]), q - taxaDe(q), f: true),
      const SizedBox(height: 6),
      if ((_erro ?? porque) case final m?) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(tr(m), style: TextStyle(color: _erro != null ? Cores.erro : Cores.texto, fontWeight: FontWeight.w700, height: 1.35))),
      Botao(q == 0 ? tr('Doar') : tr('Doar {0} plumas', [pontosBonitos(q)]), altura: 54, ocupado: _ocupado || (d == null && _erro == null), aoTocar: d == null || porque != null || q < 10 ? null : _vai),
      const SizedBox(height: 12),
      Text(d == null ? '' : (d.oficial ? tr('Doar não se desfaz. O seu nome aparece em Quem doou.') : tr('Você pode doar {0}. Doar não se desfaz, e o seu nome aparece em Quem doou.', [pontosBonitos(d.doar)])), textAlign: TextAlign.center, style: apagado.copyWith(fontSize: 14, height: 1.35)),
    ]);
  }
}

// ------------------------------------------------------------------ quem doou
/// [doar_]: mostra o botao de doar no fim.
Future<void> quemDoou(BuildContext c, {String? jogo, String? pessoa, VoidCallback? doar_}) async {
  final sim = await folha<bool>(c, tr('Quem doou'), (d) => _QuemDoou(jogo: jogo, pessoa: pessoa, doar: doar_ != null));
  if (sim == true) doar_?.call();
}

class _QuemDoou extends StatefulWidget {
  const _QuemDoou({this.jogo, this.pessoa, required this.doar});
  final String? jogo, pessoa;
  final bool doar;

  @override
  State<_QuemDoou> createState() => _QuemDoouState();
}

class _QuemDoouState extends State<_QuemDoou> {
  Doadores? _d;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final d = await Nuvem.i.doadores(jogo: widget.jogo, pessoa: widget.pessoa);
      if (mounted) setState(() => (_d = d, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (_erro != null) return Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Text(tr(_erro!), style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700)));
    if (d == null) return const Carregando();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (d.postos.isEmpty && d.pessoas == 0)
        Padding(padding: const EdgeInsets.only(bottom: 16, top: 4), child: Text(tr('Ainda ninguém doou.'), style: apagado))
      else ...[
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(d.pessoas == 1 ? tr('1 pessoa, {0} plumas', [pontosBonitos(d.total)]) : tr('{0} pessoas, {1} plumas', [d.pessoas, pontosBonitos(d.total)]), style: apagado)),
        for (final p in d.postos) LinhaPosto.de(p),
        if (d.meu != null && !d.postos.any((p) => p.eu)) LinhaPosto(n: d.lugar, usuario: Nuvem.i.usuario ?? '', avatar: Posts.i.fotoDe(Nuvem.i.usuario ?? ''), pontos: d.meu!, eu: true),
        const SizedBox(height: 14),
      ],
      if (widget.doar) Botao(tr('Doar'), altura: 54, aoTocar: () => Navigator.of(context).pop(true)),
    ]);
  }
}

/// Os tres que mais doaram, a flutuar por cima da capa.
class DoadoresFlutuantes extends StatefulWidget {
  const DoadoresFlutuantes(this.d, {super.key, required this.aoTocar});
  final Doadores d;
  final VoidCallback aoTocar;

  @override
  State<DoadoresFlutuantes> createState() => _DoadoresFlutuantesState();
}

class _DoadoresFlutuantesState extends State<DoadoresFlutuantes> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 7));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    semMovimento(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Longe do botao de voltar, em cima, e da folha da pagina, em baixo.
  static const _onde = [Alignment(-0.78, -0.02), Alignment(0.62, -0.3), Alignment(0.16, 0.4)];

  @override
  Widget build(BuildContext context) => Stack(children: [
        for (final (i, p) in widget.d.postos.take(3).indexed)
          Align(
            alignment: _onde[i],
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, filho) => Transform.translate(offset: Offset(0, 5 * math.sin(2 * math.pi * (_c.value + i / 3))), child: filho),
              child: Toque(
                aoTocar: widget.aoTocar,
                raio: 22,
                nome: tr('{0} doou {1} plumas', ['${p.nome}', p.pontos]),
                child: ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                    decoration: BoxDecoration(color: const Color(0xD90B1220), borderRadius: BorderRadius.circular(22)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [Foto(p.nome, p.avatar, tamanho: 34), const SizedBox(width: 7), Text(curto(p.pontos.toInt()), style: const TextStyle(fontWeight: FontWeight.w800, color: Cores.ambar))]),
                  ),
                ),
              ),
            ),
          ),
      ]);
}

// ------------------------------------------------------------------ agradecimento
/// O que aparece depois de doar: a mensagem, a cor e o efeito de quem recebeu.
Future<void> agradecer(BuildContext c, Agradecimento a, {required String usuario, required String pessoaId, required int quanto}) => showGeneralDialog<void>(
      context: c,
      barrierDismissible: true,
      barrierLabel: tr('Fechar'),
      barrierColor: const Color(0xB3000000),
      transitionDuration: Duration(milliseconds: semMovimento(c) ? 0 : 260),
      transitionBuilder: (_, x, __, filho) => FadeTransition(opacity: x, child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(CurvedAnimation(parent: x, curve: Curves.easeOutBack)), child: filho)),
      pageBuilder: (d, _, __) => Stack(children: [
        Positioned.fill(child: IgnorePointer(child: Efeito(a.efeito, Agradecimento.cores[a.cor]!.$3))),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Material(
                  color: Colors.transparent,
                  child: CartaoObrigado(
                    a,
                    usuario: usuario,
                    quanto: quanto,
                    aoFechar: () => Navigator.pop(d),
                    aoDenunciar: a.texto.isEmpty
                        ? null
                        : () {
                            Navigator.pop(d);
                            denunciar(c, 'perfil', pessoaId, tr('esta mensagem'));
                          },
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );

class CartaoObrigado extends StatelessWidget {
  const CartaoObrigado(this.a, {super.key, required this.usuario, required this.quanto, this.aoFechar, this.aoDenunciar});
  final Agradecimento a;
  final String usuario;
  final int quanto;
  final VoidCallback? aoFechar, aoDenunciar;

  @override
  Widget build(BuildContext context) {
    final (_, fundo, letra) = Agradecimento.cores[a.cor]!;
    const branco = Color(0xFFF1F4F9);
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 16),
      decoration: BoxDecoration(color: fundo, borderRadius: BorderRadius.circular(26)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Foto(usuario, Posts.i.fotoDe(usuario), tamanho: 76),
        const SizedBox(height: 10),
        Text('$usuario', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: branco)),
        const SizedBox(height: 14),
        Text(a.texto.isEmpty ? tr('Obrigado pelo apoio!') : a.texto, textAlign: TextAlign.center, style: titulo(23).copyWith(color: letra)),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Pluma(tamanho: 28),
          const SizedBox(width: 9),
          Flexible(child: Text(tr('Você doou {0} plumas', [pontosBonitos(quanto)]), style: const TextStyle(fontWeight: FontWeight.w700, color: branco))),
        ]),
        const SizedBox(height: 18),
        Toque(
          aoTocar: aoFechar,
          raio: 12,
          child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: letra, borderRadius: BorderRadius.circular(12)), child: Text(tr('Continuar'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fundo))),
        ),
        if (aoDenunciar != null) TextButton(style: TextButton.styleFrom(foregroundColor: const Color(0xFFB9C3D4)), onPressed: aoDenunciar, child: Text(tr('Denunciar a mensagem'))) else const SizedBox(height: 8),
      ]),
    );
  }
}

/// Plumas, confetes, coracoes ou estrelas a cair uma vez.
class Efeito extends StatefulWidget {
  const Efeito(this.nome, this.cor, {super.key});
  final String nome;
  final Color cor;

  @override
  State<Efeito> createState() => _EfeitoState();
}

class _EfeitoState extends State<Efeito> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!semMovimento(context) && _c.value == 0) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.nome == 'nenhum' || semMovimento(context) ? const SizedBox.shrink() : RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _PintaEfeito(widget.nome, widget.cor, _c)));
}

class _PintaEfeito extends CustomPainter {
  _PintaEfeito(this.nome, this.cor, this.t) : super(repaint: t);
  final String nome;
  final Color cor;
  final Animation<double> t;

  static final _coracao = caminhoSvg(Ic.coracao);
  static final _estrela = caminhoSvg('M12 3L14.7 8.9L21 9.6L16.3 13.9L17.6 20.2L12 17L6.4 20.2L7.7 13.9L3 9.6L9.3 8.9L12 3Z');
  static const _festa = [Color(0xFFFFC857), Color(0xFF6BE8BB), Color(0xFF8CC4FF), Color(0xFFFF9CCB), Color(0xFFC3A6FF)];

  @override
  void paint(Canvas c, Size s) {
    if (t.value == 0 || t.value == 1) return;
    final r = math.Random(8);
    for (var i = 0; i < 44; i++) {
      final x0 = r.nextDouble(), atraso = r.nextDouble() * 0.4, tam = 0.7 + r.nextDouble() * 0.9, gira = (r.nextDouble() - 0.5) * 7, balanco = 14 + r.nextDouble() * 26;
      final v = (t.value - atraso) / 0.6;
      if (v <= 0 || v >= 1) continue;
      final alfa = v > 0.75 ? (1 - v) * 4 : 1.0;
      final tinta = Paint()..color = (nome == 'confetes' ? _festa[i % 5] : Color.lerp(cor, Colors.white, (i % 3) * 0.22)!).withValues(alpha: alfa);
      c.save();
      c.translate(x0 * s.width + math.sin(v * 6 + i) * balanco, -30 + v * (s.height + 60));
      c.rotate(gira * v + i);
      c.scale(tam);
      c.translate(-12, -12);
      switch (nome) {
        case 'confetes':
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(7, 9, 11, 6), const Radius.circular(1.5)), tinta);
        case 'coracoes':
          c.drawPath(_coracao, tinta);
        case 'estrelas':
          c.drawPath(_estrela, tinta);
        default:
          _pintarFolha(c, tinta.color);
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_PintaEfeito o) => o.nome != nome || o.cor != cor;
}

/// Onde o criador escreve o seu obrigado.
class AgradecimentoTela extends StatefulWidget {
  const AgradecimentoTela(this.a, {super.key});
  final Agradecimento a;

  @override
  State<AgradecimentoTela> createState() => _AgradecimentoTelaState();
}

class _AgradecimentoTelaState extends State<AgradecimentoTela> {
  late final _texto = TextEditingController(text: widget.a.texto);
  late String _cor = widget.a.cor, _efeito = widget.a.efeito;
  bool _ocupado = false;

  Agradecimento get _agora => Agradecimento(_texto.text.trim(), _cor, _efeito);

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (temLink(_texto.text)) return aviso(context, tr('O agradecimento não pode ter links.'));
    setState(() => _ocupado = true);
    final deu = await tentar(context, () => Nuvem.i.porAgradecimento(_agora));
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (deu) {
      aviso(context, tr('Guardado.'));
      Navigator.of(context).pop();
    }
  }

  Widget _nome(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 20, 0, 9), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)));

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Agradecimento'),
        largura: 620,
        acao: Botao(tr('Guardar'), altura: 42, ocupado: _ocupado, aoTocar: _guardar),
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 36), children: [
          Text(tr('Aparece a quem doar a você ou a um jogo seu.'), style: apagado),
          const SizedBox(height: 14),
          Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: ExcludeFocus(child: IgnorePointer(child: CartaoObrigado(_agora, usuario: Nuvem.i.usuario ?? '', quanto: 50))))),
          const SizedBox(height: 12),
          Botao(tr('Ver com o efeito'), icone: Ic.tocar, principal: false, aoTocar: () => agradecer(context, Agradecimento('', _cor, _efeito).comTexto(_texto.text.trim()), usuario: Nuvem.i.usuario ?? '', pessoaId: Nuvem.i.usuarioId ?? '', quanto: 50)),
          _nome(tr('Mensagem')),
          TextField(controller: _texto, maxLength: 120, minLines: 2, maxLines: 4, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: tr('Obrigado pelo apoio!')), onChanged: (_) => setState(() {})),
          _nome(tr('Cor')),
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (final e in Agradecimento.cores.entries)
              Semantics(
                selected: _cor == e.key,
                child: Toque(
                  aoTocar: () => setState(() => _cor = e.key),
                  raio: 26,
                  nome: tr(e.value.$1),
                  child: Container(width: 52, height: 52, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: e.value.$2, border: Border.all(width: 3, color: _cor == e.key ? Cores.menta : Cores.linha)), child: Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: e.value.$3))),
                ),
              ),
          ]),
          _nome(tr('Efeito')),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final e in Agradecimento.efeitos.entries)
              Semantics(
                selected: _efeito == e.key,
                child: Toque(
                  aoTocar: () => setState(() => _efeito = e.key),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    decoration: BoxDecoration(color: _efeito == e.key ? Cores.mentaFundo : Cores.cartao, borderRadius: BorderRadius.circular(12)),
                    child: Text(tr(e.value), style: TextStyle(fontWeight: FontWeight.w800, color: _efeito == e.key ? Cores.menta : Cores.texto)),
                  ),
                ),
              ),
          ]),
        ]),
      );
}

extension on Agradecimento {
  Agradecimento comTexto(String t) => Agradecimento(t, cor, efeito);
}

// ------------------------------------------------------------------ conta oficial
/// So a conta oficial chega aqui, e o servidor confirma.
class DarPlumas extends StatefulWidget {
  const DarPlumas({super.key});

  @override
  State<DarPlumas> createState() => _DarPlumasState();
}

class _DarPlumasState extends State<DarPlumas> {
  final _quem = TextEditingController(), _quanto = TextEditingController(), _texto = TextEditingController();
  bool _ocupado = false;
  String _pedido = novoId();

  @override
  void dispose() {
    _quem.dispose();
    _quanto.dispose();
    _texto.dispose();
    super.dispose();
  }

  Future<void> _dar() async {
    final u = _quem.text.trim().replaceFirst('@', '').toLowerCase(), q = int.tryParse(_quanto.text) ?? 0;
    if (u.isEmpty || q < 1) return aviso(context, tr('Escreva o nome e quantas plumas.'));
    if (!await confirmar(context, tr('Dar {0} plumas a {1}?', [pontosBonitos(q), u]), tr('Não dá para desfazer. Fica registrado.'), tr('Dar#verbo')) || !mounted) return;
    setState(() => _ocupado = true);
    final deu = await tentar(context, () => Nuvem.i.darPlumas(_pedido, u, q, _texto.text.trim()));
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!deu) return;
    aviso(context, tr('{0} recebeu {1} plumas.', [u, pontosBonitos(q)]));
    _novo();
    _quem.clear();
    _quanto.clear();
  }

  void _novo() => _pedido = novoId();

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Dar plumas'),
        largura: 620,
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 36), children: [
          Text(tr('Para eventos e testes. Estas plumas podem ser doadas e gastas, mas nunca viram dinheiro.'), style: apagado.copyWith(height: 1.4)),
          const SizedBox(height: 16),
          TextField(key: const ValueKey('quem'), controller: _quem, autocorrect: false, onChanged: (_) => _novo(), decoration: InputDecoration(hintText: tr('nome'))),
          const SizedBox(height: 10),
          TextField(key: const ValueKey('quantas'), controller: _quanto, keyboardType: TextInputType.number, onChanged: (_) => _novo(), inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)], decoration: InputDecoration(hintText: tr('Quantas plumas?'))),
          const SizedBox(height: 10),
          TextField(controller: _texto, maxLength: 60, onChanged: (_) => _novo(), decoration: InputDecoration(hintText: tr('Porquê? (opcional, a pessoa vê)'))),
          const SizedBox(height: 8),
          Botao(tr('Dar plumas'), altura: 54, ocupado: _ocupado, aoTocar: _dar),
        ]),
      );
}

// ------------------------------------------------------------------ faixa de aviso
/// Desce do topo quando chegam plumas com a app aberta. Fica por cima de qualquer tela.
class FaixaDeAviso extends StatefulWidget {
  const FaixaDeAviso({super.key, required this.child, this.navegador});
  final Widget child;

  /// Para abrir a conversa: a faixa fica por fora das telas.
  final GlobalKey<NavigatorState>? navegador;

  @override
  State<FaixaDeAviso> createState() => _FaixaDeAvisoState();
}

class _FaixaDeAvisoState extends State<FaixaDeAviso> {
  Map<String, dynamic>? _n;
  bool _la = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    Nuvem.i.chegou.addListener(_chegou);
  }

  @override
  void dispose() {
    Nuvem.i.chegou.removeListener(_chegou);
    _t?.cancel();
    super.dispose();
  }

  void _chegou() {
    final n = Nuvem.i.chegou.value;
    if (n == null || !(n['tipo'] == 'mensagem' ? Prefs.i.avisoMensagens : Prefs.i.avisoPlumas)) return;
    _t?.cancel();
    setState(() => (_n = n, _la = true));
    _t = Timer(const Duration(seconds: 5), _fechar);
  }

  void _fechar() {
    _t?.cancel();
    if (mounted) setState(() => _la = false);
  }

  void _tocar() {
    final n = _n, c = widget.navegador?.currentContext;
    _fechar();
    if (n == null || c == null) return;
    n['tipo'] == 'mensagem' ? abrir<void>(c, ConversaTela('${n['de']}', '${(n['perfis'] as Map)['usuario']}')) : abrirCarteira(c);
  }

  @override
  Widget build(BuildContext context) {
    final n = _n, alto = MediaQuery.paddingOf(context).top;
    final msg = n?['tipo'] == 'mensagem';
    final q = '${(n?['perfis'] as Map?)?['usuario'] ?? ''}', quanto = pontosBonitos((n?['quanto'] as num?) ?? 0);
    return Stack(children: [
      widget.child,
      if (n != null)
        AnimatedPositioned(
          duration: Duration(milliseconds: semMovimento(context) ? 0 : 320),
          curve: Curves.easeOutCubic,
          left: 14,
          right: 14,
          top: _la ? alto + 12 : -110,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Material(
                color: Cores.cartao2,
                elevation: 10,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: _tocar,
                  child: Semantics(
                    liveRegion: _la,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                      child: Row(children: [
                        Foto(q, (n['perfis'] as Map?)?['avatar'] as String? ?? Posts.i.fotoDe(q), tamanho: 42),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(msg ? '$q' : n['tipo'] == 'plumas' ? tr('Você ganhou {0} plumas', [quanto]) : tr('{0} doou {1} plumas', ['$q', quanto]), maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
                            Text(msg ? '${n['texto']}' : n['tipo'] == 'plumas' ? tr('Um presente da Veyra') : (n['alvo_tipo'] == 'jogo' ? tr('A um jogo seu') : tr('A você')), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
                          ]),
                        ),
                        const SizedBox(width: 10),
                        if (msg) Icone(Ic.conversa, cor: Cores.menta) else const Pluma(tamanho: 34),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}
