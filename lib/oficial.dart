import 'dart:async';

import 'package:flutter/material.dart';

import 'casca.dart';
import 'config.dart';
import 'icones.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'privacidade.dart';
import 'regras.dart';
import 'tema.dart';

/// O que um botao de um aviso faz. Um aviso so leva a lugares da app, ao Discord ou a um endereco https.
const acoesDoAviso = {
  'fechar': ('Fechar o aviso', Ic.fechar),
  'criar': ('Abrir Criar', Ic.criar),
  'comunidade': ('Abrir a Comunidade', Ic.comunidade),
  'conversas': ('Abrir as Conversas', Ic.conversa),
  'discord': ('Abrir o Discord', Ic.megafone),
  'link': ('Abrir um link', Ic.elo),
};

List<Map> botoesDo(Map a) => [for (final b in a['botoes'] is List ? a['botoes'] as List : const []) if (b is Map && acoesDoAviso.containsKey(b['a'])) b];

void _fazer(BuildContext context, Map b, void Function(int) ir) {
  switch (b['a']) {
    case 'criar':
      ir(Casca.criar);
    case 'comunidade':
      ir(Casca.comunidade);
    case 'conversas':
      ir(Casca.conversas);
    case 'discord':
      abrirDiscord(context);
    case 'link':
      final u = Uri.tryParse('${b['v']}');
      if (u != null && u.scheme == 'https' && u.host.isNotEmpty) abrirEndereco(context, '$u');
  }
}

/// O retrato da Veyra ou da moderacao, com o selo.
class RetratoOficial extends StatelessWidget {
  const RetratoOficial({super.key, this.moderacao = false, this.tamanho = 52});
  final bool moderacao;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Container(
        width: tamanho,
        height: tamanho,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: moderacao ? const Color(0xFF17304E) : const Color(0xFF13243F), shape: BoxShape.circle),
        child: moderacao ? Icone(Ic.escudo, tamanho: tamanho * 0.5, cor: const Color(0xFFA3C9FF)) : Image.asset('assets/logo.png', width: tamanho * 0.72, excludeFromSemantics: true),
      );
}

Widget nomeOficial(String nome) => Row(children: [
      Flexible(child: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte.copyWith(fontSize: 16))),
      const SizedBox(width: 6),
      SeloCheio(tamanho: 18, cor: Cores.menta, certo: Cores.sobreMenta),
    ]);

/// O aviso como a pessoa o ve. [tocar] nulo = so para ver antes de mandar.
class CartaoAviso extends StatelessWidget {
  const CartaoAviso(this.a, {super.key, required this.tocar});
  final Map a;
  final void Function(Map)? tocar;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const RetratoOficial(),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [nomeOficial('Veyra'), Text(tr('Aviso oficial'), style: TextStyle(fontSize: 14, color: Cores.texto2))])),
        ]),
        const SizedBox(height: 16),
        Text('${a['titulo']}', style: titulo(22)),
        if ('${a['texto'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${a['texto']}', style: const TextStyle(fontSize: 16, height: 1.45))),
        const SizedBox(height: 18),
        for (final (i, b) in botoesDo(a).indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 10), child: Botao('${b['t']}', principal: i == 0, aoTocar: tocar == null ? () {} : () => tocar!(b))),
      ]);
}

/// O aviso mais novo que ainda nao vi. Fica por cima da app ate escolher um botao ou fechar, e nao volta.
Future<void> mostrarAvisoNovo(BuildContext context, void Function(int) ir) async {
  final Map<String, dynamic>? a;
  try {
    a = (await Nuvem.i.meusAvisos()).where((x) => x['visto'] != true).firstOrNull;
  } on ErroNuvem {
    return;
  }
  if (a == null || !context.mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
  final b = await showDialog<Map>(
    context: context,
    builder: (d) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: CartaoAviso(a!, tocar: (b) => Navigator.pop(d, b))))),
  );
  try {
    await Nuvem.i.viAviso('${a['id']}', b == null ? null : '${b['t']}');
  } on ErroNuvem {
    // sem internet volta a aparecer da proxima vez
  }
  if (b != null && context.mounted) _fazer(context, b, ir);
}

