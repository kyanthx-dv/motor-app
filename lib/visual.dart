import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'icones.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'tema.dart';

/// Os enfeites do perfil: moldura da foto, tema e efeito. Os da casa estao desenhados aqui; os feitos no
/// Painel da equipe chegam como uma receita (forma, cores, quantos) e desenham-se com as mesmas pecas.

// ------------------------------------------------------------------ o que cada pessoa usa
class Visual {
  const Visual({this.moldura, this.tema, this.efeito, this.nome, this.fonte, this.selo = false});
  Visual.de(Object? j)
      : moldura = j is Map ? j['moldura'] : null,
        tema = j is Map ? j['tema'] : null,
        efeito = j is Map ? j['efeito'] : null,
        nome = j is Map ? j['nome'] : null,
        fonte = j is Map ? j['fonte'] : null,
        selo = j is Map && j['selo'] == true;

  /// O id de um da casa, ou a receita (um mapa com `id`).
  final Object? moldura, tema, efeito, nome, fonte;

  /// Verificado pela Veyra (e quis mostrar).
  final bool selo;
  static const tipos = ['moldura', 'tema', 'efeito', 'nome', 'fonte'];
  static const nenhum = Visual();
  static String? id(Object? x) => x is String ? x : (x is Map ? x['id'] as String? : null);
  Visual com(String tipo, Object? x) => Visual(moldura: tipo == 'moldura' ? x : moldura, tema: tipo == 'tema' ? x : tema, efeito: tipo == 'efeito' ? x : efeito, nome: tipo == 'nome' ? x : nome, fonte: tipo == 'fonte' ? x : fonte, selo: selo);
  Object? operator [](String tipo) => switch (tipo) { 'moldura' => moldura, 'tema' => tema, 'nome' => nome, 'fonte' => fonte, _ => efeito };
}

/// As molduras de quem aparece na app. Cada foto pede a sua; os pedidos do mesmo quadro vao juntos.
class Visuais extends ChangeNotifier {
  Visuais._();
  static final i = Visuais._();
  final _de = <String, (Visual, DateTime)>{};
  final _falta = <String>{};
  bool _marcado = false;
  DateTime? _parado;

  Visual? de(String usuario) {
    final x = _de[usuario];
    if ((x == null || DateTime.now().difference(x.$2).inMinutes >= 5) && Nuvem.usuarioValido(usuario) && !_falta.contains(usuario)) {
      _falta.add(usuario);
      if (!_marcado) {
        _marcado = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _pedir());
      }
    }
    return x?.$1;
  }

  Future<void> _pedir() async {
    _marcado = false;
    final l = [..._falta];
    // Sem internet nao se insiste a cada quadro.
    if (l.isEmpty || (_parado != null && DateTime.now().difference(_parado!).inSeconds < 30)) return _falta.clear();
    try {
      final r = await Nuvem.i.visuaisDe(l), agora = DateTime.now();
      _parado = null;
      for (final u in l) {
        _de[u] = (Visual.de(r[u]), agora);
      }
      if (l.any((u) => _de[u]!.$1.moldura != null || _de[u]!.$1.nome != null || _de[u]!.$1.fonte != null || _de[u]!.$1.selo)) notifyListeners();
    } on ErroNuvem {
      _parado = DateTime.now();
    }
    _falta.removeAll(l);
  }

  void mudou(String usuario, Visual v) {
    final selo = v.selo || (_de[usuario]?.$1.selo ?? false);
    _de[usuario] = (Visual(moldura: v.moldura, tema: v.tema, efeito: v.efeito, nome: v.nome, fonte: v.fonte, selo: selo), DateTime.now());
    notifyListeners();
  }

  void limpar() {
    _de.clear();
    _falta.clear();
    _parado = null;
  }
}

// ------------------------------------------------------------------ receitas
Color? corDe(Object? x) {
  if (x is! String || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(x)) return null;
  return Color(0xFF000000 | int.parse(x.substring(1), radix: 16));
}

List<Color> _cores(Object? x, List<Color> senao) {
  final l = [for (final c in x is List ? x.take(6) : const []) if (corDe(c) case final k?) k];
  return l.isEmpty ? senao : l;
}

double _num(Object? x, double min, double max, double senao) => x is num && x.isFinite ? x.toDouble().clamp(min, max) : senao;

/// As formas que caem, sobem ou rodeiam a foto.
const formas = {'pluma': 'Pluma', 'folha': 'Folha', 'estrela': 'Estrela', 'coracao': 'Coração', 'floco': 'Floco', 'bolha': 'Bolha', 'confete': 'Confete'};

/// Os fundos animados.
const cenas = {'estrelas': 'Estrelas', 'aurora': 'Aurora', 'bolhas': 'Mar', 'chamas': 'Chamas', 'fogos': 'Fogos'};

class TemaPerfil {
  const TemaPerfil(this.cima, this.baixo, this.cor);
  final Color cima, baixo, cor;

  static const daCasa = {
    't_floresta': TemaPerfil(Color(0xFF0E2A20), Color(0xFF0A1712), Color(0xFF8CE99A)),
    't_oceano': TemaPerfil(Color(0xFF0B2F4A), Color(0xFF071626), Color(0xFF6FD3FF)),
    't_doce': TemaPerfil(Color(0xFF43213F), Color(0xFF1E1230), Color(0xFFFFA6D5)),
    't_brasa': TemaPerfil(Color(0xFF40190F), Color(0xFF190B0A), Color(0xFFFFB066)),
    't_poente': TemaPerfil(Color(0xFF4A2350), Color(0xFF1B1433), Color(0xFFFFB27A)),
    't_galaxia': TemaPerfil(Color(0xFF27175A), Color(0xFF0B0A22), Color(0xFFBFA6FF)),
  };

  static TemaPerfil? de(Object? x) {
    if (x is String) return daCasa[x];
    if (x is! Map) return null;
    final a = corDe(x['cima']), b = corDe(x['baixo']);
    return a == null ? null : TemaPerfil(a, b ?? a, corDe(x['cor']) ?? const Color(0xFF6BE8BB));
  }

