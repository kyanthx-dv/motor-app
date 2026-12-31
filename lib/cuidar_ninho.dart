import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'equipe.dart';
import 'icones.dart';
import 'lingua.dart';
import 'ninho.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'rankings.dart';
import 'tema.dart';
import 'visual.dart';

/// O Fundador cuida do Ninho daqui: cria itens sem atualizar a app, vende, limita e da em eventos.
class CuidarNinho extends StatefulWidget {
  const CuidarNinho({super.key});

  @override
  State<CuidarNinho> createState() => _CuidarNinhoState();
}

class _CuidarNinhoState extends State<CuidarNinho> {
  List<Item>? _l;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final l = [for (final x in await Nuvem.i.itensDaEquipe()) Item(x)];
      if (mounted) setState(() => (_l = l, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted && _l == null) setState(() => _erro = e.msg);
    }
  }

  Future<void> _novo() async {
    final tipo = await folha<String>(context, tr('Criar um item'), (d) => Column(children: [
          for (final (t, ic, n, x) in [
            ('efeito', Ic.varinha, tr('Efeito de perfil'), tr('Coisas a cair, fundo animado ou asas')),
            ('moldura', Ic.elipse, tr('Moldura da foto'), tr('Um anel com enfeites à volta')),
            ('tema', Ic.paleta, tr('Tema de perfil'), tr('As cores do perfil')),
            ('nome', Ic.letra, tr('Efeito de nome'), tr('O nome com fogo, brilho ou a aparecer')),
            ('pack', Ic.presente, tr('Pack'), tr('Vários itens juntos, mais baratos')),
          ])
            LinhaMenu_(ic, n, x, () => Navigator.pop(d, t)),
        ]));
    if (tipo == null || !mounted) return;
    if (await abrir<bool>(context, CriarItem(tipo, itens: _l!)) == true) await _ler();
  }

  String _estado(Item i) => [
        tr(const {'pack': 'Pack', 'moldura': 'Moldura', 'tema': 'Tema', 'efeito': 'Efeito', 'nome': 'Nome', 'fonte': 'Letra'}[i.tipo] ?? ''),
        i.vende ? tr('{0} plumas', [pontosBonitos(i.preco)]) : (i.aVenda ? tr('O prazo acabou') : tr('Fora da loja')),
        i.limite == null ? (i.tem == 1 ? tr('1 pessoa tem') : tr('{0} têm', [i.tem])) : tr('{0} de {1} vendidos', [i.tem, i.limite]),
      ].join(', ');

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return Pagina(
      nome: tr('Cuidar do Ninho'),
      largura: 680,
      child: _erro != null
          ? Falhou(_erro!, deNovo: _ler)
          : l == null
              ? const Center(child: Carregando())
              : RefreshIndicator(
                  onRefresh: _ler,
                  child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 40), children: [
                    Botao(tr('Criar um item'), icone: Ic.mais, aoTocar: _novo),
                    const SizedBox(height: 14),
                    for (final i in l)
                      if (i.conhecido)
                        Toque(
                          aoTocar: () async {
                            await folha<void>(context, i.nome, (_) => _Mudar(i));
                            await _ler();
                          },
                          nome: '${i.nome}, ${_estado(i)}',
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(children: [
                              SizedBox(width: 74, child: DesenhoItem(i, outros: l, altura: 74)),
                              const SizedBox(width: 14),
                              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(i.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte.copyWith(fontSize: 16)), Text(_estado(i), style: TextStyle(fontSize: 14, color: Cores.texto2))])),
                              Icone(Ic.seta, tamanho: 20, cor: Cores.texto2),
                            ]),
                          ),
                        ),
                  ]),
                ),
    );
  }
}

/// Uma escolha grande, com o que faz por baixo.
class LinhaMenu_ extends StatelessWidget {
  const LinhaMenu_(this.icone, this.nome, this.texto, this.f, {super.key});
  final String icone, nome, texto;
  final VoidCallback f;

  @override
  Widget build(BuildContext context) => Toque(
        aoTocar: f,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(children: [Icone(icone, cor: Cores.menta), const SizedBox(width: 15), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(nome, style: forte), Text(texto, style: TextStyle(fontSize: 14, color: Cores.texto2))]))]),
        ),
      );
}

/// Preco, se vende, quantos e ate quando. O mesmo ao criar e ao mudar.
class _Venda {
  _Venda({int preco = 300, this.vende = true, int? limite, this.ate})
      : preco = TextEditingController(text: '$preco'),
        limite = TextEditingController(text: limite == null ? '' : '$limite');
  final TextEditingController preco, limite;
  bool vende;
  DateTime? ate;
  void fechar() {
    preco.dispose();
    limite.dispose();
  }

