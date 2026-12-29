import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import 'abertura.dart';
import 'nuvem.dart';
import 'posts.dart';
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

/// Le a sessao guardada e adianta os posts, sem fazer a abertura esperar pela rede.
Future<void> _preparar() async {
  await Nuvem.i.carregar();
  unawaited(Posts.i.abrir());
}

class VeyraApp extends StatelessWidget {
  const VeyraApp({super.key, this.inicio});
  final Widget? inicio;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Veyra',
        debugShowCheckedModeBanner: false,
        theme: temaVeyra(),
        home: inicio ?? const Abertura(preparar: _preparar),
      );
}
