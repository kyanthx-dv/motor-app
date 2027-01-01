import 'package:flutter/material.dart';

import 'caixas.dart';
import 'editor_folhas.dart';
import 'editor_tela.dart';
import 'frases.dart';
import 'icones.dart';
import 'lingua.dart';
import 'mesa.dart';
import 'momentos.dart';
import 'nucleo/blocos.dart';
import 'nucleo/ui_modelo.dart' show arrumarNome;
import 'pecas.dart';
import 'sons.dart';
import 'sons_do_jogo.dart';
import 'tema.dart';

Color corDeHex(String h) => Color(0xFF000000 | (int.tryParse(h.replaceFirst('#', ''), radix: 16) ?? 0xFFFFFF));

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
          decoration: BoxDecoration(color: CoresDosBlocos.atual.pilula(tipo, 0), borderRadius: BorderRadius.circular(tipo == Cabe.logico || tipo == Cabe.lista ? 10 : 20)),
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
    await folhaEd<bool>(context, r.daCena ? tr('Quando a cena…') : tr('Quando {0}…', [r.nome]), (d) => _Momentos(r, abrir)) ?? false;

class _Momentos extends StatefulWidget {
  const _Momentos(this.r, this.abrir);
  final Roteiro r;
  final bool abrir;

  @override
  State<_Momentos> createState() => _MomentosState();
}

class _MomentosState extends State<_Momentos> {
  Roteiro get r => widget.r;

  Widget _linha(Momento m) {
    final todos = r.de(m.t).toList(), vivos = [for (final b in todos) if (!dorme(b)) b], sim = vivos.isNotEmpty;
    final n = todos.fold(0, (s, b) => s + quantos(b));
    final conta = n == 1 ? tr('1 bloco') : tr('{0} blocos', [n]);
    final cor = sim ? Cx.verde : Cx.fraco;
    return Container(
      padding: const EdgeInsets.fromLTRB(2, 0, 0, 0),
      decoration: BoxDecoration(color: Cx.linha, borderRadius: BorderRadius.circular(7)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          checked: sim,
          child: Toque(
            aoTocar: () {
              Sons.tocar(sim ? Som.desligar : Som.ligar);
              r.marcar(m.t, !sim);
            },
            nome: tr(m.nome),
            raio: 7,
            child: Container(
              constraints: const BoxConstraints(minHeight: 54),
              padding: const EdgeInsets.fromLTRB(12, 6, 9, 6),
              child: Row(children: [
                Icone(m.icone, tamanho: 21, cor: cor),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    ExcludeSemantics(child: Text(tr(m.nome), style: forte.copyWith(fontSize: 15.5))),
                    if (todos.isNotEmpty && !(m.varios && sim)) Text(sim ? conta : tr('{0}, a dormir', [conta]), style: const TextStyle(fontSize: 13, color: Cx.fraco)),
                  ]),
                ),
                const SizedBox(width: 9),
                Container(width: 32, height: 32, decoration: BoxDecoration(color: sim ? Cores.menta : Cx.valor, borderRadius: BorderRadius.circular(7)), child: sim ? Icone(Ic.certo, tamanho: 20, cor: Cores.sobreMenta) : null),
              ]),
            ),
          ),
        ),
        // Cada um com quem encostou, e outro com o +.
        if (m.varios && sim)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 9, 9),
            child: Wrap(spacing: 7, runSpacing: 7, children: [
              for (final b in vivos)
                Container(
                  height: 36,
                  constraints: const BoxConstraints(maxWidth: 230),
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  decoration: BoxDecoration(color: Cx.valor, borderRadius: BorderRadius.circular(8)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(child: Text(nomeCurto(b, r.daCena), maxLines: 1, overflow: TextOverflow.ellipsis, style: forte.copyWith(fontSize: 14.5))),
                    const SizedBox(width: 8),
                    Text('${quantos(b)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Cx.fraco)),
                  ]),
                ),
              Tooltip(
                message: tr('Mais um: {0}', [tr(m.nome)]),
                child: Toque(aoTocar: () => r.outro(m.t), nome: tr('Mais um: {0}', [tr(m.nome)]), raio: 8, child: Container(width: 44, height: 36, decoration: BoxDecoration(color: Cx.valor, borderRadius: BorderRadius.circular(8)), child: Center(child: Icone(Ic.mais, tamanho: 18, cor: Cores.menta)))),
              ),
            ]),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: r,
        builder: (context, _) {
          final iguais = r.iguais;
          final raros = [for (final m in momentosDeTodos) if (m.raro) m];
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (r.daCena)
              Secao(Ch.fundo, Cx.verde, tr('A cena'), fixa: true, [for (final m in momentosDaCena) _linha(m)])
            else ...[
              Secao(Ch.estrela, Cx.verde, tr('A vida dele'), fixa: true, [for (final m in momentosDoObjeto.take(2)) _linha(m)]),
              Secao(Ch.contato, Cx.verde, tr('Contato'), fixa: true, [for (final m in momentosDoObjeto.skip(2)) _linha(m)]),
            ],
            Secao(Ch.relogio, Cx.verde, tr('Tempo e avisos'), fixa: true, [for (final m in momentosDeTodos) if (!m.raro) _linha(m)]),
            Secao(Ch.raio, Cx.verde, tr('Outros momentos'), aberta: raros.any((m) => r.de(m.t).isNotEmpty), resumo: '${raros.length}', [for (final m in raros) _linha(m)]),
            if (iguais.isNotEmpty) ...[
              Linha(iguais.length == 1 ? tr('Outro objeto usa estes mesmos blocos.') : tr('Outros {0} objetos usam estes mesmos blocos.', [iguais.length]), fim: Valor(tr('Separar'), r.separar)),
              const SizedBox(height: 12),
            ],
            Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(tr('Desmarcar um momento guarda os blocos dele, não os apaga.'), style: const TextStyle(fontSize: 13.5, height: 1.35, color: Cx.fraco))),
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
Future<(Object?,)?> folhaValor(BuildContext context, Roteiro r, Object? agora, Cabe cabe) => folhaEd<(Object?,)>(context, tr(cabe == Cabe.logico ? 'Sim ou não' : 'Valor'), (d) {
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
        const SizedBox(height: 12),
        if (cabe == Cabe.logico) Grupo(null, doTipo(Cabe.logico)),
        Grupo(tr('Variáveis'), variaveis),
        if (cabe != Cabe.logico && cabe != Cabe.variavel) ...[
          Grupo(tr('Contas e valores do jogo'), doTipo(Cabe.numero)),
          if (cabe != Cabe.numero) Grupo(tr('Textos'), doTipo(Cabe.texto)),
          if (cabe == Cabe.tudo) Grupo(tr('Sim ou não'), doTipo(Cabe.logico)),
        ],
      ]);
    });