  List<Widget> campos(void Function() mudou) => [
        TituloCaixa(tr('Onde se consegue')),
        Escolhas({'loja': tr('À venda'), 'evento': tr('Só em eventos')}, vende ? 'loja' : 'evento', (v) {
          vende = v == 'loja';
          mudou();
        }),
        if (vende) ...[
          TituloCaixa(tr('Preço, em plumas')),
          TextField(controller: preco, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)], onChanged: (_) => mudou()),
          TituloCaixa(tr('Até quando')),
          Escolhas({
            '': tr('Sem prazo'),
            if (ate case final d?) 'atual': tr('Até {0}', ['${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}']),
            for (final n in const [1, 3, 7, 30]) '$n': n == 1 ? tr('1 dia') : tr('{0} dias', [n]),
          }, ate == null ? '' : 'atual', (v) {
            if (v == 'atual') return;
            ate = v == '' ? null : DateTime.now().add(Duration(days: int.parse(v)));
            mudou();
          }),
        ],
        TituloCaixa(tr('Quantos existem')),
        TextField(controller: limite, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)], onChanged: (_) => mudou(), decoration: InputDecoration(hintText: tr('Vazio: sem limite'))),
      ];
}

class _Mudar extends StatefulWidget {
  const _Mudar(this.i);
  final Item i;

  @override
  State<_Mudar> createState() => _MudarState();
}

class _MudarState extends State<_Mudar> {
  late final _v = _Venda(preco: widget.i.cheio, vende: widget.i.aVenda, limite: widget.i.limite, ate: widget.i.ate);
  bool _ocupado = false;
  String? _erro;

  @override
  void dispose() {
    _v.fechar();
    super.dispose();
  }

  Future<void> _fazer(Future<String> Function() f) async {
    setState(() => (_ocupado = true, _erro = null));
    try {
      final t = await f();
      if (!mounted) return;
      aviso(context, t);
      Navigator.of(context).pop();
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => (_ocupado = false, _erro = e.msg));
    }
  }

  Future<void> _dar() async {
    final g = await folha<String>(context, tr('Dar {0}', [widget.i.nome]), (d) => Column(children: [
          LinhaMenu_(Ic.pessoa, tr('A uma pessoa'), tr('Procurar pelo nome ou ID'), () => Navigator.pop(d, 'escolher')),
          LinhaMenu_(Ic.frasco, tr('Aos testadores'), tr('A quem tem o cargo Testador'), () => Navigator.pop(d, 'testador')),
          LinhaMenu_(Ic.cubo, tr('Aos criadores'), tr('A quem tem o cargo Criador'), () => Navigator.pop(d, 'criador')),
          LinhaMenu_(Ic.comunidade, tr('A todos'), tr('Um presente para toda a Veyra'), () => Navigator.pop(d, 'todos')),
        ]));
    if (g == null || !mounted) return;
    var para = const <String>[];
    if (g == 'escolher') {
      final p = await abrir<Map<String, dynamic>>(context, const PessoasTela(escolher: true));
      if (p == null || !mounted) return;
      para = ['${p['id']}'];
      if (!await confirmar(context, tr('Dar {0}?', [widget.i.nome]), tr('Vai para @{0}, que é avisada. Dar não se desfaz.', [p['usuario']]), tr('Dar'), perigo: false)) return;
    } else {
      if (!await confirmar(context, tr('Dar {0}?', [widget.i.nome]), tr('Cada pessoa recebe e é avisada. Dar não se desfaz.'), tr('Dar'), perigo: false)) return;
    }
    if (!mounted) return;
    await _fazer(() async {
      final n = await Nuvem.i.darItem(widget.i.id, g, para);
      return n == 1 ? tr('Dado a 1 pessoa.') : tr('Dado a {0} pessoas.', [n]);
    });
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Botao(tr('Dar este item'), icone: Ic.presente, principal: false, aoTocar: _ocupado ? null : _dar),
        ..._v.campos(() => setState(() {})),
        if (_erro != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_erro!, style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700))),
        const SizedBox(height: 18),
        Botao(tr('Guardar'), ocupado: _ocupado, aoTocar: () => _fazer(() async {
              await Nuvem.i.mudarItem(widget.i.id, int.tryParse(_v.preco.text) ?? 0, vende: _v.vende, limite: int.tryParse(_v.limite.text), ate: _v.ate);
              return tr('Guardado.');
            })),
      ]);
}

// ------------------------------------------------------------------ criar
const _paleta = ['#FFFFFF', '#FFE6A6', '#FFC857', '#F2A541', '#E8743B', '#C94F3D', '#FF5A2B', '#FF7BAC', '#FFA6D5', '#B8659A', '#A77BFF', '#6E50D6', '#4F8BD0', '#4FA8FF', '#8FE9FF', '#4CF0B0', '#6BE8BB', '#4A9A67', '#7A4A2B', '#A3B0C6'];
const _escuras = ['#0E2A20', '#0B2F4A', '#27175A', '#4A2350', '#43213F', '#40190F', '#3A2A0A', '#1C2943', '#26262B', '#0A1712', '#071626', '#0B0A22', '#1B1433', '#1E1230', '#190B0A', '#141416'];

