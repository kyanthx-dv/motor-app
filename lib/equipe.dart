import 'dart:async';

import 'package:flutter/material.dart';

import 'cargos.dart';
import 'cartoes.dart';
import 'conversas.dart';
import 'cuidar_ninho.dart';
import 'icones.dart';
import 'lingua.dart';
import 'moderar.dart';
import 'nuvem.dart';
import 'oficial.dart';
import 'pecas.dart';
import 'privacidade.dart';
import 'regras.dart';
import 'tema.dart';

void abrirPainel(BuildContext c) => abrir<void>(c, const PainelEquipe());

String _pessoas(int n) => n == 1 ? tr('1 pessoa') : tr('{0} pessoas', [n]);

/// O painel da equipe. Esconder um botao aqui e so conforto: quem manda e o servidor, que confirma o cargo em cada pedido.
class PainelEquipe extends StatefulWidget {
  const PainelEquipe({super.key});

  @override
  State<PainelEquipe> createState() => _PainelEquipeState();
}

class _PainelEquipeState extends State<PainelEquipe> {
  List<Map<String, dynamic>>? _l;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      unawaited(Nuvem.i.atualizarNaoLidas());
      final l = await Nuvem.i.registroDaEquipe();
      if (mounted) setState(() => _l = l);
    } on ErroNuvem {
      if (mounted) setState(() => _l ??= const []);
    }
  }

  Widget _quadro(String icone, Color cor, String nome, String texto, Widget tela, {int conta = 0}) => Toque(
        aoTocar: () async {
          await abrir<void>(context, tela);
          await _ler();
        },
        raio: 16,
        nome: conta > 0 ? tr('{0}, {1} por ler', [nome, conta]) : '$nome, $texto',
        child: ExcludeSemantics(
          child: Container(
            constraints: const BoxConstraints(minHeight: 138),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Icone(icone, cor: cor), const Spacer(), if (conta > 0) Conta(conta)]),
              const SizedBox(height: 14),
              Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte.copyWith(fontSize: 16)),
              Text(texto, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int?>(
        valueListenable: Nuvem.i.moderador,
        builder: (context, total, _) {
          final n = Nuvem.i, d = (total ?? 0) - n.porBanir;
          final quadros = [
            _quadro(Ic.escudo, Cores.erro, tr('Denúncias'), d <= 0 ? tr('Nada por resolver') : tr('{0} por resolver', [d]), const Moderacao(), conta: d),
            _quadro(Ic.pessoa, Cores.menta, tr('Pessoas'), tr('Buscar por nome ou ID'), const PessoasTela()),
            if (n.nivel >= 2) _quadro(Ic.megafone, Cores.menta, tr('Avisos'), tr('Para todos ou só alguns'), const AvisosMandados()),
            if (n.nivel >= 3) _quadro(Ic.presente, Cores.menta, tr('Ninho'), tr('Criar, vender e dar itens'), const CuidarNinho()),
            _quadro(Ic.coroa, Cargo.todos['fundador']!.cor, tr('Cargos'), n.nivel >= 3 ? tr('Dar e tirar') : tr('Só o Fundador muda'), const CargosTela()),
          ];
          return Pagina(
            nome: tr('Painel da equipe'),
            largura: 760,
            child: RefreshIndicator(
              onRefresh: _ler,
              child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 40), children: [
                LayoutBuilder(builder: (_, c) {
                  final k = c.maxWidth > 620 ? 4 : 2, w = (c.maxWidth - 12 * (k - 1)) / k - 0.01;
                  return Wrap(spacing: 12, runSpacing: 12, children: [for (final q in quadros) SizedBox(width: w, child: q)]);
                }),
                if (n.porBanir > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: CaixaLinhas([LinhaMenu(Ic.bloquear, tr('Pedidos para banir'), cor: Cores.erro, texto: tr('Esperam a confirmação de outro ADM'), fim: Conta(n.porBanir), aoTocar: () => abrir<void>(context, const RegistroTela()))]),
                  ),
                TituloCaixa(tr('Quem fez o quê'), fim: TextButton(onPressed: () => abrir<void>(context, const RegistroTela()), child: Text(tr('Ver tudo')))),
                if (_l == null) const Carregando() else if (_l!.isEmpty) Text(tr('Ainda nada.'), style: apagado) else CaixaLinhas([for (final x in _l!.take(5)) LinhaRegistro(x)]),
                const SizedBox(height: 16),
                Text(tr('Tudo o que a equipe faz fica registrado e não se apaga. Conversas privadas só se veem quando alguém as denuncia.'), style: apagado),
              ]),
            ),
          );
        },
      );
}

