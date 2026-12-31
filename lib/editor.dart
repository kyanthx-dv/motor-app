import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'carregar_jogo.dart';
import 'editor_folhas.dart';
import 'icones.dart';
import 'lingua.dart';
import 'mesa.dart';
import 'motor.dart';
import 'nucleo/ffi.dart';
import 'nucleo/vista.dart';
import 'nuvem.dart';
import 'pacote.dart';
import 'partida.dart';
import 'pecas.dart';
import 'prefs.dart';
import 'projetos.dart';
import 'registro.dart';
import 'tema.dart';

/// Abre um projeto no editor do celular. Enquanto esta aberto, a app fica cinza.
Future<void> abrirEditor(BuildContext c, Projeto p) async {
  final Mesa m;
  try {
    m = Mesa(p);
  } catch (e) {
    Registro.erro('Abrir projeto: $e');
    return aviso(c, e is ErroEditor ? e.mensagem : tr('O editor não abriu. Atualize a app.'));
  }
  Prefs.i.forcarTema(Tema.escuro);
  try {
    await abrir<void>(c, EditorJogo(m), inteira: true);
  } finally {
    m.guardar();
    Prefs.i.forcarTema(null);
    await m.fotografar();
    await Projetos.i.carregar();
    // A tela ainda se desvanece por uns instantes e continua a desenhar o mapa.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    m.dispose();
  }
}

enum _Gesto { nada, mapa, mover, puxar }

/// O mapa com o dedo: tocar escolhe, arrastar o escolhido move, puxar um canto muda o tamanho, dois dedos aproximam.
class EditorJogo extends StatefulWidget {
  const EditorJogo(this.mesa, {super.key});
  final Mesa mesa;

  @override
  State<EditorJogo> createState() => _EditorJogoState();
}

class _EditorJogoState extends State<EditorJogo> with WidgetsBindingObserver {
  final _vista = VistaViewport();
  Size _area = Size.zero;
  bool _painel = false;
  var _gesto = _Gesto.nada;
  Offset _inicio = Offset.zero, _desvio = Offset.zero;
  double _escala = 1;
  bool _direita = false, _baixo = false;

