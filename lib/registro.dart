import 'package:flutter/foundation.dart';

/// Erros que nao param a app. Nunca leva senha, sessao nem e-mail.
class Registro {
  static final linhas = ValueNotifier<List<String>>([]);

  static void erro(String texto) {
    debugPrint(texto);
    linhas.value = [texto, ...linhas.value.take(99)];
  }
}
