import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'prefs.dart';
import 'registro.dart';

enum Som { pegar, encaixar, pilula, apagar, ligar, desligar }

/// Os sons do editor (feitos por `ferramentas/sons.py`). Um que falhe nunca atrapalha quem esta a criar.
class Sons {
  static const _canal = MethodChannel('veyra/som');
  static const jeitos = {'macio': ('Macio', 'Madeira e feltro. O mais calmo.'), 'estalo': ('Estalo', 'Como peças de montar.'), 'gota': ('Gota', 'Uma bolha de água.')};
  static bool _pronto = false;
  static int _nota = 0;
  static DateTime _ultimo = DateTime(2000);

  /// Nos testes: o que se teria ouvido.
  static List<Som>? ouvidos;

  static Future<void> preparar() async {
    if (_pronto || !Platform.isAndroid) return;
    try {
      await _canal.invokeMethod<void>('carregar', [
        for (final j in jeitos.keys)
          for (final s in const ['pegar', 'encaixar1', 'encaixar2', 'encaixar3', 'encaixar4', 'encaixar5', 'pilula', 'apagar', 'ligar', 'desligar']) '${j}_$s',
      ]);
      _pronto = true;
    } catch (e) {
      Registro.erro('Sons do editor: $e');
    }
  }

  /// Quem encaixa varios seguidos ouve a nota subir e descer; depois de uma pausa recomeca da primeira.
  @visibleForTesting
  static int nota(DateTime agora) {
    _nota = agora.difference(_ultimo) < const Duration(seconds: 5) ? _nota + 1 : 0;
    _ultimo = agora;
    final k = _nota % 8;
    return (k < 5 ? k : 8 - k) + 1;
  }

  static void tocar(Som s) {
    if (!Prefs.i.sonsEditor) return;
    ouvidos?.add(s);
    _mandar(s == Som.encaixar ? 'encaixar${nota(DateTime.now())}' : s.name);
  }

  /// Ouvir um som do jogo, do principio. Um de cada vez.
  static Future<void> ouvir(File f) async {
    if (!Platform.isAndroid) return;
    try {
      await _canal.invokeMethod<void>('ouvir', f.path);
    } catch (e) {
      Registro.erro('Ouvir som: $e');
    }
  }

  static void calar() {
    if (Platform.isAndroid) _canal.invokeMethod<void>('calar').catchError((Object _) {});
  }

  /// Para escolher: tres encaixes seguidos do jeito que esta marcado.
  static Future<void> amostra() async {
    for (var i = 1; i <= 3; i++) {
      _mandar('encaixar$i');
      await Future<void>.delayed(const Duration(milliseconds: 190));
    }
  }

  static void _mandar(String nome) {
    final v = Prefs.i.somVolume;
    if (!_pronto || v <= 0) return;
    // O ouvido nao sente o volume em linha reta.
    _canal.invokeMethod<void>('tocar', {'nome': '${Prefs.i.somJeito}_$nome', 'volume': v * v}).catchError((Object _) {});
  }
}