/// O que se fez, em palavras. O servidor guarda so o essencial.
String fraseDoRegistro(Map r) {
  final s = '@${r['sobre'] ?? '?'}', d = '${r['detalhe'] ?? ''}'.split(' ');
  final coisa = switch (d.first) { 'post' => tr('um post'), 'jogo' => tr('um jogo'), 'comentario' => tr('um comentário'), 'conversa' => tr('mensagens'), 'perfil' => tr('coisas do perfil'), _ => '' };
  final cargo = tr(Cargo.todos[d.first]?.nome ?? '');
  return switch (r['acao']) {
    'remover' => tr('removeu {0} de {1}', [coisa, s]),
    'suspender' => coisa.isNotEmpty ? tr('removeu {0} de {1} e suspendeu por 7 dias', [coisa, s]) : (d.first == '1' ? tr('suspendeu {0} por 1 dia', [s]) : tr('suspendeu {0} por {1} dias', [s, d.first])),
    'fechou' => tr('fechou uma denúncia sem mexer em nada'),
    'conversa' => tr('abriu uma conversa com {0}', [s]),
    'mensagem' => tr('mandou uma mensagem da moderação a {0}', [s]),
    'aviso' => tr('avisou {0}', [s]),
    'livrar' => tr('tirou a suspensão de {0}', [s]),
    'banir' => tr('baniu {0}', [s]),
    'pediu_banir' => tr('pediu para banir {0}', [s]),
    'deu_cargo' => tr('deu o cargo {0} a {1}', [cargo, s]),
    'tirou_cargo' => tr('tirou o cargo {0} a {1}', [cargo, s]),
    'item_criou' => tr('criou o item {0}', ['${r['detalhe']}']),
    'item_mudou' => tr('mudou o item {0}', ['${r['detalhe']}']),
    'item_deu' => tr('deu um item: {0}', ['${r['detalhe']}'.split(' ').skip(1).join(' ')]),
    'avisou' => tr('mandou um aviso: {0}', ['${r['detalhe']}'.split(': ').skip(1).join(': ')]),
    _ => '${r['acao']}',
  };
}

class LinhaRegistro extends StatelessWidget {
  const LinhaRegistro(this.r, {super.key});
  final Map r;

