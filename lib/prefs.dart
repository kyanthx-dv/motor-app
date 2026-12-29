import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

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
  Hora? hora; // null = a do relogio

  static final letras = {0.9: 'Pequena', 1.0: 'Normal', 1.15: 'Grande', 1.3: 'Muito grande'};

  Hora get paisagem => hora ?? Hora.agora();

  Future<File> _arq() async => File('${(await getApplicationSupportDirectory()).path}/preferencias.json');

  Future<void> carregar() async {
    try {
      final f = await _arq();
      if (!f.existsSync()) return;
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      tema = Tema.values.asNameMap()[j['tema']] ?? Tema.noite;
      menosAnimacoes = j['calmo'] == true;
      final l = (j['letra'] as num?)?.toDouble();
      letra = letras.containsKey(l) ? l! : 1;
      hora = Hora.values.asNameMap()[j['hora']];
      Cores.tema = tema;
    } catch (e) {
      Registro.erro('Preferências não abriram: $e');
    }
  }

  Future<void> mudar(void Function() f) async {
    f();
    Cores.tema = tema;
    notifyListeners();
    try {
      await (await _arq()).writeAsString(jsonEncode({'tema': tema.name, 'calmo': menosAnimacoes, 'letra': letra, 'hora': hora?.name}));
    } catch (e) {
      Registro.erro('Preferências não guardadas: $e');
    }
  }
}
