import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'blocos_folhas.dart';
import 'caixas.dart';
import 'editor.dart';
import 'frases.dart';
import 'icones.dart';
import 'lingua.dart';
import 'mesa.dart';
import 'momentos.dart';
import 'nucleo/blocos.dart';
import 'opcoes_editor.dart';
import 'pecas.dart';
import 'prefs.dart';
import 'sons.dart';
import 'tema.dart';

/// Abre os blocos de um objeto ou da cena (sem [id]). Sem nenhum momento marcado, comeca por perguntar qual.
Future<void> abrirBlocos(BuildContext c, Mesa m, int? id, {void Function(Roteiro)? antes}) async {
  final r = Roteiro(m, id);
  try {
    if (r.lua != null) return await folhaLua(c, r.lua!, aviso: true);
    antes?.call(r);
    if (r.acordados.isEmpty && !await folhaMomentos(c, r, abrir: true)) return;
    if (c.mounted) await abrir<void>(c, EditorBlocos(r), inteira: true);
  } finally {
    r.gravar();
    // A tela ainda se desvanece por uns instantes.
    Future<void>.delayed(const Duration(milliseconds: 500), r.dispose);
  }
}

/// O que o dedo leva: um bloco ou uma pilula, novos ou tirados da mesa, ou um grupo inteiro.
class _Carga {
  _Carga.bloco(Bloco this.bloco, {this.novo = false})
      : valor = null,
        grupo = null,
        sair = null;
  _Carga.grupo(Bloco this.grupo)
      : bloco = null,
        valor = null,
        sair = null,
        novo = false;
  _Carga.pilula(Object this.valor, {this.sair})
      : bloco = null,
        grupo = null,
        novo = sair == null;
  final Bloco? bloco, grupo;
  final Object? valor;
  final VoidCallback? sair;
  final bool novo;
}

class EditorBlocos extends StatefulWidget {
  const EditorBlocos(this.r, {super.key});
  final Roteiro r;

  @override
  State<EditorBlocos> createState() => _EditorBlocosState();
}

class _EditorBlocosState extends State<EditorBlocos> with WidgetsBindingObserver, TickerProviderStateMixin {
  Roteiro get r => widget.r;
  Mesa get m => r.m;
  CoresDosBlocos get cores => CoresDosBlocos.atual;

  final _tira = ScrollController();
  final _mesa = GlobalKey(), _gaveta = GlobalKey();
  late String _cat = r.daCena ? 'controle' : 'mover';

  // -- arrastar
  final _vaos = <_VaoState>{}, _encaixes = <_EncaixeState>{};
  final _carga = ValueNotifier<_Carga?>(null);
  final _cai = ValueNotifier<_VaoState?>(null);
  final _acende = ValueNotifier<_EncaixeState?>(null);
  final _noLixo = ValueNotifier(false);
  Offset _pega = Offset.zero, _dedo = Offset.zero, _partida = Offset.zero;
  Timer? _sobe;

