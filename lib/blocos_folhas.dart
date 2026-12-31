import 'package:flutter/material.dart';

import 'editor_folhas.dart';
import 'frases.dart';
import 'icones.dart';
import 'lingua.dart';
import 'momentos.dart';
import 'nucleo/blocos.dart';
import 'pecas.dart';
import 'prefs.dart';
import 'tema.dart';

Color corDeHex(String h) => Color(0xFF000000 | (int.tryParse(h.replaceFirst('#', ''), radix: 16) ?? 0xFFFFFF));

Widget _titulo(String t) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 9), child: Text(tr(t), style: forte.copyWith(fontSize: 15.5)));
Widget _nota(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(tr(t), style: apagado.copyWith(fontSize: 14, height: 1.4)));

/// Uma pilula para tocar, numa folha.
class _Ficha extends StatelessWidget {
  const _Ficha(this.tipo, this.texto, this.f);
  final Cabe tipo;
  final String texto;
  final VoidCallback f;

  @override
  Widget build(BuildContext context) => Toque(
        aoTocar: f,
        nome: texto,
        raio: tipo == Cabe.logico || tipo == Cabe.lista ? 10 : 20,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: const CoresDosBlocos().pilula(tipo, 0), borderRadius: BorderRadius.circular(tipo == Cabe.logico || tipo == Cabe.lista ? 10 : 20)),
          child: ExcludeSemantics(child: Text(texto, style: forte.copyWith(fontSize: 15, color: const Color(0xFF1B1D22)))),
        ),
      );
}

Widget _fichas(List<Widget> l) => Wrap(spacing: 8, runSpacing: 8, children: l);

/// Um campo de texto que vale no Certo do teclado ou no botao ao lado.
class _Escrever extends StatefulWidget {
  const _Escrever(this.inicial, this.dica, this.aoValer, {this.numero = false, this.foco = false});
  final String inicial, dica;
  final void Function(String) aoValer;
  final bool numero, foco;

  @override
  State<_Escrever> createState() => _EscreverState();
}

class _EscreverState extends State<_Escrever> {
  late final _c = TextEditingController(text: widget.inicial)..selection = TextSelection(baseOffset: 0, extentOffset: widget.inicial.length);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: TextField(
            controller: _c,
            autofocus: widget.foco,
            keyboardType: widget.numero ? const TextInputType.numberWithOptions(decimal: true, signed: true) : null,
            textInputAction: TextInputAction.done,
            onSubmitted: widget.aoValer,
            maxLength: 200,
            decoration: InputDecoration(hintText: tr(widget.dica), counterText: ''),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(width: 92, child: Botao(tr('Certo'), compacto: true, aoTocar: () => widget.aoValer(_c.text))),
      ]);
}

// ------------------------------------------------------------ momentos
/// "Quando o jogador...": as caixas de marcar. Devolve true se ha momentos e se quer ir para os blocos.
Future<bool> folhaMomentos(BuildContext context, Roteiro r, {bool abrir = false}) async =>
    await folha<bool>(context, r.daCena ? tr('Quando a cena…') : tr('Quando {0}…', [r.nome]), (d) => _Momentos(r, abrir)) ?? false;

class _Momentos extends StatefulWidget {
  const _Momentos(this.r, this.abrir);
  final Roteiro r;
  final bool abrir;

  @override
  State<_Momentos> createState() => _MomentosState();
}

class _MomentosState extends State<_Momentos> {
  Roteiro get r => widget.r;
  late bool _mais = momentosDeTodos.any((m) => m.raro && r.de(m.t).isNotEmpty);