  Mesa get m => widget.mesa;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    m
      ..aoFalhar = ((e) {
        if (mounted) aviso(context, e);
      })
      ..addListener(_mudou);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    m
      ..aoFalhar = null
      ..removeListener(_mudou);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // O celular pode fechar a app sem avisar mais nada.
    if (s != AppLifecycleState.resumed) {
      m
        ..acabarGesto()
        ..guardar();
    }
  }

  void _mudou() => setState(() {
        if (m.sel == null) _painel = false;
      });

  // ------------------------------------------------------------ mapa
  /// Ao abrir ve-se de perto, a volta do jogador: um jogo deitado inteiro num celular em pe fica pequeno para o dedo.
  void _abrirVista(Size t) {
    _vista.enquadrar(t, m.telaW, m.telaH, margem: 18);
    final z = min(1.0, t.height * 0.72 / m.telaH);
    if (z <= _vista.zoom * 1.15) return;
    final j = m.nomes.indexOf('jogador');
    final c = j < 0 || j >= m.quadro.n ? Offset(m.telaW / 2, m.telaH / 2) : Offset(m.quadro.x(j), m.quadro.y(j));
    final meio = t.width / 2 / z;
    _vista
      ..zoom = z
      ..pan = Offset(t.width / 2 - c.dx.clamp(meio - 20, max(meio - 20, m.telaW - meio + 20)) * z, (t.height - m.telaH * z) / 2);
  }

  void _enquadrar() => setState(() => _vista.enquadrar(_area, m.telaW, m.telaH, margem: 18));

  /// O meio do que se ve, dentro da tela do jogo: e ali que nasce um objeto.
  Offset get _meio {
    final c = _vista.mundo(_area.center(Offset.zero));
    return Offset(c.dx.clamp(20, m.telaW - 20), c.dy.clamp(20, m.telaH - 20));
  }

  Rect? get _caixaNaTela {
    final r = m.caixa(m.sel);
    return r == null ? null : Rect.fromPoints(_vista.tela(r.topLeft), _vista.tela(r.bottomRight));
  }

  void _comecar(ScaleStartDetails d) {
    _escala = 1;
    _gesto = _Gesto.mapa;
    final r = _caixaNaTela, p = d.localFocalPoint;
    if (r == null || d.pointerCount > 1) return;
    _inicio = _vista.mundo(p);
    // Os cantos ficam por fora do desenho; num objeto pequeno, o meio continua a servir para mover.
    final mol = _moldura(r);
    var perto = 25.0;
    for (final (dir, bai) in const [(false, false), (true, false), (false, true), (true, true)]) {
      final c = _canto(mol, dir, bai), longe = (p - c).distance;
      if (longe < perto) {
        perto = longe;
        _gesto = _Gesto.puxar;
        _direita = dir;
        _baixo = bai;
        _desvio = c - _canto(r, dir, bai);
      }
    }
    if (_gesto == _Gesto.mapa && mol.inflate(4).contains(p)) _gesto = _Gesto.mover;
    if (_gesto != _Gesto.mapa) m.comecarGesto();
  }

  /// A moldura do escolhido, em volta do desenho e nunca mais pequena do que um dedo precisa.
  static Rect _moldura(Rect r) => Rect.fromCenter(center: r.center, width: max(r.width + 12, 62), height: max(r.height + 12, 62));
  static Offset _canto(Rect m, bool dir, bool bai) => Offset(dir ? m.right : m.left, bai ? m.bottom : m.top);

  void _andar(ScaleUpdateDetails d) {
    if (d.pointerCount > 1 && _gesto != _Gesto.mapa) {
      m.acabarGesto();
      _gesto = _Gesto.mapa;
      _escala = d.scale;
    }
    switch (_gesto) {
      case _Gesto.mover:
        m.arrastar(_vista.mundo(d.localFocalPoint) - _inicio);
      case _Gesto.puxar:
        m.puxar(_direita, _baixo, _vista.mundo(d.localFocalPoint - _desvio));
      case _Gesto.mapa:
        setState(() {
          _vista.deslocar(d.focalPointDelta);
          if (d.scale != _escala) _vista.zoomEm(d.localFocalPoint, d.scale / _escala);
          _escala = d.scale;
        });
      case _Gesto.nada:
        break;
    }
  }

  void _acabar(ScaleEndDetails d) {
    if (_gesto == _Gesto.mover || _gesto == _Gesto.puxar) m.acabarGesto();
    _gesto = _Gesto.nada;
  }

  // ------------------------------------------------------------ acoes
  static const _teste = '00000000-0000-0000-0000-000000000001';

  Future<void> _testar() async {
    FocusScope.of(context).unfocus();
    m.guardar();
    final capa = CustomPaint(size: Size.infinite, painter: _Fundo(m));
    await testarJogo(
      context,
      nome: m.projeto.nome,
      capa: capa,
      obter: () async {
        try {
          final t = await getTemporaryDirectory(), pasta = Directory('${t.path}/projeto_teste');
          m.exportar(pasta);
          final f = File('${t.path}/projeto_teste.motor');
          await f.writeAsBytes(lerJogo(pasta.path).bytes, flush: true);
          await Motor.apagarProgresso(_teste);
          return f;
        } on ErroEditor catch (e) {
          throw ErroNuvem(e.mensagem);
        } on ErroPacote catch (e) {
          throw ErroNuvem('$e');
        } on FileSystemException catch (e) {
          Registro.erro('Testar projeto: $e');
          throw ErroNuvem('Não deu para preparar o jogo. Veja se há espaço no aparelho.');
        }
      },
      abrir: (f, aoVer) async => Motor.abrir(arquivo: f, nome: m.projeto.nome, id: _teste, vertical: m.telaH > m.telaW, convite: tr('Teste de um jogo por publicar'), canal: (await Partida.teste(_teste)).pasta.path, aoVer: aoVer),
    );
  }

  Future<void> _juntar() async {
    final feito = await folhaJuntar(context, m, _meio);
    if (feito && mounted) setState(() => _painel = false);
  }

  Future<void> _objetos() async {
    final id = await folhaObjetos(context, m);
    if (id == null || !mounted) return;
    m.escolher(id);
    // Se estava fora da vista, o mapa vai ate la.
    final r = _caixaNaTela;
    if (r != null && !(Offset.zero & _area).deflate(20).contains(r.center)) setState(() => _vista.deslocar(_area.center(Offset.zero) - r.center));
  }

  Future<void> _apagar() async {
    final id = m.sel;
    if (id == null) return;
    m.apagar(id);
    aviso(context, tr('Apagado. Toque em Desfazer para o trazer de volta.'));
  }

  // ------------------------------------------------------------ desenho
  Widget _mapa() => LayoutBuilder(builder: (context, c) {
        final t = Size(c.maxWidth, c.maxHeight);
        if (_area.isEmpty) {
          _abrirVista(t);
        } else if (t != _area) {
          _vista.deslocar(t.center(Offset.zero) - _area.center(Offset.zero));
        }
        _area = t;
        final r = _caixaNaTela;
        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fill(
            child: Semantics(
              label: tr('Mapa do jogo'),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => m.tocar(_vista.mundo(d.localPosition)),
                onScaleStart: _comecar,
                onScaleUpdate: _andar,
                onScaleEnd: _acabar,
                child: ClipRect(child: CustomPaint(size: Size.infinite, painter: m.pintor(_vista), foregroundPainter: _Marca(r))),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Row(children: [
              _ficha(Text('${(_vista.zoom * 100).round()}%', style: forte), tr('Ver a tela toda'), _enquadrar),
              const SizedBox(width: 8),
              _ficha(Icone(m.verFundo ? Ic.olho : Ic.olhoFechado, tamanho: 21, cor: m.verFundo ? Cores.menta : Cores.texto2), m.verFundo ? tr('Esconder o fundo') : tr('Mostrar o fundo'), () => setState(() => m.verFundo = !m.verFundo)),
              const SizedBox(width: 8),
              _ficha(Icone(Ic.grade, tamanho: 21, cor: m.ima ? Cores.menta : Cores.texto2), m.ima ? tr('Soltar da grade') : tr('Prender à grade'), () => setState(() => m.ima = !m.ima)),
            ]),
          ),
          if (m.quadro.n == 0)
            IgnorePointer(
              child: Center(
                child: Container(
                  margin: const EdgeInsets.all(40),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
                  child: Text(tr('O mapa está vazio. Toque em + para juntar o primeiro objeto.'), textAlign: TextAlign.center, style: const TextStyle(height: 1.4)),
                ),
              ),
            ),
          if (r != null && !_painel && (_gesto == _Gesto.nada || _gesto == _Gesto.mapa)) _acoes(r, t),
        ]);
      });

  Widget _ficha(Widget x, String nome, VoidCallback f) => Tooltip(
        message: nome,
        child: Toque(aoTocar: f, nome: nome, child: Container(height: 44, constraints: const BoxConstraints(minWidth: 44), padding: const EdgeInsets.symmetric(horizontal: 11), alignment: Alignment.center, decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(12)), child: x)),
      );

  Widget _acoes(Rect r, Size t) {
    const w = 142.0, h = 50.0;
    final mol = _moldura(r), cima = mol.top - h - 14;
    return Positioned(
      left: (r.center.dx - w / 2).clamp(8, max(8, t.width - w - 8)),
      top: cima > 64 ? cima : (mol.bottom + 14).clamp(64, max(64, t.height - h - 8)),
      child: Container(
        height: h,
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(15), border: Border.all(color: Cores.linha)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          BotaoIcone(Ic.ajustes, tr('Ajustes do objeto'), cor: Cores.menta, aoTocar: () => setState(() => _painel = true)),
          BotaoIcone(Ic.copiar, tr('Duplicar'), aoTocar: () => m.duplicar(m.sel!)),
          BotaoIcone(Ic.lixo, tr('Apagar'), cor: Cores.erro, aoTocar: _apagar),
        ]),
      ),
    );
  }

  Widget _desfazer() => BotaoIcone(Ic.desfazer, tr('Desfazer'), cor: m.podeDesfazer ? null : Cores.linha, aoTocar: m.podeDesfazer ? m.desfazer : null);
  Widget _refazer() => BotaoIcone(Ic.refazer, tr('Refazer'), cor: m.podeRefazer ? null : Cores.linha, aoTocar: m.podeRefazer ? m.refazer : null);
  Widget _botaoTestar() => Botao(tr('Testar'), icone: Ic.tocar, altura: 44, compacto: true, aoTocar: _testar);
  Widget _sair() => BotaoIcone(Ic.voltar, tr('Sair do editor'), aoTocar: () => Navigator.of(context).maybePop());

  Widget _cimeira() => Container(
        color: Cores.cartao,
        padding: const EdgeInsets.fromLTRB(6, 7, 12, 10),
        child: Row(children: [
          _sair(),
          const SizedBox(width: 2),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(m.projeto.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(16.5)),
              Text(m.ed.cenaAtual, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: Cores.texto2)),
            ]),
          ),
          _desfazer(),
          _refazer(),
          const SizedBox(width: 4),
          SizedBox(width: 98, child: _botaoTestar()),
        ]),
      );

  Widget _mais(double w, double h) => Tooltip(
        message: tr('Juntar'),
        child: Toque(aoTocar: _juntar, nome: tr('Juntar'), raio: 16, child: Container(width: w, height: h, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.menta, borderRadius: BorderRadius.circular(16)), child: Icone(Ic.mais, tamanho: 27, cor: Cores.sobreMenta))),
      );

  List<(String, String, VoidCallback)> get _abas => [(Ic.camadas, tr('Objetos'), _objetos), (Ic.config, tr('Cena'), () => folhaCena(context, m))];

  Widget _barra() => DecoratedBox(
        decoration: BoxDecoration(color: Cores.cartao, border: Border(top: BorderSide(color: Cores.linha))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(children: [
              for (final (i, (ic, n, f)) in _abas.indexed) ...[
                if (i == 1) Expanded(child: Center(child: _mais(60, 50))),
                Expanded(
                  child: Toque(
                    aoTocar: f,
                    nome: n,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icone(ic, cor: Cores.texto2), const SizedBox(height: 4), ExcludeSemantics(child: Text(n, maxLines: 1, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Cores.texto2)))]),
                  ),
                ),
              ],
            ]),
          ),
        ),
      );

  Widget _ajustes() => PainelAjustes(m, key: ValueKey(m.sel), aoFechar: () => setState(() => _painel = false));

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_painel,
        onPopInvokedWithResult: (saiu, _) {
          if (!saiu) setState(() => _painel = false);
        },
        child: Scaffold(
          backgroundColor: Cores.cartao,
          body: SafeArea(
            bottom: false,
            child: LayoutBuilder(builder: (context, c) {
              if (c.maxWidth > c.maxHeight) {
                return Row(children: [
                  Container(
                    width: 64,
                    decoration: BoxDecoration(border: Border(right: BorderSide(color: Cores.linha))),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(children: [_sair(), const SizedBox(height: 10), _mais(48, 48), const SizedBox(height: 10), for (final (ic, n, f) in _abas) BotaoIcone(ic, n, aoTocar: f), const Spacer(), _desfazer(), _refazer()]),
                  ),
                  Expanded(
                    child: Stack(children: [Positioned.fill(child: _mapa()), Positioned(right: 12, top: 12, child: SizedBox(width: 104, child: _botaoTestar()))]),
                  ),
                  if (_painel) SizedBox(width: min(320, c.maxWidth * 0.42), child: _ajustes()),
                ]);
              }
              return Column(children: [
                _cimeira(),
                Expanded(child: _mapa()),
                if (_painel) SizedBox(height: min(400, c.maxHeight * 0.56), child: _ajustes()) else _barra(),
              ]);
            }),
          ),
        ),
      );
}