Future<Object?> folhaObjeto(BuildContext context, Roteiro r, Object? agora) => folhaEd<Object>(context, tr('Qual objeto?'), (d) {
      void por(Object v) => Navigator.pop(d, v);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!r.daCena) LinhaMenuSimples(Ic.selecionar, r.nome, tr('O dono destes blocos'), () => por({'o': 'eu'}), escolhido: agora is Map && agora['o'] == 'eu'),
        LinhaMenuSimples(Ic.juntar, tr('O outro objeto'), tr('O que encostou, nasceu ou foi tocado'), () => por({'o': 'outro'}), escolhido: agora is Map && agora['o'] == 'outro'),
        const SizedBox(height: 5),
        if (r.nomes('objeto').isNotEmpty) Grupo(tr('Da cena'), [for (final n in r.nomes('objeto')) _Ficha(Cabe.objeto, n, () => por({'o': 'nome', 'n': n}))]),
        Grupo(tr('Procurar no mapa'), [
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
Future<Map<String, dynamic>?> folhaVariavel(BuildContext context, Roteiro r, {bool objeto = false}) => folhaEd<Map<String, dynamic>>(context, tr('Variável'), (d) {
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

Future<Map<String, dynamic>?> folhaNovaVariavel(BuildContext context, Roteiro r, {bool objeto = false}) => folhaEd<Map<String, dynamic>>(context, tr('Nova variável'), (d) => _NovaVariavel(r, objeto));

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
Future<String?> folhaNome(BuildContext context, Roteiro r, String fonte, String titulo, String agora, {String? vazio}) => folhaEd<String>(context, titulo, (d) {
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
            'som' => 'Este jogo ainda não tem sons.',
            'botao' => 'Este jogo ainda não tem botões na tela.',
            _ => 'Este jogo ainda não tem nenhum. Por agora faz-se no editor do PC.',
          }),
        if (l.isNotEmpty || vazio != null)
          _fichas([
            if (vazio != null) _Ficha(Cabe.lista, vazio, () => Navigator.pop(d, '')),
            for (final n in l) _Ficha(Cabe.objeto, traduz ? tr(nomesBonitos[n] ?? n) : n, () => por(n)),
          ]),
        if (fonte == 'som') ...[
          const SizedBox(height: 12),
          Botao(tr('Juntar um som'), icone: Ic.mais, principal: l.isEmpty, compacto: true, aoTocar: () async {
            final n = await folhaSons(d, r.m, escolher: true);
            if (n != null && d.mounted) Navigator.pop(d, n);
          }),
        ],
        if (fonte == 'botao') ...[
          const SizedBox(height: 12),
          Botao(tr('Criar na tela do jogo'), icone: Ic.mais, principal: l.isEmpty, compacto: true, aoTocar: () async {
            final n = await abrir<String>(d, EditorTela(r.m, juntar: 'botao'), inteira: true);
            if (n != null && d.mounted) Navigator.pop(d, n);
          }),
        ],
        if (livre) ...[const SizedBox(height: 14), _Escrever(traduz ? '' : agora, l.isEmpty ? 'Escreva um nome' : 'Ou escreva outro', por, foco: l.isEmpty && vazio == null)],
      ]);
    });

/// Uma variavel do jogo inteiro, que a tela pode mostrar: uma que ja ha ou uma nova. So letras sem acento, numeros e _.
Future<String?> folhaVarDaTela(BuildContext context, Mesa m) => folhaEd<String>(context, tr('Qual variável?'), (d) {
      final l = m.nomesPara('variavel');
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (l.isNotEmpty) ...[
          _fichas([for (final n in l) _Ficha(Cabe.variavel, n, () => Navigator.pop(d, n))]),
          const SizedBox(height: 14),
        ],
        _Escrever('', l.isEmpty ? 'Pontos, vidas, moedas…' : 'Ou escreva outra', (t) {
          final n = arrumarNome(t).replaceFirst(RegExp(r'^[0-9]+'), '');
          if (n.isNotEmpty) Navigator.pop(d, n);
        }, foco: l.isEmpty),
      ]);
    });

