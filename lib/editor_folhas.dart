import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'caixas.dart';
import 'criar.dart';
import 'desenhos.dart';
import 'blocos_folhas.dart' show folhaTexto;
import 'editor_blocos.dart';
import 'icones.dart';
import 'lingua.dart';
import 'mesa.dart';
import 'nucleo/hitbox.dart';
import 'pecas.dart';
import 'registro.dart';
import 'sons.dart';
import 'sons_do_jogo.dart';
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
  final r = await folhaEd<Object>(context, tr('Juntar'), (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _MeusModelos(m),
        Secao(Ch.cubo, Cx.barro, tr('Prontos'), fixa: true, [
          Grelha(4, [for (final (t, n) in _prontos) Azulejo(tr(n), CustomPaint(size: Size.infinite, painter: _Pronto(t)), () => Navigator.pop(d, t))]),
        ]),
        Secao(Ch.paleta, Cx.roxo, tr('Com uma imagem'), fixa: true, [
          DuasImagens((f) => Navigator.pop(d, f)),
          Linha(tr('Objeto vazio'), texto: tr('Um quadrado, para começar do zero'), aoTocar: () => Navigator.pop(d, 'vazio'), fim: const Icone(Ic.mais, tamanho: 20, cor: Cx.fraco)),
        ]),
      ]));
  if (r == null || !context.mounted) return false;
  if (r is _UmModelo) {
    m.porModelo(r.nome, onde);
    return true;
  }
  if (r is String) {
    m.juntar(r, onde);
    return true;
  }
  final img = await (r as Future<ImagemEscolhida?> Function(BuildContext))(context);
  if (img == null) return false;
  m.porImagem(img.png, onde: onde, nome: img.nome, lado: img.lado);
  return true;
}

class _UmModelo {
  const _UmModelo(this.nome);
  final String nome;
}

/// Os objetos que o Dev guardou, prontos a por outra vez.
class _MeusModelos extends StatelessWidget {
  const _MeusModelos(this.m);
  final Mesa m;

  Widget _desenho(String n) {
    final r = m.raizDoModelo(n), s = r?['Sprite'], c = (r?['Retangulo'] as Map?)?['cor'];
    final img = m.imagens[s is Map ? s['arquivo'] ?? s['imagem'] ?? s['nome'] : s];
    return Container(
      width: 40,
      height: 40,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: Cx.chao, borderRadius: BorderRadius.circular(7)),
      child: img != null
          ? RawImage(image: img, fit: BoxFit.contain, filterQuality: FilterQuality.none)
          : DecoratedBox(decoration: BoxDecoration(color: c is List && c.length >= 3 ? Color.fromARGB(255, (c[0] as num).round(), (c[1] as num).round(), (c[2] as num).round()) : Cx.valor, borderRadius: BorderRadius.circular(4))),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          final l = m.ed.modelos();
          if (l.isEmpty) return const SizedBox.shrink();
          return Secao(Ch.estrela, Cx.agua, tr('Meus modelos'), fixa: true, [
            for (final n in l)
              Linha(
                n,
                inicio: _desenho(n),
                aoTocar: () => Navigator.pop(context, _UmModelo(n)),
                fim: BotaoIcone(Ic.lixo, tr('Apagar {0}', [n]), cor: Cores.erro, aoTocar: () async {
                  if (await confirmar(context, tr('Apagar o modelo {0}?', [n]), tr('Os objetos que já estão no mapa ficam. Os blocos que criam cópias dele deixam de funcionar. Não se desfaz.'), tr('Apagar'))) m.apagarModelo(n);
                }),
              ),
          ]);
        },
      );
}