  @override
  Widget build(BuildContext context) {
    final por = r['por'] as String?, motivo = motivosDaDenuncia['${r['detalhe'] ?? ''}'.split(' ').last];
    final sobre = r['sobre'] as String?;
    return Toque(
      aoTocar: sobre == null ? null : () => abrir<void>(context, PessoasTela(texto: sobre)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          Foto(por ?? '?', r['avatar'] as String?, tamanho: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(text: por == null ? 'Veyra ' : '@$por ', style: forte, children: [TextSpan(text: fraseDoRegistro(r), style: const TextStyle(fontWeight: FontWeight.w400))])),
              Text([haQuanto(DateTime.tryParse('${r['em']}') ?? DateTime.now()), if (motivo != null) tr(motivo)].join(', '), style: TextStyle(fontSize: 13.5, color: Cores.texto2)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class RegistroTela extends StatefulWidget {
  const RegistroTela({super.key});

  @override
  State<RegistroTela> createState() => _RegistroTelaState();
}

class _RegistroTelaState extends State<RegistroTela> {
  List<Map<String, dynamic>>? _l;
  bool _mais = false, _lendo = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler([bool seguir = false]) async {
    if (_lendo) return;
    _lendo = true;
    try {
      final l = await Nuvem.i.registroDaEquipe(seguir ? (_l!.last['id'] as num).toInt() : null);
      if (mounted) setState(() => (_l = [if (seguir) ..._l!, ...l], _mais = l.length >= 40, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted) _l == null ? setState(() => _erro = e.msg) : aviso(context, e.msg);
    }
    _lendo = false;
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return Pagina(
      nome: tr('Quem fez o quê'),
      largura: 680,
      child: _erro != null
          ? Falhou(_erro!, deNovo: _ler)
          : l == null
              ? const Center(child: Carregando())
              : RefreshIndicator(
                  onRefresh: _ler,
                  child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 40), children: [
                    if (l.isNotEmpty) CaixaLinhas([for (final r in l) LinhaRegistro(r)]),
                    if (_mais) Padding(padding: const EdgeInsets.only(top: 14), child: Botao(tr('Ver mais'), principal: false, aoTocar: () => _ler(true))),
                  ]),
                ),
    );
  }
}

// ------------------------------------------------------------------ pessoas
/// Procura uma pessoa. Com [escolher], devolve a que for tocada; sem isso, abre a ficha.
class PessoasTela extends StatefulWidget {
  const PessoasTela({super.key, this.texto = '', this.escolher = false});
  final String texto;
  final bool escolher;

  @override
  State<PessoasTela> createState() => _PessoasTelaState();
}

class _PessoasTelaState extends State<PessoasTela> {
  late final _t = TextEditingController(text: widget.texto);
  List<Map<String, dynamic>>? _l;
  String? _erro;
  Timer? _espera;
  int _vez = 0;

  @override
  void initState() {
    super.initState();
    if (widget.texto.isNotEmpty) _ler();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _t.dispose();
    super.dispose();
  }

  Future<void> _ler() async {
    final vez = ++_vez;
    if (_t.text.trim().isEmpty) return setState(() => _l = null);
    try {
      final l = await Nuvem.i.procurarGente(_t.text);
      if (mounted && vez == _vez) setState(() => (_l = l, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted && vez == _vez) setState(() => _erro = e.msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    // O nome inteiro ou o ID: abre logo a ficha, sem mais um toque.
    final certa = !widget.escolher && l != null && l.isNotEmpty && l.first['exato'] == true ? l.first : null;
    return Pagina(
      nome: tr('Pessoas'),
      largura: 680,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 40), children: [
        TextField(
          controller: _t,
          autofocus: widget.texto.isEmpty,
          onChanged: (_) {
            _espera?.cancel();
            _espera = Timer(const Duration(milliseconds: 350), _ler);
          },
          decoration: InputDecoration(hintText: tr('Nome ou ID'), prefixIcon: Padding(padding: const EdgeInsets.all(12), child: Icone(Ic.buscar, tamanho: 20, cor: Cores.texto2))),
        ),
        const SizedBox(height: 14),
        if (_erro != null) Text(_erro!, style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700)),
        if (certa != null) FichaPessoa(certa, key: ValueKey('${certa['id']}'), aoMudar: _ler),
        if (l != null && l.isEmpty) Padding(padding: const EdgeInsets.only(top: 20), child: Text(tr('Ninguém com esse nome ou ID.'), textAlign: TextAlign.center, style: apagado)),
        for (final p in l ?? const <Map<String, dynamic>>[])
          if (p != certa)
            Toque(
              aoTocar: () {
                if (widget.escolher) return Navigator.of(context).pop(p);
                _t.text = '${p['usuario']}';
                _ler();
              },
              nome: '@${p['usuario']}',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Foto('${p['usuario']}', p['avatar'] as String?, tamanho: 46),
                  const SizedBox(width: 13),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('@${p['usuario']}', style: forte), if (p['nome'] != null) Text('${p['nome']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))])),
                ]),
              ),
            ),
      ]),
    );
  }
}

/// A ficha: quem e, o que ja teve, e o que a equipe pode fazer.
class FichaPessoa extends StatelessWidget {
  const FichaPessoa(this.p, {super.key, required this.aoMudar});
  final Map<String, dynamic> p;
  final Future<void> Function() aoMudar;

  String get _id => '${p['id']}';
  String get _u => '${p['usuario']}';

  Future<void> _feito(BuildContext context, String t) async {
    aviso(context, t);
    await aoMudar();
  }

  /// Motivo, e nos casos que pedem, quantos dias.
  Future<void> _agir(BuildContext context, String acao, String nome, String nota) async {
    var motivo = 'outro', dias = 1;
    final com = acao == 'suspender';
    String? resposta;
    final foi = await folha<bool>(
      context,
      nome,
      (d) => PedirTexto(
        dica: acao == 'mensagem' ? tr('O que quer dizer?') : tr('Explique à pessoa (ela lê isto)'),
        nota: nota,
        botao: acao == 'banir' ? tr('Banir') : (com ? tr('Suspender') : tr('Enviar')),
        vazio: acao != 'mensagem' && acao != 'aviso',
        antes: acao == 'mensagem'
            ? null
            : (redesenhar) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (com) ...[
                      Text(tr('Por quanto tempo'), style: forte),
                      const SizedBox(height: 8),
                      Escolhas({for (final n in [1, 7, if (Nuvem.i.nivel >= 2) 30]) '$n': n == 1 ? tr('1 dia') : tr('{0} dias', [n])}, '$dias', (v) {
                        dias = int.parse(v);
                        redesenhar();
                      }),
                      const SizedBox(height: 14),
                    ],
                    Text(tr('Motivo'), style: forte),
                    const SizedBox(height: 8),
                    Escolhas({for (final e in motivosDaDenuncia.entries) e.key: tr(e.value)}, motivo, (v) {
                      motivo = v;
                      redesenhar();
                    }),
                  ]),
                ),
        enviar: (t) async => resposta = await Nuvem.i.agir(_id, acao, dias: com ? dias : null, motivo: acao == 'mensagem' ? null : motivo, texto: t),
      ),
    );
    if (foi == true && context.mounted) await _feito(context, resposta == 'pedido' ? tr('Pedido feito. Falta outro ADM confirmar.') : tr('Feito. A pessoa foi avisada.'));
  }

  Future<void> _livrar(BuildContext context) async {
    if (!await confirmar(context, tr('Tirar a suspensão de @{0}?', [_u]), tr('A pessoa volta a poder publicar, comentar e conversar, e é avisada.'), tr('Tirar')) || !context.mounted) return;
    if (await tentar(context, () => Nuvem.i.agir(_id, 'livrar')) && context.mounted) await _feito(context, tr('Feito. A pessoa foi avisada.'));
  }

  Future<void> _conversar(BuildContext context) async {
    if (await tentar(context, () => Nuvem.i.abrirCom(_id)) && context.mounted) abrirConversa(context, _id, _u);
  }

  @override
  Widget build(BuildContext context) {
    final n = Nuvem.i, nivel = (p['nivel'] as num?)?.toInt() ?? 0, eu = _id == n.usuarioId, oficial = p['oficial'] == true;
    final desde = DateTime.tryParse('${p['criado_em']}')?.toLocal(), ate = DateTime.tryParse('${p['suspenso_ate']}')?.toLocal(), banido = p['banido'] == true;
    final a = (p['avisos'] as num?)?.toInt() ?? 0, s = (p['suspensoes'] as num?)?.toInt() ?? 0, pedido = p['pedido'] as Map?;
    final cargos = EtiquetasCargos.de(p);
    String dia(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Toque(
        aoTocar: () => abrirPerfil(context, _u),
        raio: 14,
        nome: tr('Perfil de @{0}', [_u]),
        child: Row(children: [
          Foto(_u, p['avatar'] as String?, tamanho: 66),
          const SizedBox(width: 15),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('@$_u', maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(20)),
              Text([tr('ID {0}', [p['numero']]), if (desde != null) tr('desde {0}', ['${desde.month.toString().padLeft(2, '0')}/${desde.year}'])].join(', '), style: TextStyle(fontSize: 14.5, color: Cores.texto2)),
              Text('${a == 1 ? tr('1 aviso') : tr('{0} avisos', [a])}, ${s == 1 ? tr('1 suspensão') : tr('{0} suspensões', [s])}', style: TextStyle(fontSize: 14.5, color: Cores.texto2)),
            ]),
          ),
        ]),
      ),
      if (cargos.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Wrap(spacing: 8, runSpacing: 8, children: [for (final x in cargos) EtiquetaCargo(x)])),
      if (banido || ate != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(banido ? tr('Esta conta está banida.') : tr('Suspensa até {0}.', [dia(ate!)]), style: TextStyle(fontWeight: FontWeight.w800, color: Cores.erro))),
      if (pedido != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(pedido['meu'] == true ? tr('Você pediu para banir. Falta outro ADM confirmar.') : tr('@{0} pediu para banir. Confirme ou tire o pedido.', [pedido['por'] ?? '?']), style: const TextStyle(fontWeight: FontWeight.w800))),
      if (eu || oficial)
        Padding(padding: const EdgeInsets.only(top: 18), child: Text(eu ? tr('Esta é a sua conta.') : tr('Esta é a conta oficial: não conversa nem se modera.'), style: apagado))
      else ...[
        TituloCaixa(tr('Falar')),
        CaixaLinhas([
          if (!n.oficial) LinhaMenu(Ic.conversa, tr('Abrir conversa'), texto: tr('Mesmo sem serem amigos. Aparece o seu cargo'), aoTocar: () => _conversar(context)),
          LinhaMenu(Ic.escudo, tr('Mensagem da moderação'), texto: tr('Não dá para responder'), aoTocar: () => _agir(context, 'mensagem', tr('Mensagem da moderação'), tr('Chega como Moderação da Veyra. O seu nome fica só no registro.'))),
        ]),
        if (nivel < n.nivel) ...[
          TituloCaixa(tr('Agir')),
          CaixaLinhas([
            LinhaMenu(Ic.aviso, tr('Avisar'), cor: ouroDoAviso, texto: tr('Fica na ficha da pessoa'), aoTocar: () => _agir(context, 'aviso', tr('Avisar @{0}', [_u]), tr('A pessoa pode contestar.'))),
            LinhaMenu(Ic.relogio, tr('Suspender'), cor: Cores.erro, texto: n.nivel >= 2 ? tr('1 dia, 7 dias ou 30 dias') : tr('1 dia ou 7 dias'), aoTocar: () => _agir(context, 'suspender', tr('Suspender @{0}', [_u]), tr('Não pode publicar, comentar nem conversar durante esse tempo.'))),
            if (n.nivel >= 2 && !n.oficial && !banido) LinhaMenu(Ic.bloquear, tr('Banir'), cor: Cores.erro, texto: n.nivel >= 3 ? tr('Para sempre') : tr('Pede a confirmação de outro ADM'), aoTocar: () => _agir(context, 'banir', tr('Banir @{0}', [_u]), n.nivel >= 3 ? tr('A pessoa não pode voltar a publicar, comentar nem conversar.') : tr('Só acontece quando outro ADM também confirmar.'))),
            if (n.nivel >= 2 && (banido || ate != null || pedido != null)) LinhaMenu(Ic.certo, pedido != null && !banido && ate == null ? tr('Tirar o pedido para banir') : tr('Tirar a suspensão'), aoTocar: () => _livrar(context)),
            if (n.nivel >= 3) LinhaMenu(Ic.coroa, tr('Cargos'), texto: tr('Dar ou tirar'), aoTocar: () => mudarCargos(context, p, aoMudar)),
          ]),
        ],
      ],
    ]);
  }
}

