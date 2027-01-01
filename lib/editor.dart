import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'caixas.dart';
import 'carregar_jogo.dart';
import 'editor_blocos.dart';
import 'editor_cenas.dart';
import 'editor_folhas.dart';
import 'editor_tela.dart';
import 'cartoes.dart';
import 'icones.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'mesa.dart';
import 'motor.dart';
import 'nucleo/ffi.dart';
import 'nucleo/vista.dart';
import 'nuvem.dart';
import 'pacote.dart';
import 'partida.dart';
import 'opcoes_editor.dart';
import 'pecas.dart';
import 'prefs.dart';
import 'projetos.dart';
import 'publicar.dart';
import 'registro.dart';
import 'sons.dart';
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

const _teste = '00000000-0000-0000-0000-000000000001';

/// Exporta o projeto como esta e joga-o, a comecar na cena aberta.
Future<void> testarProjeto(BuildContext context, Mesa m) async {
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

/// Exporta o projeto e abre a tela de publicar ja preenchida. A segunda vez e uma versao nova do mesmo jogo.
Future<void> publicarProjeto(BuildContext context, Mesa m) async {
  FocusScope.of(context).unfocus();
  if (!comConta(context, tr('publicar jogos'))) return;
  final p = m.projeto;
  m.guardar();
  ArquivoJogo? a;
  File? capa;
  Jogo? j;
  final deu = await tentar(context, () async {
    try {
      final t = await getTemporaryDirectory(), d = Directory('${t.path}/projeto_publicar');
      m.exportarJogo(d);
      final x = lerJogo(d.path);
      a = ArquivoJogo('${p.nome}.motor', x.bytes, x.arquivos);
      final c = p.ficha['capa'], dele = File('${p.pasta}/$c');
      capa = c is String && dele.existsSync() ? dele : await m.capaDoJogo(t);
    } on ErroEditor catch (e) {
      throw ErroNuvem(e.mensagem);
    } on ErroPacote catch (e) {
      throw ErroNuvem(e.msg);
    } on FileSystemException catch (e) {
      Registro.erro('Publicar projeto: $e');
      throw ErroNuvem('Não deu para preparar o jogo. Veja se há espaço no aparelho.');
    }
    if (p.jogo != null) j = (await Jogos.i.buscar('id=eq.${p.jogo}&autor=eq.${Nuvem.i.usuarioId}')).firstOrNull;
  });
  if (!deu || !context.mounted) return;
  final id = await abrir<String>(context, Publicar(jogo: j, projeto: p, arquivo: a, capa: j == null ? capa : null));
  if (id == null || !context.mounted) return;
  final feito = await Jogos.i.buscar('id=eq.$id').then((l) => l.firstOrNull, onError: (Object _) => null);
  if (feito != null && context.mounted) await abrir<void>(context, JogoTela(feito));
}

enum _Gesto { nada, mapa, mover, puxar, borda, varios, laco }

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
    Sons.preparar();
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
    _vista.enquadrar(t, m.mapa.width, m.mapa.height, margem: 18);
    final z = min(1.0, t.height * 0.72 / m.telaH);
    if (z <= _vista.zoom * 1.15) return;
    final j = m.nomes.indexOf('jogador');
    final c = j < 0 || j >= m.quadro.n ? Offset(m.mapa.width / 2, m.mapa.height / 2) : Offset(m.quadro.x(j), m.quadro.y(j));
    final meio = t.width / 2 / z;
    _vista
      ..zoom = z
      ..pan = Offset(t.width / 2 - c.dx.clamp(meio - 20, max(meio - 20, m.mapa.width - meio + 20)) * z, t.height / 2 - c.dy.clamp(m.telaH / 2, m.mapa.height - m.telaH / 2) * z);
  }

  void _enquadrar() => setState(() => _vista.enquadrar(_area, m.mapa.width, m.mapa.height, margem: 18));

  /// Os puxadores da borda do mapa: a direita e em baixo, a meio do que se ve dela.
  (Offset, Offset) get _bordas {
    final a = _vista.tela(Offset.zero), b = _vista.tela(Offset(m.mapa.width, m.mapa.height));
    double meio(double i, double f, double t) => ((max(i, 0.0) + min(f, t)) / 2).clamp(0.0, t);
    return (Offset(b.dx, meio(a.dy, b.dy, _area.height)), Offset(meio(a.dx, b.dx, _area.width), b.dy));
  }

  /// O meio do que se ve, dentro da tela do jogo: e ali que nasce um objeto.
  Offset get _meio {
    final c = _vista.mundo(_area.center(Offset.zero));
    return Offset(c.dx.clamp(20, m.mapa.width - 20), c.dy.clamp(20, m.mapa.height - 20));
  }

  Rect? get _caixaNaTela {
    final r = m.caixa(m.sel);
    return r == null ? null : Rect.fromPoints(_vista.tela(r.topLeft), _vista.tela(r.bottomRight));
  }

  Rect _noEcra(Rect r) => Rect.fromPoints(_vista.tela(r.topLeft), _vista.tela(r.bottomRight));

  /// Com varios escolhidos, um dedo no vazio faz um laco.
  Rect? _laco;
  Offset _pousou = Offset.zero;

  /// Segurar um objeto comeca a escolher varios.
  void _segurar(LongPressStartDetails d) {
    final w = _vista.mundo(d.localPosition);
    int? id;
    try {
      id = m.ed.escolher(w.dx, w.dy);
    } on ErroEditor {
      id = null;
    }
    if (id == null) return;
    HapticFeedback.mediumImpact();
    Sons.tocar(Som.pegar);
    final sel = m.sel;
    m.varios.isEmpty ? m.trocarVarios({if (sel != null) sel, id}) : m.juntarAosVarios(id);
  }

  void _tocarMapa(Offset p) {
    if (m.varios.isEmpty) return m.tocar(_vista.mundo(p));
    final w = _vista.mundo(p);
    try {
      final id = m.ed.escolher(w.dx, w.dy);
      if (id != null) m.juntarAosVarios(id);
    } on ErroEditor {
      // tocou no vazio
    }
  }

  void _comecar(ScaleStartDetails d) {
    _escala = 1;
    _gesto = _Gesto.mapa;
    if (m.varios.isNotEmpty) {
      if (d.pointerCount > 1) return;
      // Conta onde o dedo pousou: quando o gesto comeca, ja saiu de cima de um objeto pequeno.
      _inicio = _vista.mundo(_pousou);
      final emCima = m.varios.any((id) => m.caixa(id) != null && _noEcra(m.caixa(id)!).inflate(12).contains(_pousou));
      _gesto = emCima ? _Gesto.varios : _Gesto.laco;
      if (emCima) m.comecarVarios();
      return;
    }
    final r = _caixaNaTela, p = d.localFocalPoint;
    if (d.pointerCount > 1) return;
    if (r == null) {
      final (dir, bai) = _bordas;
      if ((p - dir).distance < 30 || (p - bai).distance < 30) {
        _gesto = _Gesto.borda;
        _direita = (p - dir).distance < 30;
        _desvio = p - (_direita ? dir : bai);
        m.comecarBorda();
      }
      return;
    }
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
      _laco = null;
      switch (_gesto) {
        case _Gesto.borda:
          m.acabarBorda();
        case _Gesto.varios:
          m.acabarVarios();
        default:
          m.acabarGesto();
      }
      _gesto = _Gesto.mapa;
      _escala = d.scale;
    }
    switch (_gesto) {
      case _Gesto.mover:
        m.arrastar(_vista.mundo(d.localFocalPoint) - _inicio);
      case _Gesto.puxar:
        m.puxar(_direita, _baixo, _vista.mundo(d.localFocalPoint - _desvio));
      case _Gesto.borda:
        m.puxarBorda(_direita, _vista.mundo(d.localFocalPoint - _desvio));
      case _Gesto.mapa:
        setState(() {
          _vista.deslocar(d.focalPointDelta);
          if (d.scale != _escala) _vista.zoomEm(d.localFocalPoint, d.scale / _escala);
          _escala = d.scale;
        });
      case _Gesto.varios:
        m.arrastarVarios(_vista.mundo(d.localFocalPoint) - _inicio);
      case _Gesto.laco:
        setState(() => _laco = Rect.fromPoints(_inicio, _vista.mundo(d.localFocalPoint)));
      case _Gesto.nada:
        break;
    }
  }

  void _acabar(ScaleEndDetails d) {
    if (_gesto == _Gesto.mover || _gesto == _Gesto.puxar) m.acabarGesto();
    if (_gesto == _Gesto.borda) m.acabarBorda();
    if (_gesto == _Gesto.varios) m.acabarVarios();
    if (_laco case final l?) {
      m.trocarVarios({...m.varios, ...m.dentroDe(l)});
      _laco = null;
    }
    _gesto = _Gesto.nada;
  }

  // ------------------------------------------------------------ acoes
  Future<void> _testar() => testarProjeto(context, m);

  Future<void> _blocos() => abrirBlocos(context, m, m.sel);

  bool _preparando = false;
  Future<void> _publicar() async {
    if (_preparando) return;
    _preparando = true;
    await publicarProjeto(context, m);
    _preparando = false;
  }

  Future<void> _juntar() async {
    final feito = await folhaJuntar(context, m, _meio);
    if (!feito) return;
    Sons.tocar(Som.encaixar);
    if (mounted) setState(() => _painel = false);
  }

  Future<void> _cenas() async {
    final antes = m.cena;
    await abrir<void>(context, GerenteCenas(m), inteira: true);
    if (mounted && m.cena != antes) setState(() => _abrirVista(_area));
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
    Sons.tocar(Som.apagar);
    aviso(context, tr('Apagado. Toque em Desfazer para o trazer de volta.'));
  }

  // ------------------------------------------------------------ desenho
  Widget _mapa() => LayoutBuilder(builder: (context, c) {
        final t = Size(c.maxWidth, c.maxHeight);
        if (_area.isEmpty) {
          _abrirVista(t);
        } else if (t != _area) {
          _vista.deslocar(t.center(Offset.zero) - _area.center(Offset.zero));
          // Com o painel aberto, o objeto que se esta a mudar tem de se ver inteiro.
          if (_painel) {
            double falta(double de, double ate, double tudo) => ate - de > tudo - 48 ? 0 : (ate > tudo - 24 ? tudo - 24 - ate : (de < 24 ? 24 - de : 0));
            final o = _caixaNaTela;
            if (o != null) _vista.deslocar(Offset(falta(o.left, o.right, t.width), falta(o.top, o.bottom, t.height)));
          }
        }
        _area = t;
        final r = _caixaNaTela;
        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fill(
            child: Semantics(
              label: tr('Mapa do jogo'),
              child: Listener(
                onPointerDown: (e) => _pousou = e.localPosition,
                child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _tocarMapa(d.localPosition),
                onLongPressStart: _segurar,
                onScaleStart: _comecar,
                onScaleUpdate: _andar,
                onScaleEnd: _acabar,
                child: ClipRect(child: CustomPaint(size: Size.infinite, painter: m.pintor(_vista), foregroundPainter: m.varios.isNotEmpty ? _MarcaVarios([for (final id in m.varios) if (m.caixa(id) case final c?) _noEcra(c)], _laco == null ? null : _noEcra(_laco!)) : _Marca(r, r == null ? _bordas : null, _gesto == _Gesto.borda ? m.mapa : null))),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Row(children: [
              _ficha(Text('${(_vista.zoom * 100).round()}%', style: forte), tr('Ver a tela toda'), _enquadrar),
              const SizedBox(width: 8),
              _ficha(const Icone(Ic.pontos, tamanho: 21), tr('Opções do editor'), () => abrir<void>(context, OpcoesDoEditor(m), inteira: true)),
              const SizedBox(width: 8),
              _ficha(Row(mainAxisSize: MainAxisSize.min, children: [const Icone(Ic.config, tamanho: 20), const SizedBox(width: 8), Text(tr('Cena'), style: forte.copyWith(fontSize: 15))]), tr('Cena'), () => folhaCena(context, m)),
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
    const w = 186.0, h = 50.0;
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
          BotaoIcone(Ic.blocos, tr('Blocos do objeto'), cor: Cores.menta, aoTocar: _blocos),
          BotaoIcone(Ic.copiar, tr('Duplicar'), aoTocar: () {
            m.duplicar(m.sel!);
            Sons.tocar(Som.encaixar);
          }),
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
            child: Toque(
              aoTocar: _cenas,
              nome: tr('Cenas do jogo'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(m.projeto.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(16.5)),
                Row(children: [Flexible(child: Text(m.cena, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: Cores.texto2))), const SizedBox(width: 4), Icone(Ic.baixo, tamanho: 15, cor: Cores.texto2)]),
              ]),
            ),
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

  List<(String, String, VoidCallback)> get _abas => [(Ic.camadas, tr('Objetos'), _objetos), (Ic.controle, tr('Tela'), () => abrir<void>(context, EditorTela(m), inteira: true)), (Ic.blocos, tr('Blocos'), _blocos), (Ic.compartilhar, tr('Publicar'), _publicar)];

  Widget _barra() => DecoratedBox(
        decoration: BoxDecoration(color: Cores.cartao, border: Border(top: BorderSide(color: Cores.linha))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(children: [
              for (final (i, (ic, n, f)) in _abas.indexed) ...[
                if (i == 2) Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _mais(60, 50)),
                Expanded(
                  child: Toque(
                    aoTocar: f,
                    nome: n,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icone(ic, cor: Cores.texto2), const SizedBox(height: 4), ExcludeSemantics(child: FittedBox(child: Text(n, maxLines: 1, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Cores.texto2))))]),
                  ),
                ),
              ],
            ]),
          ),
        ),
      );

  /// Em vez da barra, enquanto ha varios escolhidos.
  Widget _barraVarios() => DecoratedBox(
        decoration: BoxDecoration(color: Cores.cartao, border: Border(top: BorderSide(color: Cores.linha))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(children: [
              const SizedBox(width: 16),
              Expanded(child: Text(m.varios.length == 1 ? tr('1 escolhido') : tr('{0} escolhidos', [m.varios.length]), maxLines: 1, overflow: TextOverflow.ellipsis, style: forte)),
              TextButton(onPressed: () => m.trocarVarios(m.comOMesmoNome), child: Text(tr('Todos iguais'))),
              BotaoIcone(Ic.copiar, tr('Duplicar todos'), aoTocar: () {
                m.duplicarVarios();
                Sons.tocar(Som.encaixar);
              }),
              BotaoIcone(Ic.lixo, tr('Apagar todos'), cor: Cores.erro, aoTocar: () {
                m.apagarVarios();
                Sons.tocar(Som.apagar);
                aviso(context, tr('Apagados. Toque em Desfazer para os trazer de volta.'));
              }),
              BotaoIcone(Ic.fechar, tr('Deixar de escolher vários'), aoTocar: m.sairDosVarios),
              const SizedBox(width: 6),
            ]),
          ),
        ),
      );

  Widget _ajustes() => PainelAjustes(m, key: ValueKey(m.sel), aoFechar: () => setState(() => _painel = false));

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_painel && m.varios.isEmpty,
        onPopInvokedWithResult: (saiu, _) {
          if (saiu) return;
          if (m.varios.isNotEmpty) return m.sairDosVarios();
          setState(() => _painel = false);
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
                    child: SingleChildScrollView(child: Column(children: [_sair(), const SizedBox(height: 8), _mais(48, 48), const SizedBox(height: 8), for (final (ic, n, f) in [..._abas, (Ic.videos, tr('Cenas'), _cenas)]) BotaoIcone(ic, n, aoTocar: f)])),
                  ),
                  Expanded(
                    child: Stack(children: [Positioned.fill(child: _mapa()), if (m.varios.isNotEmpty) Positioned(left: 12, right: 12, bottom: 0, child: _barraVarios()), Positioned(
                        right: 12,
                        top: 12,
                        child: Row(children: [
                          DecoratedBox(decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(12)), child: Row(children: [_desfazer(), _refazer()])),
                          const SizedBox(width: 8),
                          SizedBox(width: 104, child: _botaoTestar()),
                        ]),
                      )]),
                  ),
                  if (_painel) Puxavel('ajustes_lado', total: c.maxWidth, inicial: 0.44, min: 0.36, max: 0.6, deLado: true, child: _ajustes()),
                ]);
              }
              return Column(children: [
                _cimeira(),
                Expanded(child: _mapa()),
                if (_painel) Puxavel('ajustes', total: c.maxHeight, inicial: 0.54, min: 0.2, max: 0.8, child: _ajustes()) else if (m.varios.isNotEmpty) _barraVarios() else _barra(),
              ]);
            }),
          ),
        ),
      );
}

