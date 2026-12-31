import 'package:flutter/material.dart';

import 'tema.dart';

/// Le um caminho de SVG com letras absolutas (M, L, Q, C, Z).
Path caminhoSvg(String d) {
  final p = Path();
  for (final m in _pedaco.allMatches(d)) {
    final n = [for (final x in _numero.allMatches(m[2]!)) double.parse(x[0]!)];
    switch (m[1]) {
      case 'M':
        p.moveTo(n[0], n[1]);
      case 'L':
        p.lineTo(n[0], n[1]);
      case 'Q':
        p.quadraticBezierTo(n[0], n[1], n[2], n[3]);
      case 'C':
        p.cubicTo(n[0], n[1], n[2], n[3], n[4], n[5]);
      default:
        p.close();
    }
  }
  return p;
}

final _pedaco = RegExp(r'([MLQCZ])([^MLQCZ]*)');
final _numero = RegExp(r'-?[\d.]+');

/// Os icones da Veyra, num quadro de 24.
class Ic {
  static const coracao = 'M12 20C5 15 3.5 12 3.5 9C3.53 6.93 4.96 5.15 6.97 4.68C8.98 4.21 11.05 5.16 12 7C12.95 5.16 15.02 4.21 17.03 4.68C19.04 5.15 20.47 6.93 20.5 9C20.5 12 19 15 12 20Z';
  static const ajustes = 'M4 7L13 7M17 7L20 7M17.2 7C17.2 8.22 16.22 9.2 15 9.2C13.78 9.2 12.8 8.22 12.8 7C12.8 5.78 13.78 4.8 15 4.8C16.22 4.8 17.2 5.78 17.2 7M4 17L7 17M11 17L20 17M11.2 17C11.2 18.22 10.22 19.2 9 19.2C7.78 19.2 6.8 18.22 6.8 17C6.8 15.78 7.78 14.8 9 14.8C10.22 14.8 11.2 15.78 11.2 17';
  static const conversa = 'M4 5L20 5L20 16L13 16L8.5 20L8.5 16L4 16L4 5ZM8.5 10.5L8.51 10.5M12 10.5L12.01 10.5M15.5 10.5L15.51 10.5';
  static const toque = 'M9 11.5L9 5.5C9 4.67 9.67 4 10.5 4C11.33 4 12 4.67 12 5.5L12 10.5L16.8 11.6C17.9 11.9 18.6 12.9 18.4 14L17.6 18.4C17.4 19.6 16.4 20.5 15.2 20.5L11.8 20.5C10.9 20.5 10.1 20.1 9.6 19.4L6 14.6C5.5 13.9 5.7 13 6.4 12.6C7 12.2 7.7 12.3 8.2 12.8L9 13.6L9 11.5Z';
  static const blocos = 'M4 4L8 4L8 5.5L12 5.5L12 4L18 4L18 10L12 10L12 11.5L8 11.5L8 10L4 10L4 4ZM4 14L8 14L8 15.5L12 15.5L12 14L20 14L20 20L4 20L4 14Z';
  static const trocar = 'M8 10L12 6L16 10M8 14L12 18L16 14';
  static const mudo = 'M4 9L8 9L13 5L13 19L8 15L4 15L4 9ZM17 9.5L21.5 14.5M21.5 9.5L17 14.5';
  static const relogio = 'M12 20C16.42 20 20 16.42 20 12C20 7.58 16.42 4 12 4C7.58 4 4 7.58 4 12C4 16.42 7.58 20 12 20ZM12 8L12 12L15 14';
  static const estrela = 'M12 3L14.7 8.9L21 9.6L16.3 13.9L17.6 20.2L12 17L6.4 20.2L7.7 13.9L3 9.6L9.3 8.9L12 3Z';
  static const pluma = 'M20.9 2.7C9.7 3.6 4.7 9.2 6.2 15.7C6.4 16.5 6.8 17.2 7.3 17.3C15 18 20.6 12.5 20.9 2.7ZM3.3 20.8L14 10';
  static const comentar = 'M4 5L20 5L20 16L10 16L6 19.5L6 16L4 16L4 5Z';
  static const tocar = 'M7 4.5L7 19.5L19 12L7 4.5Z';
  static const mais = 'M12 5L12 19M5 12L19 12';
  static const seta = 'M9 5L16 12L9 19';
  static const voltar = 'M15 5L8 12L15 19';
  static const guardar = 'M6 4L18 4L18 20L12 15.5L6 20L6 4Z';
  static const buscar = 'M10.5 17C14.09 17 17 14.09 17 10.5C17 6.91 14.09 4 10.5 4C6.91 4 4 6.91 4 10.5C4 14.09 6.91 17 10.5 17ZM15.5 15.5L20 20';
  static const sino = 'M6 17L6 10.5C6 7.19 8.69 4.5 12 4.5C15.31 4.5 18 7.19 18 10.5L18 17L19.5 18.5L4.5 18.5L6 17ZM10 21L14 21';
  static const lapis = 'M4 20L5 15.5L16 4.5L19.5 8L8.5 19L4 20Z';
  static const config = 'M12 15.2C13.77 15.2 15.2 13.77 15.2 12C15.2 10.23 13.77 8.8 12 8.8C10.23 8.8 8.8 10.23 8.8 12C8.8 13.77 10.23 15.2 12 15.2ZM19 12.9L19 11.1L21 9.6L19 6.2L16.7 7.1L15.1 6.2L14.7 4L9.3 4L8.9 6.2L7.3 7.1L5 6.2L3 9.6L5 11.1L5 12.9L3 14.4L5 17.8L7.3 16.9L8.9 17.8L9.3 20L14.7 20L15.1 17.8L16.7 16.9L19 17.8L21 14.4L19 12.9Z';
  static const inicio = 'M4 11L12 4L20 11L20 20L14.5 20L14.5 14L9.5 14L9.5 20L4 20L4 11Z';
  static const comunidade = 'M4 4L16 4L16 13L8 13L4 16.5L4 4ZM19 9L20.5 9L20.5 20.5L16.5 17L9.5 17';
  static const videos = 'M4 5L20 5L20 19L4 19L4 5ZM10 9L10 15L15 12L10 9Z';
  static const fechar = 'M6 6L18 18M18 6L6 18';
  static const certo = 'M5 12.5L9.5 17L19 7.5';
  static const imagem = 'M4 5L20 5L20 19L4 19L4 5ZM4 15L9 11L13 14L16 12L20 15';
  static const bandeira = 'M6 21L6 4M6 5L18 5L15 9L18 13L6 13';
  static const bloquear = 'M12 20C16.42 20 20 16.42 20 12C20 7.58 16.42 4 12 4C7.58 4 4 7.58 4 12C4 16.42 7.58 20 12 20ZM6.5 6.5L17.5 17.5';
  static const escudo = 'M12 4L19 6.5L19 12C19 16 16 19 12 20.5C8 19 5 16 5 12L5 6.5L12 4ZM9 12L11.2 14.2L15.2 10';
  static const documento = 'M6 3.5L14 3.5L18 7.5L18 20.5L6 20.5L6 3.5ZM9 11L15 11M9 15L15 15';
  static const pontos = 'M5 12L5.01 12M12 12L12.01 12M19 12L19.01 12';
  static const olho = 'M2.5 12C5 7.5 8.3 5.5 12 5.5C15.7 5.5 19 7.5 21.5 12C19 16.5 15.7 18.5 12 18.5C8.3 18.5 5 16.5 2.5 12ZM12 14.8C13.55 14.8 14.8 13.55 14.8 12C14.8 10.45 13.55 9.2 12 9.2C10.45 9.2 9.2 10.45 9.2 12C9.2 13.55 10.45 14.8 12 14.8Z';
  static const olhoFechado = 'M2.5 12C5 7.5 8.3 5.5 12 5.5C15.7 5.5 19 7.5 21.5 12C19 16.5 15.7 18.5 12 18.5C8.3 18.5 5 16.5 2.5 12ZM12 14.8C13.55 14.8 14.8 13.55 14.8 12C14.8 10.45 13.55 9.2 12 9.2C10.45 9.2 9.2 10.45 9.2 12C9.2 13.55 10.45 14.8 12 14.8ZM4 4L20 20';
  static const enviar = 'M4 12L20 4L14 20L11 14L4 12Z';
  static const pessoa = 'M12 12C14.21 12 16 10.21 16 8C16 5.79 14.21 4 12 4C9.79 4 8 5.79 8 8C8 10.21 9.79 12 12 12ZM4.5 20C5.5 16 8.5 14.5 12 14.5C15.5 14.5 18.5 16 19.5 20';
  static const paleta = 'M12 4C7.58 4 4 7.58 4 12C4 16.42 7.58 20 12 20C13.5 20 14 19 13.5 17.8C12.9 16.3 13.9 15 15.5 15L18 15C18.59 15.01 19.15 14.76 19.53 14.31C19.92 13.87 20.09 13.28 20 12.7C19.5 7.5 16 4 12 4ZM8 11L8.01 11M11 8L11.01 8M15 9L15.01 9';
  static const ajuda = 'M12 20C16.42 20 20 16.42 20 12C20 7.58 16.42 4 12 4C7.58 4 4 7.58 4 12C4 16.42 7.58 20 12 20ZM9.5 9.5C9.5 8.12 10.62 7 12 7C13.38 7 14.5 8.12 14.5 9.5C14.5 11.3 12 11.5 12 13M12 16.3L12.01 16.3';
  static const criar = 'M5 3.5L19 3.5C19.83 3.5 20.5 4.17 20.5 5L20.5 19C20.5 19.83 19.83 20.5 19 20.5L5 20.5C4.17 20.5 3.5 19.83 3.5 19L3.5 5C3.5 4.17 4.17 3.5 5 3.5ZM12 8L12 16M8 12L16 12';
  static const pincel = 'M4 20C7 20 9 19 9 16.5L19.5 6L18 4.5L7.5 15C5 15 4 17 4 20Z';
  static const borracha = 'M8 19L4 15L14 5L20 11L12 19L8 19ZM9 10L15 16M8 19L20 19';
  static const balde = 'M5 12L12 5L19 12L12 19L5 12ZM12 5L9.5 2.5M20 15C21.5 17 21.5 19 20 19C18.5 19 18.5 17 20 15Z';
  static const gotas = 'M14 6L18 10M12.5 7.5L16.5 11.5L8 20L4 20L4 16L12.5 7.5ZM15 5L16.5 3.5C17.33 2.67 18.67 2.67 19.5 3.5C20.33 4.33 20.33 5.67 19.5 6.5L18 8';
  static const formas = 'M4 4L13 4L13 13L4 13L4 4ZM15.5 21C18.54 21 21 18.54 21 15.5C21 12.46 18.54 10 15.5 10C12.46 10 10 12.46 10 15.5C10 18.54 12.46 21 15.5 21Z';
  static const selecionar = 'M4 8L4 4L8 4M16 4L20 4L20 8M20 16L20 20L16 20M8 20L4 20L4 16';
  static const desfazer = 'M9 7L5 11L9 15M5 11L14 11C16.76 11 19 13.24 19 16C19 18.76 16.76 21 14 21L12 21';
  static const refazer = 'M15 7L19 11L15 15M19 11L10 11C7.24 11 5 13.24 5 16C5 18.76 7.24 21 10 21L12 21';
  static const camadas = 'M12 4L20 8.5L12 13L4 8.5L12 4ZM4 13L12 17.5L20 13';
  static const menos = 'M5 12L19 12';
  static const cima = 'M6 15L12 9L18 15';
  static const baixo = 'M6 9L12 15L18 9';
  static const juntar = 'M4 8L20 8M4 16L20 16M12 3L12 6M12 21L12 18M10 11L12 13L14 11';
  static const retangulo = 'M4 6L20 6L20 18L4 18L4 6Z';
  static const elipse = 'M12 19C16.42 19 20 15.87 20 12C20 8.13 16.42 5 12 5C7.58 5 4 8.13 4 12C4 15.87 7.58 19 12 19Z';
  static const linha = 'M5 19L19 5';
  static const varinha = 'M4 20L14 10M17 3L17 7M15 5L19 5M20 11L20 14M18.5 12.5L21.5 12.5';
  static const virarH = 'M12 4L12 20M9 7L4 17L9 17L9 7ZM15 7L20 17L15 17L15 7Z';
  static const virarV = 'M4 12L20 12M7 9L17 4L17 9L7 9ZM7 15L17 20L17 15L7 15Z';
  static const girar = 'M19 12C18.98 15.28 16.69 18.11 13.49 18.8C10.28 19.5 7.03 17.88 5.65 14.9C4.27 11.93 5.14 8.39 7.75 6.4C10.35 4.41 13.99 4.49 16.5 6.6M17 3L17 7L13 7';
  static const grade = 'M4 4L20 4L20 20L4 20L4 4ZM4 9.3L20 9.3M4 14.7L20 14.7M9.3 4L9.3 20M14.7 4L14.7 20';
  static const baixar = 'M12 4L12 15M8 11L12 15L16 11M5 20L19 20';
  static const animar = 'M3 12L7 12L10 5L14 19L17 12L21 12';
  static const letra = 'M4 6L20 6M4 12L15 12M4 18L11 18';
  static const sair = 'M10 4L5 4L5 20L10 20M14 8L18 12L14 16M18 12L9 12';
  static const lixo = 'M5 7L19 7M9 7L9 4.5L15 4.5L15 7M7 7L8 20L16 20L17 7M10.5 11L10.5 16M13.5 11L13.5 16';
  static const cadeado = 'M6 11L18 11L18 20L6 20L6 11ZM8.5 11L8.5 8C8.5 6.07 10.07 4.5 12 4.5C13.93 4.5 15.5 6.07 15.5 8L15.5 11';
  static const aviso = 'M12 4L21 20L3 20L12 4ZM12 10L12 14M12 17L12.01 17';
  static const abrir = 'M14 5L19 5L19 10M19 5L11 13M17 14L17 19L5 19L5 7L10 7';
  static const pausa = 'M8 5L8 19M16 5L16 19';
  static const controle = 'M7 8L17 8C19.2 8 21 9.8 21 12L21 14C21 15.66 19.66 17 18 17C16.9 17 16 16.5 15.5 15.7L14.5 14L9.5 14L8.5 15.7C8 16.5 7.1 17 6 17C4.34 17 3 15.66 3 14L3 12C3 9.8 4.8 8 7 8ZM8 10L8 13M6.5 11.5L9.5 11.5M16 11.5L16.01 11.5';
  static const podio = 'M4 20L4 12L9 12L9 20M9 20L9 5L15 5L15 20M15 20L15 9L20 9L20 20M3 20L21 20';
  static const cubo = 'M4 7L12 3L20 7L20 17L12 21L4 17L4 7ZM4 7L12 11L20 7M12 11L12 21';
  static const globo = 'M12 20C16.42 20 20 16.42 20 12C20 7.58 16.42 4 12 4C7.58 4 4 7.58 4 12C4 16.42 7.58 20 12 20ZM4 12L20 12M12 4C15 7 15 17 12 20C9 17 9 7 12 4Z';
  static const elo = 'M9.5 14.5L14.5 9.5M11 7L13.5 4.5C15.16 2.84 17.84 2.84 19.5 4.5C21.16 6.16 21.16 8.84 19.5 10.5L17 13M13 17L10.5 19.5C8.84 21.16 6.16 21.16 4.5 19.5C2.84 17.84 2.84 15.16 4.5 13.5L7 11';
  static const compartilhar = 'M12 15L12 4M8 7.5L12 4L16 7.5M5 12L5 20L19 20L19 12';
  static const copiar = 'M9 9L20 9L20 20L9 20L9 9ZM15 9L15 4L4 4L4 15L9 15';
}