  // No tema claro da app a letra e escura: o tema fica em pastel, para se ler sempre.
  static Color _tom(Color c) => Cores.claro ? Color.lerp(c, Colors.white, 0.86)! : c;
  Color get fundo => _tom(cima);
  Color get fundo2 => _tom(baixo);
  Color get destaque => Cores.claro ? Color.lerp(cor, Colors.black, 0.52)! : cor;
  Color get cartao => Cores.claro ? Colors.white.withValues(alpha: 0.72) : Color.lerp(cima, Colors.white, 0.09)!;
  Color get cartao2 => Cores.claro ? Color.lerp(cima, Colors.white, 0.74)! : Color.lerp(cima, Colors.white, 0.17)!;
}

/// [modo]: cai, sobe, fundo ou asas. [segundos] 0 = sempre; senao toca ao abrir e da lugar ao tema.
class EfeitoPerfil {
  const EfeitoPerfil({required this.modo, this.forma = 'pluma', this.cena = 'estrelas', this.cores = const [], this.quantos = 14, this.veloz = 1, this.segundos = 0});
  final String modo, forma, cena;
  final List<Color> cores;
  final int quantos, segundos;
  final double veloz;

  static const daCasa = {
    'e_outono': EfeitoPerfil(modo: 'cai', forma: 'folha', cores: [Color(0xFFE8743B), Color(0xFFF2A541), Color(0xFFC94F3D), Color(0xFFF2C14E)], quantos: 16),
    'e_plumas': EfeitoPerfil(modo: 'cai', cores: [Color(0xFFFFC857), Color(0xFF6BE8BB), Color(0xFFFFE6A6)], quantos: 14),
    'e_estrelas': EfeitoPerfil(modo: 'fundo', cena: 'estrelas', cores: [Color(0xFFCFEFFF), Color(0xFF8FE9FF)]),
    'e_bolhas': EfeitoPerfil(modo: 'fundo', cena: 'bolhas', cores: [Color(0xFF9BE3FF), Color(0xFF4FB4E6)]),
    'e_fogos': EfeitoPerfil(modo: 'fundo', cena: 'fogos', cores: [Color(0xFFFFC857), Color(0xFFFF7BAC), Color(0xFF6BE8BB), Color(0xFF8FB8FF)], segundos: 8),
    'e_aurora': EfeitoPerfil(modo: 'fundo', cena: 'aurora', cores: [Color(0xFF4CF0B0), Color(0xFF4FA8FF), Color(0xFFA77BFF)]),
    'e_chamas': EfeitoPerfil(modo: 'fundo', cena: 'chamas', cores: [Color(0xFFFF5A2B), Color(0xFFFF9A3D), Color(0xFFFFD36B)]),
    'e_asas': EfeitoPerfil(modo: 'asas', cores: [Color(0xFF2E8F73), Color(0xFF46BE98), Color(0xFF6BE8BB)]),
  };

  static EfeitoPerfil? de(Object? x) {
    if (x is String) return daCasa[x];
    if (x is! Map) return null;
    final m = '${x['modo']}';
    return EfeitoPerfil(
      modo: const {'cai', 'sobe', 'fundo', 'asas'}.contains(m) ? m : 'cai',
      forma: formas.containsKey(x['forma']) ? x['forma'] as String : 'estrela',
      cena: cenas.containsKey(x['cena']) ? x['cena'] as String : 'estrelas',
      cores: _cores(x['cores'], const [Color(0xFF6BE8BB)]),
      quantos: _num(x['quantos'], 4, 40, 14).round(),
      veloz: _num(x['veloz'], 0.4, 2.5, 1),
      segundos: _num(x['segundos'], 0, 20, 0).round(),
    );
  }

  Color cor(int i) => cores.isEmpty ? const Color(0xFF6BE8BB) : cores[i % cores.length];
}

class MolduraFeita {
  const MolduraFeita(this.anel, this.forma, this.cores, this.quantos, this.gira);
  final Color anel;
  final String forma;
  final List<Color> cores;
  final int quantos;
  final bool gira;

  static MolduraFeita? de(Object? x) => x is! Map
      ? null
      : MolduraFeita(corDe(x['anel']) ?? const Color(0xFFFFC857), formas.containsKey(x['forma']) ? x['forma'] as String : 'estrela', _cores(x['cores'], const [Color(0xFFFFC857)]), _num(x['quantos'], 3, 18, 8).round(), x['gira'] == true);
}

/// A cor do anel, para as fotos pequenas onde o desenho nao se via.
Color corDaMoldura(Object? m) => switch (m) {
      'm_blocos' => const Color(0xFF8672C9),
      'm_outono' => const Color(0xFFE8743B),
      'm_vagalumes' => const Color(0xFF7FD06B),
      'm_cometa' => const Color(0xFF6FB2FF),
      'm_asas' => const Color(0xFF6BE8BB),
      'm_lua' => const Color(0xFFF4E3AE),
      'm_cristais' => const Color(0xFFA98BFF),
      Map() => MolduraFeita.de(m)!.anel,
      _ => const Color(0xFFFFC857),
    };

/// As letras do nome: a familia, e quanto se ajusta o tamanho para todas parecerem do mesmo.
const fontesDoNome = {
  'f_pincel': ('NomePincel', 0.92),
  'f_quadrinhos': ('NomeQuadrinhos', 1.2),
  'f_manuscrita': ('NomeManuscrita', 1.26),
  'f_pixel': ('NomePixel', 0.72),
  'f_futuro': ('NomeFuturo', 0.88),
  'f_terror': ('NomeTerror', 1.18),
};

TextStyle _comFonte(TextStyle e, Object? fonte) => switch (fontesDoNome[fonte]) { (final f, final k) => e.copyWith(fontFamily: f, fontSize: (e.fontSize ?? 15) * k, height: 1.3, fontWeight: FontWeight.w400), _ => e };

/// [modo]: brilho (a cor corre), neon (pulsa), escrito (letra a letra) ou onda (as letras balancam).
class NomeEnfeitado {
  const NomeEnfeitado(this.modo, this.cores);
  final String modo;
  final List<Color> cores;

