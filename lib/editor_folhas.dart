import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'criar.dart';
import 'desenhos.dart';
import 'editor_blocos.dart';
import 'icones.dart';
import 'lingua.dart';
import 'mesa.dart';
import 'pecas.dart';
import 'registro.dart';
import 'tema.dart';

/// Uma imagem escolhida, ja em PNG (o motor so le PNG): o arquivo, o lado maior e um nome para o objeto.
typedef ImagemEscolhida = ({File png, int lado, String nome});

Future<ImagemEscolhida?> deDesenho(BuildContext c) async {
  final d = await abrir<Desenho>(c, const MeusDesenhos(escolher: true));
  if (d == null) return null;
  try {
    final doc = await Desenhos.i.abrir(d.id);
    final f = File('${(await getTemporaryDirectory()).path}/${_limpo(d.nome)}.png');
    await f.writeAsBytes(await pngDe(doc));
    return (png: f, lado: doc.l > doc.a ? doc.l : doc.a, nome: d.nome);
  } catch (e) {
    Registro.erro('Desenho para o jogo: $e');
    if (c.mounted) aviso(c, tr('Não deu para abrir este desenho.'));
    return null;
  }
}

Future<ImagemEscolhida?> daGaleria(BuildContext c) async {
  try {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, maxHeight: 1024);
    if (x == null) return null;
    final img = (await (await ui.instantiateImageCodec(await x.readAsBytes())).getNextFrame()).image;
    final b = await img.toByteData(format: ui.ImageByteFormat.png), lado = img.width > img.height ? img.width : img.height;
    img.dispose();
    final f = File('${(await getTemporaryDirectory()).path}/imagem.png');
    await f.writeAsBytes(b!.buffer.asUint8List());
    return (png: f, lado: lado, nome: 'imagem');
  } catch (e) {
    Registro.erro('Imagem para o jogo: $e');
    if (c.mounted) aviso(c, tr('Não deu para abrir esse arquivo.'));
    return null;
  }
}

String _limpo(String n) {
  final t = n.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  return t.isEmpty ? 'desenho' : t;
}

// ------------------------------------------------------------ juntar
const _prontos = [('jogador', 'Jogador'), ('inimigo', 'Inimigo'), ('chao', 'Chão'), ('coletavel', 'Moeda'), ('texto', 'Texto'), ('luz', 'Luz'), ('sensor', 'Sensor'), ('circulo', 'Círculo')];

/// true = nasceu um objeto.
Future<bool> folhaJuntar(BuildContext context, Mesa m, Offset onde) async {
  final r = await folha<Object>(context, tr('Juntar'), (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 4),
        LayoutBuilder(builder: (_, c) {
          final w = (c.maxWidth - 36) / 4 - 0.01;
          return Wrap(spacing: 12, runSpacing: 14, children: [
            for (final (t, n) in _prontos)
              SizedBox(
                width: w,
                child: Toque(
                  aoTocar: () => Navigator.pop(d, t),
                  raio: 16,
                  nome: tr(n),
                  child: Column(children: [
                    Container(height: 78, decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(16)), child: CustomPaint(size: const Size(double.infinity, 78), painter: _Pronto(t))),
                    const SizedBox(height: 6),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(tr(n), maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                  ]),
                ),
              ),
          ]);
        }),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: Botao(tr('Meus desenhos'), icone: Ic.lapis, principal: false, compacto: true, aoTocar: () => Navigator.pop(d, deDesenho))),
          const SizedBox(width: 10),
          Expanded(child: Botao(tr('Galeria'), icone: Ic.imagem, principal: false, compacto: true, aoTocar: () => Navigator.pop(d, daGaleria))),
        ]),
        const SizedBox(height: 10),
        LinhaMenuSimples(Ic.cubo, tr('Objeto vazio'), tr('Um quadrado, para começar do zero'), () => Navigator.pop(d, 'vazio')),
      ]));
  if (r == null || !context.mounted) return false;
  if (r is String) {
    m.juntar(r, onde);
    return true;
  }
  final img = await (r as Future<ImagemEscolhida?> Function(BuildContext))(context);
  if (img == null) return false;
  m.porImagem(img.png, onde: onde, nome: img.nome, lado: img.lado);
  return true;
}