class Icone extends StatelessWidget {
  const Icone(this.desenho, {super.key, this.tamanho = 24, this.cor, this.cheio = false});
  final String desenho;
  final double tamanho;
  final Color? cor;
  final bool cheio;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(tamanho), painter: _PintaIcone(desenho, cor ?? IconTheme.of(context).color ?? Cores.texto, cheio));
}

class _PintaIcone extends CustomPainter {
  _PintaIcone(this.d, this.cor, this.cheio);
  final String d;
  final Color cor;
  final bool cheio;
  static final _lidos = <String, Path>{};

  @override
  void paint(Canvas c, Size s) {
    final p = _lidos[d] ??= caminhoSvg(d);
    c.scale(s.width / 24);
    if (cheio) c.drawPath(p, Paint()..color = cor);
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = d == Ic.pontos ? 3.2 : 1.9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = cor);
  }

  @override
  bool shouldRepaint(_PintaIcone o) => o.d != d || o.cor != cor || o.cheio != cheio;
}

/// O passaro da Veyra, foto de quem ainda nao pos a sua.
class Passaro {
  static const fundos = [Color(0xFFA9D8F5), Color(0xFFF6C9A8), Color(0xFFCDBDF2), Color(0xFFBFE8C9), Color(0xFFF5DC95), Color(0xFFF2BBCB)];