  static const daCasa = {
    'n_onda': NomeEnfeitado('onda', [Color(0xFF6BE8BB), Color(0xFF6FD3FF)]),
    'n_escrito': NomeEnfeitado('escrito', [Color(0xFFFFE6A6)]),
    'n_gelo': NomeEnfeitado('brilho', [Color(0xFF8FE9FF), Color(0xFFFFFFFF), Color(0xFF6FB2FF)]),
    'n_ouro': NomeEnfeitado('brilho', [Color(0xFFFFC857), Color(0xFFFFF3CF), Color(0xFFE79A2B)]),
    'n_neon': NomeEnfeitado('neon', [Color(0xFFFF7BE5), Color(0xFF8FE9FF)]),
    'n_fogo': NomeEnfeitado('fogo', [Color(0xFFFFE27A), Color(0xFFFF9A3D), Color(0xFFFF4B2B)]),
    'n_arcoiris': NomeEnfeitado('brilho', [Color(0xFFFF6B6B), Color(0xFFFFC857), Color(0xFF6BE8BB), Color(0xFF6FB2FF), Color(0xFFC79BFF)]),
  };
  static const modos = {'brilho': 'Brilho', 'neon': 'Neon', 'fogo': 'Fogo', 'escrito': 'Escrito', 'onda': 'Onda'};

  static NomeEnfeitado? de(Object? x) => x is String ? daCasa[x] : (x is! Map ? null : NomeEnfeitado(modos.containsKey(x['modo']) ? x['modo'] as String : 'brilho', _cores(x['cores'], const [Color(0xFF6BE8BB)])));
}

// ------------------------------------------------------------------ formas
const _tau = math.pi * 2;
double _seno(double t, double periodo, [double fase = 0]) => math.sin(_tau * (t / periodo + fase));

/// Um numero entre 0 e 1 que e sempre o mesmo para o mesmo [n].
double _acaso(int n) {
  final x = math.sin(n * 127.1 + 11.7) * 43758.5453;
  return x - x.floorToDouble();
}

final _pena = Path()
  ..cubicTo(10, -12, 12, -30, 2, -46)
  ..cubicTo(-9, -34, -10, -14, 0, 0)
  ..close();
final _folha = Path()
  ..cubicTo(11, -6, 13, -20, 0, -31)
  ..cubicTo(-13, -20, -11, -6, 0, 0)
  ..close();
final _coracao = Path()
  ..cubicTo(-22, -14, -18, -34, -7, -33)
  ..cubicTo(-2, -33, 0, -29, 0, -26)
  ..cubicTo(0, -29, 2, -33, 7, -33)
  ..cubicTo(18, -34, 22, -14, 0, 0)
  ..close();
Path _estrela4(double r) {
  final p = Path()..moveTo(0, -r);
  for (final (x, y) in [(r * .26, -r * .26), (r, 0.0), (r * .26, r * .26), (0.0, r), (-r * .26, r * .26), (-r, 0.0), (-r * .26, -r * .26)]) {
    p.lineTo(x, y);
  }
  return p..close();
}

final _brilho = _estrela4(17);

/// Desenha uma forma de uns 40 pontos de altura, a volta de (0, -20).
void desenharForma(Canvas c, String forma, Color cor) {
  final cheio = Paint()..color = cor, escura = Paint()
    ..color = Color.lerp(cor, Colors.black, 0.32)!.withValues(alpha: cor.a)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.2;
  switch (forma) {
    case 'pluma':
      c.drawPath(_pena, cheio);
      c.drawPath(Path()..moveTo(0, 7)..lineTo(1, -34)..moveTo(1, -12)..lineTo(7, -17)..moveTo(0, -20)..lineTo(6, -26)..moveTo(0, -14)..lineTo(-5, -19), escura);
    case 'folha':
      c.drawPath(_folha, cheio);
      c.drawLine(Offset.zero, const Offset(0, -23), escura);
    case 'coracao':
      c.drawPath(_coracao, cheio);
    case 'bolha':
      c.drawCircle(const Offset(0, -18), 15, Paint()..color = cor.withValues(alpha: cor.a * 0.22));
      c.drawCircle(const Offset(0, -18), 15, Paint()..color = cor..style = PaintingStyle.stroke..strokeWidth = 2);
      c.drawCircle(const Offset(-5, -23), 3.4, Paint()..color = Colors.white.withValues(alpha: cor.a * 0.8));
    case 'floco':
      final p = Paint()..color = cor..strokeWidth = 2.6..strokeCap = StrokeCap.round;
      c.save();
      c.translate(0, -18);
      for (var k = 0; k < 6; k++) {
        c.drawLine(Offset.zero, const Offset(0, -16), p);
        c.drawLine(const Offset(0, -9), const Offset(4.5, -13.5), p);
        c.drawLine(const Offset(0, -9), const Offset(-4.5, -13.5), p);
        c.rotate(math.pi / 3);
      }
      c.restore();
    case 'confete':
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-6, -30, 12, 22), const Radius.circular(3)), cheio);
    default:
      c.save();
      c.translate(0, -18);
      c.drawPath(_brilho, cheio);
      c.restore();
  }
}

// ------------------------------------------------------------------ molduras
/// Num quadro de 200, com a foto (raio 60) ao centro. [atras]: o que fica por baixo dela.
class PintaMoldura extends CustomPainter {
  PintaMoldura(this.m, {this.atras = false, this.tempo}) : super(repaint: tempo);
  final Object? m;
  final bool atras;

