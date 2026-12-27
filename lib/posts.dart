import 'package:flutter/foundation.dart';

import 'nuvem.dart';

class Post {
  Post(Map<String, dynamic> r)
      : id = r['id'] as String,
        autorId = r['autor'] as String,
        autor = (r['autor_usuario'] as String?) ?? '?',
        titulo = r['titulo'] as String,
        texto = (r['descricao'] as String?) ?? '',
        video = r['video'] == true,
        midia = _daNuvem((r['extras'] as Map?)?['m']),
        quando = DateTime.tryParse('${r['criado_em']}') ?? DateTime.now(),
        curtidas = (r['curtidas'] as num?)?.toInt() ?? 0,
        comentarios = (r['comentarios'] as num?)?.toInt() ?? 0;

  final String id, autorId, autor, titulo, texto;
  final bool video;
  final String? midia;
  final DateTime quando;
  int curtidas, comentarios;
  bool curti = false;

  // `extras` e escrito por quem publica: so vale um arquivo da nossa nuvem.
  static String? _daNuvem(Object? m) => m is String && m.startsWith(Nuvem.pastaPublica) ? m : null;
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

  Future<void> carregar() async {
    final vez = ++_vez;
    carregando = true;
    erro = null;
    notifyListeners();
    try {
      final l = await buscar(null);
      final s = await Nuvem.i.quemSigo();
      if (Nuvem.i.usuario != null) await buscarFotos({Nuvem.i.usuario!});
      if (vez != _vez) return;
      lista = l;
      sigo = s;
      carregou = true;
    } on ErroNuvem catch (e) {
      if (vez != _vez) return;
      erro = e.msg;
    }
    carregando = false;
    notifyListeners();
  }

  /// Posts com um filtro (ou todos), ja com as minhas curtidas e as fotos dos autores.
  Future<List<Post>> buscar(String? filtro) async => _completar(await Nuvem.i.feed('post', filtro: filtro));

  Future<List<Post>> procurar(String texto) async => _completar(await Nuvem.i.procurarPosts(texto));

  Future<List<Post>> _completar(List<Map<String, dynamic>> linhas) async {
    final l = [for (final r in linhas) Post(r)];
    final minhas = (await Nuvem.i.minhasMarcas('post', [for (final p in l) p.id]))['curtida'] ?? {};
    for (final p in l) {
      p.curti = minhas.contains(p.id);
    }
    await buscarFotos({for (final p in l) p.autor});
    return l;
  }

  Future<void> buscarFotos(Set<String> nomes) async {
    final falta = nomes.where((n) => !fotos.containsKey(n) && Nuvem.usuarioValido(n)).toList();
    if (falta.isEmpty) return;
    fotos.addAll(await Nuvem.i.avataresDe(falta));
  }

  /// Muda na hora e desfaz se o servidor recusar.
  Future<void> curtir(Post p) async {
    if (!Nuvem.i.logado) throw ErroNuvem('Entre na sua conta para curtir.');
    void virar() {
      p.curti = !p.curti;
      p.curtidas = (p.curtidas + (p.curti ? 1 : -1)).clamp(0, 1 << 30);
      notifyListeners();
    }

    virar();
    try {
      await Nuvem.i.marcar('post', p.id, 'curtida', p.curti);
    } on ErroNuvem {
      virar();
      rethrow;
    }
  }

  void comentou(Post p) {
    p.comentarios++;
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
    lista = [];
    sigo = {};
    carregou = carregando = false;
    erro = null;
    notifyListeners();
  }
}