class LinhaMenuSimples extends StatelessWidget {
  const LinhaMenuSimples(this.icone, this.nome, this.texto, this.aoTocar, {super.key, this.escolhido = false});
  final String icone, nome;
  final String? texto;
  final VoidCallback aoTocar;
  final bool escolhido;

  @override
  Widget build(BuildContext context) => Toque(
        aoTocar: aoTocar,
        raio: 14,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(color: escolhido ? Cores.mentaFundo : null, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Icone(icone, cor: Cores.menta),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte.copyWith(fontSize: 16)), if (texto != null) Text(texto!, maxLines: 2, style: TextStyle(fontSize: 14, color: Cores.texto2))])),
          ]),
        ),
      );
}

/// Um desenho simples de cada objeto pronto, com as cores que ele tem no mapa.
class _Pronto extends CustomPainter {
  _Pronto(this.tipo);
  final String tipo;

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero);
    Paint p(int cor) => Paint()..color = Color(cor);
    Rect r(double w, double h) => Rect.fromCenter(center: m, width: w, height: h);
    switch (tipo) {
      case 'jogador':
        c.drawRect(r(26, 38), p(0xFF57B3F5));
        c.drawRect(Rect.fromLTWH(m.dx - 7, m.dy - 11, 4, 7), p(0xFF10202E));
        c.drawRect(Rect.fromLTWH(m.dx + 3, m.dy - 11, 4, 7), p(0xFF10202E));
      case 'inimigo':
        c.drawRect(r(32, 32), p(0xFFE05C50));
        c.drawRect(Rect.fromLTWH(m.dx - 9, m.dy - 7, 6, 5), p(0xFF2E1010));
        c.drawRect(Rect.fromLTWH(m.dx + 3, m.dy - 7, 6, 5), p(0xFF2E1010));
      case 'chao':
        c.drawRect(r(s.width - 24 > 60 ? 60 : s.width - 16, 16), p(0xFFA9815A));
      case 'coletavel':
        c.drawRect(r(20, 20), p(0xFFFFD640));
      case 'texto':
        final t = TextPainter(text: const TextSpan(text: 'Aa', style: TextStyle(fontFamily: 'VeyraTexto', fontWeight: FontWeight.w700, fontSize: 28, color: Colors.white)), textDirection: TextDirection.ltr)..layout();
        t.paint(c, m - Offset(t.width / 2, t.height / 2));
      case 'luz':
        c.drawCircle(m, 25, Paint()..shader = ui.Gradient.radial(m, 25, const [Color(0xCCFFDCA0), Color(0x00FFDCA0)]));
        c.drawCircle(m, 6, p(0xFFFFF0D0));
      case 'sensor':
        c.drawRect(r(36, 36), p(0x339678DC));
        c.drawRect(
            r(36, 36),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = const Color(0xFF9678DC));
      case 'circulo':
        c.drawCircle(m, 18, p(0xFFFFFFFF));
    }
  }

  @override
  bool shouldRepaint(_Pronto o) => o.tipo != tipo;
}

// ------------------------------------------------------------ objetos
Future<int?> folhaObjetos(BuildContext context, Mesa m) => folha<int>(context, tr('Objetos'), (d) {
      if (m.quadro.n == 0) return Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(tr('Ainda não há objetos nesta cena.'), textAlign: TextAlign.center, style: apagado));
      return Column(children: [
        // Os de cima no mapa aparecem primeiro.
        for (var i = m.quadro.n - 1; i >= 0; i--)
          LinhaMenuSimples(_simbolo(m, m.quadro.id(i)), m.nomeDe(m.quadro.id(i)), null, () => Navigator.pop(d, m.quadro.id(i)), escolhido: m.quadro.id(i) == m.sel),
      ]);
    });

String _simbolo(Mesa m, int id) {
  bool tem(String c) => m.comps[id]?.containsKey(c) ?? false;
  if (tem('Texto')) return Ic.letra;
  if (tem('Tiles')) return Ic.grade;
  if (m.sprites.containsKey(id)) return Ic.imagem;
  return Ic.cubo;
}

