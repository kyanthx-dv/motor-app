import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'lingua.dart';

/// O nucleo do editor de imagens, sem interface: camadas, pincel, formas, selecao e historico.
/// Os pixels sao ARGB sem premultiplicar, um Uint32List por camada.

class Camada {
  Camada(this.nome, this.px, {this.visivel = true, this.opacidade = 1});
  final String nome;
  final Uint32List px;
  final bool visivel;
  final double opacidade;

  Camada com({String? nome, Uint32List? px, bool? visivel, double? opacidade}) => Camada(nome ?? this.nome, px ?? this.px, visivel: visivel ?? this.visivel, opacidade: opacidade ?? this.opacidade);

  Map<String, dynamic> toJson() => {'nome': nome, 'vis': visivel, 'opac': opacidade, 'px': base64Encode(gzip.encode(px.buffer.asUint8List(px.offsetInBytes, px.lengthInBytes)))};

  static Camada deJson(Map<String, dynamic> j, int n) {
    final b = Uint8List.fromList(gzip.decode(base64Decode(j['px'] as String)));
    if (b.length != n * 4) throw const FormatException('camada com tamanho errado');
    return Camada(j['nome'] as String, b.buffer.asUint32List(), visivel: j['vis'] != false, opacidade: ((j['opac'] as num?) ?? 1).toDouble().clamp(0, 1));
  }
}

/// Um passo do historico. As camadas nunca mudam depois de guardadas (cada edicao troca a lista de
/// pixels por outra), por isso um passo so gasta a memoria da camada que mudou.
class _Passo {
  _Passo(this.camadas, this.atual, this.sel);
  final List<Camada> camadas;
  final int atual;
  final Uint8List? sel;
}

/// Pixels fora do desenho: copiados, ou levantados para mover.
class Pedaco {
  Pedaco(this.l, this.a, this.px, this.marca);
  final int l, a;
  final Uint32List px;
  final Uint8List marca; // 1 = faz parte do pedaco (mesmo transparente)

  /// Girado 90 graus para a direita.
  Pedaco girado() => _trocar(a, l, (x, y) => (y, a - 1 - x));
  Pedaco virado({required bool deitado}) => _trocar(l, a, (x, y) => deitado ? (l - 1 - x, y) : (x, a - 1 - y));

  Pedaco _trocar(int nl, int na, (int, int) Function(int, int) de) {
    final p = Uint32List(nl * na), m = Uint8List(nl * na);
    for (var y = 0; y < na; y++) {
      for (var x = 0; x < nl; x++) {
        final (ox, oy) = de(x, y);
        p[y * nl + x] = px[oy * l + ox];
        m[y * nl + x] = marca[oy * l + ox];
      }
    }
    return Pedaco(nl, na, p, m);
  }
}

class Documento {
  Documento(this.nome, this.l, this.a, {Uint32List? imagem, this.tipo = 'Objetos', this.suave = false})
      : assert(l > 0 && a > 0 && l <= maximoDe(suave) && a <= maximoDe(suave)),
        camadas = [Camada('Camada 1', imagem ?? Uint32List(l * a))];

  Documento._(this.nome, this.l, this.a, this.camadas, this.atual, this.tipo, this.suave);

  /// Pixel: quadradinhos nitidos, desenho pequeno. Normal ([suave]): traco liso, desenho grande.
  final bool suave;
  static int maximoDe(bool suave) => suave ? 1280 : 256;

  int get maxCamadas => suave ? 8 : 12;

  /// Num desenho grande cada passo pesa megabytes: o historico para nos 100 MB.
  int get maxPassos => (100000000 ~/ (l * a * 4)).clamp(10, 60);

  String nome, tipo;
  final int l, a;
  List<Camada> camadas;
  int atual = 0;

  /// Selecao: 1 = dentro. null = sem selecao (vale tudo).
  Uint8List? sel;
  final _antes = <_Passo>[], _depois = <_Passo>[];

  Camada get cam => camadas[atual];
  bool get podeDesfazer => _antes.isNotEmpty;
  bool get podeRefazer => _depois.isNotEmpty;

  Map<String, dynamic> toJson() => {'v': 1, 'nome': nome, 'tipo': tipo, 'suave': suave, 'l': l, 'a': a, 'atual': atual, 'camadas': [for (final c in camadas) c.toJson()]};

