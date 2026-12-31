import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';

import 'prefs.dart';
import 'registro.dart';

enum Som { pegar, encaixar, pilula, apagar, ligar, desligar }

/// Os sons do editor (feitos por `ferramentas/sons.py`). Um que falhe nunca atrapalha quem esta a criar.
class Sons {
  static const _canal = MethodChannel('veyra/som');
  static final _sorte = Random();
  static bool _pronto = false;
  static int _ultimo = 1;

  /// Nos testes: o que se teria ouvido.
  static List<Som>? ouvidos;

  static Future<void> preparar() async {
    if (_pronto || !Platform.isAndroid) return;
    try {
      await _canal.invokeMethod<void>('carregar', ['pegar', 'encaixar1', 'encaixar2', 'encaixar3', 'pilula', 'apagar', 'ligar', 'desligar']);
      _pronto = true;
    } catch (e) {
      Registro.erro('Sons do editor: $e');
    }
  }

  static void tocar(Som s) {
    if (!Prefs.i.sonsEditor) return;
    ouvidos?.add(s);
    if (!_pronto) return;
    var nome = s.name;
    if (s == Som.encaixar) {
      // Nunca o mesmo tom duas vezes seguidas: dez blocos seguidos nao cansam.
      _ultimo = (_ultimo + _sorte.nextInt(2)) % 3 + 1;
      nome = 'encaixar$_ultimo';
    }
    _canal.invokeMethod<void>('tocar', nome).catchError((Object _) {});
  }
}