  /// 0 a 1, em 12 segundos. Nulo = parada.
  final Animation<double>? tempo;

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 200);
    final t = (tempo?.value ?? 0.13) * 12;
    void anel(Color cor, double r, double w) => c.drawCircle(const Offset(100, 100), r, Paint()..color = cor..style = PaintingStyle.stroke..strokeWidth = w);
    void em(double graus, double r, double giro, void Function() f) {
      final a = graus * math.pi / 180;
      c.save();
      c.translate(100 + r * math.cos(a), 100 + r * math.sin(a));
      c.rotate(giro * math.pi / 180);
      f();
      c.restore();
    }

    void brilho(double x, double y, double k, double fase, [Color cor = const Color(0xFFFFE9A8)]) {
      final v = (_seno(t, 3, fase) + 1) / 2;
      c.save();
      c.translate(x, y);
      c.scale(k * (0.25 + 0.25 * v));
      c.drawPath(_brilho, Paint()..color = cor.withValues(alpha: 0.25 + 0.75 * v));
      c.restore();
    }

    if (atras) {
      if (m == 'm_asas') {
        for (final lado in const [1.0, -1.0]) {
          c.save();
          c.translate(lado > 0 ? 44 : 156, 112);
          c.scale(lado, 1);
          c.rotate(_seno(t, 1.5) * 0.15 + 0.03);
          desenharAsa(c, const [Color(0xFF2E8F73), Color(0xFF46BE98), Color(0xFF6BE8BB)]);
          c.restore();
        }
      }
      c.restore();
      return;
    }
    switch (m) {
      case 'm_asas':
        anel(const Color(0xFF1D3C68), 65, 7);
      case 'm_plumas':
        anel(const Color(0xFFB8781F), 65, 7);
        anel(const Color(0xFFFFC857), 66, 4);
        final g = t / 12 * 144.0;
        for (var i = 0; i < 5; i++) {
          final a = i * 72 - 90 + g;
          em(a.toDouble(), 69, a + 158.0, () {
            c.scale(0.8);
            desenharForma(c, 'pluma', const Color(0xFFFFC857));
          });
        }
      case 'm_vagalumes':
        anel(const Color(0xFF24523B), 65, 7);
        for (final (i, (a, d)) in const [(28, 24), (44, -20), (60, 18), (76, -14), (92, 14), (108, -16), (124, 18), (140, -20), (154, 14)].indexed) {
          em(a.toDouble(), 68, a + 90.0 + d, () {
            c.scale(0.86);
            desenharForma(c, 'folha', const [Color(0xFF1F5A3C), Color(0xFF2C7A4E), Color(0xFF37925E)][i % 3]);
          });
        }
        for (final (i, (x, y)) in const [(30, 70), (52, 30), (98, 20), (146, 34), (172, 76), (168, 124), (26, 118)].indexed) {
          final v = ((_seno(t, 3, i * .23) + 1) / 2).clamp(0.12, 1.0), o = Offset(x + 6 * _seno(t, 6, i * .2), y + 5 * _seno(t, 4, i * .3));
          c.drawCircle(o, 9, Paint()..color = const Color(0xFFD8FF8A).withValues(alpha: .28 * v));
          c.drawCircle(o, 3.6, Paint()..color = const Color(0xFFF1FFC4).withValues(alpha: v));
        }
      case 'm_outono':
        anel(const Color(0xFF7A4A2B), 64, 6);
        for (var i = 0; i < 15; i++) {
          em(i * 24.0, 66, i * 24.0 + 90 + (i.isOdd ? 34 : -20) + 9 * _seno(t, 3, i * .13), () {
            c.scale(i.isOdd ? .92 : .74);
            desenharForma(c, 'folha', const [Color(0xFFE8743B), Color(0xFFF2A541), Color(0xFFC94F3D), Color(0xFFF2C14E)][i % 4]);
          });
        }
      case 'm_cristais':
        anel(const Color(0xFF3C3277), 65, 7);
        for (final (i, (a, l, w)) in const [(200, 16.0, 6.0), (180, 27.0, 8.0), (160, 22.0, 7.0), (140, 34.0, 9.0), (120, 26.0, 8.0), (100, 30.0, 8.0), (80, 36.0, 9.0), (60, 24.0, 8.0), (40, 33.0, 9.0), (20, 21.0, 7.0), (0, 28.0, 8.0), (-20, 15.0, 6.0)].indexed) {
          em(a.toDouble(), 62, a + 90, () {
            c.drawPath(Path()..lineTo(-w, 0)..lineTo(-w, -l * .62)..lineTo(0, -l)..close(), Paint()..color = i.isOdd ? const Color(0xFFA98BFF) : const Color(0xFF7FD8FF));
            c.drawPath(Path()..lineTo(w, 0)..lineTo(w, -l * .62)..lineTo(0, -l)..close(), Paint()..color = i.isOdd ? const Color(0xFF6E50D6) : const Color(0xFF3E9BD0));
            final v = _seno(t, 3, i * .12);
            if (v > 0) c.drawLine(Offset(-w * .55, -4), Offset(-w * .55, -l * .55), Paint()..color = Colors.white.withValues(alpha: v * .85)..strokeWidth = 2.6..strokeCap = StrokeCap.round);
          });
        }
        brilho(48, 40, 1.1, 0, Colors.white);
        brilho(150, 34, .8, .47, Colors.white);
      case 'm_blocos':
        for (var i = 0; i < 12; i++) {
          final v = _seno(t, 3, -i / 12), k = 1 + (v > .8 ? (v - .8) * 1.3 : 0.0), cor = const [Color(0xFF4A9A67), Color(0xFF4F8BD0), Color(0xFFC98238), Color(0xFFCB625D), Color(0xFFB8659A), Color(0xFF8672C9)][i % 6];
          c.save();
          c.translate(100, 100);
          c.rotate(i * math.pi / 6);
          c.translate(0, -68.5);
          c.scale(k);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-14, -10.5, 28, 21), const Radius.circular(5)), Paint()..color = cor);
          c.drawCircle(const Offset(0, 10.5), 5, Paint()..color = cor);
          c.drawLine(const Offset(-9, -7.5), const Offset(9, -7.5), Paint()..color = const Color(0x55FFFFFF)..strokeWidth = 2.4..strokeCap = StrokeCap.round);
          c.restore();
        }
      case 'm_lua':
        anel(const Color(0xFF2A3C6B), 66, 6);
        c.drawPath(
            Path()
              ..moveTo(58, 40)
              ..arcToPoint(const Offset(172, 118), radius: const Radius.circular(74), largeArc: true, clockwise: false)
              ..arcToPoint(const Offset(58, 40), radius: const Radius.circular(66), largeArc: true)
              ..close(),
            Paint()..color = const Color(0xFFF4E3AE));
        for (final (x, y, r) in const [(44.0, 136.0, 5.0), (72.0, 161.0, 3.5), (33.0, 104.0, 3.0)]) {
          c.drawCircle(Offset(x, y), r, Paint()..color = const Color(0xFFD9C27F));
        }
        for (final (i, (x, y, k)) in const [(120.0, 24.0, 1.2), (152.0, 44.0, .8), (170.0, 78.0, 1.1), (88.0, 16.0, .7)].indexed) {
          brilho(x, y, k, i * .27);
        }
        c.save();
        c.translate(8 * _seno(t, 6), 0);
        final nuvem = Path()
          ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(98, 150, 76, 23), const Radius.circular(11)))
          ..addOval(Rect.fromCircle(center: const Offset(127, 151), radius: 17))
          ..addOval(Rect.fromCircle(center: const Offset(151, 154), radius: 14));
        c.drawPath(nuvem, Paint()..color = const Color(0xFF7C8FC9));
        c.clipPath(nuvem);
        c.drawRect(const Rect.fromLTWH(90, 165, 95, 12), Paint()..color = const Color(0xFF5D70AC));
        c.restore();
      case 'm_cometa':
        c.save();
        c.translate(100, 100);
        c.rotate(t / 3 * _tau);
        c.drawCircle(Offset.zero, 71, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..shader = const SweepGradient(transform: GradientRotation(-math.pi / 2), colors: [Color(0x002B6CFF), Color(0x002B6CFF), Color(0xFF4C7DFF), Color(0xFF8FE9FF), Colors.white], stops: [0, .2, .52, .82, 1]).createShader(Rect.fromCircle(center: Offset.zero, radius: 76)));
        c.translate(0, -71);
        c.drawCircle(Offset.zero, 15, Paint()..color = const Color(0x4D8FE9FF));
        c.scale(.8);
        c.drawPath(_brilho, Paint()..color = Colors.white);
        c.restore();
      default:
        final f = MolduraFeita.de(m);
        if (f == null) break;
        anel(f.anel, 65, 6);
        final g = f.gira ? t / 12 * 360 : 0.0;
        for (var i = 0; i < f.quantos; i++) {
          final a = i * 360 / f.quantos - 90 + g;
          em(a, 63, a + 90 + (f.gira ? 0 : 7 * _seno(t, 3, i * .17)), () {
            c.scale(.8);
            desenharForma(c, f.forma, f.cores[i % f.cores.length]);
          });
        }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(PintaMoldura o) => o.m != m || o.atras != atras || o.tempo != tempo;
}