Color get ouroDoAviso => Cores.claro ? const Color(0xFF8A5200) : Cores.ambar;

/// Escolher um de varios, em etiquetas.
class Escolhas extends StatelessWidget {
  const Escolhas(this.opcoes, this.atual, this.mudar, {super.key});
  final Map<String, String> opcoes;
  final String atual;
  final void Function(String) mudar;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 9, runSpacing: 9, children: [
        for (final e in opcoes.entries)
          Semantics(
            selected: e.key == atual,
            child: Toque(
              aoTocar: () => mudar(e.key),
              raio: 11,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                decoration: BoxDecoration(color: e.key == atual ? Cores.mentaFundo : Cores.cartao2, borderRadius: BorderRadius.circular(11)),
                child: Text(e.value, style: TextStyle(fontWeight: FontWeight.w800, color: e.key == atual ? Cores.menta : Cores.texto2)),
              ),
            ),
          ),
      ]);
}

// ------------------------------------------------------------------ cargos
Future<void> mudarCargos(BuildContext context, Map p, Future<void> Function() aoMudar) async {
  await folha<void>(context, tr('Cargos de @{0}', [p['usuario']]), (_) => _MudarCargos(p));
  await aoMudar();
}

class _MudarCargos extends StatefulWidget {
  const _MudarCargos(this.p);
  final Map p;