  /// O que se copiou vale entre objetos, enquanto a app esta aberta.
  static Bloco? _copiado;
  void Function(String)? _falhava;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    r.addListener(_mudou);
    _mostrarFicha();
    _acertar();
    _falhava = m.aoFalhar;
    m.aoFalhar = (e) {
      if (mounted) aviso(context, e);
    };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    r.removeListener(_mudou);
    m.aoFalhar = _falhava;
    _sobe?.cancel();
    _voa.dispose();
    _corre.dispose();
    _tira.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed) r.gravar();
  }

  Bloco? _visto;
  final _ficha = GlobalKey();
  void _mudou() {
    if (mounted) setState(() {});
    _mostrarFicha();
    _acertar();
  }

  /// A tira de cima rola ate ao momento aberto.
  void _mostrarFicha() {
    if (identical(_visto, r.atual)) return;
    _visto = r.atual;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _ficha.currentContext;
      if (c != null && c.mounted) Scrollable.ensureVisible(c, alignment: 0.5, duration: const Duration(milliseconds: 200));
    });
  }

  // ------------------------------------------------------------ juntar
  /// Um bloco novo; na cena, "este objeto" nao existe e passa a ser um dos objetos dela.
  Bloco _novo(String t) {
    final b = novoBloco(t);
    if (!r.daCena) return b;
    final l = r.nomes('objeto'), n = l.contains('jogador') ? 'jogador' : (l.firstOrNull ?? '');
    for (final k in b.keys.toList()) {
      if (b[k] case {'o': 'eu'}) b[k] = {'o': 'nome', 'n': n};
    }
    return b;
  }

  /// Tocar num bloco da gaveta: entra depois do escolhido (ou dentro dele), ou no fim do momento aberto.
  void _juntar(Bloco b) {
    final a = r.atual, s = r.escolhido;
    Sons.tocar(Som.encaixar);
    r.mudar(() {
      final onde = s == null ? null : achar(r.raizes, s);
      if (s != null && s['corpo'] is List) {
        final l = s['corpo'] as List;
        definicoes[s['t']]!.evento ? l.insert(0, b) : l.add(b);
      } else if (onde != null) {
        onde.$1.insert(onde.$2 + 1, b);
      } else if (a != null) {
        (a['corpo'] as List).add(b);
      } else {
        r.raizes.add(novoSolto([b], _noMundo(_area.center(Offset.zero) - const Offset(110, 30))));
      }
      if (s != null) r.escolhido = b;
    });
    if (s == null && a != null) WidgetsBinding.instance.addPostFrameCallback((_) => _verFim(a));
  }

  void _duplicar(Bloco b) {
    Sons.tocar(Som.encaixar);
    r.mudar(() {
        final c = copiarJson(b) as Bloco, onde = achar(r.raizes, b);
        if (onde == null) return;
        onde.$1.insert(onde.$2 + 1, c);
        if (definicoes[b['t']]!.evento) {
          c.remove('mesa');
          r.atual = c;
        }
        r.escolhido = c;
      });
  }

  void _apagar(Bloco b) {
    r.mudar(() {
      final onde = achar(r.raizes, b);
      if (onde != null) onde.$1.removeAt(onde.$2);
      r.escolhido = null;
    });
    Sons.tocar(Som.apagar);
  }

  // ------------------------------------------------------------ arrastar
  /// Da mesa, a copia que o dedo leva tem o tamanho com que la se ve.
  Widget _levavel(_Carga c, Widget filho, {Widget? sombra}) {
    final z = c.novo ? 1.0 : _zoom;
    return LongPressDraggable<_Carga>(
      data: c,
      delay: _segurar,
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: (d, x, p) => _pega = (x.findRenderObject()! as RenderBox).globalToLocal(p) * (c.novo ? 1 : _zoom),
      onDragStarted: () => _pegar(c),
      onDragUpdate: (d) => _andar(d.globalPosition),
      onDragEnd: (_) => _largar(),
      feedback: Transform.scale(
        scale: z,
        alignment: Alignment.topLeft,
        child: Material(type: MaterialType.transparency, child: Transform.rotate(angle: -0.035, child: Opacity(opacity: 0.94, child: sombra ?? filho))),
      ),
      childWhenDragging: c.novo ? null : Opacity(opacity: 0.3, child: filho),
      child: filho,
    );
  }

  static const _segurar = Duration(milliseconds: 170);

  void _pegar(_Carga c, [Offset? onde]) {
    FocusScope.of(context).unfocus();
    _voa.stop();
    _corre.stop();
    _partida = onde ?? Offset.infinite;
    _carga.value = c;
    Sons.tocar(Som.pegar);
  }

  /// Segurar o "Quando" (ou o nome dos blocos soltos) leva o grupo inteiro.
  Widget _cabo(Bloco g, Widget filho) => RawGestureDetector(
        gestures: {
          LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(duration: _segurar),
            (x) => x
              ..onLongPressStart = (d) {
                final c = _caixaDe(_chave(g).currentContext);
                if (c == null || _carga.value != null) return;
                _pega = d.globalPosition - c.topLeft;
                HapticFeedback.selectionClick();
                _pegar(_Carga.grupo(g), d.globalPosition);
                setState(() {});
              }
              ..onLongPressMoveUpdate = ((d) => _andar(d.globalPosition))
              ..onLongPressEnd = ((_) => _largar())
              ..onLongPressCancel = () {
                if (_carga.value?.grupo == g) _largar(nada: true);
              },
          ),
        },
        child: filho,
      );

  /// Onde se ve no ecra, com o zoom da mesa.
  static Rect? _caixaDe(BuildContext? c) {
    final b = c?.findRenderObject();
    return b is RenderBox && b.hasSize && b.attached ? Rect.fromPoints(b.localToGlobal(Offset.zero), b.localToGlobal(b.size.bottomRight(Offset.zero))) : null;
  }

  Rect? _onde(GlobalKey k) => _caixaDe(k.currentContext);

  void _andar(Offset p) {
    _dedo = p;
    if (!_partida.isFinite) _partida = p;
    final c = _carga.value, mesa = _onde(_mesa);
    if (c == null || mesa == null) return;
    _noLixo.value = !c.novo && (_onde(_gaveta)?.contains(p) ?? false);
    final dentro = mesa.contains(p);
    final g = c.grupo;
    if (g != null) _desvio.value = (g, _noMundo(p - _pega - mesa.topLeft) - (lugarDe(g) ?? Offset.zero));
    if (c.bloco != null || g != null && solto(g)) {
      bool leva(List<dynamic> l) => g == null ? contem(c.bloco!, l) : contem(g, l);
      // Conta o canto de cima do bloco, nao o dedo: e ele que se ve encostar.
      final canto = p - _pega;
      _VaoState? melhor;
      // Mais longe do que isto fica solto na mesa.
      var perto = 72 * _zoom.clamp(0.55, 1.0);
      if (dentro) {
        for (final v in _vaos) {
          final x = v.caixa;
          if (x == null || leva(v.widget.lista)) continue;
          final d = (canto.dy - x.top).abs() + (canto.dx - x.left).abs() * 0.45;
          if (d < perto) {
            perto = d;
            melhor = v;
          }
        }
      }
      if (!identical(melhor, _cai.value) && melhor != null) HapticFeedback.selectionClick();
      _cai.value = melhor;
    } else if (g == null) {
      final t = tipoDe(c.valor);
      _EncaixeState? melhor;
      var perto = 34.0, area = double.infinity;
      if (dentro) {
        for (final e in _encaixes) {
          final x = e.caixa;
          if (x == null || !encaixa(t, e.widget.cabe) || contemValor(c.valor, e.widget.valor) && e.widget.valor is Map || contemValor(c.valor, e.widget.dono)) continue;
          final d = (Offset(p.dx.clamp(x.left, x.right), p.dy.clamp(x.top, x.bottom)) - p).distance, a = x.width * x.height;
          // Dos que estao debaixo do dedo ganha o de dentro.
          if (d < perto || d == perto && a < area) {
            perto = d;
            area = a;
            melhor = e;
          }
        }
      }
      if (!identical(melhor, _acende.value) && melhor != null) HapticFeedback.selectionClick();
      _acende.value = melhor;
    }
    _rolar(mesa);
  }

  /// Perto da borda a mesa anda sozinha, mas so para o lado para onde o dedo foi.
  void _rolar(Rect mesa) {
    Offset passo() {
      if (!mesa.contains(_dedo)) return Offset.zero;
      final d = _dedo - _partida;
      double eixo(double p, double a, double b, double foi) => p < a + 40 && foi < -24 ? 7 : (p > b - 40 && foi > 24 ? -7 : 0);
      return Offset(eixo(_dedo.dx, mesa.left, mesa.right, d.dx), eixo(_dedo.dy, mesa.top, mesa.bottom, d.dy));
    }

    if (passo() == Offset.zero) {
      _sobe?.cancel();
      _sobe = null;
      return;
    }
    _sobe ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      final v = passo();
      if (v == Offset.zero || _carga.value == null) return;
      _mover(_zoom, _pan + v);
      _andar(_dedo);
    });
  }

  void _largar({bool nada = false}) {
    _sobe?.cancel();
    _sobe = null;
    final c = _carga.value, vao = _cai.value, encaixe = _acende.value, lixo = _noLixo.value, mesa = _onde(_mesa);
    _carga.value = null;
    _cai.value = null;
    _acende.value = null;
    _noLixo.value = false;
    _desvio.value = null;
    if (c == null || nada || mesa == null || !mounted) return;
    final g = c.grupo;
    if (lixo) {
      if (g != null) {
        r.mudar(() => r.raizes.remove(g));
        Sons.tocar(Som.apagar);
      } else if (c.bloco != null) {
        _apagar(c.bloco!);
      } else {
        r.mudar(c.sair!);
        Sons.tocar(Som.apagar);
      }
      return;
    }
    final canto = _noMundo(_dedo - _pega - mesa.topLeft);
    void encaixou() {
      Sons.tocar(Som.encaixar);
      HapticFeedback.lightImpact();
    }

    if (g != null) {
      if (!mesa.contains(_dedo)) return setState(() {});
      r.mudar(() {
        if (vao == null) {
          g['mesa'] = naGrade(canto);
        } else {
          vao.widget.lista.insertAll(vao.widget.indice, [...g['corpo'] as List]);
          r.raizes.remove(g);
        }
      });
      vao == null ? Sons.tocar(Som.pilula) : encaixou();
    } else if (c.bloco case final b?) {
      if (vao == null) {
        if (!mesa.contains(_dedo)) return;
        r.mudar(() {
          final de = c.novo ? null : achar(r.raizes, b);
          de?.$1.removeAt(de.$2);
          r.raizes.add(novoSolto([c.novo ? copiarJson(b) : b], canto));
          r.escolhido = null;
        });
        return Sons.tocar(Som.pilula);
      }
      final l = vao.widget.lista, i = vao.widget.indice;
      r.mudar(() {
        c.novo ? l.insert(i, copiarJson(b)) : mover(r.raizes, b, l, i);
        r.escolhido = null;
      });
      encaixou();
    } else if (encaixe != null) {
      final v = copiarJson(c.valor), por = encaixe.widget.por;
      r.mudar(() {
        c.sair?.call();
        por(v);
      });
      Sons.tocar(Som.pilula);
      HapticFeedback.lightImpact();
    }
  }

  // ------------------------------------------------------------ camera
  /// Zoom e onde fica, na tela, o ponto 0,0 da mesa.
  final _cam = ValueNotifier<(double, Offset)>((1, const Offset(12, 14)));
  double get _zoom => _cam.value.$1;
  Offset get _pan => _cam.value.$2;
  Offset _noMundo(Offset p) => (p - _pan) / _zoom;
  Size _area = Size.zero;

  /// O grupo que o dedo leva e quanto ja andou.
  final _desvio = ValueNotifier<(Bloco, Offset)?>(null);
  late final _voa = AnimationController(vsync: this, duration: const Duration(milliseconds: 260)), _corre = AnimationController.unbounded(vsync: this);
  double _zoom0 = 1;
  Offset _preso = Offset.zero;
  static const _menor = 0.25, _maior = 2.0;

  /// A mesa acaba: ninguem se perde no vazio.
  void _mover(double z, Offset p) => _cam.value = (z, Offset(p.dx.clamp(-5000 * z, 4500 * z), p.dy.clamp(-9000 * z, 4500 * z)));

  void _zoomEm(Offset p, double z) {
    final n = z.clamp(_menor, _maior), m = _noMundo(p);
    _mover(n, p - m * n);
  }

  void _comecar(ScaleStartDetails d) {
    _voa.stop();
    _corre.stop();
    _zoom0 = _zoom;
    _preso = _noMundo(d.localFocalPoint);
  }

  void _puxar(ScaleUpdateDetails d) {
    final z = (_zoom0 * d.scale).clamp(_menor, _maior);
    _mover(z, d.localFocalPoint - _preso * z);
    if (_carga.value != null) _andar(_dedo);
  }

  void _soltar(ScaleEndDetails d) {
    final v = d.velocity.pixelsPerSecond, n = v.distance;
    if (d.pointerCount > 0 || n < 120 || Prefs.i.menosAnimacoes) return;
    var antes = 0.0;
    void anda() {
      _mover(_zoom, _pan + v / n * (_corre.value - antes));
      antes = _corre.value;
    }

    _corre
      ..value = 0
      ..addListener(anda);
    _corre.animateWith(FrictionSimulation(0.02, 0, n)).whenCompleteOrCancel(() => _corre.removeListener(anda));
  }

  void _voar(double z, Offset p) {
    _corre.stop();
    _voa.stop();
    final (z0, p0) = _cam.value;
    if (Prefs.i.menosAnimacoes) return _mover(z, p);
    void anda() {
      final k = Curves.easeOutCubic.transform(_voa.value);
      _mover(z0 + (z - z0) * k, Offset.lerp(p0, p, k)!);
    }

    _voa.addListener(anda);
    _voa.forward(from: 0).whenCompleteOrCancel(() => _voa.removeListener(anda));
  }

  // ------------------------------------------------------------ lugar dos grupos
  final _chaves = Expando<GlobalKey>();
  GlobalKey _chave(Bloco g) => _chaves[g] ??= GlobalKey();

  /// O grupo na mesa, sem contar com o zoom. Nulo enquanto nao foi desenhado ou arrumado.
  Rect? _caixa(Bloco g) {
    final b = _chave(g).currentContext?.findRenderObject(), o = lugarDe(g);
    return o != null && b is RenderBox && b.hasSize ? o & b.size : null;
  }

  bool _acertando = false;

  /// Depois de desenhar: da lugar a quem nao tem, afasta os que ficaram por cima de outros e mostra o momento aberto.
  void _acertar() {
    if (_acertando) return;
    _acertando = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _acertando = false;
      if (!mounted || _area.isEmpty || _carga.value != null) return;
      if (_arrumar()) {
        r.arrumado();
        setState(() {});
      }
      final a = r.atual;
      if (!identical(a, _mostrado)) {
        final primeira = _mostrado == null;
        _mostrado = a;
        if (a != null && (primeira || !_aVista(a))) _focar(a, ja: primeira);
      }
    });
  }

  Bloco? _mostrado;

  bool _arrumar() {
    final l = r.naMesa, tam = <Bloco, Size>{};
    for (final g in l) {
      final b = _chave(g).currentContext?.findRenderObject();
      if (b is! RenderBox || !b.hasSize) return false;
      tam[g] = b.size;
    }
    final novos = [for (final g in l) if (lugarDe(g) == null) g];
    var mexeu = novos.isNotEmpty;
    if (novos.length == l.length) {
      // Em colunas, cada um na mais curta.
      final n = sqrt(l.length).ceil().clamp(1, 4), alto = List.filled(n, 0.0);
      for (final g in l) {
        var c = 0;
        for (var i = 1; i < n; i++) {
          if (alto[i] < alto[c] - 1) c = i;
        }
        g['mesa'] = naGrade(Offset(c * 385.0, alto[c]));
        alto[c] += tam[g]!.height + 44;
      }
    } else {
      for (final g in novos) {
        final outros = [for (final x in l) if (lugarDe(x) case final o?) o & tam[x]!];
        g['mesa'] = naGrade(Offset(outros.map((x) => x.left).reduce(min), outros.map((x) => x.bottom).reduce(max) + 44));
      }
    }
    Rect caixa(Bloco g) => lugarDe(g)! & tam[g]!;
    for (var volta = 0; volta < l.length; volta++) {
      final ordem = [...l]..sort((a, b) => caixa(a).top.compareTo(caixa(b).top));
      var bateu = false;
      for (var i = 0; i < ordem.length; i++) {
        for (var j = i + 1; j < ordem.length; j++) {
          final a = caixa(ordem[i]), b = caixa(ordem[j]);
          if (!a.overlaps(b) || a.bottom + 33 > meiaMesa) continue;
          ordem[j]['mesa'] = naGrade(Offset(b.left, a.bottom + 33));
          bateu = mexeu = true;
        }
      }
      if (!bateu) break;
    }
    return mexeu;
  }

  bool _aVista(Bloco g) {
    final c = _caixa(g);
    if (c == null) return false;
    final t = c.topLeft * _zoom + _pan;
    return t.dx > -20 && t.dy > -10 && t.dx < _area.width - 120 && t.dy < _area.height - 90;
  }

  void _focar(Bloco g, {bool ja = false}) {
    final c = _caixa(g);
    if (c == null) return;
    final z = ((_area.width - 24) / c.width).clamp(0.7, 1.0), p = Offset(12, 14) - c.topLeft * z;
    ja ? _mover(z, p) : _voar(z, p);
  }

  /// O bloco que acabou de entrar no fim tem de se ver.
  void _verFim(Bloco g) {
    final c = mounted ? _caixa(g) : null;
    if (c == null) return;
    final t = Rect.fromPoints(c.topLeft * _zoom + _pan, c.bottomRight * _zoom + _pan), fundo = _area.height - 76;
    final dy = t.bottom > fundo ? fundo - t.bottom : (t.bottom < 70 ? 70 - t.bottom : 0.0), dx = t.left < 0 || t.left > _area.width - 150 ? 12 - t.left : 0.0;
    if (dx != 0 || dy != 0) _voar(_zoom, _pan + Offset(dx, dy));
  }

  void _verTudo() {
    final l = [for (final g in r.naMesa) _caixa(g)].nonNulls.toList();
    if (l.isEmpty) return;
    final c = l.reduce((a, b) => a.expandToInclude(b));
    final z = min((_area.width - 28) / c.width, (_area.height - 84) / c.height).clamp(_menor, 1.0);
    _voar(z, Offset((_area.width - c.width * z) / 2, max(14, (_area.height - 56 - c.height * z) / 2)) - c.topLeft * z);
  }

  /// Poe todos os grupos em colunas outra vez.
  void _porEmOrdem() {
    r.mudar(() {
      for (final g in r.raizes) {
        g.remove('mesa');
      }
    });
    Sons.tocar(Som.pilula);
    WidgetsBinding.instance.addPostFrameCallback((_) => WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _verTudo() : null));
  }

  void _escolher(Bloco b) {
    final g = r.raizes.where((g) => identical(g, b) || achar(g['corpo'] as List, b) != null).firstOrNull;
    if (g != null && !solto(g)) {
      r.atual = g;
      _mostrado = g;
    }
    r.escolher(b);
  }

  // ------------------------------------------------------------ mudar um campo
  Future<void> _valor(Object? agora, Cabe cabe, void Function(Object?) por) async {
    final x = await folhaValor(context, r, agora, cabe);
    if (x != null) r.mudar(() => por(x.$1));
  }

  Future<void> _objeto(Object? agora, void Function(Object?) por) async {
    final x = await folhaObjeto(context, r, agora);
    if (x != null) r.mudar(() => por(x));
  }

  Future<void> _opcao(Object? agora, Map<String, String> l, void Function(Object?) por) async {
    final x = await folhaOpcoes(context, tr('Escolher'), l, '$agora');
    if (x != null) r.mudar(() => por(x));
  }

  Future<void> _nome(Bloco? b, Object? agora, String fonte, String titulo, void Function(Object?) por) async {
    final definindo = b?['t'] == 'definir';
    final x = await folhaNome(context, r, definindo ? '' : fonte, titulo, '${agora ?? ''}', vazio: switch (b?['t']) {
      'clicado' => r.daCena ? null : r.nome,
      'tocar' || 'criado' || 'sumiu' || 'para_objeto' => tr('qualquer um'),
      'camada' => tr('Mundo'),
      null when fonte == 'quem' => tr('objetos'),
      _ => null,
    });
    if (x == null) return;
    r.mudar(() {
      if (definindo) {
        // O bloco muda de nome em todo o lado onde e usado.
        void ver(List<dynamic> l) {
          for (final y in l) {
            if (y['t'] == 'usar' && y['n'] == agora) y['n'] = x;
            for (final f in const ['corpo', 'senao']) {
              if (y[f] is List) ver(y[f] as List);
            }
          }
        }

        ver(r.raizes);
      }
      por(x);
    });
  }

  // ------------------------------------------------------------ pilulas
  static const _tinta = CoresDosBlocos.tinta;

  Color _corDe(Bloco b) => cores.categoria(definicoes[b['t']]!.categoria);
  static const _letra = TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _tinta, height: 1.15);

  Widget _pilula(Cabe tipo, int nivel, List<Widget> partes, VoidCallback? aoTocar) {
    final composta = partes.length > 1;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: aoTocar,
      child: Container(
        constraints: const BoxConstraints(minHeight: 33, minWidth: 38),
        padding: EdgeInsets.symmetric(horizontal: composta ? 8 : 12, vertical: composta ? 3 : 5),
        decoration: BoxDecoration(color: cores.pilula(tipo, nivel), borderRadius: BorderRadius.circular(tipo == Cabe.logico || tipo == Cabe.lista ? 9 : 17)),
        child: DefaultTextStyle.merge(
          style: _letra,
          child: composta
              ? Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: partes)
              : Center(widthFactor: 1, heightFactor: 1, child: partes.first),
        ),
      ),
    );
  }

  /// Uma escolha de lista: escura, dentro do bloco ou da pilula, com a seta para baixo.
  Widget _escolha(String texto, VoidCallback f, {Color? noBloco}) {
    final naPilula = noBloco == null, cor = naPilula ? _tinta : cores.letra(noBloco);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: f,
      child: Container(
        constraints: BoxConstraints(minHeight: naPilula ? 27 : 33),
        padding: const EdgeInsets.fromLTRB(10, 3, 6, 3),
        decoration: BoxDecoration(color: naPilula ? const Color(0x1F000000) : cores.buraco(noBloco), borderRadius: BorderRadius.circular(9)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(texto, maxLines: 2, overflow: TextOverflow.ellipsis, style: _letra.copyWith(color: cor))),
          const SizedBox(width: 3),
          Icone(Ic.baixo, tamanho: 14, cor: cor),
        ]),
      ),
    );
  }

  String _bonito(String fonte, Object? n) => fonte == 'particulas' || fonte == 'tecla' ? tr(nomesBonitos[n] ?? '$n') : '$n';

  Widget _desenhoDoValor(Object? v, int nivel, Cabe cabe, void Function(Object?) por) {
    final t = tipoDe(v);
    void tocar() => _valor(v, cabe, por);
    if (v is! Map) {
      final texto = v is num ? numeroCurto(v) : (v is bool ? tr(v ? 'verdadeiro' : 'falso') : ('$v'.isEmpty ? '“ ”' : '“$v”'));
      return _pilula(cabe == Cabe.logico ? Cabe.logico : t, nivel, [Text(texto)], tocar);
    }
    void parte(String k, Object? x) {
      v[k] = x;
      // Com verdadeiro ou falso so faz sentido "igual" ou "diferente".
      if (v['v'] == 'cmp' && k != 'op' && comparaLogico(v) && v['op'] != '~=') v['op'] = '==';
    }

    return _pilula(t, nivel, [
      for (final p in partesDoValor(v))
        switch (p) {
          PTexto(t: final x) => Text(v['v'] == 'var' ? x : tr(x)),
          PValor(:final k, cabe: final c) => _slot(v[k], nivel + 1, c, (x) => parte(k, x), v),
          POpcao(:final k, :final opcoes, :final curtas) => _escolha(tr(curtas['${v[k]}'] ?? opcoes['${v[k]}'] ?? '${v[k]}'), () => _opcao(v[k], opcoes, (x) => parte(k, x))),
          PObjeto() => _slotObjeto(v['o'], nivel + 1, (x) => parte('o', x), v),
          PNome(:final k, :final fonte, :final vazio) => _escolha('${v[k]}'.isEmpty ? tr(vazio) : _bonito(fonte, v[k]), () => _nome(null, v[k], fonte, tr('Escolher'), (x) => parte(k, x))),
          PLista(:final k) => _slotLista(v[k], nivel + 1, (x) => parte(k, x), v),
        },
    ], tocar);
  }

  Widget _slot(Object? v, int nivel, Cabe cabe, void Function(Object?) por, Object? dono) {
    final d = _desenhoDoValor(v, nivel, cabe, por);
    return _Encaixe(this, cabe, v, dono, por, v is Map ? _levavel(_Carga.pilula(v, sair: () => por(copiarJson(vazioDe[cabe]))), d) : d);
  }

  Widget _desenhoDoObjeto(Object? v, int nivel, void Function(Object?) por) {
    final o = v is Map ? v : const {'o': 'eu'}, n = '${o['n'] ?? ''}', f = '${o['f'] ?? ''}';
    void tocar() => _objeto(v, por);
    Widget filtro(String texto) => Text('$texto ${f.isEmpty ? tr('qualquer um') : f}');
    return _pilula(Cabe.objeto, nivel, [
      switch (o['o']) {
        'eu' => Text(r.daCena ? tr('objeto?') : r.nome),
        'outro' => Text(tr('o outro objeto')),
        'cada' => Text(tr('objeto da vez')),
        'filho' => Text(tr('filho {0}', [n])),
        'perto' => filtro(tr('o mais perto:')),
        'sorteado' => filtro(tr('um ao acaso:')),
        'var' => Text(n.isEmpty ? tr('variável?') : n),
        _ => Text(n.isEmpty ? tr('objeto?') : n),
      },
      if (o['o'] == 'perto' && o['d'] != null) ...[Text(tr('até')), _slot(o['d'], nivel + 1, Cabe.numero, (x) => o['d'] = x, o)],
    ], tocar);
  }

  Widget _slotObjeto(Object? v, int nivel, void Function(Object?) por, Object? dono) {
    final d = _desenhoDoObjeto(v, nivel, por);
    return _Encaixe(this, Cabe.objeto, v, dono, por, v is Map && v['o'] != 'eu' ? _levavel(_Carga.pilula(v, sair: () => por({'o': 'eu'})), d) : d);
  }

  Widget _slotLista(Object? n, int nivel, void Function(Object?) por, Object? dono) => _Encaixe(this, Cabe.lista, n, dono, (x) => por(x is Map ? x['n'] : x),
      _pilula(Cabe.lista, nivel, [Text('$n'.isEmpty ? tr('lista?') : '$n')], () => _nome(null, n, 'lista', tr('Lista'), por)));

  // ------------------------------------------------------------ blocos
  Widget _campo(Bloco b, String k, Campo c) {
    final v = b[k], cor = _corDe(b), sobre = cores.letra(cor);
    void por(Object? x) => b[k] = x;
    switch (c.tipo) {
      case Tipo.valor || Tipo.cond:
        return _slot(v, 0, cabeEm(c)!, por, b);
      case Tipo.opcao:
        return _escolha(tr(c.opcoes['$v'] ?? '$v'), () => _opcao(v, c.opcoes, por), noBloco: cor);
      case Tipo.objeto:
        return _slotObjeto(v, 0, por, b);
      case Tipo.variavel || Tipo.guarda:
        final n = '${(v as Map)['n']}', guarda = c.tipo == Tipo.guarda;
        final p = _pilula(guarda ? Cabe.objeto : Cabe.variavel, 0, [Text(n.isEmpty ? tr('variável?') : n)], () async {
          final x = await folhaVariavel(context, r, objeto: guarda);
          if (x != null) r.mudar(() => por(guarda ? {'onde': x['onde'], 'n': x['n']} : x));
        });
        return guarda ? p : _Encaixe(this, Cabe.variavel, v, b, por, p);
      case Tipo.nome:
        if (c.fonte == 'lista') return _slotLista(v, 0, por, b);
        final falta = switch (b['t']) {
          'clicado' => r.daCena ? tr('objeto?') : r.nome,
          'camada' => tr('Mundo'),
          'tile_celula' when c.fonte == 'mapa' => tr('este mapa'),
          'tocar' || 'criado' || 'sumiu' => tr('qualquer um'),
          _ => c.fonte == 'quem' ? tr('qualquer um') : '${tr(c.rotulo)}?',
        };
        return _escolha('$v'.isEmpty ? falta : _bonito(c.fonte, v), () => _nome(b, v, c.fonte, tr(c.rotulo.isEmpty ? 'Escolher' : c.rotulo), por), noBloco: cor);
      case Tipo.cor:
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            final x = await folhaCor(context, '$v');
            if (x != null) r.mudar(() => por(x));
          },
          child: Container(width: 44, height: 33, decoration: BoxDecoration(color: corDeHex('$v'), borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white, width: 2))),
        );
      case Tipo.texto:
        return _escolha('$v'.isEmpty ? '…' : '$v', () async {
          final x = await folhaTexto(context, tr(c.rotulo.isEmpty ? 'Nota' : c.rotulo), '$v');
          if (x != null) r.mudar(() => por(x));
        }, noBloco: cor);
      case Tipo.marca:
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Sons.tocar(v == true ? Som.desligar : Som.ligar);
            r.mudar(() => por(v != true));
          },
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 24, height: 24, decoration: BoxDecoration(color: v == true ? sobre : Colors.transparent, borderRadius: BorderRadius.circular(7), border: Border.all(color: sobre, width: 2)), child: v == true ? Icone(Ic.certo, tamanho: 16, cor: sobre == _tinta ? Colors.white : _tinta) : null),
            const SizedBox(width: 7),
            Text(tr(c.rotulo)),
          ]),
        );
    }
  }

  /// A frase do bloco com os campos no lugar. Na [gaveta] nada se toca por dentro.
  Widget _frase(Bloco b, {bool gaveta = false}) {
    final d = definicoes[b['t']]!, l = <Widget>[], cor = _corDe(b), sobre = cores.letra(cor);
    void por(String frase, Campo? Function(String) campo) => frase.splitMapJoin(RegExp(r'\{(\w+|\*)\}'), onMatch: (x) {
          final k = x[1]!;
          l.add(k == '*' ? Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: cores.buraco(cor), borderRadius: BorderRadius.circular(9)), child: Text(r.nome)) : _campo(b, k, campo(k)!));
          return '';
        }, onNonMatch: (t) {
          if (t.trim().isNotEmpty) l.add(Text(t.trim()));
          return '';
        });
    if (d.evento) l.add(Icone(iconeDoMomento(b['t']), tamanho: 18, cor: sobre));
    por(d.evento ? fraseDoMomento(b, r.daCena) : tr(d.frase), (k) => d.campos[k]);
    for (final x in d.extras.entries) {
      if (!b.containsKey(x.key)) continue;
      por(tr(x.value.$1).replaceFirst('{}', '{${x.key}}'), (_) => x.value.$2);
    }
    if (d.extras.isNotEmpty && !gaveta) {
      l.add(Tooltip(
        message: tr('Mais opções do bloco'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            final k = await folhaExtras(context, b, d);
            if (k != null) r.mudar(() => b.containsKey(k) ? b.remove(k) : b[k] = copiarJson(d.extras[k]!.$2.padrao));
          },
          child: Container(width: 33, height: 33, decoration: BoxDecoration(color: cores.buraco(cor), borderRadius: BorderRadius.circular(9)), child: Center(child: Icone(Ic.mais, tamanho: 17, cor: sobre))),
        ),
      ));
    }
    final w = Wrap(spacing: 7, runSpacing: 5, crossAxisAlignment: WrapCrossAlignment.center, children: l);
    return DefaultTextStyle.merge(style: _letra.copyWith(color: sobre, fontSize: 15.5), child: gaveta ? IgnorePointer(child: w) : w);
  }

  Widget _cabeca(Bloco b, {bool gaveta = false, Color? deCima, double largura = 330}) {
    final d = definicoes[b['t']]!;
    return CustomPaint(
      painter: PintaBloco(cores, cores.categoria(d.categoria), deCima: deCima, chapeu: d.evento, abraco: b['corpo'] is List && !d.evento, marca: identical(b, r.escolhido) ? cores.marca : (!gaveta && r.problemas.containsKey(b) ? Cores.erro : null)),
      child: Container(
        constraints: BoxConstraints(minHeight: d.evento ? 52 : 46, maxWidth: max(230, largura)),
        padding: EdgeInsets.fromLTRB(13, d.evento ? 9 : 7, 13, 7),
        child: Align(alignment: Alignment.centerLeft, widthFactor: 1, heightFactor: 1, child: _frase(b, gaveta: gaveta)),
      ),
    );
  }

  Widget _faixa(Color cor, Widget filho, {bool ultima = false, bool dentro = false}) => CustomPaint(
        painter: PintaBloco(cores, cor, abraco: dentro, pe: true),
        child: Container(constraints: BoxConstraints(minHeight: ultima ? 18 : 34, minWidth: 130), padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3), child: filho),
      );

  Widget _bloco(Bloco b, Color? deCima, double largura) {
    final d = definicoes[b['t']]!, cor = cores.categoria(d.categoria), erro = r.problemas[b];
    final senao = b['senao'];
    final cabeca = Semantics(
      selected: identical(b, r.escolhido),
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _escolher(b), child: _cabeca(b, deCima: deCima, largura: largura)),
    );
    Widget lado(List<dynamic> l) => Container(
          constraints: const BoxConstraints(minHeight: 38),
          // Nas bordas finas o braco e so um risco.
          decoration: BoxDecoration(border: Border(left: BorderSide(color: cor, width: cores.fino ? 2 : 15))),
          padding: EdgeInsets.only(left: cores.fino ? 13 : 0),
          child: _lista(l, cor, largura - 15),
        );
    final tudo = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      cabeca,
      if (erro != null && !identical(erro, '')) _erro(erro, largura),
      if (d.corpo) ...[
        lado(b['corpo'] as List),
        if (senao is List) ...[_faixa(cor, Align(alignment: Alignment.centerLeft, widthFactor: 1, heightFactor: 1, child: Text(tr('senão'), style: _letra.copyWith(color: cores.letra(cor)))), dentro: true), lado(senao)],
        _faixa(cor, const SizedBox(), ultima: true),
      ],
    ]);
    return _levavel(_Carga.bloco(b), tudo, sombra: _cabeca(b, gaveta: true, largura: largura));
  }

  Widget _erro(String e, double largura) => Container(
        constraints: BoxConstraints(maxWidth: max(230, largura)),
        margin: const EdgeInsets.only(top: 8, bottom: 2, left: 4),
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icone(Ic.aviso, tamanho: 16, cor: Cores.erro),
          const SizedBox(width: 6),
          Flexible(child: Text(tr(e), style: TextStyle(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w700, color: Cores.erro))),
        ]),
      );

  Widget _lista(List<dynamic> l, Color? deCima, double largura) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < l.length; i++) ...[
          _Vao(this, l, i),
          _bloco(l[i] as Bloco, i == 0 ? deCima : cores.categoria(definicoes[(l[i - 1] as Bloco)['t']]!.categoria), largura),
        ],
        _Vao(this, l, l.length, vazio: l.isEmpty),
      ]);

  // ------------------------------------------------------------ mesa
  /// A mesa e um quadrado grande que a camera mostra por partes; o 0,0 fica a [_meio] do canto dela.
  static const _meio = meiaMesa + 1000, _lado = 20000.0, _largura = 340.0;

  Widget _grupo(Bloco g) {
    final l = g['corpo'] as List, fica = solto(g);
    Widget w = _lista(l, fica ? null : cores.categoria('quando'), _largura);
    if (fica) w = Opacity(opacity: 0.62, child: w);
    return Column(key: _chave(g), crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (fica)
        _cabo(
          g,
          Container(
            height: 36,
            color: Colors.transparent,
            padding: const EdgeInsets.only(left: 2, right: 20),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icone(Ic.camadas, tamanho: 17, cor: cores.naMesa),
              const SizedBox(width: 7),
              Text(tr('Solto: fica guardado, não corre'), style: apagado.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: cores.naMesa)),
            ]),
          ),
        )
      else
        _cabo(g, GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _escolher(g), child: _cabeca(g, largura: _largura))),
      if (r.problemas[g] case final e? when !fica) _erro(e, _largura),
      w,
      if (l.isEmpty) Padding(padding: const EdgeInsets.only(left: 4), child: Text(tr('Arraste um bloco para cá, ou toque nele.'), style: apagado.copyWith(fontSize: 14, color: cores.naMesa))),
    ]);
  }

  Widget _mundo() {
    // O que se leva desenha-se por cima dos outros.
    final leva = _carga.value?.grupo, l = [...r.naMesa.where((g) => !identical(g, leva)), if (leva != null && r.raizes.contains(leva)) leva];
    return SizedBox.square(
      dimension: _lado,
      child: Stack(children: [
        for (final g in l)
          Positioned(
            key: ObjectKey(g),
            left: _meio + (lugarDe(g)?.dx ?? 0),
            top: _meio + (lugarDe(g)?.dy ?? 0),
            child: ValueListenableBuilder(
              valueListenable: _desvio,
              builder: (_, d, filho) => Transform.translate(offset: d != null && identical(d.$1, g) ? d.$2 : Offset.zero, child: filho),
              child: Opacity(opacity: lugarDe(g) == null ? 0 : 1, child: RepaintBoundary(child: _grupo(g))),
            ),
          ),
      ]),
    );
  }

  Widget _aMesa() => LayoutBuilder(builder: (_, c) {
        if (_area.isEmpty) _acertar();
        _area = c.biggest;
        return Listener(
          onPointerSignal: (e) {
            if (e is PointerScrollEvent) _zoomEm(e.localPosition, _zoom * exp(-e.scrollDelta.dy / 500));
          },
          child: GestureDetector(
            key: _mesa,
            behavior: HitTestBehavior.opaque,
            onTap: () => r.escolher(null),
            onScaleStart: _comecar,
            onScaleUpdate: _puxar,
            onScaleEnd: _soltar,
            child: Stack(fit: StackFit.expand, children: [
              ValueListenableBuilder(valueListenable: _cam, builder: (_, v, __) => CustomPaint(painter: Pontos(cores, pan: v.$2, zoom: v.$1))),
              if (r.naMesa.isEmpty)
                Center(child: Padding(padding: const EdgeInsets.all(30), child: Text(tr('Toque na roda para escolher quando os blocos correm.'), textAlign: TextAlign.center, style: apagado.copyWith(color: cores.naMesa))))
              else
                ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: _lado,
                    maxWidth: _lado,
                    minHeight: _lado,
                    maxHeight: _lado,
                    child: ValueListenableBuilder(
                      valueListenable: _cam,
                      builder: (_, v, filho) => Transform(
                        transform: Matrix4.identity()
                          ..translateByDouble(v.$2.dx - _meio * v.$1, v.$2.dy - _meio * v.$1, 0, 1)
                          ..scaleByDouble(v.$1, v.$1, 1, 1),
                        child: filho,
                      ),
                      child: _mundo(),
                    ),
                  ),
                ),
            ]),
          ),
        );
      });

  Widget _lupa() {
    final centro = _area.center(Offset.zero);
    return Container(
      height: 46,
      decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14), border: Border.all(color: Cores.linha)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        BotaoIcone(Ic.menos, tr('Afastar'), aoTocar: () => _zoomEm(centro, _zoom / 1.25)),
        ValueListenableBuilder(
          valueListenable: _cam,
          builder: (_, v, __) => Tooltip(
            message: tr('Voltar a 100%'),
            child: Toque(aoTocar: () => _zoomEm(centro, 1), nome: tr('Voltar a 100%'), child: SizedBox(width: 50, height: 44, child: Center(child: Text('${(v.$1 * 100).round()}%', style: forte.copyWith(fontSize: 14))))),
          ),
        ),
        BotaoIcone(Ic.mais, tr('Aproximar'), aoTocar: () => _zoomEm(centro, _zoom * 1.25)),
        BotaoIcone(Ic.selecionar, tr('Ver tudo'), aoTocar: _verTudo),
        BotaoIcone(Ic.grade, tr('Arrumar os blocos'), aoTocar: _porEmOrdem),
      ]),
    );
  }

  /// O que se faz ao bloco escolhido.
  Widget _acoes() {
    final b = r.escolhido!, d = definicoes[b['t']]!;
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(15), border: Border.all(color: Cores.linha)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (d.senao) TextButton(onPressed: () => r.mudar(() => b['senao'] is List ? b.remove('senao') : b['senao'] = <dynamic>[]), child: Text(tr(b['senao'] is List ? 'Tirar o senão' : 'Pôr senão'))),
        BotaoIcone(Ic.juntar, tr('Duplicar'), aoTocar: () => _duplicar(b)),
        if (!d.evento)
          BotaoIcone(Ic.copiar, tr('Copiar'), aoTocar: () {
            _copiado = copiarJson(b) as Bloco;
            r.escolher(null);
            aviso(context, tr('Copiado. Escolha outro bloco, aqui ou noutro objeto, e toque em Colar.'));
          }),
        if (_copiado != null) BotaoIcone(Ic.baixar, tr('Colar'), cor: Cores.menta, aoTocar: () => _juntar(copiarJson(_copiado) as Bloco)),
        BotaoIcone(Ic.lixo, tr('Apagar'), cor: Cores.erro, aoTocar: () => _apagar(b)),
      ]),
    );
  }

  // ------------------------------------------------------------ gaveta
  static const _ordem = ['mover', 'objeto', 'controle', 'variaveis', 'valores', 'tempo', 'conversa', 'camera', 'interface', 'jogo', 'app', 'listas', 'mapa', 'meus', 'ajuda', 'prontos'];
  static const _curtos = {'camera': 'Câmera', 'mapa': 'Tiles', 'interface': 'Tela', 'valores': 'Valores', 'prontos': 'Prontos'};
  bool get _todos => Prefs.i.blocosTodos;
  List<String> get _categorias => [
        for (final c in _ordem)
          if ((_todos || !categoriasRaras.contains(c) && c != 'app') && !(r.daCena && c == 'mover')) c,
      ];
  String _nomeDaCategoria(String c) => tr(_curtos[c] ?? categorias[c]!.$1);
  static const _icones = {
    'mover': Ch.lugar, 'objeto': Ch.cubo, 'controle': Ch.ramo, 'variaveis': Ch.etiqueta, 'valores': Ch.pilula, 'tempo': Ch.relogio, 'conversa': Ch.balao, 'camera': Ch.camera, //
    'interface': Ch.tela, 'jogo': Ch.comando, 'app': Ch.estrela, 'listas': Ch.lista, 'mapa': Ch.tiles, 'meus': Ch.blocos, 'ajuda': Ch.nota, 'prontos': Ch.raio,
  };

  /// So o icone leva a cor do assunto, clareada para se ver no escuro.
  Color _corDaCategoria(String c) => c == 'valores' ? const Color(0xFFD9C08E) : (c == 'prontos' ? Cx.verde : Color.lerp(cores.categoria(c), Colors.white, cores.categoria(c).computeLuminance() > 0.4 ? 0 : 0.3)!);

  /// Os blocos parecidos ficam na mesma caixa. O que nao esta aqui vai para uma caixa sem nome.
  static const _grupos = {
    'objeto': {
      'Mudar': ['mudar', 'somar', 'aos_poucos', 'cor', 'escrever', 'camada', 'ligar', 'luz', 'neon', 'ritmo'],
      'Criar e destruir': ['copia', 'copia_de', 'criar', 'destruir', 'atirar'],
      'Animar e virar': ['animar', 'piscar', 'virar', 'virar_para'],
      'Achar': ['guardar', 'para_objeto'],
    },
    'jogo': {
      'Sons': ['som', 'musica', 'sem_musica'],
      'Cenas': ['cena', 'recomecar', 'pausar', 'fim'],
      'Jogo salvo': ['jogo_salvar', 'jogo_carregar', 'jogo_novo'],
      'Avisos': ['avisar'],
    },
    'camera': {
      'Câmera': ['cam_seguir', 'cam_parar', 'cam_zoom', 'tremer'],
      'Efeitos': ['particulas', 'particulas_em', 'escurecer', 'clarao'],
    },
  };

  Iterable<String> _blocosDe(String cat) => [
        for (final e in definicoes.entries)
          if (e.value.categoria == cat && !e.value.evento && (_todos || !blocosRaros.contains(e.key))) e.key,
      ];

  Widget _daGaveta(String t) {
    final b = _novo(t);
    return Semantics(
      button: true,
      child: _levavel(
        _Carga.bloco(b, novo: true),
        GestureDetector(key: ValueKey('gaveta-$t'), behavior: HitTestBehavior.opaque, onTap: () => _juntar(copiarJson(b) as Bloco), child: _cabeca(b, gaveta: true)),
      ),
    );
  }

  Widget _pilulaNova(Cabe t, Pronta p, {bool traduzir = true}) => _levavel(
        _Carga.pilula(p.$3),
        _pilula(t, 0, [Text(traduzir ? tr(p.$2) : p.$2)], () => aviso(context, tr('Segure e arraste até um encaixe.'))),
      );

  List<Widget> _doLado(String cat) {
    if (cat == 'prontos') {
      return [
        Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 9), child: Text(tr('Entram inteiros, com os momentos deles. Depois é só mudar.'), style: const TextStyle(fontSize: 13.5, color: Cx.fraco))),
        for (final p in prontos.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Linha(tr(p.value.$1), fim: Icone(Ic.mais, tamanho: 20, cor: Cores.menta), aoTocar: () {
              r.juntarProntos(p.value.$2());
              Sons.tocar(Som.encaixar);
              aviso(context, tr('Entrou. Veja os momentos novos em cima.'));
            }),
          ),
      ];
    }
    if (cat == 'valores') {
      return [
        for (final (t, n) in const [(Cabe.numero, 'Números'), (Cabe.logico, 'Sim ou não'), (Cabe.texto, 'Textos'), (Cabe.objeto, 'Objetos')])
          Grupo(tr(n), [
            for (final p in pilulasFixas(t))
              if (_todos || !const {'ruido', 'tile-em', 'mira', 'angulo-ate', 'ligado', 'internet', 'na-app', 'lingua', 'traduzir', 'tem', 'tamanho', 'cada'}.contains(p.$1) && !p.$1.startsWith('do-tile') && p.$1 != 'ui')
                if (!(r.daCena && p.$1 == 'eu')) _pilulaNova(t, p),
            if (t == Cabe.objeto)
              for (final n in r.nomes('objeto').toSet().take(14)) _pilulaNova(t, (n, n, {'o': 'nome', 'n': n}), traduzir: false),
          ]),
      ];
    }
    final todos = _blocosDe(cat).toList(), grupos = _grupos[cat] ?? const <String, List<String>>{}, soltos = [for (final t in todos) if (!grupos.values.any((g) => g.contains(t))) t];
    return [
      if (cat == 'variaveis')
        Grupo(tr('As suas'), [
          for (final o in Roteiro.ondeVar.keys)
            for (final n in r.variaveis(o)) _pilulaNova(Cabe.variavel, (n, n, {'v': 'var', 'onde': o, 'n': n}), traduzir: false),
          Toque(
            aoTocar: () => folhaNovaVariavel(context, r),
            raio: 17,
            child: Container(height: 33, padding: const EdgeInsets.fromLTRB(9, 0, 13, 0), decoration: BoxDecoration(color: Cx.valor, borderRadius: BorderRadius.circular(17)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icone(Ic.mais, tamanho: 17, cor: Cores.menta), const SizedBox(width: 5), Text(tr('Nova'), style: forte.copyWith(fontSize: 15))])),
          ),
        ]),
      if (cat == 'listas')
        Grupo(tr('As suas'), [
          for (final n in r.nomes('lista')) _pilulaNova(Cabe.lista, (n, n, {'v': 'lista', 'n': n}), traduzir: false),
          for (final p in pilulasDoItem) _pilulaNova(Cabe.variavel, p),
        ]),
      if (cat == 'meus') Grupo(null, [_pilulaNova(Cabe.variavel, pilulaRecebida)]),
      for (final g in grupos.entries)
        if (g.value.any(todos.contains)) Grupo(tr(g.key), linha: 12, [for (final t in g.value) if (todos.contains(t)) _daGaveta(t)]),
      if (soltos.isNotEmpty) Grupo(null, linha: 12, [for (final t in soltos) _daGaveta(t)]),
    ];
  }

  Widget _aGaveta() {
    final cats = _categorias;
    if (!cats.contains(_cat)) _cat = cats.first;
    return Container(
      key: _gaveta,
      color: Cx.fundo,
      child: Stack(children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 60,
            child: Row(children: [
              const SizedBox(width: 4),
              BotaoIcone(Ic.buscar, tr('Procurar um bloco'), aoTocar: () async {
                final t = await folhaProcurar(context, r, _nomeDaCategoria);
                if (t != null) _juntar(_novo(t));
              }),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final c in cats)
                      Semantics(
                        selected: c == _cat,
                        child: Toque(
                          aoTocar: () => setState(() => _cat = c),
                          nome: _nomeDaCategoria(c),
                          raio: 7,
                          child: Container(
                            height: 54,
                            constraints: const BoxConstraints(minWidth: 60),
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            decoration: BoxDecoration(color: c == _cat ? Cx.valor : null, borderRadius: BorderRadius.circular(7)),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              IconeCheio(_icones[c]!, tamanho: 21, cor: _corDaCategoria(c)),
                              const SizedBox(height: 4),
                              ExcludeSemantics(child: Text(_nomeDaCategoria(c), maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c == _cat ? Cx.texto : Cx.fraco))),
                            ]),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
              BotaoIcone(Ic.pontos, tr('Opções do editor'), aoTocar: () async {
                await abrir<void>(context, OpcoesDoEditor(m, r: r), inteira: true);
                _mudou();
              }),
              const SizedBox(width: 4),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey(_cat),
              padding: EdgeInsets.fromLTRB(12, 7, 12, 14 + MediaQuery.paddingOf(context).bottom),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _doLado(_cat)),
            ),
          ),
        ]),
        // Ao levar uma coisa que ja estava na mesa, a gaveta vira o lixo.
        Positioned.fill(
          child: IgnorePointer(
            child: ListenableBuilder(
              listenable: Listenable.merge([_carga, _noLixo]),
              builder: (_, __) {
                final c = _carga.value;
                if (c == null || c.novo) return const SizedBox.shrink();
                return Container(
                  color: _noLixo.value ? const Color(0xFF7A2E2F) : const Color(0xFF4A2426),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icone(Ic.lixo, tamanho: 30, cor: Color(0xFFFFB4AB)),
                    const SizedBox(height: 10),
                    Text(tr('Solte aqui para apagar'), style: forte.copyWith(fontSize: 16, color: const Color(0xFFFFB4AB))),
                  ]),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }

  // ------------------------------------------------------------ cimeira
  Future<void> _testar() async {
    r.gravar();
    await testarProjeto(context, m);
  }

  Widget _cimeira(bool deitado) => Container(
        color: Cores.cartao,
        padding: EdgeInsets.fromLTRB(6, deitado ? 3 : 7, 12, deitado ? 3 : 8),
        child: Row(children: [
          BotaoIcone(Ic.voltar, tr('Voltar ao mapa'), aoTocar: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 2),
          Expanded(child: Text(r.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(19))),
          BotaoIcone(Ic.desfazer, tr('Desfazer'), cor: r.podeDesfazer ? null : Cores.linha, aoTocar: r.podeDesfazer ? r.desfazer : null),
          BotaoIcone(Ic.refazer, tr('Refazer'), cor: r.podeRefazer ? null : Cores.linha, aoTocar: r.podeRefazer ? r.refazer : null),
          const SizedBox(width: 4),
          SizedBox(width: 98, child: Botao(tr('Testar'), icone: Ic.tocar, altura: 44, compacto: true, aoTocar: _testar)),
        ]),
      );

  /// Os momentos marcados, cada um com quantos blocos tem.
  Widget _momentos() => Container(
        height: 56,
        color: Cores.cartao,
        width: double.infinity,
        // A roda fica sempre a vista; so as fichas rolam.
        child: Row(children: [
          Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 8), child: SizedBox(height: 44, child: Tooltip(
            message: tr('Momentos'),
            child: Toque(aoTocar: () => folhaMomentos(context, r), nome: tr('Momentos'), child: Container(width: 44, decoration: BoxDecoration(color: Cx.cabeca, borderRadius: BorderRadius.circular(9)), child: Center(child: Icone(Ic.config, tamanho: 22)))),
          ))),
          Expanded(child: SingleChildScrollView(controller: _tira, scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(0, 4, 12, 8), child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, b) in r.acordados.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Semantics(
              key: identical(b, r.atual) ? _ficha : null,
              selected: identical(b, r.atual),
              child: Toque(
                aoTocar: () {
                  _mostrado = b;
                  r.ver(b);
                  _focar(b);
                },
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 190),
                  padding: const EdgeInsets.fromLTRB(12, 0, 9, 0),
                  decoration: BoxDecoration(color: identical(b, r.atual) ? cores.corpo(cores.categoria('quando')) : Cx.cabeca, borderRadius: BorderRadius.circular(12)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icone(iconeDoMomento(b['t']), tamanho: 18, cor: identical(b, r.atual) ? cores.letra(cores.categoria('quando')) : Cores.texto),
                    const SizedBox(width: 8),
                    Flexible(child: Text(nomeCurto(b, r.daCena), maxLines: 1, overflow: TextOverflow.ellipsis, style: forte.copyWith(fontSize: 15, color: identical(b, r.atual) ? cores.letra(cores.categoria('quando')) : null))),
                    const SizedBox(width: 9),
                    Container(constraints: const BoxConstraints(minWidth: 23), height: 23, alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(7)), child: Text('${quantos(b)}', style: forte.copyWith(fontSize: 13, color: Colors.white))),
                  ]),
                ),
              ),
            ),
          ],
          ]))),
        ]),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: r.escolhido == null,
        onPopInvokedWithResult: (saiu, _) {
          if (!saiu) r.escolher(null);
        },
        child: Scaffold(
          backgroundColor: Cores.cartao,
          resizeToAvoidBottomInset: false,
          body: SafeArea(
            bottom: false,
            child: LayoutBuilder(builder: (context, c) {
              final deitado = c.maxWidth > c.maxHeight;
              final mesa = Stack(children: [
                Positioned.fill(child: ClipRect(child: _aMesa())),
                if (r.escolhido != null) Positioned(left: 0, right: 0, bottom: 12, child: Center(child: _acoes())) else if (r.naMesa.isNotEmpty) Positioned(right: 12, bottom: 12, child: _lupa()),
              ]);
              return Column(children: [
                _cimeira(deitado),
                if (!deitado) _momentos(),
                Expanded(
                  child: deitado
                      ? Row(children: [Expanded(child: Column(children: [_momentos(), Expanded(child: mesa)])), Puxavel('gaveta_lado', total: c.maxWidth, inicial: 0.44, min: 0.3, max: 0.6, deLado: true, child: _aGaveta())])
                      : Column(children: [Expanded(child: mesa), Puxavel('gaveta', total: c.maxHeight, inicial: 0.4, min: 0.2, max: 0.68, child: _aGaveta())]),
                ),
              ]);
            }),
          ),
        ),
      );
}