/// Tres penas a partir do ombro, para a esquerda.
void desenharAsa(Canvas c, List<Color> cores) {
  for (final (i, (l, h, g)) in const [(40.0, 14.0, -34.0), (47.0, 16.0, -2.0), (50.0, 18.0, 30.0)].indexed) {
    c.save();
    c.rotate(g * math.pi / 180);
    c.drawPath(
        Path()
          ..cubicTo(-l * .45, -h, -l, -h - 2, -l - 8, -h + 10)
          ..cubicTo(-l, 4, -l * .5, 12, 0, 9)
          ..close(),
        Paint()..color = cores[i % cores.length]);
    c.restore();
  }
}

/// Foto com a moldura a volta. O quadro todo mede [tamanho]; a foto encolhe um pouco para a moldura caber sem empurrar nada.
class ComMoldura extends StatefulWidget {
  const ComMoldura({super.key, required this.moldura, required this.tamanho, required this.foto});
  final Object moldura;
  final double tamanho;
  final Widget Function(double) foto;

  @override
  State<ComMoldura> createState() => _ComMolduraState();
}

class _ComMolduraState extends State<ComMoldura> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  // Nas listas fica parada: muitas a mexer cansam a vista e a bateria.
  bool get _mexe => widget.tamanho >= 72;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _acertar();
  }

  @override
  void didUpdateWidget(ComMoldura a) {
    super.didUpdateWidget(a);
    _acertar();
  }

  void _acertar() {
    if (_mexe && !semMovimento(context)) {
      _c ??= AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
    } else {
      _c?.dispose();
      _c = null;
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tamanho;
    if (t < 28) {
      return Container(width: t, height: t, padding: const EdgeInsets.all(1.8), decoration: BoxDecoration(color: corDaMoldura(widget.moldura), shape: BoxShape.circle), child: widget.foto(t - 3.6));
    }
    final f = t * 0.8, q = f / 0.6, fora = (q - t) / -2;
    return SizedBox.square(
      dimension: t,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(left: fora, top: fora, width: q, height: q, child: IgnorePointer(child: CustomPaint(painter: PintaMoldura(widget.moldura, atras: true, tempo: _c)))),
        Positioned(left: (t - f) / 2, top: (t - f) / 2, child: widget.foto(f)),
        Positioned(left: fora, top: fora, width: q, height: q, child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: PintaMoldura(widget.moldura, tempo: _c))))),
      ]),
    );
  }
}

// ------------------------------------------------------------------ fundo e efeito do perfil
/// Poe o tema e o efeito a volta de [child]: o fundo por baixo, o que cai por cima.
class CenarioPerfil extends StatefulWidget {
  const CenarioPerfil({super.key, required this.visual, required this.child, this.asas});
  final Visual visual;

  /// Onde ficam as asas (o centro da foto e o tamanho dela), a contar do canto de cima. Nulo = sem asas.
  final (Offset, double)? asas;
  final Widget child;

  @override
  State<CenarioPerfil> createState() => _CenarioPerfilState();
}

class _CenarioPerfilState extends State<CenarioPerfil> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this);
  EfeitoPerfil? _e;
  Object? _qual;
  bool? _calmo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _acertar();
  }

  @override
  void didUpdateWidget(CenarioPerfil a) {
    super.didUpdateWidget(a);
    _acertar();
  }

  void _acertar() {
    final calmo = semMovimento(context);
    if (_qual == widget.visual.efeito && _calmo == calmo) return;
    _qual = widget.visual.efeito;
    _calmo = calmo;
    _e = EfeitoPerfil.de(_qual);
    _c.stop();
    final e = _e;
    if (e == null) return;
    if (calmo) {
      _c.value = e.segundos > 0 ? 1 : 0.05;
    } else if (e.segundos > 0) {
      _c.duration = Duration(seconds: e.segundos);
      _c.forward(from: 0);
    } else {
      _c.duration = const Duration(seconds: 60);
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TemaPerfil.de(widget.visual.tema), e = _e;
    return Stack(fit: StackFit.expand, children: [
      if (t != null) DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.fundo, t.fundo2], stops: const [0.25, 1]))),
      if (e != null && e.modo == 'fundo') IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: PintaEfeito(e, _c, atras: true), size: Size.infinite))),
      widget.child,
      if (e != null && e.modo != 'asas') IgnorePointer(child: ClipRect(child: RepaintBoundary(child: CustomPaint(painter: PintaEfeito(e, _c), size: Size.infinite)))),
    ]);
  }
}

class PintaEfeito extends CustomPainter {
  PintaEfeito(this.e, this.c, {this.atras = false}) : super(repaint: c);
  final EfeitoPerfil e;
  final AnimationController c;
  final bool atras;

