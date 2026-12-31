import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import 'abertura.dart';
import 'jogos.dart';
import 'nuvem.dart';
import 'plumas.dart';
import 'posts.dart';
import 'prefs.dart';
import 'registro.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PlatformDispatcher.instance.onError = (e, s) {
    Registro.erro('$e');
    return true;
  };
  await Prefs.i.carregar(); // antes de desenhar, para o tema certo aparecer logo
  runApp(const VeyraApp());
}

/// Le a sessao guardada e adianta os posts, sem fazer a abertura esperar pela rede.
Future<void> _preparar() async {
  await Nuvem.i.carregar();
  unawaited(Posts.i.abrir());
  unawaited(Jogos.i.abrir());
}

class VeyraApp extends StatefulWidget {
  const VeyraApp({super.key, this.inicio});
  final Widget? inicio;

  @override
  State<VeyraApp> createState() => _VeyraAppState();
}

class _VeyraAppState extends State<VeyraApp> {
  final _navegador = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    Prefs.i.addListener(_mudou);
  }

  @override
  void dispose() {
    Prefs.i.removeListener(_mudou);
    super.dispose();
  }

  // As cores nao vem do contexto: ao trocar o tema, redesenha-se tudo sem perder onde a pessoa estava.
  void _mudou() {
    void sujar(Element e) {
      e.markNeedsBuild();
      e.visitChildren(sujar);
    }

    setState(() {});
    (context as Element).visitChildren(sujar);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Veyra',
        navigatorKey: _navegador,
        debugShowCheckedModeBanner: false,
        theme: temaVeyra(),
        themeAnimationDuration: Duration.zero,
        builder: (c, filho) {
          final m = MediaQuery.of(c), p = Prefs.i;
          return MediaQuery(
            data: m.copyWith(
              disableAnimations: m.disableAnimations || p.menosAnimacoes,
              textScaler: p.letra == 1 ? m.textScaler : TextScaler.linear(m.textScaler.scale(1) * p.letra),
            ),
            child: FaixaDeAviso(navegador: _navegador, child: filho!),
          );
        },
        home: widget.inicio ?? const Abertura(preparar: _preparar),
      );
}
