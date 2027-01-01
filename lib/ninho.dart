import 'dart:async';

import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'conversas.dart';
import 'icones.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'plumas.dart';
import 'posts.dart';
import 'rankings.dart';
import 'subabas.dart';
import 'tema.dart';
import 'topo.dart';
import 'visual.dart';

/// O Ninho: molduras, temas e efeitos de perfil, com plumas. O preco e o que falta vem sempre do servidor.
void abrirNinho(BuildContext c, {bool meus = false}) {
  if (comConta(c, tr('ver o Ninho'))) abrir<void>(c, Ninho(meus: meus));
}

const nomesDosItens = {
  'm_blocos': 'Blocos', 'm_outono': 'Outono', 'm_vagalumes': 'Vaga-lumes', 'm_cometa': 'Cometa', 'm_asas': 'Asas', 'm_lua': 'Lua', 'm_plumas': 'Plumas', 'm_cristais': 'Cristais', //
  't_floresta': 'Floresta', 't_oceano': 'Oceano', 't_doce': 'Doce', 't_brasa': 'Brasa', 't_poente': 'Pôr do sol', 't_galaxia': 'Galáxia', //
  'e_outono': 'Folhas de outono', 'e_estrelas': 'Estrelas cadentes', 'e_plumas': 'Chuva de plumas', 'e_bolhas': 'Fundo do mar', 'e_fogos': 'Fogos de artifício', 'e_aurora': 'Aurora', 'e_chamas': 'Chamas', 'e_asas': 'Asas abertas', //
  'n_onda': 'Onda', 'n_escrito': 'Escrito', 'n_gelo': 'Gelo', 'n_ouro': 'Ouro', 'n_neon': 'Neon', 'n_fogo': 'Fogo', 'n_arcoiris': 'Arco-íris', //
  'f_pincel': 'Pincel', 'f_quadrinhos': 'Quadrinhos', 'f_manuscrita': 'Manuscrita', 'f_pixel': 'Pixel', 'f_futuro': 'Futuro', 'f_terror': 'Terror', //
  'p_outono': 'Pack Outono', 'p_veyra': 'Pack Veyra', 'p_noite': 'Pack Noite',
};

const tiposDeItem = {'pack': 'Packs', 'moldura': 'Molduras', 'tema': 'Temas', 'efeito': 'Efeitos', 'nome': 'Nomes', 'fonte': 'Letras'};

/// Um item da loja, como o servidor o da.
class Item {
  Item(Map j)
      : id = '${j['id']}',
        tipo = '${j['tipo']}',
        preco = (j['preco'] as num?)?.toInt() ?? 0,
        cheio = (j['cheio'] as num?)?.toInt() ?? (j['preco'] as num?)?.toInt() ?? 0,
        dados = j['dados'] as Map?,
        _nome = j['nome'] as String?,
        meu = j['meu'] == true,
        vende = j['vende'] == true,
        restam = (j['restam'] as num?)?.toInt(),
        limite = (j['limite'] as num?)?.toInt(),
        tem = (j['tem'] as num?)?.toInt() ?? 0,
        aVenda = j['a_venda'] == true,
        ate = DateTime.tryParse('${j['ate']}')?.toLocal();
  final String id, tipo;
  final int preco, cheio, tem;
  final Map? dados;
  final String? _nome;
  final bool meu, vende, aVenda;
  final int? restam, limite;
  final DateTime? ate;

  String get nome => _nome ?? tr(nomesDosItens[id] ?? '');

  /// Uma versao da app que ainda nao o sabe desenhar nao o mostra.
  bool get conhecido => tipo == 'pack' ? dados != null : (dados != null || nomesDosItens.containsKey(id));

  /// O que se poe no perfil: o id, ou a receita com o id.
  Object get desenho => dados == null || tipo == 'pack' ? id : {...dados!, 'id': id, 'nome': nome};
  List<String> get traz => [for (final x in dados?['itens'] is List ? dados!['itens'] as List : const []) '$x'];

  /// Porque e limitado; nulo = nao e.
  String? get prazo {
    final l = [
      if (restam case final n?) n == 0 ? tr('Esgotado') : (n == 1 ? tr('Resta 1') : tr('Restam {0}', [pontosBonitos(n)])),
      if (ate case final d?) tr('Até {0}', ['${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}']),
    ];
    return l.isEmpty ? null : l.join(', ');
  }
}