/// Guardar este objeto como modelo, ou mudar o modelo de onde ele veio.
Future<void> folhaModelo(BuildContext context, Mesa m, int id) async {
  final de = m.modeloDe(id), n = de == null ? 0 : m.copiasDoModelo(de, id);
  var r = 'novo';
  if (de != null) {
    final x = await folhaEd<String>(context, tr('Modelo: {0}', [de]), (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LinhaMenuSimples(Ic.mais, tr('Salvar como modelo novo'), tr('O modelo {0} fica como está', [de]), () => Navigator.pop(d, 'novo')),
          LinhaMenuSimples(Ic.certo, tr('Atualizar só o modelo'), tr('Muda os próximos que você puser'), () => Navigator.pop(d, 'so')),
          LinhaMenuSimples(Ic.desfazer, tr('Voltar a ser igual ao modelo'), tr('Perde o que mudou só neste objeto'), () => Navigator.pop(d, 'igual')),
          if (n > 0) LinhaMenuSimples(Ic.camadas, n == 1 ? tr('Atualizar o modelo e mais 1 nesta cena') : tr('Atualizar o modelo e mais {0} nesta cena', [n]), tr('O nome, o lugar e o que ajustou à mão em cada um não mudam'), () => Navigator.pop(d, 'todos')),
        ]));
    if (x == null || !context.mounted) return;
    r = x;
  }
  if (r == 'novo') {
    final t = await folhaTexto(context, tr('Nome do modelo'), de == null ? m.nomeDe(id) : '');
    final nome = t?.trim() ?? '';
    if (nome.isEmpty || !context.mounted) return;
    if (m.ed.modelos().any((x) => x.toLowerCase() == nome.toLowerCase())) return aviso(context, tr('Já há um modelo com esse nome.'));
    if (!m.novoModelo(id, nome)) return;
    Sons.tocar(Som.encaixar);
    return aviso(context, tr('Modelo guardado. Está no botão +, em Meus modelos.'));
  }
  if (r == 'igual') {
    if (m.comoOModelo(id, de!)) Sons.tocar(Som.encaixar);
    return;
  }
  if (!m.atualizarModelo(id, de!, todos: r == 'todos') || !context.mounted) return;
  Sons.tocar(Som.encaixar);
  aviso(context, r == 'todos' ? tr('Modelo e cópias atualizados. Desfazer volta as cópias, não o modelo.') : tr('Modelo atualizado.'));
}

class LinhaMenuSimples extends StatelessWidget {
  const LinhaMenuSimples(this.icone, this.nome, this.texto, this.aoTocar, {super.key, this.escolhido = false});
  final String icone, nome;
  final String? texto;
  final VoidCallback aoTocar;
  final bool escolhido;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Semantics(selected: escolhido, child: Linha(nome, texto: texto, aoTocar: aoTocar, escolhida: escolhido, inicio: Icone(icone, tamanho: 21, cor: escolhido ? Cores.menta : Cx.fraco))),
      );
}

/// Dos desenhos da pessoa ou da galeria do aparelho.
class DuasImagens extends StatelessWidget {
  const DuasImagens(this.f, {super.key});
  final void Function(Future<ImagemEscolhida?> Function(BuildContext)) f;

  @override
  Widget build(BuildContext context) => LinhaLivre(Row(children: [
        Expanded(child: Valor(tr('Meus desenhos'), icone: Ic.lapis, expandido: true, () => f(deDesenho))),
        const SizedBox(width: 8),
        Expanded(child: Valor(tr('Galeria'), icone: Ic.imagem, expandido: true, () => f(daGaleria))),
      ]));
}

/// Quadrados iguais, lado a lado.
class Grelha extends StatelessWidget {
  const Grelha(this.colunas, this.filhos, {super.key});
  final int colunas;
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final w = (c.maxWidth - 4 * (colunas - 1)) / colunas - 0.01;
        return Wrap(spacing: 4, runSpacing: 4, children: [for (final f in filhos) SizedBox(width: w, child: f)]);
      });
}

/// Um desenho numa caixa, com o nome por baixo.
class Azulejo extends StatelessWidget {
  const Azulejo(this.nome, this.desenho, this.aoTocar, {super.key, this.quantos = 1, this.escolhido = false});
  final String nome;
  final Widget desenho;
  final VoidCallback aoTocar;
  final int quantos;
  final bool escolhido;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: escolhido,
        child: Toque(
          aoTocar: aoTocar,
          raio: 7,
          child: Container(
            padding: const EdgeInsets.fromLTRB(5, 5, 5, 8),
            decoration: BoxDecoration(color: Cx.linha, borderRadius: BorderRadius.circular(7), border: Border.all(width: 2, color: escolhido ? Cores.menta : Cx.linha)),
            child: Column(children: [
              Container(
                height: 62,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: Cx.chao, borderRadius: BorderRadius.circular(5)),
                child: Stack(children: [
                  Positioned.fill(child: desenho),
                  if (quantos > 1) Positioned(right: 3, top: 3, child: Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: const Color(0xCC17181B), borderRadius: BorderRadius.circular(6)), child: Text('×$quantos', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Cx.texto)))),
                ]),
              ),
              const SizedBox(height: 6),
              Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Cx.texto)),
            ]),
          ),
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
/// Os iguais (o mesmo nome) juntam-se num so, com quantos ha. Tocar outra vez passa ao seguinte.
Future<int?> folhaObjetos(BuildContext context, Mesa m) => folhaEd<int>(context, tr('Objetos'), (d) => _Objetos(m));

