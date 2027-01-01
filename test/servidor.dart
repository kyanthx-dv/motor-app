import 'dart:convert';

import 'package:veyra/jogos.dart';
import 'package:veyra/nuvem.dart';

/// Servidor de mentira: so existe nos testes. A app nunca mostra estes dados.
class Servidor {
  final pedidos = <(String, String, Object?)>[];
  /// [antiga]: ja tinha aceitado outra versao das regras.
  bool semInternet = false, aceitou = true, antiga = false;
  List<Map<String, dynamic>> bloqueados = [];
  List<Map<String, dynamic>> posts = [], jogos = [];
  final envios = <(String, int)>[];
  int respostaDoEnvio = 200;
  List<Map<String, dynamic>> comentarios = [];
  List<Map<String, dynamic>> notificacoes = [];
  (int, Object?)? login;
  Map<String, bool> contas = const {};
  final arquivos = <String>[];

  /// O que cada jogo tem de vivo, pelo id.
  Map<String, Map<String, dynamic>> aoVivo = {};
  Map<String, dynamic> nuvem = {};
  bool recusa = false;

  /// Conversas: a lista, e as mensagens de cada pessoa.
  List<Map<String, dynamic>> conversas = [], denuncias = [];
  Map<String, Map<String, dynamic>> abertas = {};
  bool oficial = false;
  Map<String, int> agora = {};
  int porLer = 0;
  String? naoManda, semInternetPara;

  /// O que a Veyra e a moderacao mandaram, e o que a equipe ve.
  List<Map<String, dynamic>> avisos = [], recados = [], registro = [], gente = [], mandados = [];
  List<String> porApagar = [];
  int? nivel;

  /// O Ninho: os itens, o que uso e o que as outras pessoas usam.
  static Map<String, dynamic> item(String id, String tipo, int preco, {bool meu = false, Map? dados, String? nome, int? limite, int? restam, int? cheio, String? ate}) => {'id': id, 'tipo': tipo, 'preco': preco, 'cheio': cheio ?? preco, 'meu': meu, 'vende': true, 'a_venda': true, 'dados': dados, 'nome': nome, 'limite': limite, 'restam': restam, 'ate': ate, 'tem': 3};
  List<Map<String, dynamic>> loja = [
    item('p_noite', 'pack', 1033, cheio: 1600, dados: {'itens': ['m_lua', 't_galaxia', 'e_estrelas']}),
    for (final (i, p) in const [('m_blocos', 300), ('m_outono', 400), ('m_vagalumes', 500), ('m_cometa', 500), ('m_asas', 600), ('m_lua', 700), ('m_plumas', 800), ('m_cristais', 900)]) item(i, 'moldura', p, meu: i == 'm_lua'),
    for (final (i, p) in const [('t_floresta', 400), ('t_oceano', 400), ('t_doce', 500), ('t_brasa', 500), ('t_poente', 600), ('t_galaxia', 800)]) item(i, 'tema', p),
    for (final (i, p) in const [('e_outono', 500), ('e_estrelas', 600), ('e_plumas', 700), ('e_bolhas', 500), ('e_fogos', 600), ('e_aurora', 700), ('e_chamas', 800), ('e_asas', 900)]) item(i, 'efeito', p),
    for (final (i, p) in const [('n_onda', 300), ('n_escrito', 300), ('n_gelo', 400), ('n_ouro', 500), ('n_neon', 500), ('n_fogo', 600), ('n_arcoiris', 700)]) item(i, 'nome', p),
    for (final (i, p) in const [('f_pincel', 300), ('f_quadrinhos', 300), ('f_manuscrita', 300), ('f_pixel', 400), ('f_futuro', 400), ('f_terror', 400)]) item(i, 'fonte', p),
    item('x_abcdefghijkl', 'efeito', 50, nome: 'Neve', dados: {'modo': 'cai', 'forma': 'floco', 'cores': ['#FFFFFF']}, limite: 20, restam: 12),
  ];
  Map<String, Object?> visual = {};
  Map<String, Map<String, Object?>> visuais = {};
  int total = 2074;
  Set<String> verificados = {};
  List<Map<String, dynamic>> cargos = [{'cargo': 'fundador', 'mostra': true}, {'cargo': 'verificado', 'mostra': true}];
  static Map<String, dynamic> msg(String id, String texto, {bool minha = false, int min = 5, Map<String, dynamic>? jogo}) => {'id': id, 'minha': minha, 'texto': texto, 'em': DateTime.now().toUtc().subtract(Duration(minutes: min)).toIso8601String(), 'tem_jogo': jogo != null, 'jogo': jogo};

