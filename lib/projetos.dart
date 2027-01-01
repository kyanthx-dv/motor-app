import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'nucleo/ffi.dart';
import 'nucleo/modelos_projeto.dart';
import 'registro.dart';

/// Um jogo a ser feito neste aparelho: `projetos/<id>/jogo` (o mesmo formato do editor do PC), `info.json` e `capa.png`.
class Projeto {
  Projeto(this.id, this.pasta, this.nome, this.mudou, {this.jogo, this.ficha = const {}});
  final String id, pasta;
  String nome;
  DateTime mudou;

  /// O jogo publicado a partir daqui: publicar outra vez e uma versao nova dele.
  String? jogo;

  /// O que ja se escreveu para publicar: descricao, categoria, quem joga, capa.
  Map<String, dynamic> ficha;

  String get raiz => '$pasta/jogo';
  File get capa => File('$pasta/capa.png');
}

/// O nucleo so le larguras inteiras: 800.0 num modelo fazia o chao desaparecer do mapa.
Object? _inteiros(Object? v) => switch (v) {
      final double d when d == d.roundToDouble() => d.round(),
      final List l => [for (final x in l) _inteiros(x)],
      final Map m => {for (final e in m.entries) '${e.key}': _inteiros(e.value)},
      _ => v,
    };

class Projetos extends ChangeNotifier {
  Projetos._();
  static final i = Projetos._();

  List<Projeto> lista = [];
  bool carregou = false;

  /// Onde esta a biblioteca do nucleo; so os testes dizem.
  @visibleForTesting
  static String? biblioteca;

  /// O editor daqui e para o celular: no PC ha o editor completo.
  static bool get ha => Platform.isAndroid || biblioteca != null;

  static EditorNativo nucleo() => EditorNativo.abrirBiblioteca(caminho: biblioteca);

  Future<Directory> _pasta() async => Directory('${(await getApplicationSupportDirectory()).path}/projetos').create(recursive: true);

  Future<void> carregar() async {
    if (!ha) return;
    final l = <Projeto>[];
    for (final d in (await _pasta()).listSync().whereType<Directory>()) {
      try {
        final j = jsonDecode(File('${d.path}/info.json').readAsStringSync()) as Map;
        if (!Directory('${d.path}/jogo').existsSync()) continue;
        l.add(Projeto(d.path.split('/').last, d.path, '${j['nome']}', DateTime.parse('${j['mudou']}'), jogo: j['jogo'] as String?, ficha: j['ficha'] is Map ? Map<String, dynamic>.from(j['ficha'] as Map) : const {}));
      } catch (e) {
        Registro.erro('Projeto não lido: $e');
      }
    }
    lista = l..sort((a, b) => b.mudou.compareTo(a.mudou));
    carregou = true;
    notifyListeners();
  }

  void _gravar(Projeto p) {
    final f = File('${p.pasta}/info.json'), t = File('${f.path}.tmp');
    t.writeAsStringSync(jsonEncode({'nome': p.nome, 'mudou': p.mudou.toIso8601String(), 'jogo': p.jogo, 'ficha': p.ficha}), flush: true);
    t.renameSync(f.path);
  }

  Future<Projeto> criar(String nome, ModeloProjeto m, {required bool vertical}) async {
    final id = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final pasta = '${(await _pasta()).path}/$id';
    final dados = {for (final a in m.arquivos.keys) a: await rootBundle.load('assets/editor/exemplo/$a')};
    Directory(pasta).createSync();
    final ed = nucleo();
    try {
      ed.projetoCriar(pasta, 'jogo');
      final raiz = ed.projetoTexto(1);
      final textos = m.textos(vertical);
      if (textos.isNotEmpty) {
        ed.projetoFechar();
        for (final t in textos.entries) {
          File('$raiz/${t.key}')
            ..parent.createSync(recursive: true)
            ..writeAsStringSync(t.key.endsWith('.json') ? jsonEncode(_inteiros(jsonDecode(t.value))) : t.value);
        }
        for (final a in m.arquivos.entries) {
          final d = dados[a.key]!;
          File('$raiz/assets/${a.value}/${a.key}')
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
        }
        ed.projetoAbrir(raiz); // confere que o modelo abre
      }
    } catch (_) {
      Directory(pasta).deleteSync(recursive: true);
      rethrow;
    } finally {
      ed.liberar();
    }
    final p = Projeto(id, pasta, nome.trim().isEmpty ? m.nome : nome.trim(), DateTime.now());
    _gravar(p);
    lista = [p, ...lista];
    notifyListeners();
    return p;
  }

  void mudou(Projeto p, {String? nome}) {
    p.mudou = DateTime.now();
    if (nome != null && nome.trim().isNotEmpty) p.nome = nome.trim();
    _gravar(p);
    lista = [p, ...lista.where((x) => x.id != p.id)];
    notifyListeners();
  }

  /// Guarda a ficha de publicar; uma capa escolhida vem para a pasta do projeto.
  void porFicha(Projeto p, Map<String, dynamic> ficha, {File? capa, String? jogo}) {
    try {
      final antes = p.ficha['capa'];
      String? c;
      if (capa != null && capa.existsSync()) {
        c = capa.parent.path == p.pasta ? capa.uri.pathSegments.last : 'capa_${DateTime.now().millisecondsSinceEpoch}.${capa.path.split('.').last}';
        if (capa.parent.path != p.pasta) capa.copySync('${p.pasta}/$c');
      }
      if (antes is String && antes != c) {
        final f = File('${p.pasta}/$antes');
        if (f.existsSync()) f.deleteSync();
      }
      p.ficha = {...ficha, 'capa': c};
      if (jogo != null) p.jogo = jogo;
      _gravar(p);
    } on FileSystemException catch (e) {
      Registro.erro('Ficha não guardada: $e');
    }
  }

  void apagar(Projeto p) {
    Directory(p.pasta).deleteSync(recursive: true);
    lista = [for (final x in lista) if (x.id != p.id) x];
    notifyListeners();
  }
}