/// As linhas da Veyra e da moderacao, no alto das conversas. So aparecem quando ha algo.
class LinhasOficiais extends StatefulWidget {
  const LinhasOficiais({super.key});

  @override
  State<LinhasOficiais> createState() => _LinhasOficiaisState();
}

class _LinhasOficiaisState extends State<LinhasOficiais> {
  List<Map<String, dynamic>> _avisos = const [], _recados = const [];

  @override
  void initState() {
    super.initState();
    _ler();
    Nuvem.i.avisosNovos.addListener(_ler);
    Nuvem.i.recadosNovos.addListener(_ler);
  }

  @override
  void dispose() {
    Nuvem.i.avisosNovos.removeListener(_ler);
    Nuvem.i.recadosNovos.removeListener(_ler);
    super.dispose();
  }

  Future<void> _ler() async {
    if (!Nuvem.i.logado) return;
    try {
      final (a, r) = await (Nuvem.i.meusAvisos(), Nuvem.i.meusRecados()).wait;
      if (mounted) setState(() => (_avisos = a, _recados = r));
    } on ParallelWaitError<Object?, Object?> {
      // sem internet ficam as que ja estavam
    }
  }

  Widget _linha(bool moderacao, String nome, String texto, Object? em, int novas, Widget tela) => Toque(
        aoTocar: () async {
          await abrir<void>(context, tela);
          await _ler();
        },
        nome: novas > 0 ? tr('{0}, {1} por ler', [nome, novas]) : nome,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Row(children: [
              RetratoOficial(moderacao: moderacao),
              const SizedBox(width: 13),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [nomeOficial(nome), Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: novas > 0 ? FontWeight.w700 : FontWeight.w400, color: novas > 0 ? Cores.texto : Cores.texto2))])),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(haQuanto(DateTime.tryParse('$em') ?? DateTime.now()), style: TextStyle(fontSize: 13, color: Cores.texto2)),
                if (novas > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Conta(novas)),
              ]),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final a = _avisos.firstOrNull, r = _recados.firstOrNull;
    if (a == null && r == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (a != null) _linha(false, 'Veyra', '${a['titulo']}', a['em'], _avisos.where((x) => x['visto'] != true).length, const AvisosDaVeyra()),
      if (r != null) _linha(true, tr('Moderação da Veyra'), tituloDoRecado(r), r['em'], _recados.where((x) => x['lido'] != true).length, const RecadosTela()),
      Container(height: 1, margin: const EdgeInsets.fromLTRB(18, 6, 18, 6), color: Cores.linha),
    ]);
  }
}

/// Uma pagina onde so se le: o cabecalho com o retrato, as mensagens e uma nota em baixo.
class _SoLeitura extends StatelessWidget {
  const _SoLeitura({required this.moderacao, required this.nome, required this.sob, required this.corpo, required this.nota});
  final bool moderacao;
  final String nome, sob, nota;
  final Widget corpo;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Cores.linha))),
                  child: Row(children: [
                    BotaoIcone(Ic.voltar, tr('Voltar'), aoTocar: () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 4),
                    RetratoOficial(moderacao: moderacao, tamanho: 40),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [nomeOficial(nome), Text(sob, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: Cores.texto2))])),
                  ]),
                ),
                Expanded(child: corpo),
                Padding(padding: const EdgeInsets.fromLTRB(28, 10, 28, 16), child: Text(nota, textAlign: TextAlign.center, style: apagado.copyWith(fontSize: 14))),
              ]),
            ),
          ),
        ),
      );
}