  /// As plumas. [doacao] nula = recusada.
  Map<String, dynamic> carteira = {'total': 185, 'doar': 185, 'hoje': 1000, 'oficial': false, 'agradecimento': {'texto': '', 'cor': 'ouro', 'efeito': 'plumas'}, 'movimentos': const <Object>[]};
  Map<String, dynamic> doadores = const {};
  Map<String, dynamic>? agradecimento = {'texto': 'Valeu! Já compro ração para os lobos.', 'cor': 'roxo', 'efeito': 'estrelas'};
  static Map<String, dynamic> quemDoou(List<(String, String, int)> l, {(int, int)? eu, int? total}) => {
        'pessoas': l.length + (eu == null ? 0 : 1),
        'total': total ?? l.fold<int>(0, (a, x) => a + x.$3),
        'linhas': [for (final (i, (id, u, p)) in l.indexed) {'n': i + 1, 'usuario': id, 'nome': u, 'avatar': null, 'pontos': p, 'eu': id == Servidor.eu}],
        'eu': eu == null ? null : {'n': eu.$1, 'pontos': eu.$2},
      };

  static Map<String, dynamic> ranking(String nome, List<(String, String, num)> l, {bool maior = true, num? limite, (int, num)? eu}) => {
        'id': 'r-$nome',
        'nome': nome,
        'maior': maior,
        'limite': limite,
        'linhas': [for (final (i, (id, u, p)) in l.indexed) {'n': i + 1, 'usuario': id, 'nome': u, 'avatar': null, 'pontos': p, 'eu': id == Servidor.eu}],
        'eu': eu == null ? null : {'n': eu.$1, 'pontos': eu.$2},
      };