class CriarItem extends StatefulWidget {
  const CriarItem(this.tipo, {super.key, required this.itens});
  final String tipo;
  final List<Item> itens;

  @override
  State<CriarItem> createState() => _CriarItemState();
}

class _CriarItemState extends State<CriarItem> {
  final _nome = TextEditingController();
  final _v = _Venda();

  /// Vai com o pedido: repetir depois de uma falha nao cria dois.
  final _id = 'x_${[for (var i = 0; i < 12; i++) String.fromCharCode(97 + Random.secure().nextInt(26))].join()}';
  late final Map<String, dynamic> _d = switch (widget.tipo) {
    'efeito' => {'modo': 'cai', 'forma': 'estrela', 'cena': 'aurora', 'cores': ['#FFC857', '#6BE8BB'], 'quantos': 14, 'veloz': 1.0, 'segundos': 0},
    'moldura' => {'anel': '#FFC857', 'forma': 'estrela', 'cores': ['#FFE6A6', '#FFC857'], 'quantos': 8, 'gira': true},
    'tema' => {'cima': '#27175A', 'baixo': '#0B0A22', 'cor': '#6BE8BB'},
    'nome' => {'modo': 'brilho', 'cores': ['#FFC857', '#FF7BAC']},
    _ => {'itens': <String>[]},
  };
  bool _ocupado = false;

  @override
  void dispose() {
    _nome.dispose();
    _v.fechar();
    super.dispose();
  }

  void _por(String k, Object v) => setState(() => _d[k] = v);

  Widget _cores(String k, List<String> paleta, {bool varias = false}) {
    final sim = varias ? (_d[k] as List).cast<String>() : ['${_d[k]}'];
    return Wrap(spacing: 9, runSpacing: 9, children: [
      for (final (n, c) in paleta.indexed)
        Semantics(
          selected: sim.contains(c),
          child: Toque(
            raio: 21,
            nome: tr('Cor {0}', [n + 1]),
            aoTocar: () {
              if (!varias) return _por(k, c);
              final l = sim.contains(c) ? [for (final x in sim) if (x != c) x] : [...sim, c];
              if (l.isNotEmpty && l.length <= 5) _por(k, l);
            },
            child: Container(width: 42, height: 42, decoration: BoxDecoration(color: corDe(c), shape: BoxShape.circle, border: Border.all(width: 3, color: sim.contains(c) ? Cores.menta : Cores.linha)), child: sim.contains(c) ? Center(child: Icone(Ic.certo, tamanho: 19, cor: corDe(c)!.computeLuminance() > .5 ? Colors.black : Colors.white)) : null),
          ),
        ),
    ]);
  }

  Widget _regua(String k, double min, double max, int passos) => Slider(value: (_d[k] as num).toDouble(), min: min, max: max, divisions: passos, activeColor: Cores.menta, onChanged: (v) => _por(k, max > 5 ? v.round() : double.parse(v.toStringAsFixed(1))));