Future<String?> folhaOpcoes(BuildContext context, String titulo, Map<String, String> l, String agora) => folhaEd<String>(
      context,
      titulo,
      (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final o in l.entries) LinhaMenuSimples(o.key == agora ? Ic.certo : Ic.seta, tr(o.value), null, () => Navigator.pop(d, o.key), escolhido: o.key == agora)]),
    );

Future<String?> folhaTexto(BuildContext context, String titulo, String agora) => folhaEd<String>(context, titulo, (d) => _Escrever(agora, '', (t) => Navigator.pop(d, t), foco: true));

Future<String?> folhaCor(BuildContext context, String agora) => folhaEd<String>(context, tr('Cor'), (d) {
      final c = corDeHex(agora).toARGB32();
      String hex(List<int> l) => '#${[for (final x in l) x.toRadixString(16).padLeft(2, '0')].join().toUpperCase()}';
      return FilaDeCores([c >> 16 & 255, c >> 8 & 255, c & 255], (l) => Navigator.pop(d, hex(l)));
    });

/// As opcoes que um bloco pode ter a mais: tocar poe ou tira.
Future<String?> folhaExtras(BuildContext context, Bloco b, Definicao def) => folhaEd<String>(
      context,
      tr('Mais opções do bloco'),
      (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final x in def.extras.entries)
          LinhaMenuSimples(b.containsKey(x.key) ? Ic.certo : Ic.mais, x.value.$2.tipo == Tipo.marca ? tr(x.value.$2.rotulo) : tr(x.value.$1).replaceAll('{}', '…'), b.containsKey(x.key) ? tr('Toque para tirar') : null, () => Navigator.pop(d, x.key), escolhido: b.containsKey(x.key)),
      ]),
    );

// ------------------------------------------------------------ procurar, opcoes e Lua
String _limpa(String t) => tr(t).replaceAll(RegExp(r'\{\w*\}'), '…');

Future<String?> folhaProcurar(BuildContext context, Roteiro r, String Function(String) categoria) => folhaEd<String>(context, tr('Procurar um bloco'), (d) => _Procurar(r, categoria));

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
      Procura(tr('Pular, som, câmera…'), (x) => setState(() => _t = x), foco: true),
      const SizedBox(height: 10),
      if (t.isNotEmpty && l.isEmpty) _nota('Nenhum bloco com esse nome.'),
      for (final e in l.take(30))
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Linha(
            _limpa(e.value.frase),
            texto: widget.categoria(e.value.categoria),
            inicio: Container(width: 15, height: 26, decoration: BoxDecoration(color: CoresDosBlocos.atual.categoria(e.value.categoria), borderRadius: BorderRadius.circular(5))),
            aoTocar: () => Navigator.pop(context, e.key),
          ),
        ),
    ]);
  }
}

/// O codigo, so para ler.
Future<void> folhaLua(BuildContext context, String codigo, {bool aviso = false}) => folhaEd<void>(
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