class _Objetos extends StatefulWidget {
  const _Objetos(this.m);
  final Mesa m;

  @override
  State<_Objetos> createState() => _ObjetosState();
}

class _ObjetosState extends State<_Objetos> {
  String _busca = '';
  Mesa get m => widget.m;

  int _grupo(int id) {
    final c = m.comps[id] ?? const {}, b = c['Body'];
    if (c.containsKey('Texto') || c.containsKey('Luz') && b == null) return 3;
    if (c.containsKey('Controller') || c.containsKey('IA') || m.nomeDe(id) == 'jogador') return 0;
    if (c.containsKey('Coletavel') || b is Map && b['sensor'] == true) return 1;
    return 2;
  }

  @override
  Widget build(BuildContext context) {
    if (m.quadro.n == 0) return Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(tr('Ainda não há objetos nesta cena.'), textAlign: TextAlign.center, style: apagado));
    final t = _busca.trim().toLowerCase();
    final grupos = List.generate(4, (_) => <String, List<int>>{});
    // Os de cima no mapa aparecem primeiro.
    for (var i = m.quadro.n - 1; i >= 0; i--) {
      final id = m.quadro.id(i), n = m.nomeDe(id);
      if (n.toLowerCase().contains(t)) (grupos[_grupo(id)][n] ??= []).add(id);
    }
    const nomes = [(Ch.comando, Cx.verde, 'Personagens'), (Ch.estrela, Cx.ocre, 'Itens'), (Ch.cubo, Cx.barro, 'Cenário'), (Ch.raio, Cx.anil, 'Texto e luz')];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (m.quadro.n > 8) ...[Procura(tr('Procurar'), (x) => setState(() => _busca = x)), const SizedBox(height: 13)],
      for (final (g, (ic, cor, n)) in nomes.indexed)
        if (grupos[g].isNotEmpty)
          Secao(ic, cor, tr(n), resumo: '${grupos[g].values.fold(0, (a, l) => a + l.length)}', [
            Grelha(3, [
              for (final e in grupos[g].entries)
                Azulejo(
                  e.key,
                  MiniObjeto(m, e.value.first),
                  () => Navigator.pop(context, e.value[(e.value.indexOf(m.sel ?? -1) + 1) % e.value.length]),
                  quantos: e.value.length,
                  escolhido: e.value.contains(m.sel),
                ),
            ]),
          ]),
      if (grupos.every((g) => g.isEmpty)) Padding(padding: const EdgeInsets.symmetric(vertical: 18), child: Text(tr('Nenhum objeto com esse nome.'), textAlign: TextAlign.center, style: apagado)),
    ]);
  }
}

/// O objeto em pequeno, como se ve no mapa.
class MiniObjeto extends StatelessWidget {
  const MiniObjeto(this.m, this.id, {super.key});
  final Mesa m;
  final int id;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.infinite, painter: _PintaMini(m, id));
}

class _PintaMini extends CustomPainter {
  _PintaMini(this.m, this.id) : super(repaint: m);
  final Mesa m;
  final int id;