  @override
  State<_MudarCargos> createState() => _MudarCargosState();
}

class _MudarCargosState extends State<_MudarCargos> {
  late final _tem = {...EtiquetasCargos.de(widget.p)};
  String? _ocupado;

  Future<void> _virar(String id) async {
    final dar = !_tem.contains(id), c = Cargo.todos[id]!;
    // Dar poder sobre as outras pessoas pergunta sempre antes.
    if (dar && Cargo.daEquipe.contains(id) && !await confirmar(context, tr('Dar o cargo {0} a @{1}?', [tr(c.nome), widget.p['usuario']]), id == 'adm' ? tr('Vai poder ver denúncias, suspender pessoas e mandar avisos a todos.') : tr('Vai poder ver denúncias, remover conteúdo e suspender pessoas.'), tr('Dar'))) return;
    if (!mounted) return;
    setState(() => _ocupado = id);
    final deu = await tentar(context, () => Nuvem.i.darCargo('${widget.p['id']}', id, dar));
    if (mounted) setState(() => (_ocupado = null, deu ? (dar ? _tem.add(id) : _tem.remove(id)) : null));
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CaixaLinhas(sobreCartao: true, [
          for (final e in Cargo.todos.entries)
            if (e.key != 'fundador')
              Semantics(
                toggled: _tem.contains(e.key),
                child: Toque(
                  aoTocar: _ocupado != null ? null : () => _virar(e.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(children: [
                      SimboloCargo(e.value),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr(e.value.nome), style: forte), Text(tr(e.value.oque), style: TextStyle(fontSize: 14, color: Cores.texto2))])),
                      ExcludeSemantics(child: IgnorePointer(child: Switch(value: _tem.contains(e.key), onChanged: (_) {}))),
                    ]),
                  ),
                ),
              ),
        ]),
      ]);
}