  /// A cor depende do nome, para nao mudar entre aberturas.
  static Color fundoDe(String usuario) => fundos[usuario.codeUnits.fold<int>(0, (a, b) => a + b) % fundos.length];

  static final _pecas = [
    ('M8 96C8 76 20 66 38 64L64 66C78 70 86 82 87 96Z', 0xFF16305F),
    ('M50 96C62 92 70 82 71 69C79 74 86 84 87 96Z', 0xFF6BE8BB),
    ('M27 34C18 30 11 23 8 13C19 14 27 17 33 22C31 16 32 11 35 6C43 9 49 14 53 20C70 22 80 33 80 47C80 63 68 73 52 73C34 73 22 62 22 47C22 42 24 38 27 34Z', 0xFF21427F),
    ('M27 34C18 30 11 23 8 13C19 14 27 17 33 22C31 16 32 11 35 6C43 9 49 14 53 20C44 21 34 26 27 34Z', 0xFF2E58A3),
    ('M76 42C84 42 91 46 93 52C86 57 79 58 72 56C75 51 76 47 76 42Z', 0xFF6BE8BB),
  ].map((x) => (caminhoSvg(x.$1), Color(x.$2))).toList();

  static final _pergunta = caminhoSvg('M51 53.1Q49.3 53.1 48.6 52.6Q47.8 52.1 47.7 51.4Q47.5 50.6 47.5 49.8L47.5 48Q47.5 46.6 48 45.8Q48.6 45 49.4 44.4Q50.3 43.9 51.2 43.5Q52.2 43.1 53 42.6Q53.9 42.1 54.4 41.4Q55 40.6 55 39.3Q55 37.5 53.9 36.5Q52.9 35.6 50.7 35.6Q49.7 35.6 49 35.9Q48.2 36.2 47.8 36.6Q47.3 37.1 47.1 37.6Q46.7 38.8 46.2 39.5Q45.6 40.2 44.8 40.4Q44 40.5 42.7 40Q41.3 39.5 40.7 38.9Q40 38.4 40 37.6Q39.9 36.9 40.3 35.7Q40.4 35.3 40.8 34.5Q41.2 33.6 41.9 32.7Q42.6 31.7 43.8 30.8Q45 29.9 46.7 29.2Q48.4 28.6 50.7 28.6Q54 28.6 56.5 30Q59 31.4 60.4 33.8Q61.8 36.1 61.8 39.2Q61.8 41.2 61.2 42.8Q60.6 44.3 59.7 45.4Q58.7 46.5 57.7 47.2Q56.6 47.8 55.7 48.2Q54.8 48.6 54.2 48.8L54.6 48.1L54.6 50.1Q54.6 50.9 54.4 51.6Q54.2 52.3 53.4 52.7Q52.7 53.1 51 53.1ZM50.9 64.5Q48.4 64.5 47.6 63.5Q46.8 62.6 46.8 60.4Q46.8 59.5 47 58.5Q47.2 57.5 48 57Q48.9 56.4 50.9 56.4Q53.5 56.4 54.2 57.3Q55 58.2 55 60.5Q55 61.4 54.9 62.3Q54.7 63.2 53.8 63.9Q52.9 64.5 50.9 64.5Z');