  static Documento deJson(Map<String, dynamic> j) {
    final l = j['l'] as int, a = j['a'] as int, suave = j['suave'] == true;
    final maximo = maximoDe(suave);
    if (l < 1 || a < 1 || l > maximo || a > maximo) throw const FormatException('tamanho invalido');
    final cs = [for (final c in j['camadas'] as List) Camada.deJson((c as Map).cast<String, dynamic>(), l * a)];
    if (cs.isEmpty) throw const FormatException('sem camadas');
    return Documento._(j['nome'] as String, l, a, cs, ((j['atual'] as num?)?.toInt() ?? 0).clamp(0, cs.length - 1), (j['tipo'] as String?) ?? 'Objetos', suave);
  }

  /// O mesmo desenho sem o historico, para mandar guardar noutro nucleo do processador.
  Documento leve() => Documento._(nome, l, a, [...camadas], atual, tipo, suave);

  /// Troca a camada atual pelo resultado de um traco liso. So muda a zona [x0]..[x1], [y0]..[y1] e o que estiver selecionado.
  void trocar(Uint32List novo, int x0, int y0, int x1, int y1) {
    marcar();
    final p = Uint32List.fromList(cam.px), m = sel;
    for (var y = max(0, y0); y < min(a, y1); y++) {
      for (int i = y * l + max(0, x0); i < y * l + min(l, x1); i++) {
        if (m == null || m[i] == 1) p[i] = novo[i];
      }
    }
    _px(p);
  }

  // ------------------------------------------------------------ historico
  _Passo _agora() => _Passo([...camadas], atual, sel);

  /// Chamar ANTES de mudar algo.
  void marcar() {
    _antes.add(_agora());
    if (_antes.length > maxPassos) _antes.removeAt(0);
    _depois.clear();
  }

  void _voltar(List<_Passo> de, List<_Passo> para) {
    if (de.isEmpty) return;
    para.add(_agora());
    _por(de.removeLast());
  }

  void _por(_Passo p) {
    camadas = [...p.camadas];
    atual = p.atual;
    sel = p.sel;
  }

  void desfazer() => _voltar(_antes, _depois);
  void refazer() => _voltar(_depois, _antes);

  /// Desiste do que se fez desde o ultimo [marcar], sem poder refazer.
  void desistir() {
    if (_antes.isNotEmpty) _por(_antes.removeLast());
  }

  void _px(Uint32List p) => camadas[atual] = cam.com(px: p);

  // ------------------------------------------------------------ camadas
  bool novaCamada() {
    if (camadas.length >= maxCamadas) return false;
    marcar();
    var n = camadas.length + 1;
    while (camadas.any((c) => c.nome == 'Camada $n')) {
      n++;
    }
    camadas.insert(++atual, Camada(tr('Camada {0}', [n]), Uint32List(l * a)));
    return true;
  }

  bool duplicarCamada() {
    if (camadas.length >= maxCamadas) return false;
    marcar();
    camadas.insert(atual + 1, cam.com(nome: '${cam.nome} 2'));
    atual++;
    return true;
  }

  void apagarCamada() {
    if (camadas.length < 2) return;
    marcar();
    camadas.removeAt(atual);
    atual = min(atual, camadas.length - 1);
  }

  void moverCamada(int d) {
    final n = atual + d;
    if (n < 0 || n >= camadas.length) return;
    marcar();
    camadas.insert(n, camadas.removeAt(atual));
    atual = n;
  }

  void juntarComABaixo() {
    if (atual == 0) return;
    marcar();
    final cima = cam, baixo = camadas[atual - 1];
    final p = Uint32List(l * a);
    // O que se via tem de ficar igual: a transparencia das duas passa para os pixels.
    for (var i = 0; i < p.length; i++) {
      final b = baixo.visivel ? sobre(0, baixo.px[i], baixo.opacidade) : 0;
      p[i] = cima.visivel ? sobre(b, cima.px[i], cima.opacidade) : b;
    }
    camadas.removeAt(atual);
    atual--;
    camadas[atual] = Camada(baixo.nome, p);
  }

  void mudarCamada(int i, {String? nome, bool? visivel, double? opacidade}) => camadas[i] = camadas[i].com(nome: nome, visivel: visivel, opacidade: opacidade);

  // ------------------------------------------------------------ cor
  /// [cima] por cima de [baixo], com [forca] de 0 a 1.
  static int sobre(int baixo, int cima, [double forca = 1]) {
    final ca = (cima >>> 24) * forca / 255;
    if (ca <= 0) return baixo;
    if (ca >= 1) return cima;
    final ba = (baixo >>> 24) / 255, ra = ca + ba * (1 - ca);
    int canal(int s) => (((cima >>> s) & 255) * ca + ((baixo >>> s) & 255) * ba * (1 - ca)) ~/ ra;
    return ((ra * 255).round() << 24) | (canal(16) << 16) | (canal(8) << 8) | canal(0);
  }