/// Entre dois blocos: abre-se e acende onde o bloco levado vai cair.
class _Vao extends StatefulWidget {
  const _Vao(this.dono, this.lista, this.indice, {this.vazio = false});
  final _EditorBlocosState dono;
  final List<dynamic> lista;
  final int indice;
  final bool vazio;

  @override
  State<_Vao> createState() => _VaoState();
}

class _VaoState extends State<_Vao> {
  @override
  void initState() {
    super.initState();
    widget.dono._vaos.add(this);
  }

  @override
  void dispose() {
    widget.dono._vaos.remove(this);
    super.dispose();
  }

  Rect? get caixa => _EditorBlocosState._caixaDe(context);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: widget.dono._cai,
        builder: (_, c, __) {
          final sim = identical(c, this);
          return Container(
            height: sim ? 14 : (widget.vazio ? 12 : widget.dono.cores.folga),
            width: 210,
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: sim ? DecoratedBox(decoration: BoxDecoration(color: Cores.menta, borderRadius: BorderRadius.circular(6))) : null,
          );
        },
      );
}

/// Um lugar onde cabe uma pilula: acende se aceita a que o dedo leva, e mais ainda se vai cair ali.
class _Encaixe extends StatefulWidget {
  const _Encaixe(this.tela, this.cabe, this.valor, this.dono, this.por, this.filho);
  final _EditorBlocosState tela;
  final Cabe cabe;
  final Object? valor, dono;
  final void Function(Object?) por;
  final Widget filho;

  @override
  State<_Encaixe> createState() => _EncaixeState();
}

class _EncaixeState extends State<_Encaixe> {
  @override
  void initState() {
    super.initState();
    widget.tela._encaixes.add(this);
  }

  @override
  void dispose() {
    widget.tela._encaixes.remove(this);
    super.dispose();
  }

  Rect? get caixa => _EditorBlocosState._caixaDe(context);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([widget.tela._carga, widget.tela._acende]),
        builder: (_, filho) {
          final c = widget.tela._carga.value;
          final serve = c?.valor != null && encaixa(tipoDe(c!.valor), widget.cabe), aqui = identical(widget.tela._acende.value, this);
          return DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.cabe == Cabe.logico || widget.cabe == Cabe.lista ? 9 : 17),
              border: aqui ? Border.all(color: Cores.menta, width: 4) : (serve ? Border.all(color: Cores.menta, width: 2) : null),
            ),
            child: filho,
          );
        },
        child: widget.filho,
      );
}