/// O contorno do objeto escolhido, com cantos grandes para o dedo.
class _Marca extends CustomPainter {
  _Marca(this.r, this.bordas, this.medida);
  final Rect? r;
  final (Offset, Offset)? bordas;

  /// O tamanho do mapa, enquanto se puxa a borda.
  final Size? medida;

  @override
  void paint(Canvas c, Size s) {
    final x = r;
    final cor = Cores.menta;
    if (bordas case (final Offset d, final Offset b)) {
      for (final (p, w, h) in [(d, 9.0, 46.0), (b, 46.0, 9.0)]) {
        final r = RRect.fromRectAndRadius(Rect.fromCenter(center: p, width: w, height: h), const Radius.circular(5));
        c
          ..drawRRect(r, Paint()..color = cor)
          ..drawRRect(
              r,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2
                ..color = Cores.cartao);
      }
      if (medida != null) {
        final t = TextPainter(text: TextSpan(text: '${medida!.width.round()} × ${medida!.height.round()}', style: TextStyle(fontFamily: 'Nunito', fontSize: 17, fontWeight: FontWeight.w800, color: Cores.texto)), textDirection: TextDirection.ltr)..layout();
        final o = Offset((s.width - t.width) / 2, 18);
        c.drawRRect(RRect.fromRectAndRadius((o & t.size).inflate(10), const Radius.circular(12)), Paint()..color = Cores.cartao);
        t.paint(c, o);
        t.dispose();
      }
    }
    if (x == null) return;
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
  bool shouldRepaint(_Marca o) => o.r != r || o.bordas != bordas || o.medida != medida;
}

class _MarcaVarios extends CustomPainter {
  _MarcaVarios(this.l, this.laco);
  final List<Rect> l;
  final Rect? laco;

  @override
  void paint(Canvas c, Size s) {
    final linha = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = Cores.menta;
    for (final r in l) {
      c
        ..drawRect(r.inflate(4), Paint()..color = Cores.menta.withValues(alpha: 0.16))
        ..drawRect(r.inflate(4), linha);
    }
    if (laco != null) {
      c
        ..drawRect(laco!, Paint()..color = Cores.menta.withValues(alpha: 0.1))
        ..drawRect(laco!, linha..strokeWidth = 1.5);
    }
  }

  @override
  bool shouldRepaint(_MarcaVarios o) => true;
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