class CargosTela extends StatefulWidget {
  const CargosTela({super.key});

  @override
  State<CargosTela> createState() => _CargosTelaState();
}

class _CargosTelaState extends State<CargosTela> {
  List<Map<String, dynamic>>? _l;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final l = await Nuvem.i.quemTemCargo();
      if (mounted) setState(() => (_l = l, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l, manda = Nuvem.i.nivel >= 3;
    return Pagina(
      nome: tr('Cargos'),
      largura: 680,
      child: _erro != null
          ? Falhou(_erro!, deNovo: _ler)
          : l == null
              ? const Center(child: Carregando())
              : ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 40), children: [
                  if (manda)
                    Botao(tr('Dar um cargo'), icone: Ic.mais, aoTocar: () async {
                      final p = await abrir<Map<String, dynamic>>(context, const PessoasTela(escolher: true));
                      if (p != null && context.mounted) await mudarCargos(context, p, _ler);
                    }),
                  for (final e in Cargo.todos.entries)
                    if ([for (final p in l) if (EtiquetasCargos.de(p).contains(e.key)) p] case final quem when quem.isNotEmpty) ...[
                      TituloCaixa(tr(e.value.nome)),
                      CaixaLinhas([
                        for (final p in quem)
                          Toque(
                            aoTocar: () => manda && !EtiquetasCargos.de(p).contains('fundador') ? mudarCargos(context, p, _ler) : abrirPerfil(context, '${p['usuario']}'),
                            nome: '@${p['usuario']}',
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              child: Row(children: [Foto('${p['usuario']}', p['avatar'] as String?), const SizedBox(width: 13), Expanded(child: Text('@${p['usuario']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: forte)), Icone(e.value.icone, tamanho: 20, cor: e.value.cor)]),
                            ),
                          ),
                      ]),
                    ],
                  const SizedBox(height: 18),
                  Text(manda ? tr('Só você dá e tira cargos. Fica tudo no registro.') : tr('Só o Fundador dá e tira cargos.'), style: apagado),
                ]),
    );
  }
}

// ------------------------------------------------------------------ avisos
class AvisosMandados extends StatefulWidget {
  const AvisosMandados({super.key});

  @override
  State<AvisosMandados> createState() => _AvisosMandadosState();
}

String _grupo(Object? g) => switch (g) { 'todos' => tr('Todos'), 'testador' => tr('Testadores'), 'criador' => tr('Criadores'), _ => tr('Escolhidos') };

class _AvisosMandadosState extends State<AvisosMandados> {
  List<Map<String, dynamic>>? _l;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final l = await Nuvem.i.avisosMandados();
      if (mounted) setState(() => (_l = l, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return Pagina(
      nome: tr('Avisos'),
      largura: 680,
      child: _erro != null
          ? Falhou(_erro!, deNovo: _ler)
          : l == null
              ? const Center(child: Carregando())
              : RefreshIndicator(
                  onRefresh: _ler,
                  child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 40), children: [
                    Botao(tr('Novo aviso'), icone: Ic.mais, aoTocar: () async {
                      if (await abrir<bool>(context, const NovoAviso()) == true) await _ler();
                    }),
                    if (l.isEmpty) Vazio(titulo_: tr('Nenhum aviso ainda'), texto: tr('O que mandar aparece aqui, com quantas pessoas viram e o que responderam.')),
                    if (l.isNotEmpty) TituloCaixa(tr('Já enviados')),
                    for (final a in l)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${a['titulo']}', style: titulo(18)),
                          Text('${_grupo(a['grupo'])}, ${haQuanto(DateTime.tryParse('${a['em']}') ?? DateTime.now())}${a['por'] == null ? '' : ', @${a['por']}'}', style: TextStyle(fontSize: 14, color: Cores.texto2)),
                          const SizedBox(height: 8),
                          Text([tr('{0} viram', [_pessoas((a['vistos'] as num?)?.toInt() ?? 0)]), for (final r in (a['respostas'] as Map? ?? const {}).entries) '${r.key}: ${r.value}'].join('  '), style: forte),
                        ]),
                      ),
                  ]),
                ),
    );
  }
}