  Widget _linha(Momento m) {
    final todos = r.de(m.t).toList(), sim = todos.any((b) => !dorme(b));
    final n = todos.fold(0, (s, b) => s + quantos(b));
    final quem = {for (final b in todos) if (m.varios && !dorme(b)) nomeCurto(b, r.daCena)}.join(', ');
    final conta = n == 1 ? tr('1 bloco') : tr('{0} blocos', [n]);
    final texto = todos.isEmpty ? null : (!sim ? tr('{0}, a dormir', [conta]) : (quem.isEmpty ? conta : '$quem: $conta'));
    return Row(children: [
      Expanded(
        child: Semantics(
          checked: sim,
          child: Toque(
            aoTocar: () => r.marcar(m.t, !sim),
            nome: tr(m.nome),
            child: Container(
              constraints: const BoxConstraints(minHeight: 58),
              child: Row(children: [
                Container(width: 40, height: 40, decoration: BoxDecoration(color: sim ? const CoresDosBlocos().categoria('quando') : Cores.cartao2, borderRadius: BorderRadius.circular(11)), child: Center(child: Icone(m.icone, tamanho: 21, cor: sim ? Colors.white : Cores.texto2))),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ExcludeSemantics(child: Text(tr(m.nome), style: forte.copyWith(fontSize: 16))),
                    if (texto != null) Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: Cores.texto2)),
                  ]),
                ),
                const SizedBox(width: 8),
                Container(width: 28, height: 28, decoration: BoxDecoration(color: sim ? Cores.menta : null, borderRadius: BorderRadius.circular(8), border: sim ? null : Border.all(width: 2, color: Cores.texto2)), child: sim ? Icone(Ic.certo, tamanho: 19, cor: Cores.sobreMenta) : null),
              ]),
            ),
          ),
        ),
      ),
      SizedBox(width: 44, child: m.varios && sim ? BotaoIcone(Ic.mais, tr('Mais um: {0}', [tr(m.nome)]), cor: Cores.menta, aoTocar: () => r.outro(m.t)) : null),
    ]);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: r,
        builder: (context, _) {
          final iguais = r.iguais;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('Cada momento marcado ganha os seus blocos. Desmarcar guarda-os, não os apaga.'), style: apagado.copyWith(fontSize: 14)),
            const SizedBox(height: 6),
            for (final m in r.daCena ? momentosDaCena : momentosDoObjeto) _linha(m),
            _titulo('Outros momentos'),
            for (final m in momentosDeTodos) if (!m.raro || _mais) _linha(m),
            if (!_mais) Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => _mais = true), child: Text(tr('Mostrar mais')))),
            if (iguais.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Expanded(child: Text(iguais.length == 1 ? tr('Outro objeto usa estes mesmos blocos.') : tr('Outros {0} objetos usam estes mesmos blocos.', [iguais.length]), style: const TextStyle(fontSize: 14, height: 1.35))),
                  TextButton(onPressed: r.separar, child: Text(tr('Separar'))),
                ]),
              ),
            ],
            if (widget.abrir) ...[
              const SizedBox(height: 14),
              Botao(tr('Abrir os blocos'), icone: Ic.blocos, aoTocar: r.acordados.isEmpty ? null : () => Navigator.pop(context, true)),
            ],
          ]);
        },
      );
}

// ------------------------------------------------------------ valores
/// Escolher o que vai num encaixe. Nulo = nada mudou.
Future<(Object?,)?> folhaValor(BuildContext context, Roteiro r, Object? agora, Cabe cabe) => folha<(Object?,)>(context, tr(cabe == Cabe.logico ? 'Sim ou não' : 'Valor'), (d) {
      void por(Object? v) => Navigator.pop(d, (v,));
      // O que ja la estava vira a primeira parte da conta nova.
      Object? comAntes(Object x) {
        final v = copiarJson(x);
        final logica = v is Map && const {'e_ou', 'nao'}.contains(v['v']);
        if (v is Map && agora != null && v['a'] != null && v['v'] != 'attr' && v['v'] != 'ui' && v['v'] != 'sorteio' && v['v'] != 'lista_tem' && (tipoDe(agora) == Cabe.logico) == logica) v['a'] = copiarJson(agora);
        return v;
      }

      final variaveis = [
        for (final o in Roteiro.ondeVar.keys)
          for (final n in r.variaveis(o)) _Ficha(Cabe.variavel, n, () => por({'v': 'var', 'onde': o, 'n': n})),
        _Ficha(Cabe.variavel, tr('+ Nova'), () async {
          final v = await folhaNovaVariavel(d, r);
          if (v != null && d.mounted) por(v);
        }),
      ];
      List<Widget> doTipo(Cabe t) => [
            for (final p in pilulasFixas(t))
              if (!const {'numero', 'texto'}.contains(p.$1)) _Ficha(t, tr(p.$2), () => por(comAntes(p.$3))),
          ];
      final composto = agora is Map;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (cabe != Cabe.logico && cabe != Cabe.variavel)
          _Escrever(agora is num ? numeroCurto(agora) : (agora is String ? agora : ''), cabe == Cabe.numero ? 'Número' : 'Número ou texto', (t) => por(cabe == Cabe.numero ? (num.tryParse(t.trim().replaceFirst(',', '.')) ?? agora) : lerDigitado(t)), numero: cabe == Cabe.numero, foco: !composto),
        if (composto) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            TextButton(onPressed: () => por(copiarJson(vazioDe[cabe] ?? 0)), child: Text(tr('Tirar daqui'))),
            if (agora['a'] != null && agora['v'] != 'attr' && agora['v'] != 'ui') TextButton(onPressed: () => por(agora['a']), child: Text(tr('Deixar só o primeiro valor'))),
          ]),
        ],
        if (cabe == Cabe.logico) _fichas(doTipo(Cabe.logico)),
        _titulo('Variáveis'),
        _fichas(variaveis),
        if (cabe != Cabe.logico && cabe != Cabe.variavel) ...[
          _titulo('Contas e valores do jogo'),
          _fichas(doTipo(Cabe.numero)),
          if (cabe != Cabe.numero) ...[_titulo('Textos'), _fichas(doTipo(Cabe.texto))],
          if (cabe == Cabe.tudo) ...[_titulo('Sim ou não'), _fichas(doTipo(Cabe.logico))],
        ],
      ]);
    });

