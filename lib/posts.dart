import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'lingua.dart';
import 'nuvem.dart';
import 'registro.dart';

class Post {
  Post(Map<String, dynamic> r)
      : tipo = r['tipo'] == 'jogo' ? 'jogo' : 'post',
        id = r['id'] as String,
        autorId = r['autor'] as String,
        autor = (r['autor_usuario'] as String?) ?? '?',
        titulo = r['titulo'] as String,
        texto = (r['descricao'] as String?) ?? '',
        video = r['video'] == true,
        midia = _daNuvem(r['extras']),
        proporcao = _prop(r['extras'], '${r['id']}', r['video'] == true),
        quando = DateTime.tryParse('${r['criado_em']}') ?? DateTime.now(),
        curtidas = (r['curtidas'] as num?)?.toInt() ?? 0,
        comentarios = (r['comentarios'] as num?)?.toInt() ?? 0;

  /// post ou jogo: e com ele que se curte, comenta e denuncia.
  final String tipo;
  final String id, autorId, autor, titulo, texto;
  final bool video;
  final String? midia;
  final DateTime quando;
  int curtidas, comentarios;
  bool curti = false, guardei = false;

  /// Largura / altura do cartao. Vem com o post; nos antigos, um valor fixo pelo id.
  final double proporcao;

  static double _prop(Object? extras, String id, bool video) {
    final e = extras is Map ? extras : const {};
    final w = e['w'], h = e['h'];
    if (w is num && h is num && w > 0 && h > 0) return (w / h).clamp(0.72, 1.6).toDouble();
    return video ? 1.25 : const [0.86, 1.1, 1.35][id.codeUnits.fold<int>(0, (a, b) => a + b) % 3];
  }

  // `extras` e escrito por quem publica: so vale um arquivo da nossa nuvem.
  static String? _daNuvem(Object? extras) {
    final m = extras is Map ? extras['m'] : null;
    return m is String && m.startsWith(Nuvem.pastaPublica) ? m : null;
  }
}

/// Os posts da Comunidade. As telas ouvem e redesenham quando uma curtida ou um comentario muda.
class Posts extends ChangeNotifier {
  Posts._();
  static final i = Posts._();

  List<Post> lista = [];
  Set<String> sigo = {};
  final Map<String, String?> fotos = {};
  bool carregando = false, carregou = false;
  String? erro;
  int _vez = 0;

  /// Quando a lista chegou do servidor.
  DateTime? lidoEm;

  Future<void> carregar() async {
    final vez = ++_vez;
    carregando = true;
    erro = null;
    notifyListeners();
    try {
      final eu = Nuvem.i.usuario;
      final (linhas, s, _) = await (Nuvem.i.feed('post'), Nuvem.i.quemSigo(), eu == null ? Future<void>.value() : buscarFotos({eu})).wait;
      final l = await _completar(linhas);
      if (vez != _vez) return;
      lista = l;
      _linhasVistas = linhas;
      lidoEm = DateTime.now();
      sigo = s;
      carregou = true;
      unawaited(_guardar(linhas));
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?, AsyncError?)> catch (e) {
      if (vez != _vez) return;
      final x = (e.errors.$1 ?? e.errors.$2 ?? e.errors.$3)?.error;
      erro = x is ErroNuvem ? x.msg : tr('Algo deu errado.');
    } on ErroNuvem catch (e) {
      if (vez != _vez) return;
      erro = e.msg;
    }
    carregando = false;
    notifyListeners();
  }

  /// Um post que ja nao existe (apagado pelo autor ou pela equipe) sai logo daqui e do que ficou guardado no aparelho.
  Future<void> tirar(String id) async {
    lista = [for (final p in lista) if (p.id != id) p];
    _linhasVistas = [for (final r in _linhasVistas) if (r['id'] != id) r];
    notifyListeners();
    if (carregou) await _guardar(_linhasVistas);
  }

  List<Map<String, dynamic>> _linhasVistas = const [];

  // A ultima lista vista fica no aparelho: a app abre com ela e troca pela nova quando chega.
  Future<File> _arq() async => File('${(await getApplicationSupportDirectory()).path}/posts.json');

  Future<void> _guardar(List<Map<String, dynamic>> linhas) async {
    try {
      final f = await _arq(), t = File('${f.path}.tmp');
      await t.writeAsString(jsonEncode({
        'de': Nuvem.i.usuarioId,
        'posts': linhas,
        'curti': [for (final p in lista) if (p.curti) p.id],
        'guardei': [for (final p in lista) if (p.guardei) p.id],
        'sigo': [...sigo],
        'fotos': {for (final p in lista) p.autor: fotos[p.autor]},
      }));
      await t.rename(f.path);
    } catch (e) {
      Registro.erro('Posts não guardados: $e');
    }
  }