  @override
  void paint(Canvas c, Size s) {
    final i = m.indice(id);
    if (i == null) return;
    final comps = m.comps[id] ?? const {}, sp = m.sprites[id] ?? m.decor[id], img = sp == null ? null : m.imagens[sp.arquivo], meio = s.center(Offset.zero);
    Rect caber(double w, double h) {
      final x = (s.width - 10) / w, y = (s.height - 10) / h, z = x < y ? x : y;
      return Rect.fromCenter(center: meio, width: w * z, height: h * z);
    }

    if (img != null) {
      final (w, h) = sp!.quadro ?? (img.width, img.height);
      c
        ..save()
        ..translate(meio.dx, meio.dy)
        ..scale(sp.flipX ? -1 : 1, sp.flipY ? -1 : 1)
        ..translate(-meio.dx, -meio.dy)
        ..drawImageRect(img, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), caber(w.toDouble(), h.toDouble()), Paint()..filterQuality = w <= 64 ? FilterQuality.none : FilterQuality.medium)
        ..restore();
    } else if (comps.containsKey('Texto') || comps.containsKey('Luz')) {
      _Pronto(comps.containsKey('Texto') ? 'texto' : 'luz').paint(c, s);
    } else if (comps.containsKey('Tiles')) {
      for (var n = 0; n < 9; n++) {
        c.drawRect(Rect.fromLTWH(meio.dx - 20 + n % 3 * 14, meio.dy - 20 + n ~/ 3 * 14, 12, 12), Paint()..color = Cx.fraco);
      }
    } else {
      // Um chao comprido corta-se: importa a cor, nao a largura toda.
      final q = m.quadro, a = comps['Aparencia'], p = Paint()..color = Color.fromARGB(255, q.r(i), q.g(i), q.b(i));
      final w = q.w(i).clamp(1, 1 << 30).toDouble(), h = q.h(i).clamp(1, 1 << 30).toDouble(), r = caber(w > h * 4 ? h * 4 : w, h > w * 2 ? w * 2 : h);
      a is Map && '${a['imagem'] ?? ''}'.contains('circulo') ? c.drawOval(r, p) : c.drawRect(r, p);
    }
  }

  @override
  bool shouldRepaint(_PintaMini o) => o.id != id;
}

// ------------------------------------------------------------ cena
Future<void> folhaCena(BuildContext context, Mesa m) => folhaEd<void>(context, m.cena, (_) => _Cena(m));

class _Cena extends StatelessWidget {
  const _Cena(this.m);
  final Mesa m;

  Future<void> _imagem(BuildContext context, Future<ImagemEscolhida?> Function(BuildContext) de) async {
    final i = await de(context);
    if (i != null) await m.porImagemDoFundo(i.png);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          final g = m.estado['gravidade'], gy = g is Map && g['y'] is num ? (g['y'] as num).toDouble() : 0.0;
          final lados = m.plataforma, s = m.mapa, imagem = m.imagemDoFundo;
          final maxW = s.width > Mesa.mapaMax.width ? s.width : Mesa.mapaMax.width, maxH = s.height > Mesa.mapaMax.height ? s.height : Mesa.mapaMax.height;
          final telas = {1: tr('1 tela'), 2: tr('{0} telas', [2]), 5: tr('{0} telas', [5])};
          final blocos = m.estado['scripts'] is List && (m.estado['scripts'] as List).isNotEmpty;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Secao(Ch.comando, Cx.verde, tr('Como se joga'), resumo: tr(lados ? 'Plataforma' : 'RPG'), [
              Escolhas({false: tr('RPG'), true: tr('Plataforma')}, lados, (v) {
                if (!m.comoSeJoga(v)) aviso(context, tr('O jogador já tem blocos seus: junte a ele os de andar e pular.'));
              }),
              Linha(tr(lados ? 'De lado, com queda e pulo' : 'Visto de cima, anda para todos os lados'), fim: Duvida(tr('Como se joga'), tr('Só nesta cena. O jogador muda junto.'), abre: folhaEd<void>)),
              if (lados) Linha(tr('Gravidade'), fim: Numero(gy, nome: tr('Gravidade'), (v) => m.mudarEstado('gravidade', {'x': 0, 'y': v}), min: 0, max: 5000)),
            ]),
            Secao(Ch.cubo, Cx.barro, tr('Tamanho do mapa'), [
              Escolhas(telas, telas.keys.where((n) => s.width.round() == (m.telaW * n).round()).firstOrNull, (n) => m.tamanhoDoMapa(Size(m.telaW * n, s.height))),
              Linha(tr('Medidas'),
                  texto: tr('máx. {0} × {1}', [maxW.round(), maxH.round()]),
                  largo: true,
                  fim: Row(mainAxisSize: MainAxisSize.min, children: [
                    Numero(s.width, nome: tr('Largura'), letra: 'L', (v) => m.tamanhoDoMapa(Size(v, s.height)), min: m.telaW, max: maxW),
                    const SizedBox(width: 7),
                    Numero(s.height, nome: tr('Altura'), letra: 'A', (v) => m.tamanhoDoMapa(Size(s.width, v)), min: m.telaH, max: maxH),
                  ])),
              LinhaSim(tr('A câmera segue o jogador'), m.cameraSegue, m.seguirJogador),
            ]),
            Secao(Ch.fundo, Cx.agua, tr('Fundo'), [
              LinhaLivre(FilaDeCores(m.corDoFundo, m.porCorDoFundo, cores: _coresDeFundo)),
              DuasImagens((f) => _imagem(context, f)),
              if (imagem != null) Linha(tr('Tirar a imagem do fundo'), aoTocar: () => m.porImagemDoFundo(null), fim: Icone(Ic.lixo, tamanho: 20, cor: Cores.erro)),
              LinhaSim(tr('Cena escura'), m.estado['luz'] is Map, (v) => m.mudarEstado('luz', v ? {'escuro': 0.85} : null), texto: tr('Só se vê onde há luz')),
            ]),
            Linha(tr('Sons do jogo'), texto: m.sons.isEmpty ? tr('Moeda, pulo, explosão… ou os seus') : m.sons.keys.join(', '), inicio: const IconeCheio(Ch.som, cor: Cx.rosa), fim: const Icone(Ic.seta, tamanho: 18, cor: Cx.fraco), aoTocar: () => folhaSons(context, m)),
            const SizedBox(height: 7),
            Linha(tr('Blocos da cena'), texto: tr(blocos ? 'Já tem blocos: ver e mudar' : 'Quando ela começa, acaba e mais'), inicio: const IconeCheio(Ch.blocos, cor: Cx.anil), fim: const Icone(Ic.seta, tamanho: 18, cor: Cx.fraco), aoTocar: () => abrirBlocos(context, m, null)),
          ]);
        },
      );
}