// ------------------------------------------------------------ cena
Future<void> folhaCena(BuildContext context, Mesa m) => folha<void>(context, tr('Cena'), (_) => _Cena(m));

class _Cena extends StatelessWidget {
  const _Cena(this.m);
  final Mesa m;

  Future<void> _imagem(BuildContext context, Future<ImagemEscolhida?> Function(BuildContext) de) async {
    final i = await de(context);
    if (i != null) await m.porImagemDoFundo(i.png);
  }

  Widget _tit(String t) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 10), child: Text(t, style: forte.copyWith(fontSize: 16)));

  /// Quantas telas de largo tem o mapa.
  Widget _telas(int n) {
    final sim = m.mapa.width.round() == (m.telaW * n).round();
    return Expanded(
      child: Semantics(
        selected: sim,
        child: Toque(
          aoTocar: () => m.tamanhoDoMapa(Size(m.telaW * n, m.mapa.height)),
          child: Container(height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: sim ? Cores.mentaFundo : Cores.cartao2, borderRadius: BorderRadius.circular(12), border: Border.all(width: 2, color: sim ? Cores.menta : Colors.transparent)), child: Text(n == 1 ? tr('1 tela') : tr('{0} telas', [n]), style: forte)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          final g = m.estado['gravidade'], gy = g is Map && g['y'] is num ? (g['y'] as num).toDouble() : 0.0;
          final lados = m.plataforma, s = m.mapa, imagem = m.imagemDoFundo;
          final maxW = s.width > Mesa.mapaMax.width ? s.width : Mesa.mapaMax.width, maxH = s.height > Mesa.mapaMax.height ? s.height : Mesa.mapaMax.height;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LinhaMenuSimples(Ic.blocos, tr('Blocos da cena'), tr('Quando ela começa, acaba e mais'), () => abrirBlocos(context, m, null)),
            const SizedBox(height: 12),
            Text(tr('Tamanho do mapa'), style: forte.copyWith(fontSize: 16)),
            const SizedBox(height: 10),
            Row(children: [_telas(1), const SizedBox(width: 9), _telas(2), const SizedBox(width: 9), _telas(5)]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: CampoNumero(tr('Largura'), s.width, (v) => m.tamanhoDoMapa(Size(v, s.height)), min: m.telaW, max: maxW)),
              const SizedBox(width: 10),
              Expanded(child: CampoNumero(tr('Altura'), s.height, (v) => m.tamanhoDoMapa(Size(s.width, v)), min: m.telaH, max: maxH)),
            ]),
            const SizedBox(height: 8),
            Text(tr('A tela tem {0} × {1}. O máximo é {2} × {3}.', [m.telaW.round(), m.telaH.round(), maxW.round(), maxH.round()]), style: apagado.copyWith(fontSize: 13.5)),
            _Liga(tr('A câmera segue o jogador'), m.cameraSegue, m.seguirJogador),
            _tit(tr('Fundo')),
            FilaDeCores(m.corDoFundo, m.porCorDoFundo, cores: _coresDeFundo),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Botao(tr('Meus desenhos'), icone: Ic.lapis, principal: false, compacto: true, aoTocar: () => _imagem(context, deDesenho))),
              const SizedBox(width: 10),
              Expanded(child: Botao(tr('Galeria'), icone: Ic.imagem, principal: false, compacto: true, aoTocar: () => _imagem(context, daGaleria))),
            ]),
            if (imagem != null) TextButton(onPressed: () => m.porImagemDoFundo(null), child: Text(tr('Tirar a imagem do fundo'))),
            _tit(tr('Como se joga')),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _Escolha(tr('Visto de cima'), tr('Anda para todos os lados'), !lados, () => m.fazer(() => m.ed
                  ..definirEstado('tipo', '"rpg"')
                  ..definirEstado('gravidade', '')))),
                const SizedBox(width: 10),
                Expanded(child: _Escolha(tr('De lado'), tr('Cai e pula'), lados, () => m.fazer(() => m.ed
                  ..definirEstado('tipo', '"plataforma"')
                  ..definirEstado('gravidade', '{"x": 0, "y": 1000}')))),
              ]),
            ),
            if (lados) ...[const SizedBox(height: 10), CampoNumero(tr('Gravidade'), gy, (v) => m.mudarEstado('gravidade', {'x': 0, 'y': v}), min: 0, max: 5000)],
            const SizedBox(height: 6),
            _Liga(tr('Cena escura'), m.estado['luz'] is Map, (v) => m.mudarEstado('luz', v ? {'escuro': 0.85} : null), texto: tr('Só se vê onde há luz')),
            _tit(tr('Enquanto edito')),
            _Liga(tr('Mostrar o fundo'), m.verFundo, (v) {
              m.verFundo = v;
              m.escolher(m.sel);
            }),
            _Liga(tr('Prender à grade'), m.ima, (v) {
              m.ima = v;
              m.escolher(m.sel);
            }),
          ]);
        },
      );
}