/// Os avisos que a Veyra mandou, do mais novo para o mais antigo.
class AvisosDaVeyra extends StatefulWidget {
  const AvisosDaVeyra({super.key});

  @override
  State<AvisosDaVeyra> createState() => _AvisosDaVeyraState();
}

class _AvisosDaVeyraState extends State<AvisosDaVeyra> {
  List<Map<String, dynamic>>? _l;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final l = await Nuvem.i.meusAvisos();
      if (mounted) setState(() => (_l = l, _erro = null));
      for (final a in l) {
        if (a['visto'] != true) await Nuvem.i.viAviso('${a['id']}');
      }
    } on ErroNuvem catch (e) {
      if (mounted && _l == null) setState(() => _erro = e.msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return _SoLeitura(
      moderacao: false,
      nome: 'Veyra',
      sob: tr('Avisos oficiais'),
      nota: tr('Aqui não se responde. Para falar com a equipe, use Pedir ajuda no menu.'),
      corpo: _erro != null
          ? Falhou(_erro!, deNovo: _ler)
          : l == null
              ? const Center(child: Carregando())
              : ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 16), children: [
                  for (final a in l)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(18)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(haQuanto(DateTime.tryParse('${a['em']}') ?? DateTime.now()), style: TextStyle(fontSize: 13.5, color: Cores.texto2)),
                        const SizedBox(height: 4),
                        Text('${a['titulo']}', style: titulo(19)),
                        if ('${a['texto'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${a['texto']}', style: const TextStyle(fontSize: 16, height: 1.45))),
                        for (final b in botoesDo(a))
                          if (b['a'] == 'discord' || b['a'] == 'link') Padding(padding: const EdgeInsets.only(top: 12), child: Botao('${b['t']}', principal: false, altura: 46, icone: Ic.abrir, aoTocar: () => _fazer(context, b, (_) {}))),
                      ]),
                    ),
                ]),
    );
  }
}

String _doque(Object? t) => switch (t) { 'post' => tr('um post seu'), 'jogo' => tr('um jogo seu'), 'comentario' => tr('um comentário seu'), 'conversa' => tr('mensagens suas'), _ => tr('coisas do seu perfil') };

String tituloDoRecado(Map r) => switch (r['tipo']) {
      'aviso' => tr('Você recebeu um aviso'),
      'removido' => tr('A equipe removeu {0}', [_doque(r['sobre'])]),
      'suspenso' => tr('A sua conta foi suspensa'),
      'banido' => tr('A sua conta foi banida'),
      'livre' => tr('A sua conta está livre outra vez'),
      _ => tr('Mensagem da equipe'),
    };

/// O que a moderacao mandou: nao se responde, mas pode-se contestar uma vez cada um.
class RecadosTela extends StatefulWidget {
  const RecadosTela({super.key});

  @override
  State<RecadosTela> createState() => _RecadosTelaState();
}

