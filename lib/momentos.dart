import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import 'icones.dart';
import 'lingua.dart';
import 'mesa.dart';
import 'nucleo/blocos.dart';
import 'nucleo/ffi.dart';
import 'projetos.dart';
import 'registro.dart';

/// Um momento que se pode marcar: o bloco "Quando" dele, como se chama na folha e se faz sentido ter mais do que um.
class Momento {
  const Momento(this.t, this.icone, this.nome, {this.varios = false, this.raro = false});
  final String t, icone, nome;
  final bool varios, raro;
}

/// Os que falam do proprio objeto ("Quando o jogador...").
const momentosDoObjeto = [
  Momento('comecar', Ic.varinha, 'for criado'),
  Momento('destruido', Ic.lixo, 'for destruído'),
  Momento('tocar', Ic.juntar, 'encostar em…', varios: true),
  Momento('clicado', Ic.toque, 'for tocado com o dedo'),
];
const momentosDaCena = [
  Momento('comecar', Ic.tocar, 'começar'),
  Momento('cena_fim', Ic.bandeira, 'acabar'),
];
const momentosDeTodos = [
  Momento('cada', Ic.relogio, 'A cada tantos segundos', varios: true),
  Momento('botao', Ic.controle, 'Quando tocarem num botão da tela', varios: true),
  Momento('aviso', Ic.sino, 'Quando chegar um aviso', varios: true),
  Momento('quadro', Ic.girar, 'O tempo todo'),
  Momento('tela', Ic.toque, 'Quando tocarem na tela', raro: true),
  Momento('tecla', Ic.letra, 'Quando apertarem uma tecla no PC', varios: true, raro: true),
  Momento('criado', Ic.varinha, 'Quando outro objeto for criado', varios: true, raro: true),
  Momento('sumiu', Ic.lixo, 'Quando outro objeto for destruído', varios: true, raro: true),
  Momento('recado', Ic.conversa, 'Quando um diálogo mandar um recado', varios: true, raro: true),
  Momento('missao_fim', Ic.estrela, 'Quando uma missão terminar', varios: true, raro: true),
  Momento('definir', Ic.cubo, 'Um bloco meu, para usar noutros', varios: true, raro: true),
];
String iconeDoMomento(Object? t) => [...momentosDaCena, ...momentosDoObjeto, ...momentosDeTodos].firstWhere((m) => m.t == t, orElse: () => momentosDeTodos.first).icone;

/// Quantos blocos ha dentro de um, contando os de dentro dos outros.
int quantos(Bloco b) {
  var n = 0;
  for (final k in const ['corpo', 'senao']) {
    for (final x in b[k] as List? ?? const []) {
      n += 1 + quantos(x as Bloco);
    }
  }
  return n;
}

/// Blocos largados na mesa, sem um "Quando": guardam-se num "Quando" adormecido com esta marca, e o jogo nao os ve.
/// E o mesmo ficheiro do PC, que os mostra como um momento a dormir.
bool solto(Bloco b) => b['solto'] == true && dorme(b);
Bloco novoSolto(List<dynamic> blocos, Offset onde) => {...novoBloco('comecar'), 'dorme': true, 'solto': true, 'corpo': blocos, 'mesa': naGrade(onde)};

/// O lugar de um grupo na mesa, em `mesa: [x, y]` no proprio bloco. Nulo: ainda nao foi arrumado.
Offset? lugarDe(Bloco b) => b['mesa'] is List && (b['mesa'] as List).length == 2 && (b['mesa'] as List).every((x) => x is num) ? Offset((b['mesa'][0] as num).toDouble(), (b['mesa'][1] as num).toDouble()) : null;
const meiaMesa = 4000.0;
List<int> naGrade(Offset o) => [for (final x in [o.dx, o.dy]) (x.clamp(-meiaMesa, meiaMesa) / 11).round() * 11];

/// Os blocos de um objeto, ou da cena aberta (sem [id]). Um ficheiro Lua com um "Quando" por momento, igual ao do PC.
class Roteiro extends ChangeNotifier {
  Roteiro(this.m, this.id) {
    _abrir();
  }
  final Mesa m;
  final int? id;

  /// Nome do ficheiro, sem a pasta. Nulo: ainda nao ha nenhum, nasce com o primeiro momento.
  String? arquivo;
  List<Bloco> raizes = [];

  /// Escrito a mao em Lua no PC: aqui so se le.
  String? lua;
  Bloco? atual, escolhido;
  Map<Bloco, String> problemas = {};
  bool get daCena => id == null;

  String get nome => daCena ? m.cena : m.nomeDe(id!);

  List<String> get _daCena => [for (final s in m.estado['scripts'] as List? ?? const []) if (s is String && s.startsWith('scripts/')) s.substring(8)];

  void _abrir() {
    final candidatos = daCena ? _daCena : [if (m.comp(id!, 'Script')?['arquivo'] case final String a) a.replaceFirst('scripts/', '')];
    for (final a in candidatos) {
      try {
        final texto = m.ed.lerScript(a), l = lerBlocos(texto);
        if (l != null) {
          arquivo = a;
          raizes = l;
          lua = null;
          break;
        }
        // Uma cena pode ter mais scripts: a mao fica onde esta e os blocos vao para outro.
        if (!daCena) lua = texto;
      } on ErroEditor catch (e) {
        Registro.erro('Blocos: ${e.mensagem}');
      }
    }
    atual = acordados.firstOrNull;
    _rever();
  }

