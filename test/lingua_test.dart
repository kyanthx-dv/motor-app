import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/lingua.dart';
import 'package:veyra/linguas/en.dart';
import 'package:veyra/linguas/es.dart';
import 'package:veyra/nucleo/blocos.dart';

void main() {
  test('todos os textos da app estao nas duas linguas, com os mesmos valores', () {
    final chamada = RegExp(r"\btr\('((?:[^'\\]|\\.)*)'"), valor = RegExp(r'\{\d+\}');
    final faltam = <String>{};
    for (final f in Directory('lib').listSync().whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in chamada.allMatches(f.readAsStringSync())) {
        final k = m[1]!.replaceAll(r'\n', '\n').replaceAll(r"\'", "'");
        for (final l in [en, es]) {
          if (!l.containsKey(k)) faltam.add('${f.path}: $k');
        }
      }
    }
    expect(faltam, isEmpty);
    expect(en.keys.toSet(), es.keys.toSet());
    for (final l in [en, es]) {
      for (final e in l.entries) {
        expect(valor.allMatches(e.value).map((m) => m[0]).toSet(), valor.allMatches(e.key).map((m) => m[0]).toSet(), reason: e.key);
        expect(e.value.trim(), isNotEmpty, reason: e.key);
      }
    }
  });

  test('os blocos estao nas duas linguas, com os mesmos campos', () {
    final l = <String>{for (final c in categorias.values) c.$1, for (final p in prontos.values) p.$1, for (final a in atributos.values) a.$1};
    void campo(Campo c) => l.addAll([if (c.rotulo.isNotEmpty) c.rotulo, ...c.opcoes.values]);
    for (final d in definicoes.values) {
      l.add(d.frase);
      d.campos.values.forEach(campo);
      for (final x in d.extras.values) {
        l.add(x.$1);
        campo(x.$2);
      }
    }
    for (final t in Cabe.values) {
      l.addAll([for (final p in pilulasFixas(t)) p.$2]);
    }
    final buraco = RegExp(r'\{[\w*]*\}');
    List<String?> buracos(String s) => [for (final m in buraco.allMatches(s)) m[0]]..sort();
    for (final lingua in [en, es]) {
      expect(l.difference(lingua.keys.toSet()), isEmpty);
      for (final k in l) {
        expect(buracos(lingua[k]!), buracos(k), reason: k);
      }
    }
  });

  test('a lingua do aparelho, a escolhida e a que nao ha', () {
    for (final (escolha, aparelho, fica) in [('', 'pt', 'pt'), ('', 'es', 'es'), ('', 'fr', 'en'), ('pt', 'en', 'pt'), ('xx', 'es', 'es')]) {
      porLingua(escolha, aparelho);
      expect(linguaAtual, fica);
    }
    porLingua('en', 'pt');
    expect(tr('há {0} dias', [3]), '3 days ago');
    expect(tr('Todos#quem'), 'Everyone');
    expect(tr('Guarda-Noturno Parque'), 'Guarda-Noturno Parque'); // o nome de um jogo nao muda
    expect(tr('Jogo {0}, de @{1}', ['a {1} b', 'zed']), 'Game a {1} b, by @zed'); // um nome com {1} nao baralha
    expect('4.2'.decimal, '4.2');
    porLingua('pt', 'pt');
    expect(tr('Todos#quem'), 'Todos');
    expect('4.2'.decimal, '4,2');
  });
}
