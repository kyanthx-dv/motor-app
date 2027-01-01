import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'etiquetas.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'posts.dart';
import 'registro.dart';

/// Um jogo publicado. E um [Post] com mais coisas: curte-se, comenta-se e guarda-se da mesma maneira.
class Jogo extends Post {
  Jogo(this.linha)
      : codigo = '${linha['codigo']}',
        arquivo = '${linha['arquivo']}',
        publico = linha['publico'] == true,
        modelo = linha['modelo'] == true,
        retirado = linha['retirado'] == true,
        vertical = linha['orientacao'] == 'vertical',
        base = linha['base'] as String?,
        baseTitulo = linha['base_titulo'] as String?,
        baseAutor = linha['base_autor'] as String?,
        tamanho = _n(linha['tamanho']),
        versao = _n(linha['versao']),
        jogadas = _n(linha['jogadas']),
        visitas = _n(linha['visitas']),
        noAr = linha['no_ar'] != false,
        novidades = '${linha['novidades'] ?? ''}',
        usos = _n(linha['usos']),
        categoria = categorias.containsKey(linha['categoria']) ? linha['categoria'] as String : null,
        jogado = DateTime.tryParse('${linha['jogado_em']}'),
        atualizado = DateTime.tryParse('${linha['atualizado_em']}') ?? DateTime.now(),
        super(linha);

  static int _n(Object? x) => (x as num?)?.toInt() ?? 0;

  /// Como veio do servidor: e assim que fica guardado no aparelho.
  final Map<String, dynamic> linha;
  final String codigo, arquivo;
  final bool publico, modelo, retirado, vertical, noAr;
  final String novidades;
  final String? base, baseTitulo, baseAutor;

  /// Uma de [categorias]. Nula nos que ainda nao a escolheram.
  final String? categoria;
  final int tamanho, versao, jogadas, visitas, usos;
  final DateTime atualizado;

  /// Quando o joguei neste aparelho.
  final DateTime? jogado;

  /// Um so ponto de entrada: todo o jogo tem codigo, e a busca da app abre-o.
  String get convite => tr('Jogue {0} na Veyra! Na app, toque em Buscar e escreva o código {1}', [titulo, codigo]);
  String get megas => '${(tamanho / 1048576).toStringAsFixed(1).decimal} MB';
}

/// Os jogos do Inicio e os que joguei neste aparelho.
class Jogos extends ChangeNotifier {
  Jogos._();
  static final i = Jogos._();

  List<Jogo> novos = [], modelos = [], continuar = [];
  bool carregando = false, carregou = false;
  String? erro;
  int _vez = 0;

  /// Quando a lista chegou do servidor.
  DateTime? lidoEm;

  static Future<List<Jogo>> _completar(List<Map<String, dynamic>> linhas) async {
    final l = [for (final r in linhas) Jogo(r)];
    await Posts.i.completar(l);
    return l;
  }

  Future<List<Jogo>> buscar(String filtro, {String ordem = 'atualizado_em.desc'}) async => _completar(await Nuvem.i.jogos(filtro: filtro, ordem: ordem));
  Future<List<Jogo>> procurar(String texto) async => _completar(await Nuvem.i.procurarJogos(texto));

  Future<Jogo?> porCodigo(String codigo) async {
    final r = await Nuvem.i.jogoPorCodigo(codigo);
    return r == null ? null : (await _completar([r])).first;
  }

  Future<Jogo?> porId(String id) async => (await buscar('id=eq.$id')).firstOrNull;

  Future<List<Jogo>> osModelos({bool usados = false}) => buscar('publico=is.true&no_ar=is.true&retirado=is.false&modelo=is.true', ordem: usados ? 'usos.desc' : 'atualizado_em.desc');

  Future<List<Jogo>> guardados() async {
    final ids = await Nuvem.i.guardados('jogo');
    return ids.isEmpty ? [] : buscar('id=in.(${ids.join(',')})');
  }

  Future<void> carregar() async {
    final vez = ++_vez;
    carregando = true;
    erro = null;
    notifyListeners();
    try {
      final l = await _completar(await Nuvem.i.jogos());
      final m = l.where((j) => j.modelo).length >= 3 ? l.where((j) => j.modelo).toList() : await osModelos();
      if (vez != _vez) return;
      novos = l;
      lidoEm = DateTime.now();
      modelos = m;
      carregou = true;
    } on ErroNuvem catch (e) {
      if (vez != _vez) return;
      erro = e.msg;
    }
    carregando = false;
    notifyListeners();
  }

  // ------------------------------------------------------------ jogados neste aparelho
  Future<File> _arq() async => File('${(await getApplicationSupportDirectory()).path}/jogados.json');

  Future<void> abrir() async {
    try {
      final f = await _arq();
      if (f.existsSync()) {
        continuar = [for (final r in (jsonDecode(f.readAsStringSync()) as List).cast<Map<String, dynamic>>()) Jogo(r)];
        notifyListeners();
      }
    } catch (e) {
      Registro.erro('Jogos jogados não abriram: $e');
    }
    await carregar();
  }

  Future<void> joguei(Jogo j) => _por(j, DateTime.now());

  /// Baixado para jogar sem internet: entra na lista, mesmo sem ter sido aberto.
  Future<void> lembrar(Jogo j) => _por(j, null);

  Future<void> _por(Jogo j, DateTime? quando) async {
    final novo = Jogo({...j.linha, 'jogado_em': quando?.toIso8601String()})
      ..curti = j.curti
      ..guardei = j.guardei;
    continuar = [novo, ...continuar.where((x) => x.id != j.id)].take(12).toList();
    notifyListeners();
    await _guardar();
  }

  Future<void> esquecer(String id) async {
    continuar = continuar.where((x) => x.id != id).toList();
    notifyListeners();
    await _guardar();
  }

  Future<void> _guardar() async {
    try {
      final f = await _arq(), t = File('${f.path}.tmp');
      await t.writeAsString(jsonEncode([for (final j in continuar) j.linha]));
      await t.rename(f.path);
    } catch (e) {
      Registro.erro('Jogos jogados não guardados: $e');
    }
  }

  @visibleForTesting
  void limpar() {
    _vez++;
    lidoEm = null;
    novos = modelos = continuar = [];
    carregou = carregando = false;
    erro = null;
  }
}
