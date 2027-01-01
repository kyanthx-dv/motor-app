import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:mime/mime.dart';
import 'package:path_provider/path_provider.dart';

import 'conversas.dart';
import 'lingua.dart';
import 'pacote.dart';
import 'plumas.dart';
import 'rankings.dart';
import 'prefs.dart';
import 'registro.dart';
import 'visual.dart';

// Chave PUBLICA (anon): pode ficar no app. A seguranca vem das regras (RLS) no banco, nao do segredo desta chave.
const _url = 'https://lzydscfeqzifxtvcpnmz.supabase.co';
const _chave = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imx6eWRzY2ZlcXppZnh0dmNwbm16Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTUwMzY2NDksImV4cCI6MjExMDYxMjY0OX0.ZdzvztGOWjZ0qfZ2nfEcpH9FaYA9paBQTJTQcDC9Ybc';

class ErroNuvem implements Exception {
  ErroNuvem(this.msg);
  final String msg;
  @override
  String toString() => msg;
}

/// O servidor percebeu o pedido e disse que nao (regra da Veyra): repetir da o mesmo.
class ErroRecusado extends ErroNuvem {
  ErroRecusado(super.msg);
}

final _reUsuario = RegExp(r'^[a-z0-9_]{3,20}$');

/// As redes que cabem no perfil. So se guarda o nome; o endereco e sempre montado aqui.
const redes = {
  'youtube': ('YouTube', 'https://www.youtube.com/@'),
  'tiktok': ('TikTok', 'https://www.tiktok.com/@'),
  'instagram': ('Instagram', 'https://www.instagram.com/'),
  'x': ('X', 'https://x.com/'),
  'twitch': ('Twitch', 'https://www.twitch.tv/'),
  'github': ('GitHub', 'https://github.com/'),
};
final _reRede = RegExp(r'^[A-Za-z0-9._-]{1,40}$');
final _reLink = RegExp(r'(https?:|www\.|[a-z0-9-]+\.(com|net|org|io|gg|tv|br|pt|cv|me|app|link|ly|xyz|site|be|co|dev|store|shop|online)(?![\p{L}\p{N}_]))', caseSensitive: false, unicode: true);

/// Aceita "@nome", "nome" ou o endereco copiado da rede. null = nao serve.
String? nomeNaRede(String rede, String texto) {
  var t = texto.trim();
  if (t.contains('/')) {
    final u = Uri.tryParse(t.contains('://') ? t : 'https://$t');
    final certo = Uri.parse(redes[rede]!.$2).host.replaceFirst('www.', '');
    if (u == null || u.host.replaceFirst(RegExp(r'^(www|m)\.'), '') != certo) return null;
    final p = u.pathSegments.where((x) => x.isNotEmpty).toList();
    if (p.length != 1 || (redes[rede]!.$2.endsWith('@') && !p.first.startsWith('@'))) return null;
    t = p.first;
  }
  if (t.startsWith('@')) t = t.substring(1);
  return _reRede.hasMatch(t) ? t : null;
}

/// Um nome que podia passar por quem cuida da Veyra. O servidor tambem recusa.
final _reReservado = RegExp(r'^_*(veyra|admin|moderador|moderator|suporte|support|oficial|official)');