  /// Quanto se ve agora: os de entrada aparecem e desaparecem devagar.
  double get _forca {
    if (e.segundos == 0) return 1;
    final t = c.value * e.segundos;
    return math.min(t / 0.5, (e.segundos - t) / 1.4).clamp(0.0, 1.0).toDouble();
  }

  double get _t => c.value * (e.segundos == 0 ? 60 : e.segundos);

  /// Voltas certas em 60 segundos, para o ciclo fechar sem salto.
  double _volta(double periodo, double fase) {
    final p = e.segundos == 0 ? 60 / (60 / periodo).round().clamp(1, 60) : periodo;
    final x = _t / p + fase;
    return x - x.floorToDouble();
  }

  static Color _tom(Color c) => Cores.claro ? Color.lerp(c, Colors.white, 0.84)! : c;

  @override
  void paint(Canvas k, Size s) {
    final f = _forca;
    if (f <= 0) return;
    if (e.modo == 'fundo') {
      atras ? _cenaAtras(k, s, f) : _cenaFrente(k, s, f);
    } else if (!atras) {
      _chuva(k, s, f);
    }
  }

  void _chuva(Canvas k, Size s, double f) {
    final n = (e.quantos * (s.width / 390).clamp(1, 2.2)).round(), sobe = e.modo == 'sobe';
    for (var i = 0; i < n; i++) {
      final a = _acaso(i), b = _acaso(i + 91), p = _volta((9 + 4 * b) / e.veloz, (i * .618) % 1);
      final x = (i + a) / n * s.width + 18 * math.sin(_tau * (p * 2 + a)), y = -70 + (sobe ? 1 - p : p) * (s.height + 140), z = .5 + .5 * a;
      k.save();
      k.translate(x, y);
      k.rotate((sobe ? .25 : 1) * (.8 * math.sin(_tau * (p * 2 + b)) + (a - .5) * 1.4));
      k.scale(z);
      desenharForma(k, e.forma, e.cor(i).withValues(alpha: (.5 + .5 * b) * f));
      k.restore();
    }
  }

  void _cenaAtras(Canvas k, Size s, double f) {
    final r = Offset.zero & s, w = s.width, h = s.height;
    void ceu(Color a, Color b) => k.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_tom(a).withValues(alpha: f), _tom(b).withValues(alpha: f)]).createShader(r));
    switch (e.cena) {
      case 'aurora':
        ceu(const Color(0xFF0A1030), const Color(0xFF07211F));
        for (var i = 0; i < 3; i++) {
          final y0 = h * (.2 + i * .16), p = Path()..moveTo(0, h);
          for (var x = 0.0; x <= w + 12; x += 12) {
            p.lineTo(x, y0 + 34 * math.sin(x / w * 5 + _tau * _volta(15, i * .3)) + 18 * math.sin(x / w * 11 - _tau * _volta(20, i * .5)));
          }
          p..lineTo(w, h)..close();
          k.drawPath(p, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [e.cor(i).withValues(alpha: .5 * f), e.cor(i).withValues(alpha: 0)]).createShader(Rect.fromLTWH(0, y0 - 50, w, h * .34)));
        }
      case 'bolhas':
        ceu(const Color(0xFF0C5474), const Color(0xFF041A2C));
        for (var i = 0; i < 4; i++) {
          final x = w * (.1 + i * .27) + 22 * math.sin(_tau * _volta(20, i * .2));
          k.drawPath(Path()..moveTo(x, 0)..lineTo(x + 46, 0)..lineTo(x - 30, h * .8)..lineTo(x - 130, h * .8)..close(), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: .13 * f), Colors.white.withValues(alpha: 0)]).createShader(Rect.fromLTWH(0, 0, w, h * .8)));
        }
      case 'chamas':
        ceu(const Color(0xFF1C0A10), const Color(0xFF4A1408));
        for (var i = 0; i < 3; i++) {
          final alto = h * (.34 - i * .09), p = Path()..moveTo(0, h);
          for (var x = 0.0; x <= w + 8; x += 8) {
            final v = math.sin(x / (34 - i * 5) + _tau * _volta(3, i * .3)) * .5 + math.sin(x / (15 + i * 2) - _tau * _volta(2, i * .6)) * .3;
            p.lineTo(x, h - alto * (.62 + .38 * v));
          }
          p..lineTo(w, h)..close();
          k.drawPath(p, Paint()..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [e.cor(i).withValues(alpha: .75 * f), e.cor(i).withValues(alpha: 0)]).createShader(Rect.fromLTWH(0, h - alto, w, alto)));
        }
      case 'fogos':
        ceu(const Color(0xFF0A0E26), const Color(0xFF1A1236));
      default:
        break;
    }
    if (e.cena == 'estrelas' || e.cena == 'fogos' || e.cena == 'aurora') {
      for (var i = 0; i < 34; i++) {
        final v = (math.sin(_tau * _volta(3 + 2 * _acaso(i + 7), _acaso(i + 3))) + 1) / 2;
        k.save();
        k.translate(_acaso(i) * w, _acaso(i + 50) * h * (e.cena == 'estrelas' ? 1 : .6));
        k.scale((.16 + .26 * _acaso(i + 20)) * (.5 + .5 * v));
        k.drawPath(_brilho, Paint()..color = (e.cena == 'estrelas' ? e.cor(0) : Colors.white).withValues(alpha: (.2 + .8 * v) * f));
        k.restore();
      }
    }
  }

  void _cenaFrente(Canvas k, Size s, double f) {
    final w = s.width, h = s.height;
    switch (e.cena) {
      case 'estrelas': // as cadentes
        for (var i = 0; i < 4; i++) {
          final p = _volta(7.5, i * .27) / .22;
          if (p > 1) continue;
          final x = w * (.45 + .6 * _acaso(i + 5)) - 300 * p, y = h * (.02 + .5 * _acaso(i + 9)) + 190 * p, l = 90.0 + 50 * _acaso(i);
          final a = Offset(x, y), b = Offset(x + l * .845, y - l * .535);
          k.drawLine(a, b, Paint()..strokeWidth = 3..strokeCap = StrokeCap.round..shader = LinearGradient(colors: [Colors.white.withValues(alpha: math.sin(p * math.pi) * f), e.cor(1).withValues(alpha: 0)]).createShader(Rect.fromPoints(a, b)));
        }
      case 'bolhas':
        for (var i = 0; i < 14; i++) {
          final a = _acaso(i), p = _volta(8 + 6 * a, (i * .618) % 1);
          k.save();
          k.translate((i + a) / 14 * w + 12 * math.sin(_tau * (p * 3 + a)), h + 40 - p * (h + 90));
          k.scale(.25 + .5 * a);
          desenharForma(k, 'bolha', e.cor(i).withValues(alpha: .75 * f));
          k.restore();
        }
      case 'chamas':
        for (var i = 0; i < 18; i++) {
          final a = _acaso(i), p = _volta(4 + 3 * a, (i * .618) % 1);
          k.drawCircle(Offset((i + a) / 18 * w + 16 * math.sin(_tau * (p * 2 + a)), h - p * h * .85), 1.4 + 2.2 * a, Paint()..color = e.cor(i + 1).withValues(alpha: (1 - p) * f));
        }
      case 'fogos':
        for (var i = 0; i < 7; i++) {
          final q = (_t - i * .85) / 2.1;
          if (q < 0 || q > 1) continue;
          final o = Offset(w * (.14 + .72 * _acaso(i + 2)), h * (.1 + .42 * _acaso(i + 31))), sobe = q / .3;
          if (sobe < 1) {
            final y = h - (h - o.dy) * Curves.easeOut.transform(sobe);
            k.drawLine(Offset(o.dx, y), Offset(o.dx, y + 26), Paint()..color = Colors.white.withValues(alpha: .8 * f)..strokeWidth = 2.4..strokeCap = StrokeCap.round);
          } else {
            final x = (q - .3) / .7, r = 92 * Curves.easeOutCubic.transform(x), cor = e.cor(i);
            for (var j = 0; j < 18; j++) {
              final a = j * _tau / 18, d = Offset(math.cos(a), math.sin(a)), queda = Offset(0, 26 * x * x);
              k.drawLine(o + d * (r * .72) + queda, o + d * r + queda, Paint()..color = (j.isEven ? cor : Color.lerp(cor, Colors.white, .5)!).withValues(alpha: (1 - x) * f)..strokeWidth = 3..strokeCap = StrokeCap.round);
            }
          }
        }
    }
  }

  @override
  bool shouldRepaint(PintaEfeito o) => o.e != e || o.c != c;
}