  /// Mostra o que ficou guardado e pede a lista nova. Chamado na abertura, para adiantar.
  Future<void> abrir() async {
    try {
      final f = await _arq();
      // Leitura direta: o arquivo e pequeno e assim a lista aparece no primeiro quadro.
      if (!carregou && f.existsSync()) {
        final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
        if (j['de'] == Nuvem.i.usuarioId) {
          final curti = {...(j['curti'] as List).cast<String>()}, guardei = {...((j['guardei'] as List?) ?? const []).cast<String>()};
          lista = [for (final r in (j['posts'] as List).cast<Map<String, dynamic>>()) Post(r)
            ..curti = curti.contains(r['id'])
            ..guardei = guardei.contains(r['id'])];
          _linhasVistas = (j['posts'] as List).cast<Map<String, dynamic>>();
          sigo = {...(j['sigo'] as List).cast<String>()};
          // So para ja: a lista nova volta a pedir as fotos, que podem ter mudado.
          _provisorias = (j['fotos'] as Map).cast<String, String?>();
          carregou = true;
          notifyListeners();
        }
      }
    } catch (e) {
      Registro.erro('Posts guardados não abriram: $e');
    }
    await carregar();
  }

  Map<String, String?> _provisorias = const {};
  String? fotoDe(String u) => fotos.containsKey(u) ? fotos[u] : _provisorias[u];

  /// Posts com um filtro (ou todos), ja com as minhas curtidas e as fotos dos autores.
  Future<List<Post>> buscar(String? filtro) async => _completar(await Nuvem.i.feed('post', filtro: filtro));

  Future<List<Post>> procurar(String texto) async => _completar(await Nuvem.i.procurarPosts(texto));

  Future<List<Post>> _completar(List<Map<String, dynamic>> linhas) async {
    final l = [for (final r in linhas) Post(r)];
    await completar(l);
    return l;
  }

  /// As minhas curtidas e as fotos dos autores. [l]: todos do mesmo tipo.
  Future<void> completar(List<Post> l) async {
    if (l.isEmpty) return;
    final fotos = buscarFotos({for (final p in l) p.autor}).then<Object?>((_) => null, onError: (Object e) => e);
    final minhas = await Nuvem.i.minhasMarcas(l.first.tipo, [for (final p in l) p.id]);
    for (final p in l) {
      p.curti = minhas['curtida']!.contains(p.id);
      p.guardei = minhas['favorito']!.contains(p.id);
    }
    final falha = await fotos;
    if (falha != null) Registro.erro('Fotos dos autores: $falha'); // sem foto aparece o passaro; os posts valem mais
  }

  Future<void> buscarFotos(Set<String> nomes) async {
    final falta = nomes.where((n) => !fotos.containsKey(n) && Nuvem.usuarioValido(n)).toList();
    if (falta.isEmpty) return;
    fotos.addAll(await Nuvem.i.avataresDe(falta));
  }

  /// Muda na hora e desfaz se o servidor recusar.
  Future<void> curtir(Post p) async {
    if (!Nuvem.i.logado) throw ErroNuvem(tr('Entre na sua conta para curtir.'));
    void virar() {
      p.curti = !p.curti;
      p.curtidas = (p.curtidas + (p.curti ? 1 : -1)).clamp(0, 1 << 30);
      notifyListeners();
    }

    virar();
    try {
      await Nuvem.i.marcar(p.tipo, p.id, 'curtida', p.curti);
    } on ErroNuvem {
      virar();
      rethrow;
    }
  }

  Future<void> guardar(Post p) async {
    void virar() {
      p.guardei = !p.guardei;
      notifyListeners();
    }

    virar();
    try {
      await Nuvem.i.marcar(p.tipo, p.id, 'favorito', p.guardei);
    } on ErroNuvem {
      virar();
      rethrow;
    }
  }

  Future<List<Post>> guardados() async {
    final ids = await Nuvem.i.guardados();
    return ids.isEmpty ? [] : buscar('id=in.(${ids.join(',')})');
  }

  void comentou(Post p, [int mais = 1]) {
    p.comentarios = (p.comentarios + mais).clamp(0, 1 << 30);
    notifyListeners();
  }

  Future<void> seguir(String usuario, String id, bool ligar) async {
    await Nuvem.i.seguir(usuario, ligar);
    ligar ? sigo.add(id) : sigo.remove(id);
    notifyListeners();
  }

  void trocouFoto(String usuario, String? url) {
    fotos[usuario] = url;
    notifyListeners();
  }

  void limpar() {
    _vez++;
    lidoEm = null;
    lista = [];
    _linhasVistas = const [];
    sigo = {};
    _provisorias = const {};
    carregou = carregando = false;
    erro = null;
    notifyListeners();
  }
}