Future<Object?> folhaObjeto(BuildContext context, Roteiro r, Object? agora) => folha<Object>(context, tr('Qual objeto?'), (d) {
      void por(Object v) => Navigator.pop(d, v);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!r.daCena) LinhaMenuSimples(Ic.selecionar, r.nome, tr('O dono destes blocos'), () => por({'o': 'eu'}), escolhido: agora is Map && agora['o'] == 'eu'),
        LinhaMenuSimples(Ic.juntar, tr('O outro objeto'), tr('O que encostou, nasceu ou foi tocado'), () => por({'o': 'outro'}), escolhido: agora is Map && agora['o'] == 'outro'),
        _titulo('Da cena'),
        _fichas([for (final n in r.nomes('objeto')) _Ficha(Cabe.objeto, n, () => por({'o': 'nome', 'n': n}))]),
        _titulo('Procurar no mapa'),
        _fichas([
          for (final (t, o, com) in const [('O mais perto', 'perto', {'d': null}), ('Um ao acaso', 'sorteado', <String, Object?>{})])
            _Ficha(Cabe.objeto, tr(t), () async {
              final f = await folhaNome(d, r, 'quem', tr('Procurar por'), '', vazio: tr('qualquer um'));
              if (f != null && d.mounted) por({'o': o, 'f': f, ...com});
            }),
          _Ficha(Cabe.objeto, tr('objeto da vez'), () => por({'o': 'cada'})),
          for (final o in Roteiro.ondeVar.keys)
            for (final n in usados(r.raizes, 'guarda:$o')) _Ficha(Cabe.objeto, n, () => por({'o': 'var', 'onde': o, 'n': n})),
        ]),
      ]);
    });

/// Uma variavel que ja existe, ou uma nova. [objeto]: das que guardam um objeto.
Future<Map<String, dynamic>?> folhaVariavel(BuildContext context, Roteiro r, {bool objeto = false}) => folha<Map<String, dynamic>>(context, tr('Variável'), (d) {
      final l = [
        for (final o in Roteiro.ondeVar.keys)
          for (final n in objeto ? usados(r.raizes, 'guarda:$o') : r.variaveis(o)) (o, n),
      ];
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (o, n) in l) LinhaMenuSimples(objeto ? Ic.cubo : Ic.guardar, n, tr(Roteiro.ondeVar[o]!), () => Navigator.pop(d, {'v': 'var', 'onde': o, 'n': n})),
        const SizedBox(height: 10),
        Botao(tr('Nova variável'), icone: Ic.mais, principal: l.isEmpty, compacto: true, aoTocar: () async {
          final v = await folhaNovaVariavel(d, r, objeto: objeto);
          if (v != null && d.mounted) Navigator.pop(d, v);
        }),
      ]);
    });

Future<Map<String, dynamic>?> folhaNovaVariavel(BuildContext context, Roteiro r, {bool objeto = false}) => folha<Map<String, dynamic>>(context, tr('Nova variável'), (d) => _NovaVariavel(r, objeto));

class _NovaVariavel extends StatefulWidget {
  const _NovaVariavel(this.r, this.objeto);
  final Roteiro r;
  final bool objeto;

  @override
  State<_NovaVariavel> createState() => _NovaVariavelState();
}