/// As asas grandes, atras da foto do perfil: abrem ao entrar e ficam a bater devagar.
class AsasPerfil extends StatefulWidget {
  const AsasPerfil(this.e, {super.key, required this.tamanho});
  final EfeitoPerfil e;
  final double tamanho;

  @override
  State<AsasPerfil> createState() => _AsasPerfilState();
}

class _AsasPerfilState extends State<AsasPerfil> with TickerProviderStateMixin {
  late final _abre = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100)), _bate = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (semMovimento(context)) {
      _abre.value = 1;
      _bate.stop();
    } else if (_abre.value == 0) {
      _abre.forward();
      _bate.repeat();
    }
  }

  @override
  void dispose() {
    _abre.dispose();
    _bate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: RepaintBoundary(child: CustomPaint(size: Size.square(widget.tamanho), painter: _PintaAsas(widget.e.cores.isEmpty ? const [Color(0xFF6BE8BB)] : widget.e.cores, _abre, _bate))));
}

class _PintaAsas extends CustomPainter {
  _PintaAsas(this.cores, this.abre, this.bate) : super(repaint: Listenable.merge([abre, bate]));
  final List<Color> cores;
  final AnimationController abre, bate;

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 200);
    final a = Curves.easeOutBack.transform(abre.value), b = math.sin(_tau * bate.value) * .07;
    for (final lado in const [1.0, -1.0]) {
      c.save();
      c.translate(100 - 26 * lado, 112);
      c.scale(lado * (.25 + .75 * a), .3 + .7 * a);
      c.rotate(.62 + b);
      // Nove penas, das de baixo (curtas) as de cima (longas).
      for (var i = 0; i < 9; i++) {
        final l = 48.0 + i * 5.2;
        c.save();
        c.rotate(-.75 + i * .16);
        final p = Path()
          ..cubicTo(-l * .4, -15, -l * .85, -13, -l, 2)
          ..cubicTo(-l * .8, 10, -l * .4, 12, 0, 8)
          ..close();
        c.drawPath(p, Paint()..color = Color.lerp(cores[i * cores.length ~/ 9], Colors.white, i.isEven ? .0 : .14)!);
        c.restore();
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_PintaAsas o) => o.cores != cores;
}

// ------------------------------------------------------------------ nome
/// O nome de alguem, com o efeito que a pessoa usa. [mexe]: so onde ha um nome grande; nas listas a cor fica parada.
/// O nome de quem fez, com o selo e os efeitos, e o que vier a seguir: "@ana, 12 jogaram".
class AutorLinha extends StatelessWidget {
  const AutorLinha(this.usuario, {super.key, this.resto = '', this.tamanho = 14});
  final String usuario, resto;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final e = TextStyle(fontSize: tamanho, color: Cores.texto2);
    return Row(children: [
      Flexible(child: NomeDe(usuario, estilo: e)),
      if (resto.isNotEmpty) Flexible(child: Text(', $resto', maxLines: 1, overflow: TextOverflow.ellipsis, style: e)),
    ]);
  }
}

class NomeDe extends StatelessWidget {
  const NomeDe(this.usuario, {super.key, this.texto, required this.estilo, this.mexe = false, this.linhas = 1, this.efeito, this.fonte, this.prova = false});
  final String usuario;

  /// Em vez do @.
  final String? texto;
  final TextStyle estilo;
  final bool mexe;
  final int linhas;

  /// [prova]: mostra este efeito e esta fonte, e nao os que a pessoa usa.
  final Object? efeito, fonte;
  final bool prova;

  static Widget _comSelo(Widget nome, bool selo, double tamanho) => !selo ? nome : Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: nome), const SizedBox(width: 5), SeloCheio(tamanho: tamanho * 1.12, cor: Cores.menta, certo: Cores.sobreMenta)]);

  @override
  Widget build(BuildContext context) {
    final t = texto ?? '$usuario';
    if (prova) return _com(NomeEnfeitado.de(efeito), t, _comFonte(estilo, fonte));
    return ListenableBuilder(listenable: Visuais.i, builder: (_, __) {
      final v = Visuais.i.de(usuario);
      return _comSelo(_com(NomeEnfeitado.de(v?.nome), t, _comFonte(estilo, v?.fonte)), v?.selo ?? false, estilo.fontSize ?? 15);
    });
  }

  Widget _com(NomeEnfeitado? n, String t, TextStyle estilo) {
    final x = n == null ? Text(t, maxLines: linhas, overflow: TextOverflow.ellipsis, style: estilo) : _NomeVivo(n, t, estilo, linhas, mexe);
    return linhas == 1 ? _Caber(x) : x;
  }
}