/// O perfil em pequeno, para ver um tema ou um efeito antes de o ter.
class AmostraPerfil extends StatelessWidget {
  const AmostraPerfil(this.v, {super.key, this.altura = 380, this.capa = 'noite'});
  final Visual v;
  final double altura;
  final String capa;

  @override
  Widget build(BuildContext context) {
    final u = Nuvem.i.usuario ?? 'veyra', t = TemaPerfil.de(v.tema), e = EfeitoPerfil.de(v.efeito), caixa = t?.cartao ?? Cores.cartao;
    Widget barra(double w, double h, Color c, [double r = 5]) => Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(r)));
    // Desenhado sempre com 300 de largura, e encolhido: a proporcao e a do perfil verdadeiro.
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: altura,
          child: FittedBox(
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 300,
              height: 380,
              child: ColoredBox(
                color: Cores.fundo,
                child: CenarioPerfil(
                  visual: v,
                  child: MediaQuery.withNoTextScaling(
                    child: Stack(children: [
                      Positioned(left: 0, right: 0, top: 0, height: 116, child: Banner_(capa, largura: 700)),
                      if (e?.modo == 'asas') Positioned(left: -42, top: -2, child: AsasPerfil(e!, tamanho: 216)),
                      Positioned(left: 18, top: 70, child: v.moldura != null ? Foto(u, Posts.i.fotoDe(u), tamanho: 96, moldura: v.moldura) : Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: t?.fundo ?? Cores.fundo, shape: BoxShape.circle), child: Foto(u, Posts.i.fotoDe(u), tamanho: 84, semMoldura: true))),
                      Positioned(left: 124, top: 126, right: 12, child: NomeDe(u, prova: true, efeito: v.nome, fonte: v.fonte, mexe: true, estilo: titulo(18))),
                      Positioned(
                        left: 18,
                        right: 18,
                        top: 180,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          barra(150, 9, Cores.texto2.withValues(alpha: .5)),
                          const SizedBox(height: 14),
                          barra(264, 48, caixa, 13),
                          const SizedBox(height: 12),
                          barra(264, 38, t?.cartao2 ?? Cores.cartao2, 11),
                          const SizedBox(height: 16),
                          Row(children: [barra(46, 5, t?.destaque ?? Cores.menta), const SizedBox(width: 16), barra(46, 5, Cores.texto2.withValues(alpha: .35)), const SizedBox(width: 16), barra(46, 5, Cores.texto2.withValues(alpha: .35))]),
                          const SizedBox(height: 14),
                          barra(264, 70, caixa, 13),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O desenho de um item, no tamanho dos cartoes da loja.
class DesenhoItem extends StatelessWidget {
  const DesenhoItem(this.i, {super.key, required this.outros, this.altura = 128});
  final Item i;

  /// Para um pack se vestir com o que traz.
  final List<Item> outros;
  final double altura;

  static Visual visualDe(Item i, List<Item> outros) {
    if (i.tipo != 'pack') return Visual.nenhum.com(i.tipo, i.desenho);
    var v = Visual.nenhum;
    for (final x in i.traz) {
      // Um item que so se vende no pack pode nao vir na lista: os da casa conhecem-se pelo nome.
      final o = outros.where((o) => o.id == x).firstOrNull;
      final tipo = o?.tipo ?? const {'m': 'moldura', 't': 'tema', 'e': 'efeito', 'n': 'nome', 'f': 'fonte'}[x[0]];
      if (tipo != null && v[tipo] == null) v = v.com(tipo, o?.desenho ?? x);
    }
    return v;
  }

  @override
  Widget build(BuildContext context) {
    final u = Nuvem.i.usuario ?? 'veyra';
    if (i.tipo == 'nome' || i.tipo == 'fonte') return SizedBox(height: altura, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Padding(padding: const EdgeInsets.all(8), child: NomeDe(u, prova: true, efeito: i.tipo == 'nome' ? i.desenho : null, fonte: i.tipo == 'fonte' ? i.id : null, mexe: true, estilo: titulo(altura > 100 ? 25 : 16))))));
    return i.tipo == 'moldura'
        ? SizedBox(height: altura, child: Center(child: Foto(u, Posts.i.fotoDe(u), tamanho: altura * .74, moldura: i.desenho)))
        : AmostraPerfil(visualDe(i, outros), altura: altura);
  }
}

/// Antes de gastar plumas: o que e, para quem, quanto custa e quanto sobra. true = pagar.
Future<bool> folhaPagar(BuildContext c, Item i, List<Item> outros, int custa, {ResumoConversa? para}) async =>
    await folha<bool>(c, para == null ? tr('Comprar {0}?', [i.nome]) : tr('Dar {0} a {1}?', [i.nome, para.usuario]), (d) => _Pagar(i, outros, custa, para)) ?? false;

class _Pagar extends StatefulWidget {
  const _Pagar(this.i, this.outros, this.custa, this.para);
  final Item i;
  final List<Item> outros;
  final int custa;
  final ResumoConversa? para;

  @override
  State<_Pagar> createState() => _PagarState();
}

class _PagarState extends State<_Pagar> {
  /// O botao acorda depois de um instante: um segundo toque por engano nao paga.
  bool _acordado = false;
  late final _espera = Timer(const Duration(milliseconds: 700), () => setState(() => _acordado = true));

  @override
  void initState() {
    super.initState();
    _espera;
  }

  @override
  void dispose() {
    _espera.cancel();
    super.dispose();
  }

  Widget _linha(String nome, Widget fim) => Padding(padding: const EdgeInsets.symmetric(vertical: 9), child: Row(children: [Expanded(child: Text(nome, style: apagado.copyWith(fontSize: 15.5))), fim]));
  Widget _plumas(int n) => Row(mainAxisSize: MainAxisSize.min, children: [const Pluma(tamanho: 20), const SizedBox(width: 6), Text(pontosBonitos(n), style: forte)]);

  @override
  Widget build(BuildContext context) {
    final p = widget.para, tenho = Nuvem.i.plumas.value;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DesenhoItem(widget.i, outros: widget.outros, altura: 150),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          if (p != null) _linha(tr('Para'), Row(mainAxisSize: MainAxisSize.min, children: [Foto(p.usuario, p.avatar, tamanho: 30), const SizedBox(width: 9), ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: NomeDe(p.usuario, estilo: forte))])),
          _linha(tr('Custa'), _plumas(widget.custa)),
          if (tenho != null) _linha(tr('Fica na sua carteira'), _plumas(tenho - widget.custa)),
        ]),
      ),
      const SizedBox(height: 12),
      Text(p == null ? tr('Fica seu para sempre. Comprar não se desfaz.') : tr('Fica de {0} para sempre. Dar não se desfaz.', [p.usuario]), textAlign: TextAlign.center, style: apagado),
      const SizedBox(height: 16),
      Botao(p == null ? tr('Comprar') : tr('Dar de presente'), enfeite: const Pluma(tamanho: 23), altura: 54, aoTocar: _acordado ? () => Navigator.pop(context, true) : null),
      const SizedBox(height: 8),
      Botao(tr('Cancelar'), principal: false, altura: 50, aoTocar: () => Navigator.pop(context, false)),
    ]);
  }
}

