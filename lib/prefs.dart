import 'dart:convert';
import 'dart:io';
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
  /// O editor de jogos e sempre cinza, para as cores do jogo se verem como sao.
  Tema? _forcado;
  void forcarTema(Tema? t) {
    _forcado = t;
    Cores.tema = t ?? tema;
    notifyListeners();
  }

  Hora? hora; // null = a do relogio
  List<String> buscas = []; // as ultimas, da mais nova para a mais antiga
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
      final l = (j['letra'] as num?)?.toDouble();
      letra = letras.containsKey(l) ? l! : 1;
      hora = Hora.values.asNameMap()[j['hora']];
      buscas = [for (final b in j['buscas'] as List? ?? const []) if (b is String) b];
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
      await (await _arq()).writeAsString(jsonEncode({'tema': tema.name, 'calmo': menosAnimacoes, 'blocos': blocosTodos, 'letra': letra, 'hora': hora?.name, 'lingua': lingua, 'buscas': buscas}));
    } catch (e) {
      Registro.erro('Preferências não guardadas: $e');
    }
  }
}
