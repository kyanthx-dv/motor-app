import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import 'abertura.dart';
import 'nuvem.dart';
import 'registro.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PlatformDispatcher.instance.onError = (e, s) {
    Registro.erro('$e');
    return true;
  };
  runApp(const VeyraApp());
}

class VeyraApp extends StatelessWidget {
  const VeyraApp({super.key, this.inicio});
  final Widget? inicio;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Veyra',
        debugShowCheckedModeBanner: false,
        theme: temaVeyra(),
        home: inicio ?? Abertura(preparar: Nuvem.i.carregar),
      );
}