/// Identificador ao acaso (UUID v4) para um pedido que nao se pode repetir.
String novoId() {
  final r = Random.secure(), b = [for (var i = 0; i < 16; i++) r.nextInt(256)];
  b[6] = b[6] & 0x0f | 0x40;
  b[8] = b[8] & 0x3f | 0x80;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

bool temLink(String t) => _reLink.hasMatch(t);

/// A conta oficial: so publica e manda avisos.
const contaVeyra = 'veyra';

/// A data das regras em vigor. Ao mudar as regras muda-se isto, e todos voltam a aceitar.
const versaoRegras = '2026-12-31-5';

/// Uma conta em que ja se entrou neste aparelho. Guarda a chave da sessao, nunca a senha.
class ContaGuardada {
  ContaGuardada(Map j)
      : id = '${j['id']}',
        usuario = '${j['u']}',
        foto = j['f'] as String?,
        token = '${j['t']}',
        refresh = '${j['r']}',
        expira = DateTime.tryParse('${j['e']}'),
        aceitou = j['a'] as String?;
  final String id;
  String usuario, token, refresh;
  String? foto, aceitou;
  DateTime? expira;
  Map<String, Object?> get linha => {'id': id, 'u': usuario, 'f': foto, 't': token, 'r': refresh, 'e': expira?.toIso8601String(), 'a': aceitou};
}

/// Cliente do Supabase (REST puro, sem pacotes): login, sessao guardada no aparelho e perfil.
class Nuvem extends ChangeNotifier {
  Nuvem._();
  static final i = Nuvem._();

  String? _token;
  String? _refresh;
  DateTime? _expira;
  String? usuarioId;
  String? usuario; // @nome (da tabela perfis)
  String? _aceitou; // a versao das regras que esta conta aceitou

  bool get logado => _token != null && usuarioId != null;

  /// Onde ficam as imagens e os videos enviados pela app.
  static const pastaPublica = '$_url/storage/v1/object/public/midia/';

  static bool usuarioValido(String u) => _reUsuario.hasMatch(u);

  Future<File> _arq() async => File('${(await getApplicationSupportDirectory()).path}/sessao.json');

  // ------------------------------------------------------------ varias contas
  static const maxContas = 5;
  List<ContaGuardada> contas = [];
  Future<File> _arqContas() async => File('${(await getApplicationSupportDirectory()).path}/contas.json');

  Future<void> _guardarContas() async {
    try {
      final f = await _arqContas(), t = File('${f.path}.tmp');
      await t.writeAsString(jsonEncode([for (final c in contas) c.linha]));
      await t.rename(f.path);
    } catch (e) {
      Registro.erro('Contas não guardadas: $e');
    }
  }

  /// A conta em uso fica (ou renova-se) na lista.
  void _porNaLista() {
    if (!logado || usuario == null) return;
    final c = ContaGuardada({'id': usuarioId, 'u': usuario, 'f': contas.where((x) => x.id == usuarioId).firstOrNull?.foto, 't': _token, 'r': _refresh, 'e': _expira?.toIso8601String(), 'a': _aceitou});
    final i = contas.indexWhere((x) => x.id == c.id);
    i < 0 ? contas = [...contas, c] : contas[i] = c;
  }

  Future<void> fotoDaConta(String? url) async {
    final c = contas.where((x) => x.id == usuarioId).firstOrNull;
    if (c == null || c.foto == url) return;
    c.foto = url;
    await _guardarContas();
  }

  void _usar(ContaGuardada c) {
    _token = c.token;
    _refresh = c.refresh;
    _expira = c.expira;
    usuarioId = c.id;
    usuario = c.usuario;
    _aceitou = c.aceitou;
  }

  /// Passa para outra conta deste aparelho. Se a sessao dela ja nao vale, fica a de antes.
  Future<void> trocarPara(ContaGuardada c) async {
    if (c.id == usuarioId) return;
    await _renovando;
    final antes = contas.where((x) => x.id == usuarioId).firstOrNull;
    if (logado) _porNaLista();
    _limpar();
    _usar(c);
    await _renovarSeVencido();
    if (!logado) {
      if (antes != null) _usar(antes);
      await _guardar();
      _iniciarSondagem();
      notifyListeners();
      throw ErroNuvem('A sessão desta conta acabou. Entre outra vez com a senha.');
    }
    await _entrou();
  }

  /// Tira uma conta deste aparelho. A que esta em uso sai-se por [sair].
  Future<void> esquecerConta(ContaGuardada c) async {
    contas = [for (final x in contas) if (x.id != c.id) x];
    await _guardarContas();
    try {
      await _req('POST', '/auth/v1/logout?scope=local', auth: false, extra: {'Authorization': 'Bearer ${c.token}'});
    } on ErroNuvem {
      // a sessao ja nao valia, ou nao ha internet
    }
  }

  /// Quantas notificacoes tem outra conta deste aparelho. Nulo = nao se sabe.
  Future<int?> avisosDe(ContaGuardada c) async {
    try {
      if (c.expira == null || DateTime.now().isAfter(c.expira!.subtract(const Duration(minutes: 1)))) {
        final j = await _req('POST', '/auth/v1/token?grant_type=refresh_token', corpo: {'refresh_token': c.refresh}, auth: false) as Map;
        c
          ..token = '${j['access_token']}'
          ..refresh = '${j['refresh_token']}'
          ..expira = DateTime.now().add(Duration(seconds: (j['expires_in'] as num?)?.toInt() ?? 3600));
        await _guardarContas();
      }
      final l = await _req('GET', '/rest/v1/notificacoes?lida=eq.false&select=id&limit=100', auth: false, extra: {'Authorization': 'Bearer ${c.token}'}) as List;
      return l.length;
    } on ErroNuvem {
      return null;
    }
  }

  Future<void> carregar() async {
    try {
      final g = await _arqContas();
      if (await g.exists()) contas = [for (final c in jsonDecode(await g.readAsString()) as List) ContaGuardada(c as Map)];
    } catch (e) {
      Registro.erro('Contas não carregadas: $e');
    }
    try {
      final f = await _arq();
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        _token = j['t'] as String?;
        _refresh = j['r'] as String?;
        _expira = DateTime.tryParse((j['e'] as String?) ?? '');
        usuarioId = j['id'] as String?;
        usuario = j['u'] as String?;
        _aceitou = j['a'] as String?;
        _porNaLista();
        // Sem esperar pela rede: a app abre logo e cada pedido renova a sessao se for preciso.
        unawaited(_renovarSeVencido());
      }
    } catch (e) {
      Registro.erro('Sessão não carregada: $e');
    }
    _iniciarSondagem();
    notifyListeners();
  }

  Timer? _sondagem;
  void _iniciarSondagem() {
    _sondagem?.cancel();
    if (!logado) return;
    atualizarNaoLidas();
    _sondagem = Timer.periodic(const Duration(seconds: 30), (_) => atualizarNaoLidas());
    aoVivo.ligar();
  }

  late final aoVivo = AoVivo(this);

  Future<void> _guardar() async {
    try {
      _porNaLista();
      await _guardarContas();
      final f = await _arq();
      if (_token == null) {
        if (await f.exists()) await f.delete();
        return;
      }
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode({'t': _token, 'r': _refresh, 'e': _expira?.toIso8601String(), 'id': usuarioId, 'u': usuario, 'a': _aceitou}));
      await tmp.rename(f.path);
    } catch (e) {
      Registro.erro('Sessão não salva: $e');
    }
  }

  void _limpar() {
    _sondagem?.cancel();
    aoVivo.desligar();
    _zerar();
    chegou.value = null;
    _token = _refresh = usuarioId = usuario = _aceitou = null;
    _expira = null;
  }

  void _aplicar(Map<String, dynamic> j) {
    _token = j['access_token'] as String?;
    _refresh = j['refresh_token'] as String?;
    final seg = (j['expires_in'] as num?)?.toInt() ?? 3600;
    _expira = DateTime.now().add(Duration(seconds: seg));
    final u = j['user'] as Map<String, dynamic>?;
    final id = u?['id'] as String?;
    if (id != usuarioId) _aceitou = null;
    usuarioId = id;
  }

  // Pedidos ao mesmo tempo partilham a mesma renovacao: usar duas vezes a mesma chave encerra a sessao.
  Future<void>? _renovando;
  Future<void> _renovarSeVencido() => _renovando ??= _renovar().whenComplete(() => _renovando = null);

  Future<void> _renovar() async {
    if (_token == null || _expira == null || _refresh == null) return;
    if (DateTime.now().isBefore(_expira!.subtract(const Duration(seconds: 60)))) return;
    final quem = usuarioId;
    try {
      final j = await _req('POST', '/auth/v1/token?grant_type=refresh_token', corpo: {'refresh_token': _refresh}, auth: false) as Map<String, dynamic>;
      if (usuarioId != quem) return; // trocou-se de conta entretanto
      _aplicar(j);
      aoVivo.renovou(_token);
      await _guardar();
    } on ErroNuvem catch (e) {
      if (usuarioId != quem || e.msg == 'Sem internet.' || e.msg.startsWith('Demorou')) return; // offline: mantem a sessao para tentar depois
      contas = [for (final c in contas) if (c.id != quem) c];
      _limpar();
      await _guardar();
      notifyListeners();
    }
  }

  Future<dynamic> _req(String metodo, String caminho, {Object? corpo, bool auth = true, Map<String, String>? extra}) async {
    if (auth) await _renovarSeVencido();
    final (status, txt) = await pedir(metodo, caminho, {
      'apikey': _chave,
      'Authorization': 'Bearer ${auth && _token != null ? _token : _chave}',
      // Sem corpo nao se diz o tipo: o Storage recusa um JSON vazio.
      if (corpo != null) 'Content-Type': 'application/json; charset=utf-8',
      ...?extra,
    }, corpo == null ? null : jsonEncode(corpo));
    dynamic j;
    if (txt.isNotEmpty) {
      try {
        j = jsonDecode(txt);
      } catch (_) {}
    }
    if (status >= 400) throw j is Map && j['code'] == 'P0001' ? ErroRecusado(_traduzir(j, status)) : ErroNuvem(_traduzir(j, status));
    return j;
  }

  /// Faz o pedido e devolve (codigo, texto). Os testes trocam isto por um servidor de mentira.
  @visibleForTesting
  Future<(int, String)> Function(String metodo, String caminho, Map<String, String> cabecalhos, String? corpo) pedir = _pedirDeVerdade;

  /// Um so cliente para toda a app: a ligacao segura fica aberta e os pedidos seguintes nao a refazem.
  static final cliente = HttpClient()
    ..connectionTimeout = const Duration(seconds: 12)
    ..idleTimeout = const Duration(seconds: 50);

  static Future<(int, String)> _pedirDeVerdade(String metodo, String caminho, Map<String, String> cabecalhos, String? corpo) async {
    try {
      return await _umPedido(metodo, caminho, cabecalhos, corpo);
    } on HttpException {
      // A ligacao guardada pode ter caido entretanto. So se repete a leitura: repetir um envio podia duplicar.
      if (metodo != 'GET') throw ErroNuvem('A ligação caiu. Tente de novo.');
    }
    try {
      return await _umPedido(metodo, caminho, cabecalhos, corpo);
    } on HttpException {
      throw ErroNuvem('A ligação caiu. Tente de novo.');
    }
  }

  static Future<(int, String)> _umPedido(String metodo, String caminho, Map<String, String> cabecalhos, String? corpo) async {
    try {
      final r = await cliente.openUrl(metodo, Uri.parse('$_url$caminho'));
      cabecalhos.forEach(r.headers.set);
      if (corpo != null) r.add(utf8.encode(corpo));
      final resp = await r.close().timeout(const Duration(seconds: 15));
      return (resp.statusCode, await resp.transform(utf8.decoder).join().timeout(const Duration(seconds: 15)));
    } on SocketException {
      throw ErroNuvem('Sem internet.');
    } on TimeoutException {
      throw ErroNuvem('Demorou demais. Tente de novo.');
    } on HandshakeException {
      throw ErroNuvem('Falha de conexão segura. Verifique a internet.');
    }
  }

  /// Entra com uma conta de mentira, so para os testes das telas.
  @visibleForTesting
  void entrarNoTeste(String id, String nome) {
    _token = 'teste';
    usuarioId = id;
    usuario = nome;
    notifyListeners();
  }

  static const faltaConfirmar = 'Falta confirmar o seu e-mail.';

  String _traduzir(dynamic j, int status) {
    final m = j is Map ? '${j['msg'] ?? j['error_description'] ?? j['message'] ?? ''}' : '';
    final cod = j is Map ? '${j['code'] ?? j['error_code'] ?? ''}' : '';
    final baixo = m.toLowerCase();
    if (baixo.contains('invalid login')) return 'E-mail ou senha incorretos.';
    if (baixo.contains('already registered') || cod == 'user_already_exists') return 'Esse e-mail já tem conta. Use Entrar.';
    if (baixo.contains('email not confirmed') || cod == 'email_not_confirmed') return faltaConfirmar;
    if (cod == 'otp_expired' || baixo.contains('token has expired')) return 'Código errado ou vencido. Confira os números ou peça outro.';
    if (baixo.contains('password') && (baixo.contains('least') || baixo.contains('weak'))) return 'Senha fraca: use 8 caracteres ou mais.';
    if (baixo.contains('rate limit') || status == 429) return 'Muitas tentativas. Espere um pouco e tente de novo.';
    if (baixo.contains('valid email') || baixo.contains('invalid email') || cod == 'validation_failed') return 'E-mail inválido.';
    if (cod == 'same_password') return 'A senha nova tem de ser diferente da atual.';
    if (cod == 'PGRST202') return tr('Esta parte ainda está a chegar ao servidor. Tente mais tarde.');
    if (cod == '23505') return 'Esse nome de usuário já existe.';
    if (cod == '42501') return 'Você não pode fazer isto aqui.';
    if (status == 401 || status == 403) return 'Sem permissão. Entre de novo.';
    return m.isEmpty ? tr('Algo deu errado ({0}).', [status]) : m;
  }

  Future<bool> usuarioLivre(String u) async {
    final l = await _req('GET', '/rest/v1/perfis?usuario=eq.${Uri.encodeQueryComponent(u)}&select=id', auth: false) as List;
    return l.isEmpty;
  }

  /// Entra e garante que o perfil exista (criado com o @ guardado no cadastro).
  Future<void> entrar(String email, String senha) async {
    final j = await _req('POST', '/auth/v1/token?grant_type=password', corpo: {'email': email.trim(), 'password': senha}, auth: false) as Map<String, dynamic>;
    await _comSessao(j);
  }

  /// O codigo que chegou por e-mail confirma a conta nova e entra logo.
  Future<void> confirmarEmail(String email, String codigo) async => _comSessao(await _req('POST', '/auth/v1/verify', corpo: {'type': 'signup', 'email': email.trim(), 'token': codigo.trim()}, auth: false) as Map<String, dynamic>);

  Future<void> outroCodigo(String email) => _req('POST', '/auth/v1/resend', corpo: {'type': 'signup', 'email': email.trim()}, auth: false);

  Future<void> _comSessao(Map<String, dynamic> j) async {
    final antes = _deixar();
    _aplicar(j);
    final meta = ((j['user'] as Map<String, dynamic>?)?['user_metadata'] as Map<String, dynamic>?)?['usuario'] as String?;
    try {
      await _garantirPerfil(meta);
    } catch (_) {
      _voltar(antes);
      rethrow;
    }
    await _entrou();
  }

  /// Antes de entrar noutra conta: a de agora fica guardada, e volta se a nova falhar.
  ContaGuardada? _deixar() {
    _porNaLista();
    final a = contas.where((x) => x.id == usuarioId).firstOrNull;
    aoVivo.desligar();
    return a;
  }

  void _voltar(ContaGuardada? a) {
    _limpar();
    if (a != null) _usar(a);
    _iniciarSondagem();
  }

  /// true = entrou direto; false = precisa confirmar o e-mail antes.
  Future<bool> criarConta(String email, String senha, String nome) async {
    final u = nome.trim().toLowerCase();
    if (!usuarioValido(u)) throw ErroNuvem('Usuário: 3 a 20 letras minúsculas, números ou _.');
    if (_reReservado.hasMatch(u)) throw ErroNuvem('Esse nome é reservado. Escolha outro.');
    if (senha.length < 8) throw ErroNuvem('Senha fraca: use 8 caracteres ou mais.');
    if (!await usuarioLivre(u)) throw ErroNuvem('Esse nome de usuário já existe.');
    final j = await _req('POST', '/auth/v1/signup', corpo: {'email': email.trim(), 'password': senha, 'data': {'usuario': u, 'lingua': linguaAtual}}, auth: false) as Map<String, dynamic>;
    if (j['access_token'] == null) return false;
    final antes = _deixar();
    _aplicar(j);
    try {
      await _garantirPerfil(u);
    } catch (_) {
      _voltar(antes);
      rethrow;
    }
    await _entrou();
    return true;
  }

  // ------------------------------------------------------------ entrar com outra conta
  /// Contas de fora que a app sabe usar. So aparecem as que estiverem ligadas no servidor.
  static const contasDeFora = {'google': 'Google', 'discord': 'Discord', 'github': 'GitHub'};

  Future<List<String>> contasLigadas() async {
    final j = await _req('GET', '/auth/v1/settings', auth: false);
    final e = j is Map ? j['external'] : null;
    return [for (final c in contasDeFora.keys) if (e is Map && e[c] == true) c];
  }

  /// Para onde o navegador volta. Tem de estar em "Redirect URLs" no Supabase.
  static const portaVolta = 47820;
  static const volta = 'http://127.0.0.1:$portaVolta/entrar';

  HttpServer? _espera;
  void cancelarEntrada() {
    _espera?.close(force: true);
    _espera = null;
  }

  /// Entra pelo navegador (OAuth com PKCE). A senha da outra conta nunca passa pela app.
  /// true = entrou; false = a conta e nova e falta escolher o nome (ver [criarPerfil]).
  Future<bool> entrarCom(String conta, Future<bool> Function(Uri) abrirNavegador) async {
    cancelarEntrada();
    final sorte = Random.secure();
    final segredo = base64UrlEncode(List.generate(48, (_) => sorte.nextInt(256))).replaceAll('=', '');
    final desafio = base64UrlEncode(sha256.convert(ascii.encode(segredo)).bytes).replaceAll('=', '');
    ContaGuardada? antes;
    var mexi = false;
    final HttpServer porta;
    try {
      porta = _espera = await HttpServer.bind(InternetAddress.loopbackIPv4, portaVolta);
    } on SocketException {
      throw ErroNuvem('Não deu para esperar pelo navegador. Feche outras janelas da Veyra e tente de novo.');
    }
    try {
      final u = Uri.parse('$_url/auth/v1/authorize').replace(queryParameters: {'provider': conta, 'redirect_to': volta, 'code_challenge': desafio, 'code_challenge_method': 's256'});
      if (!await abrirNavegador(u)) throw ErroNuvem('Não deu para abrir o navegador.');
      final codigo = await _codigo(porta).timeout(const Duration(minutes: 5), onTimeout: () => throw ErroNuvem('A entrada demorou demais. Tente de novo.'));
      final j = await _req('POST', '/auth/v1/token?grant_type=pkce', corpo: {'auth_code': codigo, 'code_verifier': segredo}, auth: false) as Map<String, dynamic>;
      antes = _deixar();
      mexi = true;
      usuario = null;
      _aplicar(j);
      final l = await _req('GET', '/rest/v1/perfis?id=eq.$usuarioId&select=usuario') as List;
      if (l.isEmpty) return false;
      usuario = (l.first as Map)['usuario'] as String?;
      await _entrou();
      return true;
    } catch (_) {
      if (mexi) _voltar(antes);
      rethrow;
    } finally {
      await porta.close(force: true);
      if (_espera == porta) _espera = null;
    }
  }

  static Future<String> _codigo(HttpServer porta) async {
    await for (final p in porta) {
      final q = p.uri.queryParameters, certo = p.uri.path == '/entrar';
      final codigo = certo ? q['code'] : null;
      p.response
        ..statusCode = certo ? 200 : 404
        ..headers.contentType = ContentType.html;
      if (certo) p.response.write('<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Veyra</title><body style="background:#0B1220;color:#F1F4F9;font:18px sans-serif;display:grid;place-items:center;height:90vh;text-align:center"><p>${codigo != null ? 'Pronto! Pode voltar para a Veyra.' : 'Não deu para entrar. Volte para a Veyra e tente de novo.'}</p>');
      await p.response.close();
      if (codigo != null) return codigo;
      if (certo) throw ErroNuvem('A entrada foi cancelada ou recusada.');
    }
    throw ErroNuvem('A entrada foi cancelada.');
  }

  /// O nome de quem entrou por outra conta pela primeira vez.
  Future<void> criarPerfil(String nome) async {
    final u = nome.trim().toLowerCase();
    if (usuarioId == null) throw ErroNuvem('Entre de novo.');
    if (!usuarioValido(u)) throw ErroNuvem('Usuário: 3 a 20 letras minúsculas, números ou _.');
    if (_reReservado.hasMatch(u)) throw ErroNuvem('Esse nome é reservado. Escolha outro.');
    await _req('POST', '/rest/v1/perfis', corpo: {'id': usuarioId, 'usuario': u}, extra: {'Prefer': 'return=minimal'});
    usuario = u;
    await _entrou();
  }

  /// O que e desta conta e nao pode passar para a seguinte.
  void _zerar() {
    naoLidas.value = mensagens.value = avisosNovos.value = recadosNovos.value = 0;
    moderador.value = null;
    plumas.value = null;
    amigos.value = const [];
    Visuais.i.limpar();
    nivel = porBanir = 0;
    oficial = oculto = false;
  }

  Future<void> _entrou() async {
    _zerar();
    await _guardar();
    _iniciarSondagem();
    notifyListeners();
  }

  // ------------------------------------------------------------ conta
  /// Confere a senha atual antes de trocar: um aparelho emprestado nao basta para mudar a conta.
  Future<void> trocarSenha(String email, String atual, String nova) async {
    if (nova.length < 8) throw ErroNuvem('Senha fraca: use 8 caracteres ou mais.');
    await _conferirSenha(email, atual);
    await _req('PUT', '/auth/v1/user', corpo: {'password': nova});
  }

  Future<void> _garantirPerfil(String? meta) async {
    final l = await _req('GET', '/rest/v1/perfis?id=eq.$usuarioId&select=usuario') as List;
    if (l.isNotEmpty) {
      usuario = (l.first as Map)['usuario'] as String?;
      return;
    }
    if (meta == null || !usuarioValido(meta)) throw ErroNuvem('Conta sem nome de usuário. Crie a conta de novo.');
    await _req('POST', '/rest/v1/perfis', corpo: {'id': usuarioId, 'usuario': meta}, extra: {'Prefer': 'return=minimal'});
    usuario = meta;
  }

  Future<void> atualizarPerfil(String nome, String bio, String? banner, Map<String, String> asRedes) async {
    if (!logado) throw ErroNuvem('Entre na sua conta para editar o perfil.');
    final n = nome.trim(), b = bio.trim();
    if (n.length > 40) throw ErroNuvem('Nome: no máximo 40 caracteres.');
    if (b.length > 280) throw ErroNuvem('Bio: no máximo 280 caracteres.');
    if (temLink('$n $b')) throw ErroNuvem('O nome e o texto não podem ter links. Use as redes sociais, mais abaixo.');
    await _req('PATCH', '/rest/v1/perfis?id=eq.$usuarioId', corpo: {'nome': n.isEmpty ? null : n, 'bio': b.isEmpty ? null : b, 'banner': banner, 'redes': asRedes}, extra: {'Prefer': 'return=minimal'});
  }

  // ------------------------------------------------------------ publicacoes
  /// [filtro]: pedaco extra do PostgREST, ja escapado (ex.: `autor=eq.ID`).
  Future<List<Map<String, dynamic>>> feed(String tipo, {int limite = 40, String? filtro}) async {
    final l = await _req('GET', '/rest/v1/publicacoes_feed?tipo=eq.$tipo${filtro == null ? '' : '&$filtro'}&order=criado_em.desc&limit=$limite', auth: logado) as List;
    return [for (final e in l) Map<String, dynamic>.from(e as Map)];
  }

  /// Perfis cujo @ ou nome contem o texto.
  Future<List<Map<String, dynamic>>> procurarPessoas(String texto) async {
    final t = Uri.encodeQueryComponent('*${_limpo(texto)}*');
    // Oito numeros sao o ID de alguem.
    final id = texto.replaceAll(' ', '');
    final l = await _req('GET', '/rest/v1/perfis?or=(${RegExp(r'^\d{8}$').hasMatch(id) ? 'numero.eq.$id,' : ''}usuario.ilike.$t,nome.ilike.$t)&apagada=is.false&select=id,usuario,nome,avatar&limit=20', auth: logado) as List;
    return [for (final e in l) Map<String, dynamic>.from(e as Map)];
  }

  Future<List<Map<String, dynamic>>> procurarPosts(String texto) => feed('post', limite: 20, filtro: 'titulo=ilike.${Uri.encodeQueryComponent('*${_limpo(texto)}*')}');

  // So letras, numeros, espaco e _: os outros sinais tem significado na consulta.
  static String _limpo(String t) => t.replaceAll(RegExp(r'[^\p{L}\p{N} _]', unicode: true), ' ').trim();

  /// Quem segue [id] ([dele] falso) ou quem ele segue ([dele] verdadeiro), dos mais novos aos mais antigos.
  Future<List<Map<String, dynamic>>> gente(String id, {required bool dele, int desde = 0, int limite = 50}) async {
    final (eu, outro) = dele ? ('seguidor', 'seguido') : ('seguido', 'seguidor');
    final l = await _req('GET', '/rest/v1/seguidores?$eu=eq.$id&select=p:perfis!seguidores_${outro}_fkey(id,usuario,nome,avatar,apagada)&order=criado_em.desc,$outro&limit=$limite&offset=$desde', auth: logado) as List;
    return [for (final e in l) if ((e as Map)['p'] case final Map p) Map<String, dynamic>.from(p)];
  }

  Future<List<Map<String, dynamic>>> pessoasNovas() async {
    final fora = {for (final b in await bloqueados()) b['id']};
    final l = await _req('GET', '/rest/v1/perfis?apagada=is.false&select=id,usuario,nome,avatar&order=criado_em.desc&limit=12', auth: logado) as List;
    return [for (final e in l.where((e) => !fora.contains((e as Map)['id'])).take(6)) Map<String, dynamic>.from(e as Map)];
  }

  /// Apaga um post meu (o servidor recusa os dos outros) e, se der, o arquivo dele.
  Future<void> apagarPublicacao(String id, String? midia) async {
    await _req('DELETE', '/rest/v1/publicacoes?id=eq.$id', extra: {'Prefer': 'return=minimal'});
    if (midia == null) return;
    try {
      await _req('DELETE', '/storage/v1/object/midia/${midia.substring(pastaPublica.length)}');
    } on ErroNuvem catch (e) {
      Registro.erro('Arquivo não apagado: ${e.msg}');
    }
  }

  Future<Map<String, dynamic>?> perfil(String nome) async {
    final l = await _req('GET', '/rest/v1/perfis?usuario=eq.${Uri.encodeQueryComponent(nome)}&select=*', auth: logado) as List;
    return l.isEmpty ? null : Map<String, dynamic>.from(l.first as Map);
  }

  /// (seguidores, seguindo) de um perfil.
  Future<(int, int)> contarSeguidores(String id) async {
    final l = await Future.wait([
      _req('GET', '/rest/v1/seguidores?seguido=eq.$id&select=seguidor&limit=1000', auth: logado),
      _req('GET', '/rest/v1/seguidores?seguidor=eq.$id&select=seguido&limit=1000', auth: logado),
    ]);
    return ((l[0] as List).length, (l[1] as List).length);
  }

  Future<void> publicar({required String tipo, required String titulo, required String descricao, bool video = false, Map<String, dynamic> extras = const {}}) async {
    if (!logado) throw ErroNuvem('Entre na sua conta para publicar.');
    final t = titulo.trim();
    if (t.isEmpty || t.length > 80) throw ErroNuvem('Título: 1 a 80 caracteres.');
    if (descricao.length > 2000) throw ErroNuvem('Descrição: no máximo 2000 caracteres.');
    await _req('POST', '/rest/v1/publicacoes', corpo: {'autor': usuarioId, 'tipo': tipo, 'titulo': t, 'descricao': descricao.trim(), 'video': video, 'extras': extras}, extra: {'Prefer': 'return=minimal'});
  }

  // ------------------------------------------------------------ jogos
  /// Onde ficam os arquivos dos jogos. Outro armazenamento, um dia, muda so esta linha e o [enviarJogo].
  static const pastaDosJogos = '$_url/storage/v1/object/public/jogos/';
  static final _reArquivo = RegExp(r'^[0-9a-f-]{36}/[0-9a-f]{64}\.motor$');

  Future<List<Map<String, dynamic>>> jogos({String? filtro, String ordem = 'atualizado_em.desc', int limite = 40}) async {
    final l = await _req('GET', '/rest/v1/jogos_feed?${filtro == null ? 'publico=is.true&no_ar=is.true&retirado=is.false' : filtro}&order=$ordem&limit=$limite', auth: logado) as List;
    return [for (final e in l) Map<String, dynamic>.from(e as Map)];
  }

  Future<List<Map<String, dynamic>>> procurarJogos(String texto) => jogos(filtro: 'publico=is.true&no_ar=is.true&retirado=is.false&titulo=ilike.${Uri.encodeQueryComponent('*${_limpo(texto)}*')}', limite: 20);

  /// Os jogos com gente a jogar agora: id e quantas pessoas.
  Future<Map<String, int>> comGente() async {
    final r = await _req('POST', '/rest/v1/rpc/com_gente', corpo: const <String, Object>{}, auth: logado);
    return {if (r is List) for (final x in r) '${(x as Map)['id']}': (x['n'] as num).toInt()};
  }

  static final reCodigo = RegExp(r'^[A-HJ-NP-Z2-9]{8}$');

  /// Abre tambem os que so se jogam com o codigo.
  Future<Map<String, dynamic>?> jogoPorCodigo(String codigo) async {
    final r = await _req('POST', '/rest/v1/rpc/jogo_por_codigo', corpo: {'codigo_': codigo.trim().toUpperCase()}, auth: logado);
    return r is Map ? Map<String, dynamic>.from(r) : null;
  }

  /// Envia o arquivo e publica (ou atualiza [id]). Devolve o id do jogo.
  Future<String> publicarJogo({String? id, required ArquivoJogo? arquivo, String? arquivoAtual, required String nome, required String descricao, required File? capa, String? capaAtual, required String orientacao, required bool publico, required bool modelo, String? base, String? novidades, String? categoria, List<Map<String, dynamic>>? rankings}) async {
    if (!logado) throw ErroNuvem('Entre na sua conta para publicar.');
    if (nome.trim().isEmpty) throw ErroNuvem('Dê um nome ao jogo.');
    if (capa == null && capaAtual == null) throw ErroNuvem('Escolha uma capa para o jogo.');
    var caminho = arquivoAtual;
    if (arquivo != null) {
      caminho = '$usuarioId/${arquivo.soma}.motor';
      if (caminho != arquivoAtual) await _enviarArquivoJogo(caminho, arquivo.bytes);
    }
    final url = capa == null ? capaAtual! : await enviarMidia(capa);
    final r = await _req('POST', '/rest/v1/rpc/publicar_jogo', corpo: {
      'id_': id, 'titulo_': nome.trim(), 'descricao_': descricao.trim(), 'capa_': url, 'arquivo_': caminho,
      'orientacao_': orientacao, 'publico_': publico, 'modelo_': modelo, 'base_': base, //
    }) as Map;
    // A versao de antes ja nao serve a ninguem.
    if (arquivoAtual != null && caminho != arquivoAtual) await _apagarArquivo('jogos', arquivoAtual);
    if (novidades != null) await mudarJogo(r['id'] as String, novidades: novidades);
    if (categoria != null) await _rpc('por_categoria', {'id_': r['id'], 'categoria_': categoria});
    if (rankings != null && (id != null || rankings.isNotEmpty)) await _rpc('por_rankings', {'id_': r['id'], 'lista_': rankings});
    return r['id'] as String;
  }

  Future<dynamic> _rpc(String nome, Map<String, dynamic> corpo) => _req('POST', '/rest/v1/rpc/$nome', corpo: corpo);

  /// Rankings e quantos jogam agora. Nulo = o jogo ja nao esta no ar.
  Future<AoVivoDoJogo?> aoVivoDoJogo(String id) async {
    final r = await _rpc('ao_vivo_do_jogo', {'id_': id});
    return r is Map ? AoVivoDoJogo(r) : null;
  }

  /// O que o jogo recebe ao abrir: a nuvem desta pessoa e os rankings.
  Future<Map?> abrirNuvemDoJogo(String id) async => await _rpc('abrir_jogo', {'id_': id}) as Map?;

  /// O que o jogo mudou; devolve os rankings como ficaram.
  Future<List?> mandarDoJogo(String id, Map nuvem, Map pontos) async => await _rpc('do_jogo', {'id_': id, 'nuvem_': nuvem, 'pontos_': pontos}) as List?;
  Future<void> apagarNuvemDoJogo(String id) => _rpc('apagar_nuvem', {'id_': id});
  Future<void> limiteDoRanking(String id, num? limite) => _rpc('limite_do_ranking', {'id_': id, 'limite_': limite});

  /// Sem pessoa, recomeca o ranking.
  Future<void> apagarPontos(String ranking, String? pessoa) => _rpc('apagar_pontos', {'id_': ranking, 'usuario_': pessoa});

  // ------------------------------------------------------------ conversas
  /// Mensagens por ler, fora as das conversas silenciadas.
  final mensagens = ValueNotifier<int>(0);

  /// O que a Veyra e a moderacao mandaram e ainda nao vi. Contam na barra, com as conversas.
  final avisosNovos = ValueNotifier<int>(0), recadosNovos = ValueNotifier<int>(0);
  int get porVer => mensagens.value + avisosNovos.value + recadosNovos.value;
  late final conversasNovas = Listenable.merge([mensagens, avisosNovos, recadosNovos]);

  /// Os amigos do Inicio: primeiro quem escreveu, depois quem esta na app.
  final amigos = ValueNotifier<List<ResumoConversa>>(const []);

  /// 0 = ninguem, 1 = moderador, 2 = ADM, 3 = Fundador. O servidor confirma cada pedido.
  int nivel = 0;
  int porBanir = 0;

  /// [oficial]: a conta Veyra, que so publica. [oculto]: ninguem ve se estou na app.
  bool oficial = false, oculto = false;

  /// Nulo = nao e a conta oficial. Senao, quantas denuncias estao abertas.
  final moderador = ValueNotifier<int?>(null);

  /// De quem chegou a ultima mensagem. O mesmo id outra vez tambem avisa.
  final mensagemDe = ValueNotifier<(String, int)?>(null);

  /// A conversa aberta agora: dela nao se mostra a faixa.
  String? conversaAberta;

  Future<List<ResumoConversa>> conversas() async {
    final r = await _rpc('ver_conversas', const {});
    final l = [for (final x in r is List ? r : const []) ResumoConversa(x as Map)];
    int vez(ResumoConversa c) => c.novas > 0 && !c.silenciada ? 0 : (c.naApp ? 1 : 2);
    // Pelo lugar em que vieram quando empatam: a lista ja chega da mais nova para a mais antiga.
    amigos.value = [for (final (_, c) in ([for (final (i, c) in l.indexed) if (c.amigos) (i, c)]..sort((a, b) => vez(a.$2) != vez(b.$2) ? vez(a.$2) - vez(b.$2) : a.$1 - b.$1))) c];
    return l;
  }

  Future<Map?> lerConversa(String outro, [DateTime? antes]) async {
    final r = await _rpc('ler_conversa', {'outro_': outro, 'antes_': antes?.toUtc().toIso8601String()});
    return r is Map ? r : null;
  }

  /// [id]: repetir o mesmo nao manda duas vezes. Devolve a hora do servidor.
  Future<DateTime> mandar(String id, String para, String texto, String? jogo) async => DateTime.parse('${(await _rpc('mandar', {'id_': id, 'para_': para, 'texto_': texto, 'jogo_': jogo}) as Map)['em']}');
  Future<void> mudarConversa(String outro, {bool? silenciar, bool apagar = false}) => _rpc('mudar_conversa', {'outro_': outro, 'silenciar_': silenciar, 'apagar_': apagar});

  Future<void> _estouAqui() async {
    try {
      final r = await _rpc('estou_aqui', const {});
      if (r is! Map || !logado) return;
      mensagens.value = (r['mensagens'] as num?)?.toInt() ?? 0;
      int n(String k) => (r[k] as num?)?.toInt() ?? 0;
      oficial = r['oficial'] == true;
      nivel = r['nivel'] is num ? n('nivel') : (oficial ? 2 : 0);
      porBanir = n('banir');
      oculto = r['oculto'] == true;
      avisosNovos.value = n('avisos');
      recadosNovos.value = n('recados');
      moderador.value = nivel >= 1 ? n('denuncias') + porBanir : null;
    } on ErroNuvem {
      // fica o que se sabia
    }
  }

  Future<void> _chegouMensagem(String de) async {
    mensagemDe.value = (de, (mensagemDe.value?.$2 ?? 0) + 1);
    if (conversaAberta == de) return;
    unawaited(_estouAqui());
    try {
      final c = (await conversas()).where((x) => x.id == de).firstOrNull;
      if (c != null && !c.silenciada) chegou.value = {'tipo': 'mensagem', 'de': c.id, 'texto': c.jogo && c.texto.isEmpty ? tr('Mandou um jogo') : c.texto, 'perfis': {'usuario': c.usuario, 'avatar': c.avatar}};
    } on ErroNuvem {
      // fica no contador
    }
  }

  // ------------------------------------------------------------ moderacao
  Future<List<Map<String, dynamic>>> denuncias(bool abertas) async {
    final r = await _rpc('ver_denuncias', {'abertas_': abertas});
    return [for (final x in r is List ? r : const []) Map<String, dynamic>.from(x as Map)];
  }

  /// [acao]: remover, suspender ou bem.
  Future<void> moderar(String id, String acao) async {
    await _rpc('moderar', {'id_': id, 'acao_': acao});
    unawaited(_estouAqui());
    if (acao != 'bem') unawaited(apagarRemovidos());
  }

  /// Os arquivos do que a equipe removeu tambem saem da nuvem. O servidor diz quais, e recusa os outros.
  Future<void> apagarRemovidos() async {
    try {
      final l = await _rpc('midia_por_apagar', const {});
      for (final x in l is List ? l : const []) {
        await _apagarArquivo('midia', '$x');
      }
    } on ErroNuvem catch (e) {
      Registro.erro('Arquivos removidos: ${e.msg}');
    }
  }

  // ------------------------------------------------------------ equipe
  static List<Map<String, dynamic>> _linhas(Object? r) => [for (final x in r is List ? r : const []) Map<String, dynamic>.from(x as Map)];

  Future<List<Map<String, dynamic>>> procurarGente(String texto) async => _linhas(await _rpc('procurar_gente', {'texto_': texto}));

  /// [acao]: mensagem, aviso, suspender, livrar ou banir. Devolve 'pedido' quando falta outro ADM confirmar.
  Future<String> agir(String quem, String acao, {int? dias, String? motivo, String texto = ''}) async {
    final r = '${await _rpc('agir', {'quem_': quem, 'acao_': acao, 'dias_': dias, 'motivo_': motivo, 'texto_': texto})}';
    unawaited(_estouAqui());
    return r;
  }

  Future<void> darCargo(String quem, String cargo, bool dar) => _rpc('dar_cargo', {'quem_': quem, 'cargo_': cargo, 'dar_': dar});
  Future<List<Map<String, dynamic>>> quemTemCargo() async => _linhas(await _rpc('quem_tem_cargo', const {}));

  /// Os meus cargos e o selo, com a escolha de os mostrar no perfil.
  Future<List<Map<String, dynamic>>> meusCargos() async => _linhas(await _rpc('meus_cargos', const {}));
  Future<void> mostrarCargo(String cargo, bool mostrar) => _rpc('mostrar_cargo', {'cargo_': cargo, 'mostrar_': mostrar});
  Future<void> abrirCom(String quem) => _rpc('abrir_com', {'quem_': quem});
  Future<List<Map<String, dynamic>>> registroDaEquipe([int? antes]) async => _linhas(await _rpc('ver_registro', {'antes_': antes}));

  Future<int> mandarAviso(String id, String titulo, String texto, List<Map<String, String>> botoes, String grupo, List<String> para) async =>
      (await _rpc('mandar_aviso', {'id_': id, 'titulo_': titulo, 'texto_': texto, 'botoes_': botoes, 'grupo_': grupo, 'para_': para}) as num?)?.toInt() ?? 0;
  Future<int> contarAviso(String grupo, List<String> para) async => (await _rpc('contar_aviso', {'grupo_': grupo, 'para_': para}) as num?)?.toInt() ?? 0;
  Future<List<Map<String, dynamic>>> avisosMandados() async => _linhas(await _rpc('ver_avisos', const {}));

  // ------------------------------------------------------------ o que a Veyra me mandou
  Future<List<Map<String, dynamic>>> meusAvisos() async => _linhas(await _rpc('meus_avisos', const {}));

  /// Marca como visto. [resposta]: o botao em que toquei.
  Future<void> viAviso(String id, [String? resposta]) async {
    await _rpc('vi_aviso', {'id_': id, 'resposta_': resposta});
    unawaited(_estouAqui());
  }

  Future<List<Map<String, dynamic>>> meusRecados({bool ler = false}) async {
    final l = _linhas(await _rpc('meus_recados', {'ler_': ler}));
    if (ler) unawaited(_estouAqui());
    return l;
  }

  Future<void> contestar(String id, String texto) => _rpc('contestar', {'id_': id, 'texto_': texto});

  Future<void> esconderPresenca(bool esconder) async {
    await _rpc('esconder_presenca', {'esconder_': esconder});
    oculto = esconder;
  }

  Future<void> mudarDestaques(String? destaque, List<String> favoritos) => _req('PATCH', '/rest/v1/perfis?id=eq.$usuarioId', corpo: {'destaque': destaque, 'favoritos': favoritos}, extra: {'Prefer': 'return=minimal'});

  // ------------------------------------------------------------ plumas
  /// O saldo, como se viu da ultima vez. Nulo = ainda nao se sabe.
  final plumas = ValueNotifier<int?>(null);

  /// Um aviso de plumas acabado de chegar, para mostrar por cima da tela.
  final chegou = ValueNotifier<Map<String, dynamic>?>(null);

  Future<DadosCarteira> carteira() async {
    if (!logado) throw ErroNuvem('Entre na sua conta.');
    final r = await _rpc('carteira', const {});
    if (r is! Map) throw ErroNuvem('Entre de novo.');
    final d = DadosCarteira(r);
    plumas.value = d.oficial ? null : d.total;
    return d;
  }

  /// [pedido]: repetir o mesmo nao doa duas vezes.
  Future<Map> doar(String pedido, {String? jogo, String? pessoa, required int quanto}) async => await _rpc('doar', {'pedido_': pedido, 'jogo_': jogo, 'pessoa_': pessoa, 'quanto_': quanto}) as Map;
  Future<void> darPlumas(String pedido, String usuario, int quanto, String texto) => _rpc('dar_plumas', {'pedido_': pedido, 'usuario_': usuario, 'quanto_': quanto, 'texto_': texto});
  Future<void> porAgradecimento(Agradecimento a) => _rpc('por_agradecimento', {'texto_': a.texto, 'cor_': a.cor, 'efeito_': a.efeito});
  Future<Doadores> doadores({String? jogo, String? pessoa}) async {
    final r = await _req('POST', '/rest/v1/rpc/doadores', corpo: {'jogo_': jogo, 'pessoa_': pessoa}, auth: logado);
    return Doadores(r is Map ? r : const {});
  }

  Future<void> _chegaramPlumas(String id) async {
    try {
      final l = await _req('GET', '/rest/v1/notificacoes?id=eq.$id&select=id,tipo,alvo_tipo,alvo_id,quanto,perfis!origem(usuario,nome,avatar)') as List;
      if (l.isNotEmpty) chegou.value = Map<String, dynamic>.from(l.first as Map);
    } on ErroNuvem {
      // fica no sino
    }
  }

  /// Tira do ar ou volta a por, e escreve o que ha de novo. O que for null fica como esta.
  Future<void> mudarJogo(String id, {bool? noAr, String? novidades}) => _req('POST', '/rest/v1/rpc/mudar_jogo', corpo: {'id_': id, 'no_ar_': noAr, 'novidades_': novidades});

  Future<void> _enviarArquivoJogo(String caminho, List<int> bytes) async {
    await _renovarSeVencido();
    final (status, txt) = await enviar('/storage/v1/object/jogos/$caminho', {'apikey': _chave, 'Authorization': 'Bearer $_token', 'Content-Type': 'application/octet-stream', 'Cache-Control': 'max-age=31536000'}, bytes);
    if (status < 400) return;
    dynamic j;
    try {
      j = jsonDecode(txt);
    } catch (_) {}
    // O nome e a soma do conteudo: se ja la esta, e o mesmo arquivo.
    if (j is Map && ('${j['error']}' == 'Duplicate' || '${j['statusCode']}' == '409')) return;
    if (status == 413) throw ErroNuvem('O jogo passa de 20 MB.');
    if (j is Map && '${j['statusCode']}' == '403') throw ErroNuvem('Você chegou ao limite de espaço para jogos. Apague um que já não use.');
    throw ErroNuvem(_traduzir(j, status));
  }

  /// Envia bytes. Os testes trocam isto por um servidor de mentira.
  @visibleForTesting
  Future<(int, String)> Function(String caminho, Map<String, String> cabecalhos, List<int> bytes) enviar = (caminho, cabecalhos, bytes) async {
    try {
      final r = await cliente.postUrl(Uri.parse('$_url$caminho'));
      cabecalhos.forEach(r.headers.set);
      r.headers.contentLength = bytes.length;
      r.add(bytes);
      final resp = await r.close().timeout(const Duration(minutes: 4));
      return (resp.statusCode, await resp.transform(utf8.decoder).join());
    } on SocketException {
      throw ErroNuvem('Sem internet.');
    } on HttpException {
      throw ErroNuvem('A ligação caiu. Tente de novo.');
    } on TimeoutException {
      throw ErroNuvem('O envio demorou demais. Tente de novo.');
    }
  };

  Future<void> _apagarArquivo(String balde, String caminho) async {
    try {
      await _req('DELETE', '/storage/v1/object/$balde/$caminho');
    } on ErroNuvem catch (e) {
      Registro.erro('Arquivo não apagado: ${e.msg}');
    }
  }

  Future<void> apagarJogo(String id, String arquivo, String? capa) async {
    await apagarPublicacao(id, capa);
    await _apagarArquivo('jogos', arquivo);
  }

  /// Descarrega um jogo e so o aceita se for mesmo o arquivo que o nome diz. [aoAndar]: de 0 a 1.
  Future<Uint8List> descarregarJogo(String arquivo, void Function(double) aoAndar) async {
    if (!_reArquivo.hasMatch(arquivo)) throw ErroNuvem('Este jogo tem um endereço estranho e não foi aberto.');
    final b = BytesBuilder(copy: false);
    try {
      final r = await (await cliente.getUrl(Uri.parse('$pastaDosJogos$arquivo'))).close().timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) {
        await r.drain<void>();
        throw ErroNuvem(r.statusCode == 400 || r.statusCode == 404 ? 'O arquivo deste jogo já não existe.' : tr('O jogo não chegou ({0}). Tente de novo.', [r.statusCode]));
      }
      await for (final p in r.timeout(const Duration(seconds: 25))) {
        b.add(p);
        if (b.length > limiteJogo) throw ErroNuvem('Este jogo passa do tamanho permitido.');
        if (r.contentLength > 0) aoAndar(b.length / r.contentLength);
      }
    } on SocketException {
      throw ErroNuvem('Sem internet.');
    } on HttpException {
      throw ErroNuvem('A ligação caiu. Tente de novo.');
    } on TimeoutException {
      throw ErroNuvem('Demorou demais. Tente de novo.');
    }
    final bytes = b.takeBytes();
    if (sha256.convert(bytes).toString() != arquivo.substring(37, 101)) throw ErroNuvem('O jogo chegou estragado. Tente de novo.');
    return bytes;
  }

  /// Quem escreveu ou o dono do post ou do jogo. As respostas vao com ele.
  Future<void> apagarComentario(String id) async {
    final l = await _req('DELETE', '/rest/v1/comentarios?id=eq.$id&select=id', extra: {'Prefer': 'return=representation'});
    if (l is List && l.isEmpty) throw ErroNuvem('Este comentário já não existe, ou não é seu para apagar.');
  }

  /// [oque]: joguei (uma vez por pessoa) ou visitei (uma vez por dia).
  Future<void> contar(String oque, String? id) async {
    if (!logado) return;
    try {
      await _req('POST', '/rest/v1/rpc/$oque', corpo: {'id_': id});
    } on ErroNuvem {
      // so conta quando ha internet
    }
  }

  // ------------------------------------------------------------ midia (Storage)
  static const _tiposMidia = {'image/jpeg', 'image/png', 'image/webp', 'video/mp4', 'video/quicktime', 'video/webm'};
  static const limiteMidia = 50 * 1024 * 1024;

  /// Envia foto/video para a pasta do usuario no bucket `midia` e devolve a URL publica.
  /// Nos testes nao ha rede: o endereco que o envio teria dado.
  @visibleForTesting
  static String Function(File)? midiaNoTeste;

  Future<String> enviarMidia(File arq) async {
    if (midiaNoTeste != null) return midiaNoTeste!(arq);
    if (!logado) throw ErroNuvem('Entre na sua conta para enviar arquivos.');
    final tipo = lookupMimeType(arq.path) ?? '';
    if (!_tiposMidia.contains(tipo)) throw ErroNuvem('Formato não aceito. Use JPG, PNG, WebP, MP4, MOV ou WebM.');
    final tam = await arq.length();
    if (tam > limiteMidia) throw ErroNuvem('Arquivo grande demais (máximo 50 MB).');
    await _renovarSeVencido();
    final ext = tipo.split('/').last == 'quicktime' ? 'mov' : tipo.split('/').last.replaceAll('jpeg', 'jpg');
    final caminho = '$usuarioId/${DateTime.now().millisecondsSinceEpoch}.$ext';
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final r = await c.postUrl(Uri.parse('$_url/storage/v1/object/midia/$caminho'));
      r.headers.set('apikey', _chave);
      r.headers.set('Authorization', 'Bearer $_token');
      r.headers.set('Content-Type', tipo);
      r.headers.contentLength = tam;
      await r.addStream(arq.openRead());
      final resp = await r.close().timeout(const Duration(minutes: 3));
      final txt = await resp.transform(utf8.decoder).join();
      if (resp.statusCode >= 400) {
        dynamic j;
        try {
          j = jsonDecode(txt);
        } catch (_) {}
        throw ErroNuvem(_traduzir(j, resp.statusCode));
      }
      return '$pastaPublica$caminho';
    } on SocketException {
      throw ErroNuvem('Sem internet.');
    } on TimeoutException {
      throw ErroNuvem('O envio demorou demais. Tente de novo.');
    } finally {
      c.close();
    }
  }

  // ------------------------------------------------------------ curtir / favoritar
  /// Ids (entre [ids]) que EU curtiu / favoritei: {'curtida': {...}, 'favorito': {...}}
  Future<Map<String, Set<String>>> minhasMarcas(String tipo, List<String> ids) async {
    final r = {'curtida': <String>{}, 'favorito': <String>{}};
    if (!logado || ids.isEmpty) return r;
    final l = await _req('GET', '/rest/v1/curtidas?usuario=eq.$usuarioId&alvo_tipo=eq.$tipo&alvo_id=in.(${ids.join(',')})&select=alvo_id,tipo') as List;
    for (final e in l) {
      (r[(e as Map)['tipo'] as String] ??= <String>{}).add(e['alvo_id'] as String);
    }
    return r;
  }

  /// Ids dos posts que guardei, do mais novo para o mais antigo.
  Future<List<String>> guardados([String tipo = 'post']) async {
    if (!logado) return [];
    final l = await _req('GET', '/rest/v1/curtidas?usuario=eq.$usuarioId&alvo_tipo=eq.$tipo&tipo=eq.favorito&select=alvo_id&limit=60') as List;
    return [for (final e in l) (e as Map)['alvo_id'] as String];
  }

  Future<void> marcar(String tipo, String id, String marca, bool ligar) async {
    if (!logado) throw ErroNuvem('Entre na sua conta para curtir e guardar.');
    if (ligar) {
      await _req('POST', '/rest/v1/curtidas', corpo: {'usuario': usuarioId, 'alvo_tipo': tipo, 'alvo_id': id, 'tipo': marca}, extra: {'Prefer': 'resolution=ignore-duplicates,return=minimal'});
    } else {
      await _req('DELETE', '/rest/v1/curtidas?usuario=eq.$usuarioId&alvo_tipo=eq.$tipo&alvo_id=eq.$id&tipo=eq.$marca', extra: {'Prefer': 'return=minimal'});
    }
  }

  // ------------------------------------------------------------ comentarios
  Future<List<Map<String, dynamic>>> comentarios(String tipo, String id) async {
    final l = await _req('GET', '/rest/v1/comentarios?alvo_tipo=eq.$tipo&alvo_id=eq.$id&select=id,autor,pai,texto,criado_em,perfis(usuario)&order=criado_em.asc&limit=300', auth: logado) as List;
    return [for (final e in l) Map<String, dynamic>.from(e as Map)];
  }

  Future<String> comentar(String tipo, String id, String texto, String? pai) async {
    if (!logado) throw ErroNuvem('Entre na sua conta para comentar.');
    final t = texto.trim();
    if (t.isEmpty || t.length > 500) throw ErroNuvem('Comentário: 1 a 500 caracteres.');
    final r = await _req('POST', '/rest/v1/comentarios', corpo: {'autor': usuarioId, 'alvo_tipo': tipo, 'alvo_id': id, 'pai': pai, 'texto': t}, extra: {'Prefer': 'return=representation'}) as List;
    return (r.first as Map)['id'] as String;
  }

  // ------------------------------------------------------------ seguir
  Future<Set<String>> quemSigo() async {
    if (!logado) return {};
    final l = await _req('GET', '/rest/v1/seguidores?seguidor=eq.$usuarioId&select=seguido') as List;
    return {for (final e in l) (e as Map)['seguido'] as String};
  }

  final Map<String, String?> _ids = {};

  /// Id do perfil pelo @usuario (null se nao existir; quem ainda nao existe).
  Future<String?> idDe(String u) async {
    if (_ids.containsKey(u)) return _ids[u];
    final l = await _req('GET', '/rest/v1/perfis?usuario=eq.${Uri.encodeQueryComponent(u)}&select=id', auth: logado) as List;
    return _ids[u] = l.isEmpty ? null : (l.first as Map)['id'] as String;
  }

  Future<bool> sigoUsuario(String u) async {
    if (!logado) return false;
    final id = await idDe(u);
    if (id == null) return false;
    final l = await _req('GET', '/rest/v1/seguidores?seguidor=eq.$usuarioId&seguido=eq.$id&select=seguido') as List;
    return l.isNotEmpty;
  }

  /// true = chamou a nuvem; false = perfil de exemplo (so local).
  Future<bool> seguir(String u, bool ligar) async {
    if (!logado) throw ErroNuvem('Entre na sua conta para seguir.');
    final id = await idDe(u);
    if (id == null) return false;
    if (id == usuarioId) throw ErroNuvem('Você não pode seguir a si mesmo.');
    if (ligar) {
      await _req('POST', '/rest/v1/seguidores', corpo: {'seguidor': usuarioId, 'seguido': id}, extra: {'Prefer': 'resolution=ignore-duplicates,return=minimal'});
    } else {
      await _req('DELETE', '/rest/v1/seguidores?seguidor=eq.$usuarioId&seguido=eq.$id', extra: {'Prefer': 'return=minimal'});
    }
    return true;
  }

  // ------------------------------------------------------------ foto de perfil
  Future<Map<String, String?>> avataresDe(List<String> usuarios) async {
    final lista = usuarios.map(Uri.encodeQueryComponent).join(',');
    final l = await _req('GET', '/rest/v1/perfis?usuario=in.($lista)&select=usuario,avatar', auth: logado) as List;
    return {for (final e in l) (e as Map)['usuario'] as String: e['avatar'] as String?};
  }

  /// O que cada um destes usa no perfil: moldura, tema e efeito.
  Future<Map<String, Object?>> visuaisDe(List<String> usuarios) async {
    final l = await _req('GET', '/rest/v1/perfis?usuario=in.(${usuarios.map(Uri.encodeQueryComponent).join(',')})&select=usuario,visual,cargos', auth: logado) as List;
    return {for (final e in l) '${(e as Map)['usuario']}': {...e['visual'] is Map ? e['visual'] as Map : const {}, 'selo': e['cargos'] is List && (e['cargos'] as List).contains('verificado')}};
  }

  // ------------------------------------------------------------ Ninho
  Future<Map> loja() async {
    final r = await _rpc('ver_loja', const {});
    return r is Map ? r : const {};
  }

  /// [preco]: o que se viu. O servidor recusa se ja for outro.
  /// As hashtags que ja se usam, da mais comum para a menos.
  Future<List<String>> etiquetasUsadas() async => [for (final e in await _rpc('etiquetas_usadas', const {}) as List? ?? const []) '$e'];

  /// De cada comentario com curtidas: quantas, se a minha la esta e se a do dono esta.
  Future<Map<String, dynamic>> curtidasDosComentarios(String tipo, String id) async {
    final r = await _req('POST', '/rest/v1/rpc/curtidas_dos_comentarios', corpo: {'tipo_': tipo, 'id_': id}, auth: logado);
    return r is Map ? Map<String, dynamic>.from(r) : const {};
  }

  /// O que custa dar isto a um amigo, e se ele ja tem. Nulo = nao da.
  Future<Map?> precoDoPresente(String item, String para) async => await _rpc('preco_do_presente', {'item_': item, 'para_': para}) as Map?;

  /// Devolve o saldo que fica.
  Future<int> presentear(String item, String para, int preco) async => (await _rpc('presentear', {'item_': item, 'para_': para, 'preco_': preco}) as num).toInt();

  /// Este jogo ja esta aberto na minha conta, noutro aparelho? Sem resposta depressa, joga-se na mesma.
  Future<bool> jogoNoutroAparelho(String id, {bool forcar = false}) async {
    if (!logado) return false;
    try {
      return await _rpc('jogo_aqui', {'id_': id, 'aparelho_': await Prefs.i.esteAparelho(), 'forcar_': forcar}).timeout(const Duration(milliseconds: 2500)) == true;
    } catch (_) {
      return false;
    }
  }

  Future<Map> comprar(String item, int preco) async => await _rpc('comprar', {'item_': item, 'preco_': preco}) as Map;

  /// [item] nulo tira o que estiver. Devolve o que fica em uso.
  Future<Object?> usarItem(String tipo, String? item) => _rpc('usar_item', {'tipo_': tipo, 'item_': item});

  Future<List<Map<String, dynamic>>> itensDaEquipe() async => _linhas(await _rpc('itens_da_equipe', const {}));
  Future<void> criarItem(String id, String tipo, String nome, int preco, Map dados, {required bool vende, int? limite, DateTime? ate}) =>
      _rpc('criar_item', {'id_': id, 'tipo_': tipo, 'nome_': nome, 'preco_': preco, 'dados_': dados, 'a_venda_': vende, 'limite_': limite, 'ate_': ate?.toUtc().toIso8601String()});
  Future<void> mudarItem(String id, int preco, {required bool vende, int? limite, DateTime? ate}) => _rpc('mudar_item', {'id_': id, 'preco_': preco, 'a_venda_': vende, 'limite_': limite, 'ate_': ate?.toUtc().toIso8601String()});
  Future<int> darItem(String id, String grupo, List<String> para) async => (await _rpc('dar_item', {'id_': id, 'grupo_': grupo, 'para_': para}) as num?)?.toInt() ?? 0;

  /// Envia o PNG e passa a ser a foto do perfil. A foto do comeco (o passaro com ?) nao volta: o servidor recusa.
  Future<String> definirAvatar(File arquivo) async {
    if (!logado) throw ErroNuvem('Entre na sua conta para trocar a foto.');
    final url = await enviarMidia(arquivo);
    await _req('PATCH', '/rest/v1/perfis?id=eq.$usuarioId', corpo: {'avatar': url}, extra: {'Prefer': 'return=minimal'});
    return url;
  }

  // ------------------------------------------------------------ regras
  /// true so quando o servidor confirma que falta: sem internet a app abre na mesma e volta a perguntar depois.
  Future<bool> faltaAceitar() async {
    if (!logado || _aceitou == versaoRegras) return false;
    try {
      final l = await _req('GET', '/rest/v1/aceites?usuario=eq.$usuarioId&versao=eq.$versaoRegras&select=versao') as List;
      if (l.isEmpty) return logado;
    } on ErroNuvem {
      return false;
    }
    _aceitou = versaoRegras;
    await _guardar();
    return false;
  }

  /// Uma conta que nunca aceitou nenhuma versao das regras acabou de nascer: e a ela que se mostra a app.
  Future<bool> contaNova() async {
    try {
      return (await _req('GET', '/rest/v1/aceites?usuario=eq.$usuarioId&select=versao&limit=1') as List).isEmpty;
    } on ErroNuvem {
      return false;
    }
  }

  Future<void> aceitarRegras() async {
    await _req('POST', '/rest/v1/aceites', corpo: {'usuario': usuarioId, 'versao': versaoRegras}, extra: {'Prefer': 'resolution=ignore-duplicates,return=minimal'});
    _aceitou = versaoRegras;
    await _guardar();
  }

  // ------------------------------------------------------------ denunciar e bloquear
  /// [tipo]: post, comentario, perfil, ou ajuda (um pedido a quem cuida da Veyra).
  Future<void> denunciar(String tipo, String id, String motivo, String texto) async {
    if (!logado) throw ErroNuvem('Entre na sua conta para denunciar.');
    if (texto.length > 1000) throw ErroNuvem('No máximo 1000 caracteres.');
    await _req('POST', '/rest/v1/denuncias', corpo: {'autor': usuarioId, 'alvo_tipo': tipo, 'alvo_id': id, 'motivo': motivo, 'texto': texto.trim()}, extra: {'Prefer': 'return=minimal'});
  }

  Future<List<Map<String, dynamic>>> bloqueados() async {
    if (!logado) return [];
    final l = await _req('GET', '/rest/v1/bloqueios?usuario=eq.$usuarioId&select=perfis!bloqueado(id,usuario,nome,avatar)&order=criado_em.desc') as List;
    return [for (final e in l) if ((e as Map)['perfis'] is Map) Map<String, dynamic>.from(e['perfis'] as Map)];
  }

  Future<void> bloquear(String id, bool ligar) async {
    if (!logado) throw ErroNuvem('Entre na sua conta para bloquear.');
    if (ligar) {
      await _req('POST', '/rest/v1/bloqueios', corpo: {'usuario': usuarioId, 'bloqueado': id}, extra: {'Prefer': 'resolution=ignore-duplicates,return=minimal'});
    } else {
      await _req('DELETE', '/rest/v1/bloqueios?usuario=eq.$usuarioId&bloqueado=eq.$id', extra: {'Prefer': 'return=minimal'});
    }
  }

  // ------------------------------------------------------------ os meus dados
  /// Tudo o que o servidor guarda desta conta, para a pessoa ver e copiar.
  Future<Map<String, dynamic>> meusDados() async {
    final eu = usuarioId;
    if (!logado) throw ErroNuvem('Entre na sua conta.');
    Future<dynamic> ler(String c) => _req('GET', '/rest/v1/$c');
    final l = await Future.wait([
      _req('GET', '/auth/v1/user'),
      ler('perfis?id=eq.$eu'),
      ler('publicacoes?autor=eq.$eu&tipo=eq.post&order=criado_em.desc'),
      ler('comentarios?autor=eq.$eu&order=criado_em.desc'),
      ler('curtidas?usuario=eq.$eu'),
      ler('seguidores?seguidor=eq.$eu'),
      ler('bloqueios?usuario=eq.$eu'),
      ler('denuncias?autor=eq.$eu&select=alvo_tipo,motivo,texto,estado,criado_em'),
      ler('aceites?usuario=eq.$eu'),
      ler('jogos_feed?autor=eq.$eu'),
      ler('rpc/o_que_joguei'),
      ler('rpc/as_minhas_mensagens'),
    ]);
    final u = l[0] as Map;
    return {
      'conta': {'email': u['email'], 'criada_em': u['created_at'], 'ultima_entrada': u['last_sign_in_at']},
      'perfil': (l[1] as List).firstOrNull,
      'posts': l[2],
      'comentarios': l[3],
      'curtidas_e_guardados': l[4],
      'quem_sigo': l[5],
      'bloqueados': l[6],
      'denuncias': l[7],
      'regras_aceites': l[8],
      'jogos': l[9],
      'o_que_joguei': l[10],
      'mensagens': l[11],
    };
  }

  /// O e-mail e se a conta tem senha (quem entra pelo Google, por exemplo, nao tem).
  Future<(String, bool)> minhaConta() async {
    final u = await _req('GET', '/auth/v1/user') as Map, m = u['app_metadata'];
    final p = m is Map ? m['providers'] : null;
    return (u['email'] as String? ?? '', p is! List || p.contains('email'));
  }

  Future<void> _conferirSenha(String email, String senha) async {
    try {
      _aplicar(await _req('POST', '/auth/v1/token?grant_type=password', corpo: {'email': email, 'password': senha}, auth: false) as Map<String, dynamic>);
    } on ErroNuvem catch (e) {
      throw e.msg.startsWith('E-mail ou senha') ? ErroNuvem('A senha não está certa.') : e;
    }
    await _guardar();
  }

  /// Apaga os arquivos e depois a conta, com tudo o que e dela. [senha] so nas contas que tem senha.
  Future<void> apagarConta(String email, String? senha) async {
    if (senha != null) await _conferirSenha(email, senha);
    // Primeiro os arquivos: sem a conta, ja ninguem os podia apagar.
    for (final balde in const ['midia', 'jogos']) {
      for (var volta = 0; volta < 50; volta++) {
        final l = await _req('POST', '/storage/v1/object/list/$balde', corpo: {'prefix': '$usuarioId/', 'limit': 100, 'offset': 0});
        final nomes = [if (l is List) for (final e in l) '$usuarioId/${(e as Map)['name']}'];
        if (nomes.isEmpty) break;
        await _req('DELETE', '/storage/v1/object/$balde', corpo: {'prefixes': nomes});
      }
    }
    await _req('POST', '/rest/v1/rpc/apagar_conta', corpo: const <String, Object>{});
    contas = [for (final c in contas) if (c.id != usuarioId) c];
    _limpar();
    await _guardar();
    notifyListeners();
  }

  // ------------------------------------------------------------ notificacoes
  /// Contador do sino (nao lidas). Atualizado por [atualizarNaoLidas].
  final naoLidas = ValueNotifier<int>(0);

  Future<void> atualizarNaoLidas() async {
    if (!logado) {
      naoLidas.value = 0;
      return;
    }
    try {
      final l = await _req('GET', '/rest/v1/notificacoes?lida=eq.false&select=id&limit=100') as List;
      naoLidas.value = l.length;
      unawaited(_estouAqui());
    } on ErroNuvem {
      // offline: mantem o ultimo valor
    }
  }

  Future<List<Map<String, dynamic>>> notificacoes() async {
    if (!logado) return [];
    final l = await _req('GET', '/rest/v1/notificacoes?select=id,tipo,alvo_tipo,alvo_id,quanto,lida,criado_em,perfis!origem(usuario,nome)&order=criado_em.desc&limit=80') as List;
    return [for (final e in l) Map<String, dynamic>.from(e as Map)];
  }

  Future<void> marcarTodasLidas() async {
    if (!logado) return;
    await _req('PATCH', '/rest/v1/notificacoes?lida=eq.false', corpo: {'lida': true}, extra: {'Prefer': 'return=minimal'});
    naoLidas.value = 0;
  }

  Future<void> sair() async {
    try {
      if (logado) await _req('POST', '/auth/v1/logout?scope=local');
    } catch (_) {}
    contas = [for (final c in contas) if (c.id != usuarioId) c];
    _limpar();
    await _guardar();
    notifyListeners();
  }
}

