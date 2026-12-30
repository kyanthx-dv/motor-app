import 'dart:convert';

import 'package:veyra/nuvem.dart';

/// Servidor de mentira: so existe nos testes. A app nunca mostra estes dados.
class Servidor {
  final pedidos = <(String, String, Object?)>[];
  bool semInternet = false, aceitou = true;
  List<Map<String, dynamic>> bloqueados = [];
  List<Map<String, dynamic>> posts = [];
  List<Map<String, dynamic>> comentarios = [];
  List<Map<String, dynamic>> notificacoes = [];
  (int, Object?)? login;
  Map<String, bool> contas = const {};
  final arquivos = <String>[];

  static const eu = '11111111-1111-1111-1111-111111111111';
  static const nia = '22222222-2222-2222-2222-222222222222';
  static const zed = '33333333-3333-3333-3333-333333333333';
  static const pessoas = [
    {'id': nia, 'usuario': 'nia', 'nome': 'Nia Lopes', 'bio': 'Jogos de plataforma e pixel art.', 'avatar': null},
    {'id': zed, 'usuario': 'zed', 'nome': null, 'bio': null, 'avatar': null},
    {'id': eu, 'usuario': 'kyan', 'nome': 'Kyan', 'bio': 'Faço jogos de aventura.', 'avatar': null, 'redes': {'youtube': 'kyan', 'tiktok': 'kyan.dev', 'mau': 'x'}},
  ];

  static Map<String, dynamic> post(String id, String autor, String usuario, String titulo, {String texto = '', String? m, bool video = false, int curtidas = 0, int comentarios = 0, int horas = 2}) => {
        'id': id,
        'autor': autor,
        'tipo': 'post',
        'titulo': titulo,
        'descricao': texto,
        'video': video,
        'extras': {if (m != null) 'm': m},
        'criado_em': DateTime.now().subtract(Duration(hours: horas)).toIso8601String(),
        'autor_usuario': usuario,
        'curtidas': curtidas,
        'favoritos': 0,
        'comentarios': comentarios,
      };

  void ligar() => Nuvem.i.pedir = _responder;

  Future<(int, String)> _responder(String metodo, String caminho, Map<String, String> cabecalhos, String? corpo) async {
    pedidos.add((metodo, caminho, corpo == null ? null : jsonDecode(corpo)));
    if (semInternet) throw ErroNuvem('Sem internet.');
    if (caminho == '/auth/v1/settings') return (200, jsonEncode({'external': contas}));
    if (caminho == '/auth/v1/user' && metodo == 'GET') return (200, jsonEncode({'email': 'kyan@exemplo.cv', 'app_metadata': {'providers': ['email']}}));
    if (caminho.startsWith('/auth/v1/token')) {
      final (c, j) = login ?? (200, {'access_token': 'a', 'refresh_token': 'b', 'expires_in': 3600, 'user': {'id': eu, 'user_metadata': {'usuario': 'kyan'}}});
      return (c, jsonEncode(j));
    }
    if (caminho == '/storage/v1/object/list/midia') return (200, jsonEncode(arquivos.isEmpty ? const <Object>[] : [{'name': arquivos.removeLast()}]));
    if (metodo != 'GET') return (201, caminho.startsWith('/rest/v1/comentarios') ? jsonEncode([{'id': 'novo'}]) : '');
    final q = Uri.parse('https://x$caminho').queryParameters;
    final tabela = caminho.split('?').first.split('/').last;
    final Object r = switch (tabela) {
      'publicacoes_feed' => [
          for (final p in posts)
            if ((q['autor'] == null || q['autor'] == 'eq.${p['autor']}') && (!(q['id']?.startsWith('in.') ?? false) || q['id']!.contains(p['id'] as String)) && (q['titulo'] == null || (p['titulo'] as String).toLowerCase().contains(q['titulo']!.replaceAll(RegExp('ilike.|[*]'), '').toLowerCase()))) p
        ],
      'perfis' when q['usuario']?.startsWith('eq.') ?? false => [for (final p in pessoas) if ('eq.${p['usuario']}' == q['usuario']) p],
      'perfis' when q['id']?.startsWith('eq.') ?? false => [for (final p in pessoas) if ('eq.${p['id']}' == q['id']) p],
      'perfis' => pessoas,
      'comentarios' => comentarios,
      'notificacoes' => notificacoes,
      'aceites' => aceitou ? [{'versao': versaoRegras}] : const <Object>[],
      'bloqueios' => [for (final b in bloqueados) {'perfis': b}],
      'seguidores' when q['seguidor'] == 'eq.$eu' => [{'seguido': nia}],
      _ => const <Object>[],
    };
    return (200, jsonEncode(r));
  }
}