/// Um nome que nao cabe encolhe, ate [minimo]; so dai para baixo se corta. As letras compradas sao mais largas que a normal.
class _Caber extends SingleChildRenderObjectWidget {
  const _Caber(Widget filho) : super(child: filho);
  static const minimo = 0.6;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCaber();
}

class _RenderCaber extends RenderProxyBox {
  double _escala = 1;
  BoxConstraints _largo(BoxConstraints c) => BoxConstraints(maxWidth: c.maxWidth / _Caber.minimo, maxHeight: c.maxHeight);
  double _quanto(Size s, BoxConstraints c) => s.width > c.maxWidth ? c.maxWidth / s.width : 1;

  @override
  void performLayout() {
    final f = child!..layout(_largo(constraints), parentUsesSize: true);
    _escala = _quanto(f.size, constraints);
    size = constraints.constrain(f.size * _escala);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final s = child!.getDryLayout(_largo(constraints));
    return constraints.constrain(s * _quanto(s, constraints));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final d = child!.getDistanceToActualBaseline(baseline);
    return d == null ? null : d * _escala;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.scaleByDouble(_escala, _escala, 1, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintTransform(transform: Matrix4.diagonal3Values(_escala, _escala, 1), position: position, hitTest: (r, p) => child!.hitTest(r, position: p));

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_escala == 1) return super.paint(context, offset);
    layer = context.pushTransform(needsCompositing, offset, Matrix4.diagonal3Values(_escala, _escala, 1), super.paint, oldLayer: layer as TransformLayer?);
  }
}

class _NomeVivo extends StatefulWidget {
  const _NomeVivo(this.n, this.texto, this.estilo, this.linhas, this.mexe);
  final NomeEnfeitado n;
  final String texto;
  final TextStyle estilo;
  final int linhas;
  final bool mexe;

  @override
  State<_NomeVivo> createState() => _NomeVivoState();
}

class _NomeVivoState extends State<_NomeVivo> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _acertar();
  }

  @override
  void didUpdateWidget(_NomeVivo a) {
    super.didUpdateWidget(a);
    if (a.n != widget.n || a.mexe != widget.mexe) _acertar();
  }

  bool get _vivo => widget.mexe && !semMovimento(context);
  void _acertar() {
    if (_vivo) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
      _c.value = 0.3;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Sobre fundo claro as cores escurecem, para o nome se ler.
  static Color _le(Color c) => Cores.claro ? Color.lerp(c, Colors.black, 0.48)! : c;

  @override
  Widget build(BuildContext context) {
    final n = widget.n, cores = [for (final c in n.cores) _le(c)];
    final volta = [...cores, cores.first];
    Text letras(String t, TextStyle e) => Text(t, maxLines: widget.linhas, overflow: TextOverflow.ellipsis, style: e);
    return Semantics(
      label: widget.texto,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          switch (n.modo) {
            case 'neon':
              final v = .55 + .45 * math.sin(t * _tau);
              return letras(widget.texto, widget.estilo.copyWith(color: cores.first, shadows: Cores.claro ? null : [Shadow(color: n.cores.last.withValues(alpha: .9 * v), blurRadius: 12), Shadow(color: n.cores.first.withValues(alpha: .7 * v), blurRadius: 5)]));
            case 'escrito':
              // Escreve no primeiro terco, fica, e volta ao comeco. O espaco do nome inteiro nunca muda.
              final letra = widget.texto.characters.toList(), k = !_vivo ? letra.length : (t / .35 * letra.length).ceil().clamp(1, letra.length), cor = widget.estilo.copyWith(color: cores.first);
              return Text.rich(TextSpan(children: [TextSpan(text: letra.take(k).join()), TextSpan(text: letra.skip(k).join(), style: const TextStyle(color: Colors.transparent))]), maxLines: widget.linhas, overflow: TextOverflow.ellipsis, style: cor);
            case 'onda' when _vivo:
              final letra = widget.texto.characters.toList();
              return FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final (i, l) in letra.indexed) Transform.translate(offset: Offset(0, 3 * math.sin(_tau * (t * 2 - i / 9))), child: Text(l, style: widget.estilo.copyWith(color: Color.lerp(cores.first, cores.last, (math.sin(_tau * (t - i / 14)) + 1) / 2)))),
                ]),
              );
            default:
              final fogo = n.modo == 'fogo';
              return ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) => fogo
                    ? LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: cores, stops: cores.length == 3 ? [0, .42 + .2 * math.sin(t * _tau * 2), 1] : null).createShader(r)
                    : LinearGradient(colors: volta, tileMode: TileMode.repeated, transform: _Desliza(t)).createShader(r),
                child: Stack(clipBehavior: Clip.none, children: [
                  letras(widget.texto, widget.estilo.copyWith(color: Colors.white)),
                  if (fogo && _vivo) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Fagulhas(t)))),
                ]),
              );
          }
        },
      ),
    );
  }
}

class _Desliza extends GradientTransform {
  const _Desliza(this.t);
  final double t;

  @override
  Matrix4? transform(Rect r, {TextDirection? textDirection}) => Matrix4.translationValues(r.width * t, 0, 0);
}

/// As fagulhas que sobem das letras.
class _Fagulhas extends CustomPainter {
  const _Fagulhas(this.t);
  final double t;

  @override
  void paint(Canvas c, Size s) {
    final n = (s.width / 12).round().clamp(4, 18);
    for (var i = 0; i < n; i++) {
      final a = _acaso(i), x = t * 2 + a, p = x - x.floorToDouble();
      c.drawCircle(Offset((i + a) / n * s.width + 3 * math.sin(p * 9 + i), s.height * .5 - p * s.height * .62), 1.7 * (1 - p), Paint()..color = Colors.white.withValues(alpha: 1 - p));
    }
  }

  @override
  bool shouldRepaint(_Fagulhas o) => o.t != t;
}
