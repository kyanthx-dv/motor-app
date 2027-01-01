import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'blocos_folhas.dart';
import 'caixas.dart';
import 'editor.dart';
import 'editor_blocos.dart';
import 'editor_folhas.dart';
import 'icones.dart';
import 'lingua.dart';
import 'mesa.dart' hide Json;
import 'nucleo/blocos.dart' show dorme;
import 'nucleo/ui_modelo.dart';
import 'nucleo/ui_pintor.dart' hide alcas;
import 'nucleo/vista.dart';
import 'pecas.dart';
import 'sons.dart';
import 'tema.dart';

/// O que se pode juntar a tela do jogo, e onde nasce: (tipo, nome, icone, ancora, x, y).
const _tipos = [
  ('botao', 'Botão', Ic.toque, 'base_dir', -30.0, -30.0),
  ('texto', 'Texto', Ic.letra, 'topo', 0.0, 20.0),
  ('barra', 'Barra', Ic.menos, 'topo_esq', 20.0, 20.0),
  ('imagem', 'Imagem', Ic.imagem, 'topo_dir', -20.0, 20.0),
  ('joystick', 'Joystick', Ic.controle, 'base_esq', 30.0, -30.0),
  ('analogico', 'Analógico', Ic.elipse, 'base_dir', -40.0, -110.0),
  ('alternar', 'Interruptor', Ic.ajustes, 'centro', 0.0, 0.0),
  ('slider', 'Deslizante', Ic.linha, 'centro', 0.0, 60.0),
  ('painel', 'Painel', Ic.retangulo, 'centro', 0.0, 0.0),
];
String _nomeDoTipo(Json e) => switch (e['tipo']) {
      'painel' when e['layout'] == 'coluna' => tr('Coluna'),
      'painel' when e['layout'] == 'linha' => tr('Linha#fila'),
      'joystick' when e['mover'] != true => tr('Analógico'),
      final t => tr(_tipos.where((x) => x.$1 == t).firstOrNull?.$2 ?? '$t'),
    };

/// Botoes, textos e comandos que ficam por cima do jogo. Muda-se uma copia ([ModeloUi], a mesma do PC) e so ao largar
/// o dedo passa para o projeto, para se desfazer de uma vez. Com [juntar], nasce logo um desse tipo e sair devolve o nome dele.
class EditorTela extends StatefulWidget {
  const EditorTela(this.m, {super.key, this.juntar});
  final Mesa m;
  final String? juntar;

  @override
  State<EditorTela> createState() => _EditorTelaState();
}

enum _Gesto { nada, mapa, mover, puxar }

class _EditorTelaState extends State<EditorTela> {
  Mesa get m => widget.m;
  late ModeloUi u = ModeloUi(m.estado);
  late Object _lido = m.estado;
  List<int>? _sel;
  final _vista = VistaViewport();
  Size _area = Size.zero;
  var _gesto = _Gesto.nada;
  void Function(String)? _falhava;
  String? _nasceu;

  /// Um celular comprido: no jogo a tela estica e cada coisa fica presa ao seu canto.
  Size get tela => m.telaW > m.telaH ? Size(m.telaH * 20 / 9, m.telaH) : Size(m.telaW, m.telaW * 20 / 9);