  List<Bloco> get acordados => [for (final b in raizes) if (!dorme(b)) b];
  Iterable<Bloco> de(String t) => raizes.where((b) => b['t'] == t && !solto(b));

  /// O que se ve na mesa: os momentos que correm e os blocos soltos.
  List<Bloco> get naMesa => [for (final b in raizes) if (!dorme(b) || solto(b)) b];

  /// Os outros objetos com estes mesmos blocos (as copias de uma moeda, por exemplo).
  List<int> get iguais => arquivo == null || daCena ? const [] : [for (final e in m.comps.entries) if (e.key != id && e.value['Script'] is Map && (e.value['Script'] as Map)['arquivo'] == 'scripts/$arquivo') e.key];

  // ------------------------------------------------------------ mudar
  final _antes = <String>[], _depois = <String>[];
  bool get podeDesfazer => _antes.isNotEmpty;
  bool get podeRefazer => _depois.isNotEmpty;

  String _foto() => jsonEncode({'b': raizes, 'a': atual == null ? -1 : raizes.indexWhere((b) => identical(b, atual))});
  void _por(String foto) {
    final j = jsonDecode(foto) as Map;
    raizes = [for (final b in j['b'] as List) b as Bloco];
    final a = j['a'] as int;
    atual = a >= 0 && a < raizes.length ? raizes[a] : acordados.firstOrNull;
    escolhido = null;
    _mudou();
  }

  void mudar(void Function() f) {
    _antes.add(_foto());
    if (_antes.length > 60) _antes.removeAt(0);
    _depois.clear();
    f();
    // Um grupo solto que ficou sem blocos some.
    raizes.removeWhere((b) => solto(b) && (b['corpo'] as List).isEmpty);
    _mudou();
  }

  void desfazer() {
    if (_antes.isEmpty) return;
    _depois.add(_foto());
    _por(_antes.removeLast());
  }

  void refazer() {
    if (_depois.isEmpty) return;
    _antes.add(_foto());
    _por(_depois.removeLast());
  }

  void _rever() {
    problemas = Map.identity()..addAll(gerarLua(raizes).problemas);
    if (!daCena) return;
    void ver(List<dynamic> l) {
      for (final b in l) {
        if (precisaDeObjeto(b as Bloco)) problemas.putIfAbsent(b, () => 'a cena não é um objeto: escolha qual');
        for (final k in const ['corpo', 'senao']) {
          if (b[k] is List) ver(b[k] as List);
        }
      }
    }

    ver(raizes);
  }