class Ninho extends StatefulWidget {
  const Ninho({super.key, this.meus = false});
  final bool meus;

  @override
  State<Ninho> createState() => _NinhoState();
}

class _NinhoState extends State<Ninho> {
  late int _aba = widget.meus ? 0 : 1;
  List<Item>? _l;
  Visual _uso = Visual.nenhum;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  void _receber(Map r) {
    _l = [for (final x in r['itens'] as List? ?? const []) if (Item(x as Map) case final i when i.conhecido) i];
    _uso = Visual.de(r['usando']);
    if (r['oficial'] != true && r['total'] is num) Nuvem.i.plumas.value = (r['total'] as num).toInt();
  }

  Future<void> _ler() async {
    try {
      final r = await Nuvem.i.loja();
      if (mounted) setState(() {
          _receber(r);
          _erro = null;
        });
    } on ErroNuvem catch (e) {
      if (mounted && _l == null) setState(() => _erro = e.msg);
    }
  }

  Future<void> _abrir(Item i) async {
    await abrir<void>(context, ItemTela(i, outros: _l!, uso: _uso));
    if (mounted) await _ler();
  }

  Widget _cartao(Item i) {
    final usa = Visual.id(_uso[i.tipo]) == i.id;
    return Toque(
      aoTocar: () => _abrir(i),
      sobe: true,
      raio: 16,
      nome: i.meu ? i.nome : tr('{0}, {1} plumas', [i.nome, i.preco]),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 11),
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
        foregroundDecoration: usa ? BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(width: 2, color: Cores.menta)) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: double.infinity, child: DesenhoItem(i, outros: _l!)),
          Padding(
            padding: const EdgeInsets.fromLTRB(5, 9, 5, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
              const SizedBox(height: 3),
              if (i.meu)
                Text(usa ? tr('Em uso') : tr('É seu'), style: TextStyle(fontWeight: FontWeight.w700, color: Cores.menta))
              else
                Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  const Pluma(tamanho: 19),
                  Text(pontosBonitos(i.preco), style: TextStyle(fontWeight: FontWeight.w800, color: ouro)),
                  if (i.preco < i.cheio) Text(pontosBonitos(i.cheio), style: TextStyle(fontSize: 13.5, decoration: TextDecoration.lineThrough, color: Cores.texto2)),
                ]),
              if (!i.meu && i.prazo != null) Text(i.prazo!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Cores.erro)),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = _l, tipos = tiposDeItem.keys.toList();
    return Pagina(
      nome: tr('Ninho'),
      largura: 940,
      acao: const Saldo(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Abas([tr('Os meus'), for (final t in tiposDeItem.values) tr(t)], _aba, (n) => setState(() => _aba = n), junto: true),
        Expanded(
          child: Deslizavel(total: tipos.length + 1, atual: _aba, mudar: (n) => setState(() => _aba = n), child: _erro != null
              ? Falhou(_erro!, deNovo: _ler)
              : l == null
                  ? const Center(child: Carregando())
                  : Builder(builder: (_) {
                      final v = _aba == 0 ? [for (final i in l) if (i.meu && i.tipo != 'pack') i] : [for (final i in l) if (i.tipo == tipos[_aba - 1] && (i.vende || i.meu)) i];
                      if (v.isEmpty) {
                        return _aba == 0
                            ? Vazio(titulo_: tr('Ainda não tem enfeites'), texto: tr('O que comprar ou ganhar em eventos aparece aqui, e fica para sempre.'), acao: tr('Ver molduras'), aoTocar: () => setState(() => _aba = 2))
                            : Vazio(titulo_: tr('Nada aqui agora'), texto: tr('Volte noutro dia: há coisas que só aparecem em eventos.'));
                      }
                      return RefreshIndicator(
                        onRefresh: _ler,
                        child: ListView(key: PageStorageKey(_aba), padding: const EdgeInsets.fromLTRB(18, 14, 18, 36), children: [
                          LayoutBuilder(builder: (_, c) {
                            final n = (c.maxWidth / 210).round().clamp(2, 5), w = (c.maxWidth - 12 * (n - 1)) / n - .01;
                            return Wrap(spacing: 12, runSpacing: 12, children: [for (final i in v) SizedBox(key: ValueKey(i.id), width: w, child: _cartao(i))]);
                          }),
                        ]),
                      );
                    })),
        ),
      ]),
    );
  }
}

