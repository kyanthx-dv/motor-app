import 'package:flutter/material.dart';

enum Tema { noite, escuro, claro }

class Paleta {
  const Paleta(this.fundo, this.cartao, this.cartao2, this.linha, this.texto, this.texto2, this.menta, this.mentaEscura, this.mentaFundo, this.sobreMenta, this.erro);
  final Color fundo, cartao, cartao2, linha, texto, texto2, menta, mentaEscura, mentaFundo, sobreMenta, erro;

  static const de = {
    Tema.noite: Paleta(Color(0xFF0B1220), Color(0xFF121C30), Color(0xFF1C2943), Color(0xFF22304D), Color(0xFFF1F4F9), Color(0xFFA3B0C6), Color(0xFF6BE8BB), Color(0xFF3AA981), Color(0xFF15342D), Color(0xFF0B2A1F), Color(0xFFFF8B7E)),
    Tema.escuro: Paleta(Color(0xFF141416), Color(0xFF1D1E21), Color(0xFF2A2C30), Color(0xFF34363B), Color(0xFFF2F2F3), Color(0xFFACAEB5), Color(0xFF6BE8BB), Color(0xFF3AA981), Color(0xFF1D3A31), Color(0xFF0B2A1F), Color(0xFFFF8B7E)),
    Tema.claro: Paleta(Color(0xFFF4F7FA), Color(0xFFFFFFFF), Color(0xFFE7EDF4), Color(0xFFD5DDE8), Color(0xFF14203A), Color(0xFF55617A), Color(0xFF0E7A58), Color(0xFF0A5B41), Color(0xFFD5F0E5), Color(0xFFFFFFFF), Color(0xFFB3261E)),
  };
}

/// As cores do tema escolhido. Quem troca o tema redesenha a app toda (ver VeyraApp).
class Cores {
  static Tema tema = Tema.noite;
  static Paleta get atual => Paleta.de[tema]!;
  static Paleta get _p => atual;
  static bool get claro => tema == Tema.claro;

  static Color get fundo => _p.fundo;
  static Color get cartao => _p.cartao;
  static Color get cartao2 => _p.cartao2;
  static Color get linha => _p.linha;
  static Color get texto => _p.texto;
  static Color get texto2 => _p.texto2;
  static Color get menta => _p.menta;
  static Color get mentaEscura => _p.mentaEscura;
  static Color get mentaFundo => _p.mentaFundo;
  static Color get sobreMenta => _p.sobreMenta;
  static Color get erro => _p.erro;

  static const ambar = Color(0xFFFFC857);

  /// Fundo dos botoes por cima de uma imagem: igual em todos os temas.
  static const vidro = Color(0xCC0B1220);
}

/// Letra dos titulos; o resto usa Nunito.
TextStyle titulo(double tamanho) => TextStyle(fontFamily: 'Fredoka', fontWeight: FontWeight.w600, fontSize: tamanho, height: 1.22, color: Cores.texto);

const forte = TextStyle(fontWeight: FontWeight.w800);
TextStyle get apagado => TextStyle(color: Cores.texto2);

/// A partir desta largura a app usa a barra lateral (PC e tablet deitado).
const larguraPc = 900.0;
bool telaLarga(BuildContext c) => MediaQuery.sizeOf(c).width >= larguraPc;

ThemeData temaVeyra() {
  final canto = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  OutlineInputBorder borda(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));
  // O Material afasta as letras; a Nunito fica melhor sem isso.
  const z = TextStyle(letterSpacing: 0);
  return ThemeData(
    textTheme: const TextTheme(bodyLarge: z, bodyMedium: z, bodySmall: z, labelLarge: z, labelMedium: z, labelSmall: z, titleLarge: z, titleMedium: z, titleSmall: z),
    useMaterial3: true,
    brightness: Cores.claro ? Brightness.light : Brightness.dark,
    fontFamily: 'Nunito',
    scaffoldBackgroundColor: Cores.fundo,
    colorScheme: (Cores.claro ? const ColorScheme.light() : const ColorScheme.dark()).copyWith(primary: Cores.menta, onPrimary: Cores.sobreMenta, secondary: Cores.ambar, surface: Cores.cartao, onSurface: Cores.texto, error: Cores.erro),
    splashFactory: NoSplash.splashFactory,
    hoverColor: Cores.cartao2.withValues(alpha: 0.6),
    highlightColor: Colors.transparent,
    textSelectionTheme: TextSelectionThemeData(selectionColor: Cores.menta.withValues(alpha: 0.3), cursorColor: Cores.menta, selectionHandleColor: Cores.menta),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Cores.cartao,
      hintStyle: TextStyle(color: Cores.texto2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: borda(Cores.linha),
      enabledBorder: borda(Cores.linha),
      focusedBorder: borda(Cores.menta, 2),
      errorBorder: borda(Cores.erro),
      focusedErrorBorder: borda(Cores.erro, 2),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: Cores.menta, shape: canto, minimumSize: const Size(44, 44), textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800, fontSize: 15))),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: Cores.texto, minimumSize: const Size(44, 44), shape: canto)),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: Cores.cartao2, contentTextStyle: TextStyle(fontFamily: 'Nunito', color: Cores.texto, fontWeight: FontWeight.w700), shape: canto),
    dialogTheme: DialogThemeData(backgroundColor: Cores.cartao, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: Cores.menta),
    dividerTheme: DividerThemeData(color: Cores.linha, thickness: 1, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Cores.sobreMenta : Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Cores.menta : (Cores.claro ? const Color(0xFF9AA7BB) : Cores.linha)),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    scrollbarTheme: ScrollbarThemeData(thumbColor: WidgetStatePropertyAll(Cores.texto2.withValues(alpha: 0.5))),
  );
}
