import 'package:flutter/material.dart';

/// Paleta da Veyra: a mesma dos desenhos aprovados.
class Cores {
  static const fundo = Color(0xFF0B1220);
  static const cartao = Color(0xFF141F35);
  static const cartao2 = Color(0xFF1F2D4A);
  static const borda = Color(0xFF2E4068);
  static const linha = Color(0xFF1B2944);
  static const texto = Color(0xFFF2F5F9);
  static const texto2 = Color(0xFFA9B6CC);
  static const menta = Color(0xFF6BE8BB);
  static const mentaEscura = Color(0xFF3AA981);
  static const mentaFundo = Color(0xFF17362F);
  static const sobreMenta = Color(0xFF0B2A1F);
  static const ambar = Color(0xFFFFC857);
  static const erro = Color(0xFFFF8B7E);
}

/// Letra dos titulos; o resto usa Nunito.
TextStyle titulo(double tamanho) => TextStyle(fontFamily: 'Fredoka', fontWeight: FontWeight.w600, fontSize: tamanho, height: 1.22, color: Cores.texto);

const forte = TextStyle(fontWeight: FontWeight.w800);
const apagado = TextStyle(color: Cores.texto2);

/// A partir desta largura a app usa a barra lateral (PC e tablet deitado).
const larguraPc = 900.0;
bool telaLarga(BuildContext c) => MediaQuery.sizeOf(c).width >= larguraPc;

ThemeData temaVeyra() {
  final canto = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  OutlineInputBorder borda(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Nunito',
    scaffoldBackgroundColor: Cores.fundo,
    colorScheme: const ColorScheme.dark(primary: Cores.menta, onPrimary: Cores.sobreMenta, secondary: Cores.ambar, surface: Cores.cartao, onSurface: Cores.texto, error: Cores.erro),
    splashFactory: NoSplash.splashFactory,
    hoverColor: Cores.cartao2.withValues(alpha: 0.6),
    highlightColor: Colors.transparent,
    textSelectionTheme: const TextSelectionThemeData(cursorColor: Cores.menta, selectionHandleColor: Cores.menta),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Cores.cartao,
      hintStyle: const TextStyle(color: Cores.texto2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: borda(Cores.borda),
      enabledBorder: borda(Cores.borda),
      focusedBorder: borda(Cores.menta, 2),
      errorBorder: borda(Cores.erro),
      focusedErrorBorder: borda(Cores.erro, 2),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: Cores.menta, shape: canto, minimumSize: const Size(44, 44), textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800, fontSize: 15))),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: Cores.texto, minimumSize: const Size(44, 44), shape: canto)),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: Cores.cartao2, contentTextStyle: const TextStyle(fontFamily: 'Nunito', color: Cores.texto, fontWeight: FontWeight.w700), shape: canto),
    dialogTheme: DialogThemeData(backgroundColor: Cores.cartao, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Cores.menta),
    dividerTheme: const DividerThemeData(color: Cores.linha, thickness: 1, space: 1),
    scrollbarTheme: ScrollbarThemeData(thumbColor: WidgetStatePropertyAll(Cores.borda.withValues(alpha: 0.8))),
  );
}