  @override
  void initState() {
    super.initState();
    m.addListener(_mudou);
    _falhava = m.aoFalhar;
    m.aoFalhar = (e) {
      if (mounted) aviso(context, e);
    };
    if (widget.juntar case final t?) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _juntar(t);
        _nasceu = _el?['id'] as String?;
      });
    }
  }

  @override
  void dispose() {
    m
      ..removeListener(_mudou)
      ..aoFalhar = _falhava;
    super.dispose();
  }

  void _mudou() {
    if (!mounted) return;
    setState(() {
      if (_gesto == _Gesto.mover || _gesto == _Gesto.puxar) return;
      // Uma imagem que acabou de chegar tambem avisa: so se le de novo se o projeto mudou.
      if (identical(_lido, m.estado)) return;
      _lido = m.estado;
      u = ModeloUi(m.estado, atual: u.atual);
      if (_sel != null && u.em(_sel!) == null) _sel = null;
    });
  }

  // ------------------------------------------------------------ onde esta cada um
  List<Disposto> _dispor(List<Object?> l) => dispor(l, tela.width, tela.height, (e) => medirTexto(e, u.vars), comOcultos: true);
  List<Disposto> get _itens => _dispor(u.raiz);
  Json? get _el => _sel == null ? null : u.em(_sel!);
  Disposto? get _escolhido => _sel == null ? null : _itens.where((i) => PintorUi.mesmo(_sel, i.caminho)).firstOrNull;
  Rect _naTela(Caixa c) => Rect.fromPoints(_vista.tela(Offset(c.x, c.y)), _vista.tela(Offset(c.dir, c.base)));

  /// O de cima debaixo do dedo. O texto de um botao conta como o botao.
  List<int>? _sob(Offset p) {
    final w = _vista.mundo(p), folga = 8 / _vista.zoom;
    for (final i in _itens.reversed) {
      final c = i.caixa;
      if (!Caixa(c.x - folga, c.y - folga, c.w + 2 * folga, c.h + 2 * folga).contem(w.dx, w.dy)) continue;
      var l = i.caminho;
      while (l.length > 1 && u.em(l.sublist(0, l.length - 1))?['tipo'] != 'painel') {
        l = l.sublist(0, l.length - 1);
      }
      if (!u.trancado(l)) return l;
    }
    return null;
  }

  void _enquadrar() => _vista.enquadrar(_area, tela.width, tela.height, margem: 16);

  // ------------------------------------------------------------ mudar
  /// Muda a copia e passa-a para o projeto.
  void _mudar(void Function() f) {
    f();
    m.porUi(u);
  }

  Future<void> _juntar(String tipo) async {
    String? arquivo;
    (int, int)? tam;
    if (tipo == 'imagem') {
      final x = await folhaEd<Future<ImagemEscolhida?> Function(BuildContext)>(context, tr('Que imagem?'), (d) => DuasImagens((f) => Navigator.pop(d, f)));
      if (x == null || !mounted) return;
      final i = await x(context);
      if (i == null || !mounted) return;
      final img = await decodeImageFromList(await i.png.readAsBytes());
      tam = (img.width, img.height);
      img.dispose();
      arquivo = m.porImagemNaUi(i.png);
      if (arquivo == null || !mounted) return;
    }
    final t = _tipos.firstWhere((x) => x.$1 == tipo);
    setState(() {
      final e = u.novo(tipo, arquivo: arquivo, tamanho: tam);
      // Um desenho pequeno quase nao se via.
      if (tam != null && max(tam.$1, tam.$2) < 64) {
        final k = (64 / max(tam.$1, tam.$2)).ceil();
        e['w'] = tam.$1 * k;
        e['h'] = tam.$2 * k;
      }
      if (t.$4 != 'topo_esq') e['ancora'] = t.$4;
      e['x'] = redondo(t.$5);
      e['y'] = redondo(t.$6);
      _sel = u.inserir(e, const []);
      // Nao nasce em cima de outro: sobe (ou desce, se nasce em cima).
      final sobe = t.$4.startsWith('base') ? -1 : 1;
      for (var volta = 0; volta < 12; volta++) {
        final eu = _escolhido!.caixa;
        final bate = _itens.where((i) => i.caminho.length == 1 && !PintorUi.mesmo(_sel, i.caminho) && eu.corte(i.caixa) != null).firstOrNull;
        if (bate == null) break;
        e['y'] = redondo(numero(e['y']) + sobe * ((sobe < 0 ? eu.base - bate.caixa.y : bate.caixa.base - eu.y) + 12));
      }
      m.porUi(u);
    });
    Sons.tocar(Som.encaixar);
  }

  void _apagar() {
    final id = _el?['id'];
    if (id != null && m.usadosNoJogo('botao').contains(id)) aviso(context, tr('Os blocos que usavam {0} ficam sem ele.', [id]));
    _mudar(() {
      u.remover(_sel!);
      _sel = null;
    });
    Sons.tocar(Som.apagar);
  }

  // ------------------------------------------------------------ dedo
  Offset _inicio = Offset.zero, _desvio = Offset.zero;
  late Caixa _c0, _pai;
  double _escala = 1, _letra0 = 20;
  bool _dir = false, _bai = false;
  List<(bool, double)> _linhas = const [];

  static Rect _moldura(Rect r) => Rect.fromCenter(center: r.center, width: max(r.width + 10, 52), height: max(r.height + 10, 52));

  void _comecar(ScaleStartDetails d) {
    _escala = 1;
    _gesto = _Gesto.mapa;
    final e = _escolhido, p = d.localFocalPoint;
    if (e == null || d.pointerCount > 1) return;
    final mol = _moldura(_naTela(e.caixa));
    var perto = 24.0;
    for (final (dir, bai) in const [(false, false), (true, false), (false, true), (true, true)]) {
      final c = Offset(dir ? mol.right : mol.left, bai ? mol.bottom : mol.top);
      if ((p - c).distance >= perto) continue;
      perto = (p - c).distance;
      _gesto = _Gesto.puxar;
      _dir = dir;
      _bai = bai;
      final r = _naTela(e.caixa);
      _desvio = p - Offset(dir ? r.right : r.left, bai ? r.bottom : r.top);
    }
    if (_gesto == _Gesto.mapa && mol.contains(p)) {
      if (e.fila != null) {
        aviso(context, tr('O painel arruma os de dentro sozinho. Use Pôr à frente ou Atrás para mudar a ordem.'));
        return;
      }
      _gesto = _Gesto.mover;
    }
    _inicio = _vista.mundo(p);
    _c0 = e.caixa;
    _pai = e.pai;
    _letra0 = numero(e.el['tamanho'], 20);
  }

  void _andar(ScaleUpdateDetails d) {
    if (d.pointerCount > 1 && _gesto != _Gesto.mapa) {
      _acabar(null);
      _gesto = _Gesto.mapa;
      _escala = d.scale;
    }
    final e = _el;
    setState(() {
      if (_gesto == _Gesto.mapa) {
        _vista.deslocar(d.focalPointDelta);
        if (d.scale != _escala) _vista.zoomEm(d.localFocalPoint, d.scale / _escala);
        _escala = d.scale;
      } else if (e != null && _gesto == _Gesto.mover) {
        final w = _vista.mundo(d.localFocalPoint) - _inicio;
        final guias = [_pai, Caixa(_pai.x + 20, _pai.y + 20, _pai.w - 40, _pai.h - 40), for (final i in _itens) if (i.caminho.length == _sel!.length && !PintorUi.mesmo(_sel, i.caminho)) i.caixa];
        final (c, l) = encaixar(_c0.mover(w.dx, w.dy), guias, 7 / _vista.zoom);
        if (l.length > _linhas.length) HapticFeedback.selectionClick();
        _linhas = l;
        posicionar(e, c, _pai);
      } else if (e != null && _gesto == _Gesto.puxar) {
        final p = _vista.mundo(d.localFocalPoint - _desvio);
        final fx = _dir ? _c0.x : _c0.dir, fy = _bai ? _c0.y : _c0.base;
        var w = max(8.0, (p.dx - fx) * (_dir ? 1 : -1)), h = max(8.0, (p.dy - fy) * (_bai ? 1 : -1));
        // Imagens, joysticks e letras crescem por igual.
        if (const {'imagem', 'joystick', 'texto'}.contains(e['tipo'])) {
          final k = max(w / _c0.w, h / _c0.h);
          w = _c0.w * k;
          h = _c0.h * k;
        }
        if (e['tipo'] == 'texto' && e['modo'] != 'quebrar') {
          e['tamanho'] = (_letra0 * h / _c0.h).round().clamp(8, 200);
          final t = medirTexto(e, u.vars);
          posicionar(e, Caixa(_dir ? fx : fx - t.$1, _bai ? fy : fy - t.$2, t.$1, t.$2), _pai);
        } else {
          posicionar(e, Caixa(_dir ? fx : fx - w, _bai ? fy : fy - h, w, h), _pai, tamanho: true);
        }
      }
    });
  }

  void _acabar(ScaleEndDetails? d) {
    final g = _gesto, e = _escolhido;
    _gesto = _Gesto.nada;
    _linhas = const [];
    if (e != null && (g == _Gesto.mover || g == _Gesto.puxar)) {
      // Preso ao canto mais perto: fica la em qualquer celular.
      if (e.fila == null) posicionar(e.el, e.caixa, e.pai, ancora: ancoraPerto(e.caixa, e.pai));
      m.porUi(u);
    }
    if (mounted) setState(() {});
  }

  // ------------------------------------------------------------ telas com nome (menus, loja, fim do jogo)
  Future<void> _telas() async {
    final r = await folhaEd<String>(context, tr('Qual tela?'), (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LinhaMenuSimples(Ic.controle, tr('Sempre na tela'), tr('Comandos, pontos e vida'), () => Navigator.pop(d, ''), escolhido: u.atual == null),
          for (final n in u.interfaces.keys) LinhaMenuSimples(Ic.retangulo, n, tr('Abre quando um botão ou um bloco mandar'), () => Navigator.pop(d, n), escolhido: u.atual == n),
          const SizedBox(height: 10),
          Botao(tr('Nova tela'), icone: Ic.mais, compacto: true, aoTocar: () async {
            final n = await folhaTexto(d, tr('Nome da tela: menu, loja, fim'), '');
            if (n != null && d.mounted) Navigator.pop(d, '+$n');
          }),
        ]));
    if (r == null || !mounted) return;
    if (r.startsWith('+')) {
      final n = arrumarNome(r.substring(1));
      if (!u.criarInterface(n)) return aviso(context, tr('Já há uma tela com esse nome, ou ele não serve.'));
      m.porUi(u);
      aviso(context, tr('Tela criada. Para a abrir, use um botão (Ao tocar) ou o bloco "abrir a interface".'));
    }
    setState(() {
      _sel = null;
      if (!r.startsWith('+')) u.atual = r.isEmpty ? null : r;
    });
  }

  Future<void> _apagarTela() async {
    final n = u.atual!;
    if (!await confirmar(context, tr('Apagar a tela {0}?', [n]), tr('Somem os botões e textos dela. Dá para desfazer.'), tr('Apagar')) || !mounted) return;
    _sel = null;
    _mudar(() => u.excluirInterface(n));
  }

  // ------------------------------------------------------------ o que se muda em cada um
  static List<Object?>? _corDo(Json e) {
    final s = e['estilo'];
    if (s is! Map) return null;
    final i = s['imagem'];
    return (i is Map ? i['cor'] : s['cor']) as List?;
  }

  static void _porCor(Json e, List<int> c) {
    final s = (e['estilo'] is Map ? e['estilo'] : e['estilo'] = <String, dynamic>{'raio': 12}) as Map, i = s['imagem'];
    (i is Map ? i : s)['cor'] = c;
    // Ao tocar fica mais escura, e com o rato por cima mais clara.
    for (final (k, f) in const [('pressionado', 0.72), ('hover', 1.18)]) {
      if (e['tipo'] != 'botao') continue;
      final x = [for (final v in c) (v * f).round().clamp(0, 255)];
      e[k] = <String, dynamic>{if (i is Map) 'imagem': <String, dynamic>{'cor': x} else 'cor': x};
    }
  }

  Widget _cor(String nome, Object? agora, void Function(List<int>) por) {
    final l = agora is List && agora.length >= 3 ? [for (final x in agora.take(3)) numero(x).round()] : null;
    return Linha(nome,
        fim: Toque(
          nome: nome,
          raio: 9,
          aoTocar: () async {
            final c = await folhaEd<List<int>>(context, nome, (d) => FilaDeCores(l, (c) => Navigator.pop(d, c)));
            if (c != null) _mudar(() => por(c));
          },
          child: Container(width: 74, height: 42, decoration: BoxDecoration(color: l == null ? Cx.valor : Color.fromARGB(255, l[0], l[1], l[2]), borderRadius: BorderRadius.circular(9), border: Border.all(color: Cores.linha))),
        ));
  }

  Widget _variavel(String nome, Json e, String k) => Linha(nome, fim: Valor('${e[k] ?? ''}'.isEmpty ? tr('Escolher') : '${e[k]}', seta: true, () async {
        final v = await folhaVarDaTela(context, m);
        if (v == null) return;
        _mudar(() {
          u.garantirVars({v: e['tipo'] == 'alternar' ? false : 0});
          // O interruptor muda a variavel por uma regra: tem de falar da mesma.
          for (final r in u.regras) {
            if (r case {'quando': {'evento': 'ui', 'nome': final Object n}, 'fazer': [{'alternar': final Map a}]} when n == e['id'] && a['variavel'] == e[k]) a['variavel'] = v;
          }
          e[k] = v;
        });
      }));

  Map<String, String> get _acoes => {
        'nada': tr('Só o que os blocos mandarem'),
        'pausar': tr('Pausar o jogo'),
        for (final (k, n) in const [('esquerda', 'Andar para a esquerda'), ('direita', 'Andar para a direita'), ('cima', 'Andar para cima'), ('baixo', 'Andar para baixo')]) 'entrada:$k': tr(n),
        for (final n in u.interfaces.keys) ...{'abrir_interface:$n': tr('Abrir a tela {0}', [n]), if (n == u.atual) 'fechar_interface:$n': tr('Fechar esta tela')},
      };

  List<Widget> _secoes(Json e) {
    final t = ModeloUi.textoDe(e), id = '${e['id'] ?? ''}', tipo = e['tipo'];
    final velho = tipo == 'botao' && identical(t, e);
    final a = u.acaoDe(e), chave = a.valor.isEmpty ? a.tipo : '${a.tipo}:${a.valor}';
    final soEm = e['so_em'];
    return [
      if (t != null)
        Secao(Ch.nota, Cx.agua, tipo == 'texto' ? tr('Texto') : tr('O que diz'), [
          Linha('${t['texto'] ?? ''}'.isEmpty ? '…' : '${t['texto']}', texto: tr('Toque para mudar'), fim: const Icone(Ic.lapis, tamanho: 19, cor: Cx.fraco), aoTocar: () async {
            final x = await folhaTexto(context, tr('Texto'), '${t['texto'] ?? ''}');
            if (x != null) _mudar(() => u.definirTexto(t, x));
          }),
          Linha(tr('Mostrar uma variável'), texto: tr('Pontos, vidas… muda sozinho no jogo'), fim: const Icone(Ic.mais, tamanho: 20, cor: Cx.fraco), aoTocar: () async {
            final v = await folhaVarDaTela(context, m);
            if (v != null) _mudar(() => u.definirTexto(t, '${t['texto'] ?? ''}'.trim() == 'Texto' ? '$v: {$v}' : '${t['texto'] ?? ''} {$v}'.trim()));
          }),
          Linha(tr('Tamanho da letra'), fim: Numero(numero(t['tamanho'], 20), nome: tr('Tamanho da letra'), (v) => _mudar(() => t['tamanho'] = redondo(v)), min: 8, max: 200)),
          _cor(tr('Cor da letra'), t[velho ? 'cor_texto' : 'cor'], (c) => t[velho ? 'cor_texto' : 'cor'] = c),
        ]),
      if (tipo == 'botao')
        Secao(Ch.raio, Cx.laranja, tr('Ao tocar'), [
          Linha(a.tipo == 'propria' ? tr('Regras feitas no PC') : (_acoes[chave] ?? a.valor), fim: const Icone(Ic.baixo, tamanho: 16, cor: Cx.fraco), aoTocar: () async {
            final x = await folhaOpcoes(context, tr('Ao tocar'), _acoes, chave);
            if (x == null || x == chave) return;
            final p = x.split(':');
            _mudar(() => u.definirAcao(e, AcaoToque(p.first, p.length > 1 ? p[1] : '')));
          }),
          Linha(tr('Blocos deste botão'), texto: tr('O que acontece quando se toca'), inicio: const IconeCheio(Ch.blocos, cor: Cx.anil), fim: const Icone(Ic.seta, tamanho: 18, cor: Cx.fraco), aoTocar: () => abrirBlocos(context, m, null, antes: (r) {
                final ja = r.de('botao').where((b) => b['id'] == id && !dorme(b)).firstOrNull;
                ja == null ? r.mudar(() {
                  r.outro('botao', solto: true);
                  r.atual!['id'] = id;
                }) : r.ver(ja);
              })),
        ]),
      if (tipo == 'barra')
        Secao(Ch.etiqueta, Cx.rosa, tr('O que mostra'), [
          _variavel(tr('Variável'), e, 'valor'),
          Linha(tr('Cheia com'), fim: Numero(numero(e['max'], 100), nome: tr('Cheia com'), (v) => _mudar(() => e['max'] = redondo(v)), min: 1)),
          _cor(tr('Cor da parte cheia'), (e['preenchimento'] as Map?)?['cor'], (c) => e['preenchimento'] = <String, dynamic>{...?(e['preenchimento'] as Map?)?.cast<String, dynamic>(), 'cor': c}),
        ]),
      if (tipo == 'slider' || tipo == 'alternar')
        Secao(Ch.etiqueta, Cx.rosa, tr('O que muda'), [
          _variavel(tr('Variável'), e, 'variavel'),
          if (tipo == 'slider')
            Linha(tr('De… até'), largo: true, fim: Row(mainAxisSize: MainAxisSize.min, children: [
              Numero(numero(e['min']), nome: tr('Mínimo'), (v) => _mudar(() => e['min'] = redondo(min(v, numero(e['max'], 100) - 1)))),
              const SizedBox(width: 7),
              Numero(numero(e['max'], 100), nome: tr('Máximo'), (v) => _mudar(() => e['max'] = redondo(max(v, numero(e['min']) + 1)))),
            ])),
        ]),
      if (tipo == 'joystick')
        Secao(Ch.comando, Cx.verde, tr('Comando'), [
          LinhaSim(tr('Move o jogador'), e['mover'] == true, (v) => _mudar(() => e['mover'] = v), texto: tr('Sem isto, só diz aos blocos para onde aponta')),
        ]),
      if (tipo == 'imagem')
        Secao(Ch.paleta, Cx.roxo, tr('Imagem'), [
          DuasImagens((f) async {
            final i = await f(context);
            final x = i == null ? null : m.porImagemNaUi(i.png);
            if (x != null) _mudar(() => _el?['arquivo'] = x);
          }),
        ]),
      Secao(Ch.lugar, Cx.azul, tr('Aparência e lugar'), aberta: false, [
        if (const {'botao', 'painel', 'barra', 'slider', 'alternar'}.contains(tipo)) _cor(tr('Cor do fundo'), _corDo(e), (c) => _porCor(e, c)),
        if (tipo == 'botao')
          LinhaLivre(Row(children: [
            Expanded(child: Valor(tr('Com um desenho'), icone: Ic.lapis, expandido: true, () async {
              final i = await deDesenho(context), x = i == null ? null : m.porImagemNaUi(i.png), b = _el;
              if (x != null && b != null) _mudar(() => ModeloUi.porImagem(b, x));
            })),
            if (!imagemPronta(ModeloUi.imagemDe(e)) && ModeloUi.imagemDe(e) != null) ...[const SizedBox(width: 8), Expanded(child: Valor(tr('Só cor'), expandido: true, () => _mudar(() => ModeloUi.porImagem(e, 'motor/arredondado.png'))))],
          ])),
        if (tipo != 'texto')
          Linha(tr('Tamanho'), largo: true, fim: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final (i, (k, l, n)) in [('w', 'L', tr('Largura')), ('h', 'A', tr('Altura'))].indexed) ...[if (i > 0) const SizedBox(width: 7), Numero(numero(e[k], 100), letra: l, nome: n, (v) => _mudar(() => e[k] = redondo(v)), min: 4, max: 2000)],
          ])),
        Linha(tr('Ver através'), fim: Numero(((1 - numero(e['opacidade'], 1)) * 100).roundToDouble(), nome: tr('Ver através'), unidade: '%', (v) => _mudar(() => v <= 0 ? e.remove('opacidade') : e['opacidade'] = redondo(1 - v / 100)), min: 0, max: 95)),
        Escolhas({null: tr('Todos#aparelho'), 'celular': tr('Só celular'), 'pc': tr('Só PC')}, soEm as String?, (v) => _mudar(() => v == null ? e.remove('so_em') : e['so_em'] = v)),
        LinhaSim(tr('Aparece ao começar'), aparece(e), (v) => _mudar(() => v ? e.remove('visivel') : e['visivel'] = false), texto: tr('Os blocos podem mostrar e esconder')),
      ]),
    ];
  }

  Future<void> _nome(Json e) async {
    final id = '${e['id'] ?? ''}';
    if (m.usadosNoJogo('botao').contains(id)) return aviso(context, tr('Há blocos que usam este nome. Mude-os primeiro.'));
    final n = await folhaTexto(context, tr('Nome para os blocos'), id);
    final novo = arrumarNome(n ?? '');
    if (novo.isEmpty || novo == id || !mounted) return;
    var deu = true;
    _mudar(() => deu = u.renomear(e, novo));
    if (!deu) aviso(context, tr('Já há um com esse nome.'));
  }

  Widget _painel(Json e) => Container(
        color: Cx.fundo,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 4),
            child: Row(children: [
              Expanded(
                child: Toque(
                  aoTocar: () => _nome(e),
                  nome: tr('Mudar o nome'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_nomeDoTipo(e), maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
                    Text('${e['id'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Cx.fraco)),
                  ]),
                ),
              ),
              BotaoIcone(Ic.cima, tr('Pôr à frente'), aoTocar: () => _mudar(() => _sel = u.reordenar(_sel!, 1))),
              BotaoIcone(Ic.baixo, tr('Atrás'), aoTocar: () => _mudar(() => _sel = u.reordenar(_sel!, -1))),
              BotaoIcone(Ic.copiar, tr('Duplicar'), aoTocar: () {
                _mudar(() => _sel = u.duplicar(_sel!) ?? _sel);
                Sons.tocar(Som.encaixar);
              }),
              BotaoIcone(Ic.lixo, tr('Apagar'), cor: Cores.erro, aoTocar: _apagar),
              BotaoIcone(Ic.fechar, tr('Fechar'), aoTocar: () => setState(() => _sel = null)),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey('${e['id']}'),
              padding: EdgeInsets.fromLTRB(12, 4, 12, 16 + MediaQuery.paddingOf(context).bottom + MediaQuery.viewInsetsOf(context).bottom),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _secoes(e)),
            ),
          ),
        ]),
      );

  Widget _oQueJuntar() => Container(
        color: Cores.cartao,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 92,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9), children: [
              for (final t in _tipos)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: Toque(
                    aoTocar: () => _juntar(t.$1),
                    nome: tr('Juntar {0}', [tr(t.$2)]),
                    raio: 11,
                    child: Container(
                      width: 84,
                      decoration: BoxDecoration(color: Cx.cabeca, borderRadius: BorderRadius.circular(11)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icone(t.$3, tamanho: 23, cor: Cores.menta),
                        const SizedBox(height: 6),
                        ExcludeSemantics(child: FittedBox(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: Text(tr(t.$2), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Cx.texto))))),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );

  Widget _quadro() => LayoutBuilder(builder: (_, c) {
        final t = Size(c.maxWidth, c.maxHeight);
        if (t != _area) {
          _area = t;
          _enquadrar();
        }
        final e = _escolhido;
        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fill(
            child: Semantics(
              label: tr('Tela do jogo'),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => setState(() => _sel = _sob(d.localPosition)),
                onScaleStart: _comecar,
                onScaleUpdate: _andar,
                onScaleEnd: _acabar,
                child: ClipRect(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _Fundo(m, _vista, tela, _vista.zoom, _vista.pan),
                    foregroundPainter: _Marca(e == null ? null : _moldura(_naTela(e.caixa))),
                    child: ClipRect(clipper: _SoATela(_vista.tela(Offset.zero) & tela * _vista.zoom), child: CustomPaint(
                      size: Size.infinite,
                      painter: PintorUi(vp: _vista, origem: Offset.zero, tela: tela, itens: _itens, fundo: u.atual == null ? const [] : _dispor(u.elementosDe(null)), vars: u.vars, imagens: m.imagens, nome: '', linhas: _linhas),
                    )),
                  ),
                ),
              ),
            ),
          ),
          if (_itens.isEmpty)
            IgnorePointer(
              child: Center(
                child: Container(
                  margin: const EdgeInsets.all(30),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
                  child: Text(tr('Esta tela está vazia. Junte um botão ou um texto em baixo.'), textAlign: TextAlign.center),
                ),
              ),
            ),
        ]);
      });

  Widget _cimeira() => Container(
        color: Cores.cartao,
        padding: const EdgeInsets.fromLTRB(6, 6, 12, 8),
        child: Row(children: [
          BotaoIcone(Ic.voltar, tr('Voltar ao mapa'), aoTocar: () => Navigator.of(context).maybePop()),
          Expanded(
            child: Toque(
              aoTocar: _telas,
              nome: tr('Trocar de tela'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(tr('Tela'), maxLines: 1, style: titulo(16.5)),
                Row(children: [Flexible(child: Text(u.atual ?? tr('Sempre na tela'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: Cores.texto2))), const SizedBox(width: 4), Icone(Ic.baixo, tamanho: 15, cor: Cores.texto2)]),
              ]),
            ),
          ),
          if (u.atual != null) BotaoIcone(Ic.lixo, tr('Apagar esta tela'), cor: Cores.erro, aoTocar: _apagarTela),
          BotaoIcone(Ic.desfazer, tr('Desfazer'), cor: m.podeDesfazer ? null : Cores.linha, aoTocar: m.podeDesfazer ? m.desfazer : null),
          BotaoIcone(Ic.refazer, tr('Refazer'), cor: m.podeRefazer ? null : Cores.linha, aoTocar: m.podeRefazer ? m.refazer : null),
          const SizedBox(width: 4),
          SizedBox(width: 98, child: Botao(tr('Testar'), icone: Ic.tocar, altura: 44, compacto: true, aoTocar: () => testarProjeto(context, m))),
        ]),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        // Quem veio dos blocos leva o nome do botao que criou.
        canPop: _sel == null && _nasceu == null,
        onPopInvokedWithResult: (saiu, _) {
          if (saiu) return;
          if (_nasceu != null) return Navigator.of(context).pop(u.ids.contains(_nasceu) ? _nasceu : null);
          setState(() => _sel = null);
        },
        child: Scaffold(
          backgroundColor: Cores.cartao,
          resizeToAvoidBottomInset: false,
          body: SafeArea(
            bottom: false,
            child: LayoutBuilder(builder: (context, c) {
              final e = _el;
              if (c.maxWidth > c.maxHeight) {
                return Row(children: [
                  Expanded(child: Column(children: [_cimeira(), Expanded(child: _quadro()), if (e == null) _oQueJuntar()])),
                  if (e != null) Puxavel('tela_lado', total: c.maxWidth, inicial: 0.42, min: 0.34, max: 0.6, deLado: true, child: _painel(e)),
                ]);
              }
              return Column(children: [
                _cimeira(),
                Expanded(child: _quadro()),
                if (e == null) _oQueJuntar() else Puxavel('tela', total: c.maxHeight, inicial: 0.5, min: 0.2, max: 0.75, child: _painel(e)),
              ]);
            }),
          ),
        ),
      );
}