  List<Widget> _campos() {
    Map<String, String> nomes(Map<String, String> m) => {for (final e in m.entries) e.key: tr(e.value)};
    switch (widget.tipo) {
      case 'efeito':
        final m = _d['modo'];
        return [
          TituloCaixa(tr('O que faz')),
          Escolhas({'cai': tr('Cai'), 'sobe': tr('Sobe'), 'fundo': tr('Fundo animado'), 'asas': tr('Asas')}, '$m', (v) => _por('modo', v)),
          if (m == 'fundo') ...[TituloCaixa(tr('Fundo')), Escolhas(nomes(cenas), '${_d['cena']}', (v) => _por('cena', v))],
          if (m == 'cai' || m == 'sobe') ...[TituloCaixa(tr('Forma')), Escolhas(nomes(formas), '${_d['forma']}', (v) => _por('forma', v))],
          TituloCaixa(tr('Cores, até 5')),
          _cores('cores', _paleta, varias: true),
          if (m == 'cai' || m == 'sobe') ...[TituloCaixa(tr('Quantidade')), _regua('quantos', 4, 40, 36), TituloCaixa(tr('Velocidade')), _regua('veloz', .4, 2.4, 20)],
          if (m != 'asas') ...[
            TituloCaixa(tr('Quanto tempo')),
            Escolhas({'0': tr('Sempre'), for (final n in const [5, 8, 12]) '$n': tr('{0} segundos ao abrir', [n])}, '${_d['segundos']}', (v) => _por('segundos', int.parse(v))),
          ],
        ];
      case 'nome':
        return [
          TituloCaixa(tr('O que faz')),
          Escolhas(nomes(NomeEnfeitado.modos), '${_d['modo']}', (v) => _por('modo', v)),
          TituloCaixa(tr('Cores, até 5')),
          _cores('cores', _paleta, varias: true),
        ];
      case 'moldura':
        return [
          TituloCaixa(tr('Cor do anel')),
          _cores('anel', _paleta),
          TituloCaixa(tr('Enfeite')),
          Escolhas(nomes(formas), '${_d['forma']}', (v) => _por('forma', v)),
          TituloCaixa(tr('Cores, até 5')),
          _cores('cores', _paleta, varias: true),
          TituloCaixa(tr('Quantidade')),
          _regua('quantos', 3, 18, 15),
          TituloCaixa(tr('Movimento')),
          Escolhas({'sim': tr('Gira'), 'nao': tr('Balança')}, _d['gira'] == true ? 'sim' : 'nao', (v) => _por('gira', v == 'sim')),
        ];
      case 'tema':
        return [TituloCaixa(tr('Cor de cima')), _cores('cima', _escuras), TituloCaixa(tr('Cor de baixo')), _cores('baixo', _escuras), TituloCaixa(tr('Destaque')), _cores('cor', _paleta)];
      default:
        final sim = (_d['itens'] as List).cast<String>();
        return [
          TituloCaixa(tr('O que traz, de 2 a 6')),
          for (final i in widget.itens)
            if (i.tipo != 'pack' && i.conhecido)
              Semantics(
                selected: sim.contains(i.id),
                child: Toque(
                  aoTocar: () {
                    final l = sim.contains(i.id) ? [for (final x in sim) if (x != i.id) x] : [...sim, i.id];
                    if (l.length <= 6) _por('itens', l);
                  },
                  nome: i.nome,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(children: [
                      SizedBox(width: 56, child: DesenhoItem(i, outros: widget.itens, altura: 56)),
                      const SizedBox(width: 13),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(i.nome, style: forte), Text(tr('{0} plumas', [pontosBonitos(i.cheio)]), style: TextStyle(fontSize: 14, color: Cores.texto2))])),
                      if (sim.contains(i.id)) Icone(Ic.certo, cor: Cores.menta),
                    ]),
                  ),
                ),
              ),
          if (sim.length > 1) Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr('Separados custam {0} plumas.', [pontosBonitos([for (final i in widget.itens) if (sim.contains(i.id)) i.cheio].fold<int>(0, (a, b) => a + b))]), style: forte)),
        ];
    }
  }

  bool get _pronto => _nome.text.trim().length >= 2 && (!_v.vende || (int.tryParse(_v.preco.text) ?? 0) > 0) && (widget.tipo != 'pack' || (_d['itens'] as List).length >= 2);

  Future<void> _criar() async {
    setState(() => _ocupado = true);
    final deu = await tentar(context, () => Nuvem.i.criarItem(_id, widget.tipo, _nome.text.trim(), int.tryParse(_v.preco.text) ?? 1, _d, vende: _v.vende, limite: int.tryParse(_v.limite.text), ate: _v.vende ? _v.ate : null));
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!deu) return;
    aviso(context, _v.vende ? tr('Já está no Ninho.') : tr('Criado. Toque nele para o dar.'));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final i = Item({'id': _id, 'tipo': widget.tipo, 'nome': 'x', 'dados': {..._d}});
    // A previa fica sempre a vista, por cima dos campos.
    final previa = Container(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
      child: Center(child: SizedBox(width: widget.tipo == 'moldura' ? null : 210, child: DesenhoItem(i, key: ValueKey('$_d'), outros: widget.itens, altura: widget.tipo == 'moldura' ? 190 : (widget.tipo == 'nome' ? 110 : 230)))),
    );
    return Pagina(
      nome: tr(const {'pack': 'Novo pack', 'moldura': 'Nova moldura', 'tema': 'Novo tema', 'efeito': 'Novo efeito', 'nome': 'Novo efeito de nome'}[widget.tipo]!),
      largura: 680,
      acao: Botao(tr('Criar'), altura: 42, ocupado: _ocupado, aoTocar: _pronto ? _criar : null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        previa,
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 40), children: [
            TituloCaixa(tr('Nome')),
            TextField(controller: _nome, maxLength: 24, textCapitalization: TextCapitalization.sentences, onChanged: (_) => setState(() {}), decoration: const InputDecoration(counterText: '')),
            ..._campos(),
            ..._v.campos(() => setState(() {})),
            const SizedBox(height: 16),
            Text(tr('O desenho e o nome não mudam depois: quem comprar fica com o que viu. O preço, o prazo e o limite podem mudar.'), style: apagado),
          ]),
        ),
      ]),
    );
  }
}