class NovoAviso extends StatefulWidget {
  const NovoAviso({super.key});

  @override
  State<NovoAviso> createState() => _NovoAvisoState();
}

class _NovoAvisoState extends State<NovoAviso> {
  final _titulo = TextEditingController(), _texto = TextEditingController();
  // O mesmo pedido repetido (a internet caiu a meio) nao manda duas vezes.
  final _id = novoId();
  String _para = 'testador';
  final _gente = <Map<String, dynamic>>[];
  List<Map<String, String>> _botoes = [{'t': tr('Entendi'), 'a': 'fechar'}];
  int? _quantos;
  int _vez = 0;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _titulo.addListener(_mudou);
    _texto.addListener(_mudou);
    _contar();
  }

  void _mudou() => setState(() {});

  @override
  void dispose() {
    _titulo.dispose();
    _texto.dispose();
    super.dispose();
  }

  List<String> get _ids => [for (final p in _gente) '${p['id']}'];

  Future<void> _contar() async {
    final vez = ++_vez;
    setState(() => _quantos = null);
    try {
      final n = await Nuvem.i.contarAviso(_para, _ids);
      if (mounted && vez == _vez) setState(() => _quantos = n);
    } on ErroNuvem {
      // o servidor volta a contar ao mandar
    }
  }

  Map get _aviso => {'titulo': _titulo.text.trim(), 'texto': _texto.text.trim(), 'botoes': _botoes};
  bool get _pronto => _titulo.text.trim().length >= 3 && (_quantos ?? 1) > 0 && (_para != 'escolher' || _gente.isNotEmpty);

  Future<void> _enviar() async {
    if (_para == 'todos' && !await confirmar(context, tr('Enviar a todos?'), tr('Aparece por cima da app a todas as pessoas, e não dá para desfazer.'), tr('Enviar'))) return;
    if (!mounted) return;
    setState(() => _ocupado = true);
    var n = 0;
    final deu = await tentar(context, () async => n = await Nuvem.i.mandarAviso(_id, _titulo.text.trim(), _texto.text.trim(), _botoes, _para, _ids));
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!deu) return;
    aviso(context, tr('Enviado a {0}.', [_pessoas(n)]));
    Navigator.of(context).pop(true);
  }

  Future<void> _botao([int? i]) async {
    final r = await folha<Map<String, String>>(context, i == null ? tr('Juntar botão') : tr('Mudar o botão'), (_) => _UmBotao(i == null ? null : _botoes[i]));
    if (r == null || !mounted) return;
    setState(() => _botoes = [for (final (k, b) in _botoes.indexed) k == i ? r : b, if (i == null) r]);
  }

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Novo aviso'),
        largura: 680,
        rodape: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: Cores.linha))),
          child: Row(children: [
            Botao(tr('Ver antes'), principal: false, altura: 52, aoTocar: _titulo.text.trim().length < 3 ? null : () => showDialog<void>(context: context, builder: (d) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: CartaoAviso(_aviso, tocar: (_) => Navigator.pop(d))))))),
            const SizedBox(width: 12),
            Expanded(child: Botao(_quantos == null ? tr('Enviar') : tr('Enviar a {0}', [_pessoas(_quantos!)]), altura: 52, ocupado: _ocupado, aoTocar: _pronto ? _enviar : null)),
          ]),
        ),
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 28), children: [
          TituloCaixa(tr('Quem recebe')),
          Escolhas({'testador': tr('Testadores'), 'criador': tr('Criadores'), 'todos': tr('Todos'), 'escolher': tr('Escolher')}, _para, (v) {
            _para = v;
            _contar();
          }),
          if (_para == 'escolher') ...[
            const SizedBox(height: 12),
            for (final p in _gente)
              Row(children: [
                Foto('${p['usuario']}', p['avatar'] as String?, tamanho: 36),
                const SizedBox(width: 12),
                Expanded(child: Text('@${p['usuario']}', style: forte)),
                BotaoIcone(Ic.fechar, tr('Tirar {0}', ['@${p['usuario']}']), cor: Cores.texto2, aoTocar: () {
                  _gente.remove(p);
                  _contar();
                }),
              ]),
            Botao(tr('Juntar uma pessoa'), icone: Ic.mais, principal: false, altura: 46, aoTocar: () async {
              final p = await abrir<Map<String, dynamic>>(context, const PessoasTela(escolher: true));
              if (p == null || !mounted || _ids.contains('${p['id']}')) return;
              _gente.add(p);
              unawaited(_contar());
            }),
          ],
          TituloCaixa(tr('Texto')),
          TextField(controller: _titulo, maxLength: 80, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: tr('Título'), counterText: '')),
          const SizedBox(height: 10),
          TextField(controller: _texto, maxLength: 600, minLines: 3, maxLines: 8, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: tr('O que quer contar? (opcional)'), counterText: '')),
          TituloCaixa(tr('Botões, até 3')),
          CaixaLinhas([
            for (final (i, b) in _botoes.indexed)
              LinhaMenu(acoesDoAviso[b['a']]!.$2, b['t']!, texto: b['a'] == 'link' ? b['v'] : tr(acoesDoAviso[b['a']]!.$1), aoTocar: () => _botao(i), fim: _botoes.length == 1 ? null : BotaoIcone(Ic.lixo, tr('Tirar {0}', [b['t']]), cor: Cores.texto2, aoTocar: () => setState(() => _botoes = [..._botoes]..removeAt(i)))),
          ]),
          if (_botoes.length < 3) Padding(padding: const EdgeInsets.only(top: 12), child: Botao(tr('Juntar botão'), icone: Ic.mais, principal: false, altura: 48, aoTocar: _botao)),
          const SizedBox(height: 18),
          Text(tr('Aparece por cima da app uma vez a cada pessoa, nunca durante um jogo, e fica guardado em Conversas. No máximo 3 avisos para todos por dia.'), style: apagado),
        ]),
      );
}