  bool dentro(int x, int y) => x >= 0 && y >= 0 && x < l && y < a;

  /// A cor que se ve num ponto, com todas as camadas.
  int corVisivel(int x, int y) {
    if (!dentro(x, y)) return 0;
    var r = 0;
    for (final c in camadas) {
      if (c.visivel) r = sobre(r, c.px[y * l + x], c.opacidade);
    }
    return r;
  }

  // ------------------------------------------------------------ pintar
  Uint32List? _base; // a camada antes do traco

  /// Comeca um traco ou uma forma. Dali em diante tudo se calcula a partir da camada como estava:
  /// passar duas vezes no mesmo sitio nao escurece.
  void comecar() {
    marcar();
    _base = cam.px;
    _px(Uint32List.fromList(cam.px));
  }

  void recomecar() => cam.px.setAll(0, _base!);
  void acabar() => _base = null;

  /// Pinta um pixel do traco. [cor] null = apagar.
  void _ponto(int x, int y, int? cor, double forca) {
    if (!dentro(x, y)) return;
    final i = y * l + x;
    if (sel != null && sel![i] == 0) return;
    final b = _base![i];
    cam.px[i] = cor == null ? (forca >= 1 ? 0 : _menosAlfa(b, forca)) : sobre(b, cor, forca);
  }

  static int _menosAlfa(int c, double forca) {
    final alfa = ((c >>> 24) * (1 - forca)).round();
    return alfa == 0 ? 0 : (alfa << 24) | (c & 0xFFFFFF);
  }

  void ponto(int x, int y, int? cor, {double forca = 1, bool espelhoX = false, bool espelhoY = false}) {
    _ponto(x, y, cor, forca);
    if (espelhoX) _ponto(l - 1 - x, y, cor, forca);
    if (espelhoY) _ponto(x, a - 1 - y, cor, forca);
    if (espelhoX && espelhoY) _ponto(l - 1 - x, a - 1 - y, cor, forca);
  }

  static final _pontas = <int, List<(int, int)>>{};

  /// Os pixels de um pincel redondo de [t] pixels, a volta do centro.
  static List<(int, int)> ponta(int t) => _pontas[t] ??= () {
        final m = (t - 1) ~/ 2, c = (t - 1) / 2, r = t / 2;
        return [
          for (var y = 0; y < t; y++)
            for (var x = 0; x < t; x++)
              if (t < 3 || (x - c) * (x - c) + (y - c) * (y - c) <= r * r - (t == 3 ? 1 : 0.2)) (x - m, y - m)
        ];
      }();

  void linha(int x0, int y0, int x1, int y1, int? cor, {int tamanho = 1, double forca = 1, bool espelhoX = false, bool espelhoY = false}) {
    final p = ponta(tamanho);
    for (final (x, y) in pontosDaLinha(x0, y0, x1, y1)) {
      for (final (dx, dy) in p) {
        ponto(x + dx, y + dy, cor, forca: forca, espelhoX: espelhoX, espelhoY: espelhoY);
      }
    }
  }

  static Iterable<(int, int)> pontosDaLinha(int x0, int y0, int x1, int y1) sync* {
    final dx = (x1 - x0).abs(), dy = -(y1 - y0).abs(), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
    var x = x0, y = y0, e = dx + dy;
    while (true) {
      yield (x, y);
      if (x == x1 && y == y1) return;
      final d = 2 * e;
      if (d >= dy) {
        e += dy;
        x += sx;
      }
      if (d <= dx) {
        e += dx;
        y += sy;
      }
    }
  }

  /// Retangulo ou elipse que cabe entre os dois cantos. Sem [cheia], so o contorno com [tamanho] de grossura.
  void forma(int x0, int y0, int x1, int y1, int? cor, {required bool elipse, required bool cheia, int tamanho = 1, double forca = 1, bool espelhoX = false, bool espelhoY = false}) {
    final xa = min(x0, x1), xb = max(x0, x1), ya = min(y0, y1), yb = max(y0, y1);
    final cx = (xa + xb) / 2, cy = (ya + yb) / 2, rx = (xb - xa + 1) / 2, ry = (yb - ya + 1) / 2;
    bool em(int x, int y, num t) {
      if (!elipse) return x >= xa + t && x <= xb - t && y >= ya + t && y <= yb - t;
      final a1 = rx - t, b1 = ry - t;
      if (a1 <= 0 || b1 <= 0) return false;
      final u = (x - cx) / a1, v = (y - cy) / b1;
      return u * u + v * v <= 1;
    }

    for (var y = max(0, ya); y <= min(a - 1, yb); y++) {
      for (var x = max(0, xa); x <= min(l - 1, xb); x++) {
        if (em(x, y, 0) && (cheia || !em(x, y, tamanho))) ponto(x, y, cor, forca: forca, espelhoX: espelhoX, espelhoY: espelhoY);
      }
    }
  }