/// O contorno do objeto escolhido, com cantos grandes para o dedo.
class _Marca extends CustomPainter {
  _Marca(this.r);
  final Rect? r;

  @override
  void paint(Canvas c, Size s) {
    final x = r;
    if (x == null) return;
    final cor = Cores.menta;
    c.drawRect(
        _EditorJogoState._moldura(x),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = cor);
    for (final (a, b) in const [(false, false), (true, false), (false, true), (true, true)]) {
      final p = _EditorJogoState._canto(_EditorJogoState._moldura(x), a, b);
      c
        ..drawCircle(p, 9, Paint()..color = cor)
        ..drawCircle(p, 6, Paint()..color = Cores.cartao);
    }
  }

  @override
  bool shouldRepaint(_Marca o) => o.r != r;
}

/// O jogo como capa, enquanto o teste abre.
class _Fundo extends CustomPainter {
  _Fundo(this.m);
  final Mesa m;

  @override
  void paint(Canvas c, Size s) {
    final z = max(s.width / m.telaW, s.height / m.telaH);
    m.pintor(VistaViewport(zoom: z, pan: Offset((s.width - m.telaW * z) / 2, (s.height - m.telaH * z) / 2)), jogo: true).paint(c, s);
  }

  @override
  bool shouldRepaint(_Fundo o) => false;
}
