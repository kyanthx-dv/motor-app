import 'dart:async';

import 'package:veyra/lingua.dart';
import 'package:veyra/prefs.dart';

/// Os testes partem do portugues: o aparelho deles diz que e americano.
Future<void> testExecutable(FutureOr<void> Function() correr) async {
  Prefs.i.lingua = 'pt';
  porLingua('pt', 'pt');
  await correr();
}