  static bool _perto(int p, int q, int t) {
    if (p == q) return true;
    if (t == 0) return false;
    final ap = p >>> 24, aq = q >>> 24;
    if ((ap - aq).abs() > t) return false;
    if (ap < 8 && aq < 8) return true; // quase transparentes: a cor nao se ve
    return (((p >>> 16) & 255) - ((q >>> 16) & 255)).abs() <= t && (((p >>> 8) & 255) - ((q >>> 8) & 255)).abs() <= t && ((p & 255) - (q & 255)).abs() <= t;
  }

  /// A area da mesma cor ligada a este ponto, na camada atual. Nos desenhos lisos, cores parecidas contam.
  Uint8List _regiao(int x, int y) {
    final t = suave ? 40 : 0;
    final px = cam.px, alvo = px[y * l + x], m = Uint8List(l * a), pilha = [y * l + x];
    m[pilha.first] = 1;
    while (pilha.isNotEmpty) {
      final i = pilha.removeLast(), cx = i % l;
      void ver(int n) {
        if (m[n] == 0 && _perto(px[n], alvo, t)) {
          m[n] = 1;
          pilha.add(n);
        }
      }

      if (cx > 0) ver(i - 1);
      if (cx < l - 1) ver(i + 1);
      if (i >= l) ver(i - l);
      if (i < l * (a - 1)) ver(i + l);
    }
    return m;
  }

  bool balde(int x, int y, int cor, {double forca = 1}) {
    if (!dentro(x, y) || (sel != null && sel![y * l + x] == 0)) return false;
    final m = _regiao(x, y);
    comecar();
    for (var i = 0; i < m.length; i++) {
      if (m[i] == 1) {
        _ponto(i % l, i ~/ l, cor, forca);
      } else if (suave && forca >= 1 && (sel == null || sel![i] == 1)) {
        // A borda lisa dos tracos fica meio transparente: a tinta entra por baixo, sem deixar um fio claro.
        final x = i % l;
        if ((x > 0 && m[i - 1] == 1) || (x < l - 1 && m[i + 1] == 1) || (i >= l && m[i - l] == 1) || (i < m.length - l && m[i + l] == 1)) cam.px[i] = sobre(cor, _base![i]);
      }
    }
    acabar();
    return true;
  }

  // ------------------------------------------------------------ selecao
  void selecionar(int x0, int y0, int x1, int y1) {
    final m = Uint8List(l * a);
    var tem = false;
    for (var y = max(0, min(y0, y1)); y <= min(a - 1, max(y0, y1)); y++) {
      for (var x = max(0, min(x0, x1)); x <= min(l - 1, max(x0, x1)); x++) {
        m[y * l + x] = 1;
        tem = true;
      }
    }
    sel = tem ? m : null;
  }

  void varinha(int x, int y) {
    if (dentro(x, y)) sel = _regiao(x, y);
  }

  bool selecionado(int x, int y) => sel != null && dentro(x, y) && sel![y * l + x] == 1;

  /// (x, y, largura, altura) da selecao, ou da camada toda.
  (int, int, int, int) get caixa {
    final m = sel;
    if (m == null) return (0, 0, l, a);
    var x0 = l, y0 = a, x1 = -1, y1 = -1;
    for (var i = 0; i < m.length; i++) {
      if (m[i] == 0) continue;
      x0 = min(x0, i % l);
      x1 = max(x1, i % l);
      y0 = min(y0, i ~/ l);
      y1 = max(y1, i ~/ l);
    }
    return x1 < 0 ? (0, 0, l, a) : (x0, y0, x1 - x0 + 1, y1 - y0 + 1);
  }