const _coresDeFundo = [0x70ACD6, 0xA9D8F5, 0xF6C9A8, 0xC95B6B, 0x5B3F78, 0x16213F, 0x0B0F1A, 0x568054, 0x2F5E38, 0xD8B56A, 0x8A6A4A, 0x5C6276, 0x2B2D31, 0xE3E8EF, 0xE58BC0, 0x2F7F86];

class _Escolha extends StatelessWidget {
  const _Escolha(this.nome, this.texto, this.sim, this.f);
  final String nome, texto;
  final bool sim;
  final VoidCallback f;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: sim,
        child: Toque(
          aoTocar: sim ? null : f,
          raio: 14,
          child: Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: sim ? Cores.mentaFundo : Cores.cartao2, borderRadius: BorderRadius.circular(14), border: Border.all(width: 2, color: sim ? Cores.menta : Colors.transparent)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(nome, style: forte), Text(texto, style: TextStyle(fontSize: 13.5, color: Cores.texto2))]),
          ),
        ),
      );
}

class _Liga extends StatelessWidget {
  const _Liga(this.nome, this.sim, this.f, {this.texto});
  final String nome;
  final String? texto;
  final bool sim;
  final void Function(bool) f;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [Text(nome, style: forte.copyWith(fontSize: 15.5)), if (texto != null) Text(texto!, style: TextStyle(fontSize: 13.5, color: Cores.texto2))])),
            Switch(value: sim, onChanged: f),
          ]),
        ),
      );
}

/// Um numero para escrever: vale ao sair do campo ou no Certo do teclado.
class CampoNumero extends StatefulWidget {
  const CampoNumero(this.nome, this.valor, this.aoMudar, {super.key, this.min = -100000, this.max = 100000});
  final String nome;
  final double valor, min, max;
  final void Function(double) aoMudar;

  @override
  State<CampoNumero> createState() => _CampoNumeroState();
}

class _CampoNumeroState extends State<CampoNumero> {
  late final _c = TextEditingController(text: _t(widget.valor));
  late final _f = FocusNode()..addListener(_foco);

  static String _t(double v) => v == v.roundToDouble() ? '${v.round()}' : double.parse(v.toStringAsFixed(2)).toString();

  @override
  void didUpdateWidget(CampoNumero o) {
    super.didUpdateWidget(o);
    if (o.valor != widget.valor && !_f.hasFocus) _c.text = _t(widget.valor);
  }

  void _foco() {
    if (_f.hasFocus) {
      _c.selection = TextSelection(baseOffset: 0, extentOffset: _c.text.length);
    } else {
      _valer();
    }
  }

  void _valer() {
    final v = double.tryParse(_c.text.trim().replaceAll(',', '.'))?.clamp(widget.min, widget.max).toDouble();
    if (v == null || _t(v) == _t(widget.valor)) {
      _c.text = _t(widget.valor);
      return;
    }
    _c.text = _t(v);
    widget.aoMudar(v);
  }

  @override
  void dispose() {
    _f
      ..removeListener(_foco)
      ..dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(13, 8, 10, 9),
        decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ExcludeSemantics(child: Text(widget.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Cores.texto2))),
          Semantics(
            label: widget.nome,
            child: TextField(
              controller: _c,
              focusNode: _f,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _f.unfocus(),
              style: forte.copyWith(fontSize: 17),
              decoration: const InputDecoration(isCollapsed: true, filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.zero),
            ),
          ),
        ]),
      );
}