  static const eu = '11111111-1111-1111-1111-111111111111';
  static const nia = '22222222-2222-2222-2222-222222222222';
  static const zed = '33333333-3333-3333-3333-333333333333';
  static const pessoas = [
    {'id': nia, 'usuario': 'nia', 'nome': 'Nia Lopes', 'bio': 'Jogos de plataforma e pixel art.', 'avatar': null, 'numero': 27730514, 'cargos': ['adm', 'criador', 'testador', 'verificado'], 'criado_em': '2026-11-30T10:00:00Z', 'redes': {'youtube': 'NiaFazJogos', 'tiktok': 'nia.jogos', 'instagram': 'nia.pixel', 'twitch': 'nia', 'x': 'nia', 'github': 'nia'}},
    {'id': zed, 'usuario': 'zed', 'nome': null, 'bio': null, 'avatar': null},
    {'id': eu, 'usuario': 'kyan', 'nome': 'Kyan', 'bio': 'Faço jogos de aventura.', 'avatar': null, 'redes': {'youtube': 'kyan', 'tiktok': 'kyan.dev', 'mau': 'x'}, 'numero': 48172093, 'criado_em': '2026-11-22T10:00:00Z'},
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

  /// Um jogo como a vista `jogos_feed` o da.
  static Map<String, dynamic> jogo(String id, String autor, String usuario, String titulo, {String texto = '', String? m, String codigo = 'ABCD2345', bool publico = true, bool modelo = false, bool retirado = false, int curtidas = 0, int jogadas = 0, int usos = 0, int horas = 5, String? base, String? baseTitulo, String? baseAutor, String? categoria}) => {
        'categoria': categoria,
        ...post(id, autor, usuario, titulo, texto: texto, m: m, curtidas: curtidas, horas: horas),
        'tipo': 'jogo',
        'codigo': codigo,
        'publico': publico,
        'modelo': modelo,
        'retirado': retirado,
        'base': base,
        'base_titulo': baseTitulo,
        'base_autor': baseAutor,
        'arquivo': '$autor/${'a' * 64}.motor',
        'tamanho': 4404019,
        'orientacao': 'horizontal',
        'versao': 3,
        'jogadas': jogadas,
        'visitas': jogadas * 2,
        'no_ar': true,
        'novidades': jogadas > 100 ? 'A lanterna agora falha quando chove.\nHá um lobo novo na fase 3.' : '',
        'usos': usos,
        'atualizado_em': DateTime.now().subtract(Duration(hours: horas)).toIso8601String(),
      };

  /// Respostas fixas para funcoes do servidor, pelo nome.
  final rpc = <String, Object?>{};

  void ligar() {
    AoVivo.permitido = false;
    Nuvem.i.pedir = _responder;
    Nuvem.i.enviar = (caminho, _, bytes) async {
      envios.add((caminho, bytes.length));
      return (respostaDoEnvio, respostaDoEnvio < 400 ? '{}' : '{"statusCode":"$respostaDoEnvio","error":"x"}');
    };
    Jogos.i.limpar();
  }

  Future<(int, String)> _responder(String metodo, String caminho, Map<String, String> cabecalhos, String? corpo) async {
    pedidos.add((metodo, caminho, corpo == null ? null : jsonDecode(corpo)));
    if (semInternet || (semInternetPara != null && caminho.contains(semInternetPara!))) throw ErroNuvem('Sem internet.');
    if (caminho == '/auth/v1/settings') return (200, jsonEncode({'external': contas}));
    if (caminho == '/auth/v1/resend') return (200, '{}');
    if (caminho == '/auth/v1/verify') {
      if (!'$corpo'.contains('123456')) return (403, jsonEncode({'code': 403, 'error_code': 'otp_expired', 'msg': 'Token has expired or is invalid'}));
      return (200, jsonEncode({'access_token': 'a', 'refresh_token': 'b', 'expires_in': 3600, 'user': {'id': eu, 'user_metadata': {'usuario': 'kyan'}}}));
    }
    if (caminho == '/auth/v1/user' && metodo == 'GET') return (200, jsonEncode({'email': 'kyan@exemplo.cv', 'app_metadata': {'providers': ['email']}}));
    if (caminho.startsWith('/auth/v1/token')) {
      final (c, j) = login ?? (200, {'access_token': 'a', 'refresh_token': 'b', 'expires_in': 3600, 'user': {'id': eu, 'user_metadata': {'usuario': 'kyan'}}});
      return (c, jsonEncode(j));
    }
    if (caminho == '/storage/v1/object/list/midia') return (200, jsonEncode(arquivos.isEmpty ? const <Object>[] : [{'name': arquivos.removeLast()}]));
    if (caminho == '/rest/v1/rpc/jogo_por_codigo') {
      final c = (jsonDecode(corpo!) as Map)['codigo_'];
      return (200, jsonEncode(jogos.where((j) => j['codigo'] == c).firstOrNull));
    }
    final id = corpo == null || !caminho.startsWith('/rest/v1/rpc/') ? null : (jsonDecode(corpo) as Map)['id_'];
    if (caminho == '/rest/v1/rpc/ao_vivo_do_jogo') return (200, jsonEncode(aoVivo[id]));
    if (caminho == '/rest/v1/rpc/estou_aqui') return (200, jsonEncode({'mensagens': porLer, 'oficial': oficial, 'denuncias': denuncias.length, 'nivel': nivel ?? (oficial ? 2 : 0), 'avisos': [for (final a in avisos) if (a['visto'] != true) a].length, 'recados': [for (final a in recados) if (a['lido'] != true) a].length}));
    if (caminho == '/rest/v1/rpc/meus_avisos') return (200, jsonEncode(avisos));
    if (caminho == '/rest/v1/rpc/vi_aviso') {
      for (final a in avisos) {
        if (a['id'] == id) a['visto'] = true;
      }
      return (200, 'null');
    }
    if (caminho == '/rest/v1/rpc/meus_recados') return (200, jsonEncode(recados));
    if (caminho == '/rest/v1/rpc/ver_registro') return (200, jsonEncode(registro));
    if (caminho == '/rest/v1/rpc/procurar_gente') return (200, jsonEncode(gente));
    if (caminho == '/rest/v1/rpc/ver_avisos') return (200, jsonEncode(mandados));
    if (caminho == '/rest/v1/rpc/contar_aviso' || caminho == '/rest/v1/rpc/mandar_aviso') return (200, '14');
    if (caminho == '/rest/v1/rpc/ver_loja') return (200, jsonEncode({'itens': loja, 'usando': visual, 'total': total, 'oficial': false}));
    if (caminho == '/rest/v1/rpc/comprar') {
      final x = loja.firstWhere((x) => x['id'] == (jsonDecode(corpo!) as Map)['item_']);
      x['meu'] = true;
      total -= x['preco'] as int;
      return (200, jsonEncode({'itens': loja, 'usando': visual, 'total': total, 'oficial': false}));
    }
    if (caminho == '/rest/v1/rpc/usar_item') {
      final p = jsonDecode(corpo!) as Map;
      p['item_'] == null ? visual.remove(p['tipo_']) : visual['${p['tipo_']}'] = p['item_'];
      return (200, jsonEncode(visual));
    }
    if (caminho == '/rest/v1/rpc/itens_da_equipe') return (200, jsonEncode(loja));
    if (caminho == '/rest/v1/rpc/dar_item') return (200, '4');
    if (caminho.startsWith('/rest/v1/perfis?') && caminho.endsWith('select=usuario,visual,cargos')) return (200, jsonEncode([for (final e in visuais.entries) {'usuario': e.key, 'visual': e.value, 'cargos': verificados.contains(e.key) ? ['verificado'] : const <String>[]}]));
    if (caminho == '/rest/v1/rpc/quem_tem_cargo') return (200, jsonEncode([for (final p in pessoas) if (p['cargos'] != null) p]));
    if (caminho == '/rest/v1/rpc/meus_cargos') return (200, jsonEncode(cargos));
    if (caminho == '/rest/v1/rpc/agir') return (200, '"feito"');
    if (caminho == '/rest/v1/rpc/midia_por_apagar') return (200, jsonEncode(porApagar));
    if (caminho == '/rest/v1/rpc/com_gente') return (200, jsonEncode([for (final e in agora.entries) {'id': e.key, 'n': e.value}]));
    if (caminho == '/rest/v1/rpc/ver_conversas') return (200, jsonEncode(conversas));
    if (caminho == '/rest/v1/rpc/ver_denuncias') return (200, jsonEncode((jsonDecode(corpo!) as Map)['abertas_'] == true ? denuncias : const <Object>[]));
    if (caminho == '/rest/v1/rpc/ler_conversa') return (200, jsonEncode(abertas[(jsonDecode(corpo!) as Map)['outro_']]));
    if (caminho == '/rest/v1/rpc/mandar') return naoManda != null ? (400, jsonEncode({'code': 'P0001', 'message': naoManda})) : (200, jsonEncode({'em': DateTime.now().toUtc().toIso8601String()}));
    if (caminho == '/rest/v1/rpc/carteira') return (200, jsonEncode(carteira));
    if (caminho == '/rest/v1/rpc/doadores') return (200, jsonEncode(doadores));
    if (caminho == '/rest/v1/rpc/doar') {
      final q = (jsonDecode(corpo!) as Map)['quanto_'] as int;
      return agradecimento == null ? (400, '{"code":"P0001","message":"Você não pode doar a esta pessoa."}') : (200, jsonEncode({'quanto': q, 'recebe': q - q ~/ 10, 'agradecimento': agradecimento}));
    }
    if (caminho.startsWith('/rest/v1/rpc/') && rpc.containsKey(caminho.substring(13))) return (200, jsonEncode(rpc[caminho.substring(13)]));
    if (caminho == '/rest/v1/rpc/abrir_jogo') return (200, jsonEncode({'nuvem': nuvem, 'rankings': aoVivo[id]?['rankings'] ?? const <Object>[]}));
    if (caminho == '/rest/v1/rpc/do_jogo') return recusa ? (400, '{"code":"P0001","message":"não"}') : (200, jsonEncode(aoVivo[id]?['rankings'] ?? const <Object>[]));
    if (caminho == '/rest/v1/rpc/publicar_jogo') return (200, jsonEncode({'id': eu, 'codigo': 'NVNVNVNV', 'versao': 1}));
    if (metodo == 'DELETE' && caminho.startsWith('/rest/v1/comentarios')) return (200, '[{"id":"x"}]');
    if (metodo != 'GET') return (201, caminho.startsWith('/rest/v1/comentarios') ? jsonEncode([{'id': 'novo'}]) : '');
    final q = Uri.parse('https://x$caminho').queryParameters;
    final tabela = caminho.split('?').first.split('/').last;
    final Object r = switch (tabela) {
      'publicacoes_feed' => [
          for (final p in posts)
            if ((q['autor'] == null || q['autor'] == 'eq.${p['autor']}') && (!(q['id']?.startsWith('in.') ?? false) || q['id']!.contains(p['id'] as String)) && (q['titulo'] == null || (p['titulo'] as String).toLowerCase().contains(q['titulo']!.replaceAll(RegExp('ilike.|[*]'), '').toLowerCase()))) p
        ],
      'jogos_feed' => [
          for (final j in jogos)
            if ((q['publico'] == null || j['publico'] == true) &&
                (q['modelo'] == null || j['modelo'] == true) &&
                (q['autor'] == null || q['autor'] == 'eq.${j['autor']}') &&
                (q['id'] == null || q['id']!.contains(j['id'] as String)) &&
                (q['titulo'] == null || (j['titulo'] as String).toLowerCase().contains(q['titulo']!.replaceAll(RegExp('ilike.|[*]'), '').toLowerCase()))) j
        ],
      'perfis' when q['usuario']?.startsWith('eq.') ?? false => [for (final p in pessoas) if ('eq.${p['usuario']}' == q['usuario']) {...p, 'visual': visuais[p['usuario']] ?? const <String, Object?>{}}],
      'perfis' when q['id']?.startsWith('eq.') ?? false => [for (final p in pessoas) if ('eq.${p['id']}' == q['id']) p],
      'perfis' => pessoas,
      'comentarios' => comentarios,
      'notificacoes' => notificacoes,
      'aceites' => aceitou || (antiga && q['versao'] == null) ? [{'versao': versaoRegras}] : const <Object>[],
      'bloqueios' => [for (final b in bloqueados) {'perfis': b}],
      'seguidores' when q['select']?.startsWith('p:') ?? false => [for (final p in pessoas) {'p': p}],
      'seguidores' when q['seguidor'] == 'eq.$eu' => [{'seguido': nia}],
      _ => const <Object>[],
    };
    return (200, jsonEncode(r));
  }
}