class _NovaVariavelState extends State<_NovaVariavel> {
  final _c = TextEditingController();
  late String _onde = widget.objeto ? 'local' : 'jogo';

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _criar() {
    final n = _c.text.trim();
    if (n.isEmpty) return;
    Navigator.pop(context, widget.objeto ? {'v': 'var', 'onde': _onde, 'n': n} : widget.r.criarVariavel(_onde, n));
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(controller: _c, autofocus: true, maxLength: 30, textInputAction: TextInputAction.done, onSubmitted: (_) => _criar(), decoration: InputDecoration(hintText: tr('Pontos, vidas, moedas…'), counterText: '')),
        const SizedBox(height: 12),
        for (final o in Roteiro.ondeVar.entries)
          LinhaMenuSimples(const {'jogo': Ic.globo, 'objeto': Ic.cubo, 'local': Ic.relogio}[o.key]!, tr(o.value), tr(const {'jogo': 'Todas as cenas a veem, e a tela também', 'objeto': 'Cada cópia tem a sua', 'local': 'Esquece-se quando os blocos acabam'}[o.key]!), () => setState(() => _onde = o.key), escolhido: _onde == o.key),
        const SizedBox(height: 14),
        Botao(tr('Criar'), aoTocar: _criar),
      ]);
}

/// Um nome dos que existem no jogo, ou escrito. [vazio]: como se chama nao escolher nenhum.
Future<String?> folhaNome(BuildContext context, Roteiro r, String fonte, String titulo, String agora, {String? vazio}) => folha<String>(context, titulo, (d) {
      final l = fonte.isEmpty ? const <String>[] : r.nomes(fonte);
      final traduz = fonte == 'particulas' || fonte == 'tecla';
      void por(String t) {
        var n = t.trim();
        if (n.isEmpty && vazio == null) return;
        if (fonte == 'lista' && n.isNotEmpty) {
          n = nomeDeLista(n);
          r.m.garantir('dados', n, const []);
        }
        if (fonte == 'ranking' && n.isNotEmpty) {
          final x = r.m.criarRanking(n);
          if (x == null) return;
          n = x;
        }
        Navigator.pop(d, fonte == 'nuvem' && n.length > 40 ? n.substring(0, 40) : n);
      }

      // So se escreve um nome que os proprios blocos podem criar.
      final livre = const {'', 'aviso', 'lista', 'ranking', 'nuvem', 'tecla', 'quem', 'objeto'}.contains(fonte);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (l.isEmpty && !livre)
          _nota(switch (fonte) {
            'som' => 'Este jogo ainda não tem sons. Por agora juntam-se no editor do PC.',
            'botao' => 'Este jogo ainda não tem botões na tela. Por agora juntam-se no editor do PC.',
            _ => 'Este jogo ainda não tem nenhum. Por agora faz-se no editor do PC.',
          }),
        if (l.isNotEmpty || vazio != null)
          _fichas([
            if (vazio != null) _Ficha(Cabe.lista, vazio, () => Navigator.pop(d, '')),
            for (final n in l) _Ficha(Cabe.objeto, traduz ? tr(nomesBonitos[n] ?? n) : n, () => por(n)),
          ]),
        if (livre) ...[const SizedBox(height: 14), _Escrever(traduz ? '' : agora, l.isEmpty ? 'Escreva um nome' : 'Ou escreva outro', por, foco: l.isEmpty && vazio == null)],
      ]);
    });

Future<String?> folhaOpcoes(BuildContext context, String titulo, Map<String, String> l, String agora) => folha<String>(
      context,
      titulo,
      (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final o in l.entries) LinhaMenuSimples(o.key == agora ? Ic.certo : Ic.seta, tr(o.value), null, () => Navigator.pop(d, o.key), escolhido: o.key == agora)]),
    );

Future<String?> folhaTexto(BuildContext context, String titulo, String agora) => folha<String>(context, titulo, (d) => _Escrever(agora, '', (t) => Navigator.pop(d, t), foco: true));

Future<String?> folhaCor(BuildContext context, String agora) => folha<String>(context, tr('Cor'), (d) {
      final c = corDeHex(agora).toARGB32();
      String hex(List<int> l) => '#${[for (final x in l) x.toRadixString(16).padLeft(2, '0')].join().toUpperCase()}';
      return FilaDeCores([c >> 16 & 255, c >> 8 & 255, c & 255], (l) => Navigator.pop(d, hex(l)));
    });