// ------------------------------------------------------------ ajustes do objeto
const _coresProntas = [0xFFFFFF, 0xC9CED6, 0x7B8290, 0x2B2F36, 0xE05C50, 0xF2913D, 0xFFD640, 0x6BC46D, 0x3AA981, 0x57B3F5, 0x3B6FD4, 0x8E4EC6, 0xE58BC0, 0xA9815A, 0x5C4632, 0xFFDCA0];

/// Cores para tocar; a escolhida tem moldura.
class FilaDeCores extends StatelessWidget {
  const FilaDeCores(this.atual, this.aoEscolher, {super.key, this.cores = _coresProntas});
  final List<Object?>? atual;
  final void Function(List<int>) aoEscolher;
  final List<int> cores;

  @override
  Widget build(BuildContext context) {
    int n(Object? x) => x is num ? x.round() : 0;
    final l = atual, a = l == null || l.length < 3 ? -1 : n(l[0]) << 16 | n(l[1]) << 8 | n(l[2]);
    return Wrap(spacing: 9, runSpacing: 9, children: [
      for (final (i, c) in cores.indexed)
        Semantics(
          selected: a == c,
          child: Toque(
            aoTocar: () => aoEscolher([c >> 16, c >> 8 & 255, c & 255]),
            nome: tr('Cor {0}', [i + 1]),
            child: Container(width: 44, height: 44, decoration: BoxDecoration(color: Color(0xFF000000 | c), borderRadius: BorderRadius.circular(12), border: Border.all(width: a == c ? 3 : 1, color: a == c ? Cores.menta : Cores.linha))),
          ),
        ),
    ]);
  }
}

class PainelAjustes extends StatefulWidget {
  const PainelAjustes(this.m, {super.key, required this.aoFechar});
  final Mesa m;
  final VoidCallback aoFechar;

  @override
  State<PainelAjustes> createState() => _PainelAjustesState();
}

class _PainelAjustesState extends State<PainelAjustes> {
  static int _aba = 1; // lembra-se de objeto para objeto
  Mesa get m => widget.m;
  int get id => m.sel!;

  static double _n(Object? x, [double d = 0]) => x is num ? x.toDouble() : d;