class _RecadosTelaState extends State<RecadosTela> {
  List<Map<String, dynamic>>? _l;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final l = await Nuvem.i.meusRecados(ler: true);
      if (mounted) setState(() => (_l = l, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted && _l == null) setState(() => _erro = e.msg);
    }
  }

  Future<void> _contestar(Map r) async {
    final foi = await folha<bool>(context, tr('Contestar'), (d) => PedirTexto(dica: tr('O que aconteceu? Conte com as suas palavras.'), nota: tr('Dá para contestar uma vez. A equipe lê e responde por aqui.'), botao: tr('Enviar'), maximo: 800, enviar: (t) => Nuvem.i.contestar('${r['id']}', t)));
    if (foi == true && mounted) {
      aviso(context, tr('Enviado. A equipe vai ler.'));
      await _ler();
    }
  }

  Widget _cartao(Map r) {
    final motivo = motivosDaDenuncia[r['motivo']], texto = '${r['texto'] ?? ''}', trecho = '${r['trecho'] ?? ''}', ate = DateTime.tryParse('${r['ate']}')?.toLocal();
    Widget linha(String t, {bool leve = false}) => Padding(padding: const EdgeInsets.only(top: 8), child: Text(t, style: TextStyle(fontSize: leve ? 14.5 : 16, height: 1.45, color: leve ? Cores.texto2 : null)));
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(haQuanto(DateTime.tryParse('${r['em']}') ?? DateTime.now()), style: TextStyle(fontSize: 13.5, color: Cores.texto2)),
        const SizedBox(height: 4),
        Text(tituloDoRecado(r), style: titulo(19)),
        if (texto.isNotEmpty) linha(texto),
        if (motivo != null) linha(tr('Motivo: {0}.', [tr(motivo)])),
        if (trecho.isNotEmpty) Container(margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11), decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(12)), child: Text(trecho, style: TextStyle(color: Cores.texto2))),
        if (ate != null) linha(tr('Até {0} não pode publicar, comentar nem conversar.', ['${ate.day.toString().padLeft(2, '0')}/${ate.month.toString().padLeft(2, '0')}/${ate.year}']), leve: true),
        if (r['tipo'] != 'livre' && r['tipo'] != 'mensagem') ...[
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Botao(tr('Ver as regras'), principal: false, altura: 46, compacto: true, aoTocar: () => abrir<void>(context, const Regras()))),
            if (r['contestado'] != true) ...[const SizedBox(width: 10), Expanded(child: Botao(tr('Contestar'), principal: false, altura: 46, compacto: true, aoTocar: () => _contestar(r)))],
          ]),
          if (r['contestado'] == true) linha(tr('Você contestou. A equipe vai responder aqui.'), leve: true),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return _SoLeitura(
      moderacao: true,
      nome: tr('Moderação da Veyra'),
      sob: tr('Só envia mensagens'),
      nota: tr('Aqui não se responde. Se acha que foi engano, toque em Contestar. A equipe nunca pede a sua senha.'),
      corpo: _erro != null
          ? Falhou(_erro!, deNovo: _ler)
          : l == null
              ? const Center(child: Carregando())
              : l.isEmpty
                  ? Vazio(titulo_: tr('Nada da moderação'), texto: tr('Se a equipe precisar de falar com você sobre as regras, aparece aqui.'))
                  : ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 16), children: [for (final r in l) _cartao(r)]),
    );
  }
}

/// Um campo de texto e um botao, para as folhas. Fecha com true quando deu certo.
class PedirTexto extends StatefulWidget {
  const PedirTexto({super.key, required this.dica, required this.botao, required this.enviar, this.nota, this.maximo = 600, this.vazio = false, this.antes});
  final String dica, botao;
  final String? nota;
  final int maximo;

  /// Pode ir sem texto.
  final bool vazio;
  final Widget Function(void Function() redesenhar)? antes;
  final Future<void> Function(String) enviar;

  @override
  State<PedirTexto> createState() => _PedirTextoState();
}

class _PedirTextoState extends State<PedirTexto> {
  final _t = TextEditingController();
  bool _ocupado = false;
  String? _erro;

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!widget.vazio && _t.text.trim().length < 3) return setState(() => _erro = tr('Escreva a mensagem.'));
    setState(() => (_ocupado = true, _erro = null));
    try {
      await widget.enviar(_t.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => (_erro = e.msg, _ocupado = false));
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (widget.antes != null) widget.antes!(() => setState(() {})),
        TextField(controller: _t, maxLength: widget.maximo, minLines: 3, maxLines: 7, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(fillColor: Cores.fundo, counterText: '', hintText: widget.dica)),
        if (widget.nota != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(widget.nota!, style: apagado.copyWith(fontSize: 14))),
        if (_erro != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr(_erro!), style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700))),
        const SizedBox(height: 14),
        Botao(widget.botao, aoTocar: _enviar, ocupado: _ocupado),
      ]);
}