  /// [semCara]: a foto de quem ainda nao escolheu a sua, com um ? no lugar da cara.
  static void pintar(Canvas c, double lado, Color fundo, {bool semCara = false}) {
    c.save();
    c.scale(lado / 96);
    c.drawRect(const Rect.fromLTWH(0, 0, 96, 96), Paint()..color = fundo);
    for (final (p, cor) in _pecas.take(semCara ? 4 : 5)) {
      c.drawPath(p, Paint()..color = cor);
    }
    if (semCara) {
      c.drawPath(_pergunta, Paint()..color = Colors.white);
      return c.restore();
    }
    c.drawOval(Rect.fromCenter(center: const Offset(60, 44), width: 14.4, height: 20), Paint()..color = Colors.white);
    c.drawOval(Rect.fromCenter(center: const Offset(62.2, 45.5), width: 7.2, height: 11.2), Paint()..color = const Color(0xFF0E1B36));
    c.drawCircle(const Offset(63.4, 42.6), 1.5, Paint()..color = Colors.white);
    c.restore();
  }
}

class PintaPassaro extends CustomPainter {
  const PintaPassaro(this.fundo, {this.semCara = false});
  final Color fundo;
  final bool semCara;

  @override
  void paint(Canvas c, Size s) => Passaro.pintar(c, s.width, fundo, semCara: semCara);

  @override
  bool shouldRepaint(PintaPassaro o) => o.fundo != fundo || o.semCara != semCara;
}