/// Um item em grande: experimentar, comprar e usar.
class ItemTela extends StatefulWidget {
  const ItemTela(this.i, {super.key, required this.outros, required this.uso});
  final Item i;
  final List<Item> outros;
  final Visual uso;

  @override
  State<ItemTela> createState() => _ItemTelaState();
}

class _ItemTelaState extends State<ItemTela> {
  late Item _i = widget.i;
  late Visual _uso = widget.uso;
  late List<Item> _outros = widget.outros;
  bool _ocupado = false;

  bool get _usa => _i.tipo == 'pack' ? _i.traz.every((x) => Visual.tipos.any((t) => Visual.id(_uso[t]) == x)) : Visual.id(_uso[_i.tipo]) == _i.id;

  /// O perfil como ficaria: o que ja uso, com isto por cima.
  Visual get _prova {
    final v = DesenhoItem.visualDe(_i, _outros);
    return Visual(moldura: v.moldura ?? _uso.moldura, tema: v.tema ?? _uso.tema, efeito: v.efeito ?? _uso.efeito, nome: v.nome ?? _uso.nome, fonte: v.fonte ?? _uso.fonte);
  }

  Future<void> _comprar() async {
    if (!await folhaPagar(context, _i, _outros, _i.preco) || !mounted) return;
    setState(() => _ocupado = true);
    final deu = await tentar(context, () async {
      final r = await Nuvem.i.comprar(_i.id, _i.preco);
      _outros = [for (final x in r['itens'] as List? ?? const []) Item(x as Map)];
      _i = _outros.where((x) => x.id == _i.id).firstOrNull ?? _i;
      if (r['oficial'] != true && r['total'] is num) Nuvem.i.plumas.value = (r['total'] as num).toInt();
    });
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (deu) await _usar(true);
  }