const _coresDeFundo = [0x70ACD6, 0xA9D8F5, 0xF6C9A8, 0xC95B6B, 0x5B3F78, 0x16213F, 0x0B0F1A, 0x568054, 0x2F5E38, 0xD8B56A, 0x8A6A4A, 0x5C6276, 0x2B2D31, 0xE3E8EF, 0xE58BC0, 0x2F7F86];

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
  Mesa get m => widget.m;
  int get id => m.sel!;

  static double _n(Object? x, [double d = 0]) => x is num ? x.toDouble() : d;

  Future<void> _trocar(Future<ImagemEscolhida?> Function(BuildContext) de) async {
    final x = id, i = await de(context);
    if (i != null && mounted) m.porImagem(i.png, id: x, lado: i.lado);
  }

  Future<void> _nome() async {
    final x = id, c = TextEditingController(text: m.nomeDe(x));
    final n = await folhaEd<String>(context, tr('Nome do objeto'), (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(controller: c, autofocus: true, maxLength: 40, onSubmitted: (t) => Navigator.pop(d, t)),
          const SizedBox(height: 8),
          Botao(tr('Guardar'), aoTocar: () => Navigator.pop(d, c.text)),
        ]));
    if (n != null && n.trim().isNotEmpty) m.fazer(() => m.ed.nome(x, n.trim()));
  }

  Widget _dois(Widget a, Widget b) => Row(mainAxisSize: MainAxisSize.min, children: [a, const SizedBox(width: 7), b]);

  Widget _lugar() {
    final p = m.ed.propriedades(id), r = m.caixa(id)!, sp = m.sprites[id], rot = _n(m.comp(id, 'Aparencia')?['rot']);
    void mover(double x, double y) => m.fazer(() => m.ed.mover(id, x, y));
    return Secao(Ch.lugar, Cx.azul, tr('Lugar e tamanho'), [
      Linha(tr('Posição'), largo: true, fim: _dois(Numero(p.x, nome: 'X', letra: 'x', (v) => mover(v, p.y)), Numero(p.y, nome: 'Y', letra: 'y', (v) => mover(p.x, v)))),
      if (sp != null)
        Linha(tr('Tamanho'), fim: Numero(sp.escala * 100, nome: tr('Tamanho (%)'), unidade: '%', (v) => m.escala(id, v / 100), min: 5, max: 6000, largura: 100))
      else
        Linha(tr('Tamanho'),
            largo: true,
            fim: _dois(Numero(r.width, nome: tr('Largura'), letra: 'L', (v) => m.tamanho(id, v.round(), r.height.round()), min: 1, max: 4096), Numero(r.height, nome: tr('Altura'), letra: 'A', (v) => m.tamanho(id, r.width.round(), v.round()), min: 1, max: 4096))),
      Linha(tr('Girar'), fim: Numero(rot, nome: tr('Girar'), unidade: '°', (v) => m.mudar(id, 'Aparencia', {'rot': v == 0 ? null : v}))),
    ]);
  }

  Widget _aparencia() {
    final sp = m.sprites[id], p = m.ed.propriedades(id), texto = m.comp(id, 'Texto'), luz = m.comp(id, 'Luz'), ap = m.comp(id, 'Aparencia');
    return Secao(Ch.paleta, Cx.roxo, tr('Aparência'), [
      if (texto != null) ...[
        LinhaLivre(_Escrito('${texto['texto'] ?? ''}', (t) => m.mudar(id, 'Texto', {'texto': t}))),
        Linha(tr('Tamanho da letra'), fim: Numero(_n(texto['tamanho'], 16), nome: tr('Tamanho da letra'), (v) => m.mudar(id, 'Texto', {'tamanho': v}), min: 6, max: 200)),
        LinhaLivre(FilaDeCores(texto['cor'] as List? ?? const [255, 255, 255], (c) => m.mudar(id, 'Texto', {'cor': c}))),
      ] else if (luz != null && _n(ap?['alfa'], 1) == 0) ...[
        Linha(tr('Alcance da luz'), fim: Numero(_n(luz['raio'], 150), nome: tr('Alcance da luz'), (v) => m.mudar(id, 'Luz', {'raio': v}), min: 10, max: 2000)),
        LinhaLivre(FilaDeCores(luz['cor'] as List?, (c) => m.mudar(id, 'Luz', {'cor': c}))),
      ] else ...[
        DuasImagens(_trocar),
        if (sp == null)
          LinhaLivre(FilaDeCores([p.r, p.g, p.b], (c) => m.fazer(() => m.ed.cor(id, c[0], c[1], c[2]))))
        else ...[
          LinhaSim(tr('Virar para o outro lado'), sp.flipX, (v) => m.fazer(() => m.ed.spriteFlip(id, v, sp.flipY))),
          Linha(tr('Tirar a imagem'), aoTocar: () => m.fazer(() => m.ed.spriteRemover(id)), fim: Icone(Ic.lixo, tamanho: 20, cor: Cores.erro)),
        ],
        LinhaSim(tr('Contorno'), m.comp(id, 'Contorno') != null, (v) => m.fazer(() => m.definir(id, 'Contorno', v ? {'grossura': 2, 'cor': [0, 0, 0]} : null))),
      ],
    ]);
  }

  Widget _faz() {
    final c = m.comp(id, 'Controller'), ia = m.comp(id, 'IA'), col = m.comp(id, 'Coletavel'), n = [c, ia, col].nonNulls.length;
    void ligar(String n, Map<String, dynamic>? v) => m.fazer(() {
          m.definir(id, n, v);
          if (v != null && n != 'Coletavel') m.ed.velocidade(id, 0, 0);
          if (v != null && n != 'Coletavel' && m.comp(id, 'Body') == null) m.definir(id, 'Body', {'w': m.caixa(id)!.width, 'h': m.caixa(id)!.height, 'massa': 1});
        });
    return Secao(Ch.raio, Cx.laranja, tr('O que faz'), aberta: false, resumo: n == 0 ? tr('Nada') : (n == 1 ? tr('1 ligado') : tr('{0} ligados', [n])), [
      LinhaSim(tr('Anda com o joystick'), c != null, (v) => ligar('Controller', v ? {'aceleracao': 3600, 'velMax': 280} : null), texto: tr('No PC, com as setas')),
      if (c != null) Linha(tr('Velocidade'), fim: Numero(_n(c['velMax'], 280), nome: tr('Velocidade'), (v) => m.mudar(id, 'Controller', {'velMax': v}), min: 10, max: 2000)),
      LinhaSim(tr('Persegue o jogador'), ia != null, (v) => ligar('IA', v ? {'modo': 'perseguir', 'alvo': 'jogador', 'velocidade': 60} : null)),
      if (ia != null) Linha(tr('Velocidade'), fim: Numero(_n(ia['velocidade'], 60), nome: tr('Velocidade'), (v) => m.mudar(id, 'IA', {'velocidade': v}), min: 1, max: 2000)),
      LinhaSim(tr('Some quando o jogador toca'), col != null, (v) => ligar('Coletavel', v ? {'modo': ['tocar']} : null), texto: tr('Para moedas e itens')),
    ]);
  }

  Widget _corpo() {
    final b = m.comp(id, 'Body'), r = m.caixa(id)!, parado = _n(b?['massa']) == 0;
    return Secao(Ch.cubo, Cx.barro, tr('Corpo'), aberta: false, resumo: tr(b == null ? 'Não tem' : (b['sensor'] == true ? 'Deixa passar' : (parado ? 'Fica parado' : 'Mexe-se'))), [
      LinhaSim(tr('Tem corpo'), b != null, (v) => m.fazer(() => m.definir(id, 'Body', v ? {'w': r.width, 'h': r.height, 'massa': 0} : null)), texto: tr('Bate nos outros objetos')),
      if (b != null) ...[
        LinhaSim(tr('Fica parado'), parado, (v) => m.mudar(id, 'Body', {'massa': v ? 0 : 1}), texto: tr('Como o chão e as paredes')),
        LinhaSim(tr('Deixa passar'), b['sensor'] == true, (v) => m.mudar(id, 'Body', {'sensor': v ? true : null}), texto: tr('Só sente quem encosta, como uma moeda')),
        if (!corpoIgualAoDesenho(b, r.width, r.height, aparencia: m.comp(id, 'Aparencia'), temSprite: m.sprites.containsKey(id)))
          Linha(
            tr('Ajustar ao desenho'),
            texto: tr('O corpo é de outro tamanho'),
            aoTocar: () => m.fazer(() => m.definir(id, 'Body', corpoDoDesenho(b, r.width, r.height, aparencia: m.comp(id, 'Aparencia'), temSprite: m.sprites.containsKey(id)))),
            fim: const Icone(Ic.formas, tamanho: 20, cor: Cx.fraco),
          ),
      ],
    ]);
  }

  /// O desenho, o nome e a porta para os blocos. Num painel estreito fica so o essencial.
  Widget _cabeca() => LayoutBuilder(builder: (context, c) {
        final cheio = c.maxWidth > 330;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 6, 10),
          child: Row(children: [
            if (cheio) ...[Container(width: 48, height: 48, clipBehavior: Clip.antiAlias, decoration: BoxDecoration(color: Cx.chao, borderRadius: BorderRadius.circular(7)), child: MiniObjeto(m, id)), const SizedBox(width: 8)],
            Expanded(
              child: Toque(
                aoTocar: _nome,
                raio: 9,
                nome: tr('Mudar o nome de {0}', [m.nomeDe(id)]),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: Cx.valor, borderRadius: BorderRadius.circular(9)),
                  child: Row(children: [Expanded(child: ExcludeSemantics(child: Text(m.nomeDe(id), maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(17)))), if (cheio) const Icone(Ic.lapis, tamanho: 16, cor: Cx.fraco)]),
                ),
              ),
            ),
            const SizedBox(width: 8),
            cheio ? Valor(tr('Blocos'), icone: Ic.blocos, () => abrirBlocos(context, m, id)) : BotaoIcone(Ic.blocos, tr('Blocos do objeto'), cor: Cores.menta, aoTocar: () => abrirBlocos(context, m, id)),
            BotaoIcone(Ic.fechar, tr('Fechar'), aoTocar: widget.aoFechar),
          ]),
        );
      });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          if (m.sel == null || m.indice(m.sel) == null) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _cabeca(),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(12, 2, 12, 16 + MediaQuery.paddingOf(context).bottom),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Linha(
                    tr('Blocos'),
                    texto: tr(m.comp(id, 'Script') != null ? 'Já tem blocos: ver e mudar' : 'Ainda sem blocos: o que ele faz no jogo'),
                    inicio: const IconeCheio(Ch.blocos, cor: Cx.anil),
                    fim: const Icone(Ic.seta, tamanho: 18, cor: Cx.fraco),
                    aoTocar: () => abrirBlocos(context, m, id),
                  ),
                  const SizedBox(height: 13),
                  _lugar(),
                  _aparencia(),
                  _faz(),
                  _corpo(),
                  Linha(
                    tr('Modelo'),
                    texto: m.modeloDe(id) == null ? tr('Guardar para usar outra vez') : tr('Veio de {0}', [m.modeloDe(id)!]),
                    inicio: const IconeCheio(Ch.estrela, cor: Cx.agua),
                    fim: const Icone(Ic.seta, tamanho: 18, cor: Cx.fraco),
                    aoTocar: () => folhaModelo(context, m, id),
                  ),
                ]),
              ),
            ),
          ]);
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