  Widget _par(Widget a, Widget b, [Widget? c]) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b), if (c != null) ...[const SizedBox(width: 10), Expanded(child: c)]]));

  Future<void> _trocar(Future<ImagemEscolhida?> Function(BuildContext) de) async {
    final x = id, i = await de(context);
    if (i != null && mounted) m.porImagem(i.png, id: x, lado: i.lado);
  }

  Future<void> _nome() async {
    final x = id, c = TextEditingController(text: m.nomeDe(x));
    final n = await folha<String>(context, tr('Nome do objeto'), (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(controller: c, autofocus: true, maxLength: 40, onSubmitted: (t) => Navigator.pop(d, t)),
          const SizedBox(height: 8),
          Botao(tr('Guardar'), aoTocar: () => Navigator.pop(d, c.text)),
        ]));
    if (n != null && n.trim().isNotEmpty) m.fazer(() => m.ed.nome(x, n.trim()));
  }

  List<Widget> _lugar() {
    final p = m.ed.propriedades(id), r = m.caixa(id)!, sp = m.sprites[id];
    void mover(double x, double y) => m.fazer(() => m.ed.mover(id, x, y));
    return [
      _par(CampoNumero('X', p.x, (v) => mover(v, p.y)), CampoNumero('Y', p.y, (v) => mover(p.x, v))),
      if (sp != null)
        _par(CampoNumero(tr('Tamanho (%)'), sp.escala * 100, (v) => m.escala(id, v / 100), min: 5, max: 6000), CampoNumero(tr('Girar'), _n(m.comp(id, 'Aparencia')?['rot']), (v) => m.mudar(id, 'Aparencia', {'rot': v == 0 ? null : v})))
      else ...[
        _par(CampoNumero(tr('Largura'), r.width, (v) => m.tamanho(id, v.round(), r.height.round()), min: 1, max: 4096), CampoNumero(tr('Altura'), r.height, (v) => m.tamanho(id, r.width.round(), v.round()), min: 1, max: 4096),
            CampoNumero(tr('Girar'), _n(m.comp(id, 'Aparencia')?['rot']), (v) => m.mudar(id, 'Aparencia', {'rot': v == 0 ? null : v}))),
      ],
      Text(tr('Também pode arrastar o objeto no mapa e puxar os cantos.'), style: apagado.copyWith(fontSize: 14)),
    ];
  }

  Widget _cores(List<Object?>? atual, void Function(List<int>) f) => FilaDeCores(atual, f);

  List<Widget> _aparencia() {
    final sp = m.sprites[id], p = m.ed.propriedades(id), texto = m.comp(id, 'Texto'), luz = m.comp(id, 'Luz'), ap = m.comp(id, 'Aparencia');
    return [
      if (texto != null) ...[
        _Escrito('${texto['texto'] ?? ''}', (t) => m.mudar(id, 'Texto', {'texto': t})),
        const SizedBox(height: 10),
        CampoNumero(tr('Tamanho da letra'), _n(texto['tamanho'], 16), (v) => m.mudar(id, 'Texto', {'tamanho': v}), min: 6, max: 200),
        const SizedBox(height: 14),
        _cores(texto['cor'] as List? ?? const [255, 255, 255], (c) => m.mudar(id, 'Texto', {'cor': c})),
      ] else if (luz != null && _n(ap?['alfa'], 1) == 0) ...[
        CampoNumero(tr('Alcance da luz'), _n(luz['raio'], 150), (v) => m.mudar(id, 'Luz', {'raio': v}), min: 10, max: 2000),
        const SizedBox(height: 14),
        _cores(luz['cor'] as List?, (c) => m.mudar(id, 'Luz', {'cor': c})),
      ] else ...[
        Row(children: [
          Expanded(child: Botao(tr('Meus desenhos'), icone: Ic.lapis, principal: false, compacto: true, aoTocar: () => _trocar(deDesenho))),
          const SizedBox(width: 10),
          Expanded(child: Botao(tr('Galeria'), icone: Ic.imagem, principal: false, compacto: true, aoTocar: () => _trocar(daGaleria))),
        ]),
        const SizedBox(height: 14),
        if (sp == null)
          _cores([p.r, p.g, p.b], (c) => m.fazer(() => m.ed.cor(id, c[0], c[1], c[2])))
        else ...[
          _Liga(tr('Virar para o outro lado'), sp.flipX, (v) => m.fazer(() => m.ed.spriteFlip(id, v, sp.flipY))),
          TextButton(onPressed: () => m.fazer(() => m.ed.spriteRemover(id)), child: Text(tr('Tirar a imagem'))),
        ],
        const SizedBox(height: 6),
        _Liga(tr('Contorno'), m.comp(id, 'Contorno') != null, (v) => m.fazer(() => m.definir(id, 'Contorno', v ? {'grossura': 2, 'cor': [0, 0, 0]} : null))),
      ],
    ];
  }

  List<Widget> _corpo() {
    final b = m.comp(id, 'Body'), r = m.caixa(id)!;
    final parado = _n(b?['massa'], 1) == 0;
    return [
      _Liga(tr('Tem corpo'), b != null, (v) => m.fazer(() => m.definir(id, 'Body', v ? {'w': r.width, 'h': r.height, 'massa': 0} : null)), texto: tr('Bate nos outros objetos')),
      if (b != null) ...[
        _Liga(tr('Fica parado'), parado, (v) => m.mudar(id, 'Body', {'massa': v ? 0 : 1}), texto: tr('Como o chão e as paredes')),
        _Liga(tr('Deixa passar'), b['sensor'] == true, (v) => m.mudar(id, 'Body', {'sensor': v ? true : null}), texto: tr('Só sente quem encosta, como uma moeda')),
      ],
    ];
  }

  List<Widget> _jeito() {
    final c = m.comp(id, 'Controller'), ia = m.comp(id, 'IA'), col = m.comp(id, 'Coletavel');
    final script = m.comp(id, 'Script')?['arquivo'];
    void ligar(String n, Map<String, dynamic>? v) => m.fazer(() {
          m.definir(id, n, v);
          if (v != null && n != 'Coletavel') m.ed.velocidade(id, 0, 0);
          if (v != null && n != 'Coletavel' && m.comp(id, 'Body') == null) m.definir(id, 'Body', {'w': m.caixa(id)!.width, 'h': m.caixa(id)!.height, 'massa': 1});
        });
    return [
      _Liga(tr('Anda com o joystick'), c != null, (v) => ligar('Controller', v ? {'aceleracao': 3600, 'velMax': 280} : null), texto: tr('No PC, com as setas')),
      if (c != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: CampoNumero(tr('Velocidade'), _n(c['velMax'], 280), (v) => m.mudar(id, 'Controller', {'velMax': v}), min: 10, max: 2000)),
      _Liga(tr('Persegue o jogador'), ia != null, (v) => ligar('IA', v ? {'modo': 'perseguir', 'alvo': 'jogador', 'velocidade': 60} : null)),
      if (ia != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: CampoNumero(tr('Velocidade'), _n(ia['velocidade'], 60), (v) => m.mudar(id, 'IA', {'velocidade': v}), min: 1, max: 2000)),
      _Liga(tr('Some quando o jogador toca'), col != null, (v) => ligar('Coletavel', v ? {'modo': ['tocar']} : null), texto: tr('Para moedas e itens')),
      const SizedBox(height: 8),
      LinhaMenuSimples(Ic.blocos, tr('Blocos do objeto'), tr(script == null ? 'O que ele faz, e quando' : 'Já tem blocos: ver e mudar'), () => abrirBlocos(context, m, id)),
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          if (m.sel == null || m.indice(m.sel) == null) return const SizedBox.shrink();
          return DecoratedBox(
            decoration: BoxDecoration(color: Cores.cartao, border: Border(top: BorderSide(color: Cores.linha), left: BorderSide(color: Cores.linha))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 6, 0),
                child: Row(children: [
                  Expanded(child: Align(alignment: Alignment.centerLeft, child: Toque(aoTocar: _nome, nome: tr('Mudar o nome de {0}', [m.nomeDe(id)]), child: Padding(padding: const EdgeInsets.symmetric(vertical: 9), child: Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: Text(m.nomeDe(id), maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(19))), const SizedBox(width: 9), Icone(Ic.lapis, tamanho: 17, cor: Cores.texto2)]))))),
                  BotaoIcone(Ic.fechar, tr('Fechar'), aoTocar: widget.aoFechar),
                ]),
              ),
              Abas([tr('Lugar'), tr('Aparência'), tr('Corpo'), tr('Jeito')], _aba, (n) => setState(() => _aba = n), junto: true),
              Expanded(child: ListView(key: ValueKey(_aba), padding: EdgeInsets.fromLTRB(16, 14, 16, 20 + MediaQuery.paddingOf(context).bottom), children: switch (_aba) { 0 => _lugar(), 1 => _aparencia(), 2 => _corpo(), _ => _jeito() })),
            ]),
          );
        },
      );
}

/// O texto de um objeto: vale ao sair do campo.
class _Escrito extends StatefulWidget {
  const _Escrito(this.texto, this.aoMudar);
  final String texto;
  final void Function(String) aoMudar;

  @override
  State<_Escrito> createState() => _EscritoState();
}

class _EscritoState extends State<_Escrito> {
  late final _c = TextEditingController(text: widget.texto);
  late final _f = FocusNode()..addListener(_sair);

  void _sair() {
    if (!_f.hasFocus && _c.text != widget.texto && _c.text.trim().isNotEmpty) widget.aoMudar(_c.text);
  }

  @override
  void dispose() {
    _f
      ..removeListener(_sair)
      ..dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(controller: _c, focusNode: _f, maxLength: 200, textInputAction: TextInputAction.done, onSubmitted: (_) => _f.unfocus(), decoration: InputDecoration(labelText: tr('Texto'), counterText: ''));
}