/// As opcoes que um bloco pode ter a mais: tocar poe ou tira.
Future<String?> folhaExtras(BuildContext context, Bloco b, Definicao def) => folha<String>(
      context,
      tr('Mais opções do bloco'),
      (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final x in def.extras.entries)
          LinhaMenuSimples(b.containsKey(x.key) ? Ic.certo : Ic.mais, x.value.$2.tipo == Tipo.marca ? tr(x.value.$2.rotulo) : tr(x.value.$1).replaceAll('{}', '…'), b.containsKey(x.key) ? tr('Toque para tirar') : null, () => Navigator.pop(d, x.key), escolhido: b.containsKey(x.key)),
      ]),
    );

// ------------------------------------------------------------ procurar, opcoes e Lua
String _limpa(String t) => tr(t).replaceAll(RegExp(r'\{\w*\}'), '…');

Future<String?> folhaProcurar(BuildContext context, Roteiro r, String Function(String) categoria) => folha<String>(context, tr('Procurar um bloco'), (d) => _Procurar(r, categoria));

class _Procurar extends StatefulWidget {
  const _Procurar(this.r, this.categoria);
  final Roteiro r;
  final String Function(String) categoria;

  @override
  State<_Procurar> createState() => _ProcurarState();
}

class _ProcurarState extends State<_Procurar> {
  String _t = '';

  @override
  Widget build(BuildContext context) {
    final t = _t.trim().toLowerCase();
    // A procura acha todos, mesmo os que o modo simples esconde.
    final l = [
      for (final e in definicoes.entries)
        if (!e.value.evento && t.isNotEmpty && [_limpa(e.value.frase), for (final x in e.value.extras.values) _limpa(x.$1), for (final c in e.value.campos.values) ...c.opcoes.values.map(tr), widget.categoria(e.value.categoria)].join(' ').toLowerCase().contains(t)) e,
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(autofocus: true, onChanged: (x) => setState(() => _t = x), decoration: InputDecoration(hintText: tr('Pular, som, câmera…'))),
      const SizedBox(height: 10),
      if (t.isNotEmpty && l.isEmpty) _nota('Nenhum bloco com esse nome.'),
      for (final e in l.take(30))
        Toque(
          aoTocar: () => Navigator.pop(context, e.key),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
            child: Row(children: [
              Container(width: 15, height: 15, decoration: BoxDecoration(color: const CoresDosBlocos().categoria(e.value.categoria), borderRadius: BorderRadius.circular(5))),
              const SizedBox(width: 12),
              Expanded(child: Text(_limpa(e.value.frase), style: forte.copyWith(fontSize: 15.5))),
              const SizedBox(width: 8),
              Text(widget.categoria(e.value.categoria), style: apagado.copyWith(fontSize: 13)),
            ]),
          ),
        ),
    ]);
  }
}

Future<void> folhaOpcoesDosBlocos(BuildContext context, Roteiro r) => folha<void>(
      context,
      tr('Opções dos blocos'),
      (d) => ListenableBuilder(
        listenable: Prefs.i,
        builder: (_, __) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (v, i, n, t) in const [(false, Ic.estrela, 'Modo simples', 'Só os blocos que mais se usam'), (true, Ic.camadas, 'Modo avançado', 'Todos os blocos, com listas, tiles e blocos seus')])
            LinhaMenuSimples(i, tr(n), tr(t), () => Prefs.i.mudar(() => Prefs.i.blocosTodos = v), escolhido: Prefs.i.blocosTodos == v),
          if (Prefs.i.blocosTodos) LinhaMenuSimples(Ic.documento, tr('Ver em Lua'), tr('O código que estes blocos fazem'), () => folhaLua(d, gerarLua(r.raizes).texto)),
        ]),
      ),
    );

/// O codigo, so para ler.
Future<void> folhaLua(BuildContext context, String codigo, {bool aviso = false}) => folha<void>(
      context,
      tr('Código Lua'),
      (_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (aviso) _nota('Este objeto tem um script escrito à mão. Aqui só se lê: muda-se no editor do PC.'),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Cores.fundo, borderRadius: BorderRadius.circular(12)),
          child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: SelectableText(codigo.trimRight(), style: const TextStyle(fontFamily: 'monospace', fontSize: 13, height: 1.45))),
        ),
      ]),
    );