  Timer? _espera;
  bool _sujo = false;
  void _mudou() {
    if (atual == null || dorme(atual!) || !raizes.any((b) => identical(b, atual))) atual = acordados.firstOrNull;
    _rever();
    _sujo = true;
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 600), gravar);
    notifyListeners();
  }

  void ver(Bloco momento) {
    atual = momento;
    escolhido = null;
    notifyListeners();
  }

  /// A mesa acertou os lugares: guarda-se com a proxima gravacao, sem entrar no Desfazer.
  void arrumado() => _sujo = _sujo || arquivo != null && _antes.isNotEmpty;

  void escolher(Bloco? b) {
    escolhido = identical(b, escolhido) ? null : b;
    notifyListeners();
  }

  /// Marca ou desmarca um momento. Desmarcar so o adormece: os blocos ficam guardados.
  void marcar(String t, bool sim) => mudar(() {
        final l = de(t).toList();
        if (!sim) {
          for (final b in l) {
            b['dorme'] = true;
          }
        } else if (l.isEmpty) {
          outro(t, solto: true);
        } else {
          for (final b in l) {
            b.remove('dorme');
          }
          atual = l.first;
        }
      });

  /// Mais um momento do mesmo tipo (encostar noutra coisa, outro botao).
  void outro(String t, {bool solto = false}) {
    void f() {
      final b = novoBloco(t);
      if (t == 'definir') b['n'] = _semRepetir('bloco', [for (final x in de('definir')) '${x['n']}']);
      if (t == 'aviso') b['n'] = _semRepetir('aviso', [for (final x in de('aviso')) '${x['n']}']);
      raizes.add(b);
      atual = b;
    }

    solto ? f() : mudar(f);
  }

  void juntarProntos(List<Bloco> l) => mudar(() {
        raizes.addAll(l);
        atual = l.firstOrNull ?? atual;
      });

  static String _semRepetir(String base, List<String> ja) {
    for (var n = 1;; n++) {
      if (!ja.contains('$base$n')) return '$base$n';
    }
  }

  // ------------------------------------------------------------ ficheiro
  String _livre() {
    final base = nome.toLowerCase().replaceAll(RegExp('[áàâã]'), 'a').replaceAll(RegExp('[éê]'), 'e').replaceAll('í', 'i').replaceAll(RegExp('[óôõ]'), 'o').replaceAll('ú', 'u').replaceAll('ç', 'c').replaceAll(RegExp('[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
    final ja = m.ed.scripts(), b = daCena ? 'cena_$base' : (base.isEmpty ? 'objeto' : base);
    if (!ja.contains('$b.luau')) return '$b.luau';
    for (var n = 2;; n++) {
      if (!ja.contains('${b}_$n.luau')) return '${b}_$n.luau';
    }
  }

  void _ligar(String novo) => m.fazer(() => daCena ? m.ed.definirEstado('scripts', jsonEncode([...?(m.estado['scripts'] as List?), 'scripts/$novo'])) : m.definir(id!, 'Script', {...?m.comp(id!, 'Script'), 'arquivo': 'scripts/$novo'}));

  void gravar() {
    _espera?.cancel();
    if (!_sujo) return;
    try {
      final texto = gravarBlocos(raizes), a = arquivo;
      if (a == null) {
        final novo = _livre();
        m.ed.criarScript(novo, texto);
        arquivo = novo;
        _ligar(novo);
      } else {
        m.ed.gravarScript(a, texto);
      }
      _sujo = false;
      Projetos.i.mudou(m.projeto);
    } on ErroEditor catch (e) {
      m.aoFalhar?.call(e.mensagem);
    } on FileSystemException catch (e) {
      Registro.erro('Blocos não guardados: $e');
      m.aoFalhar?.call('Não deu para guardar os blocos.');
    }
  }

  /// Este objeto passa a ter os seus proprios blocos; os outros ficam como estavam.
  void separar() {
    gravar();
    final novo = _livre();
    try {
      m.ed.criarScript(novo, gravarBlocos(raizes));
      arquivo = novo;
      _ligar(novo);
      notifyListeners();
    } on ErroEditor catch (e) {
      m.aoFalhar?.call(e.mensagem);
    }
  }

  // ------------------------------------------------------------ nomes
  final _novas = <(String, String)>{};
  static const ondeVar = {'jogo': 'Do jogo inteiro', 'objeto': 'Só deste objeto', 'local': 'Só neste momento'};

  Set<String> variaveis(String onde) => {if (onde == 'jogo') ...m.nomesPara('variavel'), ...usados(raizes, onde), for (final (o, n) in _novas) if (o == onde) n};

  Map<String, dynamic> criarVariavel(String onde, String n) {
    if (onde == 'jogo') m.garantir('vars', n, 0);
    _novas.add((onde, n));
    notifyListeners();
    return {'v': 'var', 'onde': onde, 'n': n};
  }

  List<String> nomes(String fonte) => switch (fonte) {
        'quem' => {...m.nomesPara('etiqueta'), ...m.nomesPara('objeto')}.toList(),
        'tecla' => teclasDoJogo,
        // Um aviso atravessa o jogo: os que os outros mandam tambem contam.
        'aviso' || 'nuvem' => {...usados(raizes, fonte), ...m.usadosNoJogo(fonte)}.toList(),
        'bloco' => usados(raizes, fonte).toList(),
        'lista' => {...m.nomesPara(fonte), ...usados(raizes, fonte)}.toList(),
        _ => m.nomesPara(fonte).toSet().toList(),
      };

  @override
  void dispose() {
    gravar();
    super.dispose();
  }
}

/// Como se le o "Quando": `{*}` e o nome do objeto.
String fraseDoMomento(Bloco b, bool daCena) => tr(switch (b['t']) {
      'comecar' => daCena ? 'Quando a cena começar' : 'Quando {*} for criado',
      'destruido' => 'Quando {*} for destruído',
      'tocar' => daCena ? 'Quando encostar em {quem}' : 'Quando {*} encostar em {quem}',
      'clicado' => 'Quando {quem} for tocado com o dedo',
      final t => definicoes[t]!.frase,
    });

/// O nome curto, para a tira de cima.
String nomeCurto(Bloco b, bool daCena) {
  String ou(Object? n, String vazio) => '${n ?? ''}'.isEmpty ? tr(vazio) : '$n';
  return switch (b['t']) {
    'comecar' => tr(daCena ? 'Começo' : 'Criado'),
    'destruido' => tr('Destruído'),
    'cena_fim' => tr('Fim'),
    'tocar' => ou(b['quem'], 'Encostar'),
    'clicado' => ou(b['quem'], 'Toque'),
    'cada' => tr('Cada {0} s', [b['s'] is num ? numeroCurto(b['s'] as num) : '…']),
    'botao' => ou(b['id'], 'Botão'),
    'quadro' => tr('Sempre'),
    'tela' => tr('Tela'),
    'tecla' => tr('Tecla {0}', [nomesBonitos[b['k']] ?? b['k']]),
    'criado' => tr('Nasce {0}', [ou(b['quem'], 'qualquer um')]),
    'sumiu' => tr('Some {0}', [ou(b['quem'], 'qualquer um')]),
    'recado' || 'missao_fim' || 'aviso' || 'definir' => ou(b['n'], 'Escolher'),
    _ => '?',
  };
}