class _UmBotao extends StatefulWidget {
  const _UmBotao(this.b);
  final Map<String, String>? b;

  @override
  State<_UmBotao> createState() => _UmBotaoState();
}

class _UmBotaoState extends State<_UmBotao> {
  late final _t = TextEditingController(text: widget.b?['t']), _v = TextEditingController(text: widget.b?['v']);
  late String _a = widget.b?['a'] ?? 'fechar';
  String? _erro;

  @override
  void dispose() {
    _t.dispose();
    _v.dispose();
    super.dispose();
  }

  void _guardar() {
    final t = _t.text.trim(), v = _v.text.trim();
    if (t.isEmpty) return setState(() => _erro = tr('Escreva o texto do botão.'));
    if (_a == 'link' && !RegExp(r'^https://[a-zA-Z0-9.-]+\.[a-z]{2,}(/[^\s<>"]{0,250})?$').hasMatch(v)) return setState(() => _erro = tr('O link começa por https://'));
    Navigator.of(context).pop({'t': t, 'a': _a, if (_a == 'link') 'v': v});
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(controller: _t, maxLength: 24, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(fillColor: Cores.fundo, hintText: tr('Texto do botão'), counterText: '')),
        const SizedBox(height: 10),
        for (final e in acoesDoAviso.entries) LinhaMenu(e.value.$2, tr(e.value.$1), margem: 2, fim: _a == e.key ? Icone(Ic.certo, cor: Cores.menta) : const SizedBox.shrink(), aoTocar: () => setState(() => _a = e.key)),
        if (_a == 'link') Padding(padding: const EdgeInsets.only(top: 8), child: TextField(controller: _v, keyboardType: TextInputType.url, maxLength: 300, decoration: InputDecoration(fillColor: Cores.fundo, hintText: 'https://', counterText: ''))),
        if (_erro != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_erro!, style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700))),
        const SizedBox(height: 14),
        Botao(tr('Guardar'), aoTocar: _guardar),
      ]);
}
