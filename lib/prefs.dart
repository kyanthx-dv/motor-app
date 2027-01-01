import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'lingua.dart';
import 'paisagem.dart';
import 'registro.dart';
import 'tema.dart';

/// O que a pessoa escolheu nas configuracoes. Fica so neste aparelho.
class Prefs extends ChangeNotifier {
  Prefs._();
  static final i = Prefs._();

  Tema tema = Tema.noite;
  bool menosAnimacoes = false;
  double letra = 1;

  /// Modo avancado dos blocos: todos a vista.
  bool blocosTodos = false;
  String formatoBlocos = 'padrao', coresBlocos = 'veyra';

  /// Cores escolhidas uma a uma: categoria -> cor.
  Map<String, int> corDeCada = {};

  /// Os sons do editor: encaixar, apagar, ligar.
  bool sonsEditor = true;

  /// Os sons dos blocos: macio, estalo ou gota; e o volume, de 0 a 1.
  String somJeito = 'macio';
  double somVolume = 0.6;

  /// As faixas no topo da app: uma mensagem ou plumas que chegaram.
  bool avisoMensagens = true, avisoPlumas = true;

  /// A altura (ou largura, deitado) a que a pessoa deixou cada painel, em parte da tela.
  Map<String, double> paineis = {};
  /// O editor de jogos e sempre cinza, para as cores do jogo se verem como sao.
  Tema? _forcado;
  void forcarTema(Tema? t) {
    _forcado = t;
    Cores.tema = t ?? tema;
    notifyListeners();
  }

  Hora? hora; // null = a do relogio
  List<String> buscas = []; // as ultimas, da mais nova para a mais antiga
  String _aparelho = '';

  /// Um nome ao acaso so para este aparelho: serve para saber se o mesmo jogo esta aberto em dois.
  Future<String> esteAparelho() async {
    if (_aparelho.isEmpty) {
      final r = Random.secure();
      await mudar(() => _aparelho = [for (var i = 0; i < 20; i++) r.nextInt(16).toRadixString(16)].join());
    }
    return _aparelho;
  }

  String lingua = ''; // vazia = a do aparelho

  void _porLingua() => porLingua(lingua, PlatformDispatcher.instance.locale.languageCode);

  static Map<double, String> get letras => {0.9: tr('Pequena'), 1.0: tr('Normal'), 1.15: tr('Grande'), 1.3: tr('Muito grande')};

  Hora get paisagem => hora ?? Hora.agora();

  Future<File> _arq() async => File('${(await getApplicationSupportDirectory()).path}/preferencias.json');

  Future<void> carregar() async {
    _porLingua();
    try {
      final f = await _arq();
      if (!f.existsSync()) return;
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      tema = Tema.values.asNameMap()[j['tema']] ?? Tema.noite;
      menosAnimacoes = j['calmo'] == true;
      blocosTodos = j['blocos'] == true;
      formatoBlocos = j['formato_blocos'] as String? ?? 'padrao';
      coresBlocos = j['cores_blocos'] as String? ?? 'veyra';
      corDeCada = {for (final e in (j['cor_de_cada'] as Map? ?? const {}).entries) if (e.value is int) '${e.key}': e.value as int};
      sonsEditor = j['sons_editor'] != false;
      somJeito = const {'macio', 'estalo', 'gota'}.contains(j['som_jeito']) ? j['som_jeito'] as String : 'macio';
      somVolume = j['som_volume'] is num ? (j['som_volume'] as num).toDouble().clamp(0.0, 1.0) : 0.6;
      avisoMensagens = j['aviso_mensagens'] != false;
      avisoPlumas = j['aviso_plumas'] != false;
      paineis = {for (final e in (j['paineis'] as Map? ?? const {}).entries) if (e.value is num) '${e.key}': (e.value as num).toDouble()};
      final l = (j['letra'] as num?)?.toDouble();
      letra = letras.containsKey(l) ? l! : 1;
      hora = Hora.values.asNameMap()[j['hora']];
      buscas = [for (final b in j['buscas'] as List? ?? const []) if (b is String) b];
      _aparelho = j['aparelho'] as String? ?? '';
      Cores.tema = tema;
      lingua = linguas.containsKey(j['lingua']) ? j['lingua'] as String : '';
      _porLingua();
    } catch (e) {
      Registro.erro('Preferências não abriram: $e');
    }
  }

  Future<void> mudar(void Function() f) async {
    f();
    Cores.tema = _forcado ?? tema;
    _porLingua();
    notifyListeners();
    try {
      await (await _arq()).writeAsString(jsonEncode({'tema': tema.name, 'calmo': menosAnimacoes, 'blocos': blocosTodos, 'formato_blocos': formatoBlocos, 'cores_blocos': coresBlocos, 'cor_de_cada': corDeCada, 'sons_editor': sonsEditor, 'som_jeito': somJeito, 'som_volume': somVolume, 'aviso_mensagens': avisoMensagens, 'aviso_plumas': avisoPlumas, 'paineis': paineis, 'letra': letra, 'hora': hora?.name, 'lingua': lingua, 'buscas': buscas, 'aparelho': _aparelho}));
    } catch (e) {
      Registro.erro('Preferências não guardadas: $e');
    }
  }
}