/// Ligacao sempre aberta ao servidor (Supabase Realtime): um aviso novo chega em um ou dois segundos.
/// Se cair, volta sozinha, e entretanto a sondagem de meio em meio minuto continua.
class AoVivo {
  AoVivo(this._n);
  final Nuvem _n;
  WebSocket? _ws;
  Timer? _bate, _volta;
  int _falhas = 0, _ref = 0, _vez = 0;
  bool _quer = false;

  static const _canal = 'realtime:avisos';

  /// Os testes nao abrem ligacoes.
  @visibleForTesting
  static bool permitido = true;

  void ligar() {
    if (!permitido) return;
    _quer = true;
    if (_ws == null) unawaited(_abrir());
  }

  void desligar() {
    _quer = false;
    _vez++;
    _fechar();
  }

  /// Ao voltar a app: o celular pode ter cortado a ligacao sem avisar.
  void acordar() {
    if (!_quer) return;
    _vez++;
    _fechar();
    _falhas = 0;
    unawaited(_abrir());
  }

  void renovou(String? token) => _mandar(_canal, 'access_token', {'access_token': token});

  void _mandar(String topico, String evento, Object dados) => _ws?.add(jsonEncode({'topic': topico, 'event': evento, 'payload': dados, 'ref': '${++_ref}'}));