  /// Os pixels selecionados (ou a camada toda) e onde estavam.
  (Pedaco, int, int) copiar() {
    final (x0, y0, w, h) = caixa;
    final p = Uint32List(w * h), m = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y0 + y) * l + x0 + x;
        if (sel != null && sel![i] == 0) continue;
        p[y * w + x] = cam.px[i];
        m[y * w + x] = 1;
      }
    }
    return (Pedaco(w, h, p, m), x0, y0);
  }

  void apagar() {
    comecar();
    for (var i = 0; i < cam.px.length; i++) {
      _ponto(i % l, i ~/ l, null, 1);
    }
    acabar();
  }

  /// Tira o pedaco da camada para o mover com [pousar]. Conta como um so passo do historico.
  (Pedaco, int, int) levantar() {
    final r = copiar();
    apagar();
    _base = cam.px;
    return r;
  }

  /// Poe o pedaco em (x, y) por cima da camada como estava em [levantar], e seleciona-o.
  void pousar(Pedaco p, int x, int y) {
    final px = Uint32List.fromList(_base!), m = Uint8List(l * a);
    for (var i = 0; i < p.px.length; i++) {
      final nx = x + i % p.l, ny = y + i ~/ p.l;
      if (p.marca[i] == 0 || !dentro(nx, ny)) continue;
      m[ny * l + nx] = 1;
      px[ny * l + nx] = sobre(px[ny * l + nx], p.px[i]);
    }
    _px(px);
    sel = m;
  }

  void colar(Pedaco p, int x, int y) {
    marcar();
    _base = cam.px;
    pousar(p, x, y);
    acabar();
  }

  /// Vira ou gira a selecao, ou a camada toda se nada estiver selecionado.
  void transformar(Pedaco Function(Pedaco) f) {
    final tudo = sel == null;
    final (p, x, y) = levantar();
    final n = f(p);
    pousar(n, x + ((p.l - n.l) / 2).floor(), y + ((p.a - n.a) / 2).floor());
    acabar();
    if (tudo) sel = null;
  }

  // ------------------------------------------------------------ resultado
  /// Uma camada em RGBA premultiplicado, como a tela pede.
  static Uint8List paraRgba(Uint32List px) {
    final r = Uint32List(px.length);
    for (var i = 0; i < px.length; i++) {
      final v = px[i], al = v >>> 24;
      if (al == 0) continue;
      r[i] = al == 255 ? 0xFF000000 | ((v & 255) << 16) | (v & 0xFF00) | ((v >>> 16) & 255) : (al << 24) | (((v & 255) * al ~/ 255) << 16) | ((((v >>> 8) & 255) * al ~/ 255) << 8) | (((v >>> 16) & 255) * al ~/ 255);
    }
    return r.buffer.asUint8List();
  }

  /// Todas as camadas visiveis juntas, em RGBA premultiplicado, cada pixel repetido [vezes].
  Uint8List compor({int vezes = 1}) {
    final n = l * a, junto = Uint32List(n);
    for (final c in camadas) {
      if (!c.visivel || c.opacidade <= 0) continue;
      final p = c.px, o = c.opacidade;
      for (var i = 0; i < n; i++) {
        final v = p[i];
        if (v >>> 24 != 0) junto[i] = sobre(junto[i], v, o);
      }
    }
    final w = l * vezes, r = Uint8List(n * vezes * vezes * 4);
    for (var y = 0; y < a; y++) {
      final linha = y * vezes * w * 4;
      for (var x = 0; x < l; x++) {
        final v = junto[y * l + x], al = v >>> 24;
        if (al == 0) continue;
        final re = ((v >>> 16) & 255) * al ~/ 255, g = ((v >>> 8) & 255) * al ~/ 255, b = (v & 255) * al ~/ 255;
        for (var k = 0; k < vezes; k++) {
          final j = linha + (x * vezes + k) * 4;
          r[j] = re;
          r[j + 1] = g;
          r[j + 2] = b;
          r[j + 3] = al;
        }
      }
      for (var k = 1; k < vezes; k++) {
        r.setRange(linha + k * w * 4, linha + (k + 1) * w * 4, r, linha);
      }
    }
    return r;
  }

  /// As [n] cores que mais aparecem nas camadas visiveis, da mais usada para a menos.
  List<int> coresUsadas(int n) {
    final conta = <int, int>{};
    for (final c in camadas) {
      if (!c.visivel || c.opacidade <= 0) continue;
      // Pixels iguais seguidos contam-se de uma vez: e o caso normal, e poupa quase todo o trabalho.
      var antes = 0, seguidos = 0;
      void juntar() {
        if (antes >>> 24 != 0) conta[antes | 0xFF000000] = (conta[antes | 0xFF000000] ?? 0) + seguidos;
      }

      for (final v in c.px) {
        if (v == antes) {
          seguidos++;
        } else {
          juntar();
          antes = v;
          seguidos = 1;
        }
      }
      juntar();
    }
    final l = conta.keys.toList()..sort((a, b) => conta[b]!.compareTo(conta[a]!));
    return l.take(n).toList();
  }

  /// Quantas vezes aumentar para o lado maior chegar perto de [lado], sem borrar.
  int vezesPara(int lado) => max(1, lado ~/ max(l, a));
}