/// So se desenha dentro da moldura da tela: o que fica fora tambem nao se ve no jogo.
class _SoATela extends CustomClipper<Rect> {
  const _SoATela(this.r);
  final Rect r;

  @override
  Rect getClip(Size size) => r.inflate(1);

  @override
  bool shouldReclip(_SoATela o) => o.r != r;
}

/// O jogo por tras, apagado, para se saber o que a interface tapa.
class _Fundo extends CustomPainter {
  _Fundo(this.m, this.v, this.tela, this.zoom, this.pan);
  final Mesa m;
  final VistaViewport v;
  final Size tela;
  final double zoom;
  final Offset pan;

  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromPoints(v.tela(Offset.zero), v.tela(Offset(tela.width, tela.height)));
    c
      ..drawRect(Offset.zero & s, Paint()..color = Cx.chao)
      ..save()
      ..clipRect(r);
    m.pintor(v, jogo: true).paint(c, s);
    c
      ..drawRect(r, Paint()..color = const Color(0x9926282C))
      ..restore();
  }

  @override
  bool shouldRepaint(_Fundo o) => true;
}

class _Marca extends CustomPainter {
  _Marca(this.r);
  final Rect? r;

  @override
  void paint(Canvas c, Size s) {
    final x = r;
    if (x == null) return;
    c.drawRect(
        x,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Cores.menta);
    for (final p in [x.topLeft, x.topRight, x.bottomLeft, x.bottomRight]) {
      c
        ..drawCircle(p, 9, Paint()..color = Cores.menta)
        ..drawCircle(p, 6, Paint()..color = Cores.cartao);
    }
  }

  @override
  bool shouldRepaint(_Marca o) => o.r != r;
}