  void _fechar() {
    _bate?.cancel();
    _volta?.cancel();
    final w = _ws;
    _ws = null;
    if (w != null) unawaited(w.close().then<void>((_) {}, onError: (Object _) {}));
  }

  Future<void> _abrir() async {
    final vez = _vez;
    try {
      await _n._renovarSeVencido();
      if (vez != _vez || !_n.logado) return;
      final w = await WebSocket.connect('${_url.replaceFirst('https', 'wss')}/realtime/v1/websocket?apikey=$_chave&vsn=1.0.0').timeout(const Duration(seconds: 15));
      if (vez != _vez) return unawaited(w.close());
      _ws = w;
      w.listen((m) => _recebeu(m), onDone: () => _caiu(vez), onError: (Object _) {}, cancelOnError: false);
      _mandar(_canal, 'phx_join', {
        'config': {
          'postgres_changes': [
            {'event': 'INSERT', 'schema': 'public', 'table': 'notificacoes', 'filter': 'destino=eq.${_n.usuarioId}'},
            {'event': 'INSERT', 'schema': 'public', 'table': 'mensagens', 'filter': 'para=eq.${_n.usuarioId}'},
          ],
        },
        'access_token': _n._token,
      });
      _bate = Timer.periodic(const Duration(seconds: 25), (_) {
        _mandar('phoenix', 'heartbeat', const {});
        unawaited(_n._renovarSeVencido());
      });
    } catch (_) {
      _caiu(vez);
    }
  }

  void _recebeu(Object? m) {
    if (m is! String) return;
    try {
      final j = jsonDecode(m) as Map;
      if (j['event'] == 'postgres_changes') {
        final p = j['payload'], d = p is Map ? p['data'] : null, r = d is Map ? d['record'] : null;
        if (d is Map && d['table'] == 'mensagens') {
          if (r is Map && r['de'] is String) unawaited(_n._chegouMensagem(r['de'] as String));
          return;
        }
        unawaited(_n.atualizarNaoLidas());
        if (r is Map && (r['tipo'] == 'doacao' || r['tipo'] == 'plumas') && r['id'] is String) unawaited(_n._chegaramPlumas(r['id'] as String));
      }
      // O que chegou enquanto a ligacao esteve em baixo.
      if (j['event'] == 'phx_reply' && j['topic'] == _canal) {
        _falhas = 0;
        unawaited(_n.atualizarNaoLidas());
      }
    } on FormatException {
      // nao e para nos
    }
  }

  void _caiu(int vez) {
    if (vez != _vez || !_quer) return;
    _fechar();
    _falhas++;
    _volta = Timer(Duration(seconds: min(120, 3 << min(_falhas, 5))), () {
      if (_quer) unawaited(_abrir());
    });
  }
}