  Future<void> _usar(bool por) async {
    setState(() => _ocupado = true);
    final deu = await tentar(context, () async {
      Object? v;
      if (_i.tipo == 'pack') {
        for (final x in _i.traz) {
          final o = _outros.where((o) => o.id == x).firstOrNull;
          if (o != null) v = await Nuvem.i.usarItem(o.tipo, por ? o.id : null);
        }
      } else {
        v = await Nuvem.i.usarItem(_i.tipo, por ? _i.id : null);
      }
      _uso = Visual.de(v);
    });
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!deu) return;
    if (Nuvem.i.usuario case final u?) Visuais.i.mudou(u, _uso);
    aviso(context, por ? tr('Pronto! Já está no seu perfil.') : tr('Tirado do perfil.'));
  }

  /// Escolhe o amigo, ve quanto custa a ele e paga.
  Future<void> _presentear() async {
    if (Nuvem.i.amigos.value.isEmpty) await Nuvem.i.conversas().then<void>((_) {}, onError: (Object _) {});
    if (!mounted) return;
    final l = [for (final c in Nuvem.i.amigos.value) if (c.amigos) c];
    if (l.isEmpty) return aviso(context, tr('Só dá para presentear amigos: pessoas que se seguem uma à outra.'));
    final c = await folha<ResumoConversa>(
      context,
      tr('Dar {0} a quem?', [_i.nome]),
      (d) => Column(children: [
        for (final c in l)
          Toque(
            aoTocar: () => Navigator.pop(d, c),
            nome: c.usuario,
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [Foto(c.usuario, c.avatar, tamanho: 44), const SizedBox(width: 13), Expanded(child: NomeDe(c.usuario, estilo: forte)), Icone(Ic.presente, cor: Cores.menta)])),
          ),
      ]),
    );
    if (c == null || !mounted) return;
    Map? p;
    if (!await tentar(context, () async => p = await Nuvem.i.precoDoPresente(_i.id, c.id)) || !mounted) return;
    final custa = (p?['preco'] as num?)?.toInt() ?? 0, tenho = Nuvem.i.plumas.value ?? 0;
    if (p == null) return aviso(context, tr('Este presente não pode ser dado agora.'));
    if (p!['tem'] == true || custa == 0) return aviso(context, tr('{0} já tem isto.', [c.usuario]));
    if (custa > tenho) return aviso(context, tr('Faltam {0} plumas.', [pontosBonitos(custa - tenho)]));
    if (!await folhaPagar(context, _i, _outros, custa, para: c) || !mounted) return;
    setState(() => _ocupado = true);
    final deu = await tentar(context, () async => Nuvem.i.plumas.value = await Nuvem.i.presentear(_i.id, c.id, custa));
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!deu) return;
    await folha<void>(
      context,
      tr('Presente entregue'),
      (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DesenhoItem(_i, outros: _outros, altura: 150),
        const SizedBox(height: 12),
        Text(tr('{0} já tem {1}. Chegou um aviso a contar que foi você.', [c.usuario, _i.nome]), textAlign: TextAlign.center, style: TextStyle(height: 1.4)),
        const SizedBox(height: 18),
        Botao(tr('Fechar'), altura: 52, aoTocar: () => Navigator.pop(d)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = Nuvem.i.usuario ?? 'veyra', e = EfeitoPerfil.de(_i.tipo == 'efeito' ? _i.desenho : null);
    final oque = switch (_i.tipo) {
      'moldura' => tr('Moldura da foto. Aparece em toda a app'),
      'tema' => tr('Tema do perfil. Quem visitar também vê'),
      'fonte' => tr('A letra do seu nome. Junta-se com um efeito'),
      'nome' => tr('Efeito do nome. Aparece no perfil, nas conversas e nos comentários'),
      'efeito' => (e?.segundos ?? 0) > 0 ? tr('Efeito de entrada: toca {0} segundos ao abrir o perfil', [e!.segundos]) : tr('Efeito do perfil, sempre a tocar'),
      _ => tr('Traz {0}', [[for (final x in _i.traz) _outros.where((o) => o.id == x).firstOrNull?.nome ?? tr(nomesDosItens[x] ?? '')].where((x) => x.isNotEmpty).join(', ')]),
    };
    return Pagina(
      nome: _i.nome,
      largura: 520,
      acao: const Saldo(),
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 32), children: [
        if (_i.tipo == 'moldura') SizedBox(height: 270, child: Center(child: Foto(u, Posts.i.fotoDe(u), tamanho: 200, moldura: _i.desenho))) else Center(child: SizedBox(width: 300, child: AmostraPerfil(_prova, key: ValueKey(_i.id)))),
        const SizedBox(height: 16),
        Text(_i.nome, textAlign: TextAlign.center, style: titulo(24)),
        const SizedBox(height: 4),
        Text(oque, textAlign: TextAlign.center, style: apagado.copyWith(fontSize: 15.5, height: 1.4)),
        if (!_i.meu && _i.prazo != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_i.prazo!, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: Cores.erro))),
        const SizedBox(height: 18),
        if (_i.tipo == 'moldura' || _i.tipo == 'nome' || _i.tipo == 'fonte' || _i.tipo == 'pack')
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Foto(u, Posts.i.fotoDe(u), tamanho: 50, moldura: _prova.moldura),
              const SizedBox(width: 15),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [NomeDe(u, prova: true, efeito: _prova.nome, fonte: _prova.fonte, mexe: true, estilo: forte), Text(tr('Como fica nas conversas e comentários'), style: TextStyle(fontSize: 14, color: Cores.texto2))])),
            ]),
          ),
        const SizedBox(height: 16),
        ValueListenableBuilder<int?>(
          valueListenable: Nuvem.i.plumas,
          builder: (_, tenho, __) {
            if (_i.meu) return Botao(_usa ? tr('Tirar do perfil') : tr('Usar'), principal: !_usa, altura: 54, ocupado: _ocupado, aoTocar: () => _usar(!_usa));
            final falta = tenho == null ? 0 : _i.preco - tenho, acabou = !_i.vende || _i.restam == 0;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Botao(acabou ? (_i.restam == 0 ? tr('Esgotado') : tr('Já não está à venda')) : tr('Comprar por {0}', [pontosBonitos(_i.preco)]), enfeite: acabou ? null : const Pluma(tamanho: 23), altura: 54, ocupado: _ocupado, aoTocar: acabou || falta > 0 ? null : _comprar),
              if (!acabou && falta > 0) Padding(padding: const EdgeInsets.only(top: 10), child: Text(tr('Faltam {0} plumas.', [pontosBonitos(falta)]), textAlign: TextAlign.center, style: apagado)),
            ]);
          },
        ),
        if (_i.vende && _i.restam != 0 && !Nuvem.i.oficial) Padding(padding: const EdgeInsets.only(top: 12), child: Botao(tr('Dar a um amigo'), icone: Ic.presente, principal: false, altura: 50, aoTocar: _ocupado ? null : _presentear)),
      ]),
    );
  }
}

/// A moldura de outra pessoa: abre o item, se ainda se vende.
Future<void> verItem(BuildContext c, String tipo, Object desenho) async {
  if (!comConta(c, tr('ver o Ninho'))) return;
  await tentar(c, () async {
    final r = await Nuvem.i.loja();
    final l = [for (final x in r['itens'] as List? ?? const []) Item(x as Map)];
    if (!c.mounted) return;
    final i = l.where((x) => x.id == Visual.id(desenho)).firstOrNull;
    i == null ? aviso(c, tr('Este item é de um evento e não está à venda.')) : await abrir<void>(c, ItemTela(i, outros: l, uso: Visual.de(r['usando'])));
  });
}
