import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'desenho.dart';
import 'desenho_nucleo.dart';
import 'desenhos.dart';
import 'icones.dart';
import 'lingua.dart';
import 'novo_post.dart';
import 'publicar.dart';
import 'pecas.dart';
import 'posts.dart';
import 'nuvem.dart';
import 'registro.dart';
import 'tema.dart';

/// A secao Criar: jogos, desenhos e posts.
class Criar extends StatefulWidget {
  const Criar({super.key});

  @override
  State<Criar> createState() => _CriarState();
}

class _CriarState extends State<Criar> {
  @override
  void initState() {
    super.initState();
    Desenhos.i.carregar();
  }

  Widget _opcao(BuildContext c, String icone, String nome, String texto, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Toque(
          aoTocar: f,
          raio: 16,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Container(width: 52, height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.mentaFundo, borderRadius: BorderRadius.circular(12)), child: Icone(icone, cor: Cores.menta)),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(nome, style: titulo(18)), Text(texto, style: apagado)])),
              Icone(Ic.seta, tamanho: 20),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context), m = largo ? 36.0 : 18.0;
    void novo() => abrir<void>(context, const NovoDesenho());
    return ListenableBuilder(
      listenable: Desenhos.i,
      builder: (context, _) {
        final l = Desenhos.i.lista;
        return ListView(padding: EdgeInsets.fromLTRB(m, (largo ? 24 : 8) + MediaQuery.paddingOf(context).top, m, 40), children: [
          Row(children: [
            Expanded(child: Semantics(header: true, child: Text(tr('Criar'), style: titulo(largo ? 32 : 25)))),
            if (largo) ...[
              Botao(tr('Os seus jogos'), icone: Ic.controle, principal: false, altura: 48, aoTocar: () => meusJogos(context)),
              const SizedBox(width: 12),
              Botao(tr('Novo post'), icone: Ic.comentar, principal: false, altura: 48, aoTocar: () => novoPost(context)),
              const SizedBox(width: 12),
              Botao(tr('Novo desenho'), icone: Ic.lapis, altura: 48, aoTocar: novo),
            ],
          ]),
          const SizedBox(height: 16),
          if (!largo) ...[
            _opcao(context, Ic.controle, tr('Jogos'), tr('Publicar e cuidar dos seus jogos'), () => meusJogos(context)),
            _opcao(context, Ic.lapis, tr('Desenho'), tr('Personagens, objetos e fundos'), novo),
            _opcao(context, Ic.comentar, tr('Post'), tr('Mostre o que está fazendo'), () => novoPost(context)),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 44,
            child: Row(children: [
              Expanded(child: Text(tr('Seus desenhos'), style: titulo(largo ? 22 : 20))),
              if (l.length > (largo ? 12 : 6)) TextButton(onPressed: () => abrir<void>(context, const MeusDesenhos()), child: Text(tr('Ver tudo'))),
            ]),
          ),
          const SizedBox(height: 6),
          if (Desenhos.i.carregou && l.isEmpty)
            Vazio(titulo_: tr('Ainda não há desenhos'), texto: tr('Comece por um item pequeno, de 16 × 16.'), acao: largo ? tr('Novo desenho') : null, aoTocar: novo)
          else
            GradeDesenhos(l.take(largo ? 12 : 6).toList(), aoTocar: (d) => abrirDesenho(context, d)),
        ]);
      },
    );
  }
}

Future<void> abrirDesenho(BuildContext c, Desenho d) async {
  try {
    final doc = await Desenhos.i.abrir(d.id);
    if (c.mounted) await abrir<void>(c, EditorDesenho(doc, d.id));
  } catch (e) {
    Registro.erro('Abrir desenho: $e');
    if (c.mounted) aviso(c, tr('Não deu para abrir este desenho.'));
  }
}

/// A imagem de um desenho, com pixels nitidos, sobre o quadriculado claro.
class QuadroDesenho extends StatelessWidget {
  const QuadroDesenho(this.d, {super.key});
  final Desenho d;

  @override
  Widget build(BuildContext context) {
    final img = Desenhos.i.miniatura(d.id);
    final cheio = d.tipo == 'Fundos';
    return Container(
      color: const Color(0xFFE3E8EF),
      padding: cheio ? EdgeInsets.zero : const EdgeInsets.all(12),
      child: img == null ? null : RawImage(image: img, fit: cheio ? BoxFit.cover : BoxFit.contain, filterQuality: d.suave ? FilterQuality.medium : FilterQuality.none, width: double.infinity, height: double.infinity),
    );
  }
}

class GradeDesenhos extends StatelessWidget {
  const GradeDesenhos(this.l, {super.key, required this.aoTocar});
  final List<Desenho> l;
  final void Function(Desenho) aoTocar;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final n = (c.maxWidth / 200).round().clamp(2, 7), w = (c.maxWidth - 14 * (n - 1)) / n - 0.01;
        return Wrap(spacing: 14, runSpacing: 16, children: [
          for (final (i, d) in l.indexed)
            SizedBox(
              key: ValueKey(d.id),
              width: w,
              child: Entra(
                ordem: i,
                child: Toque(
                  aoTocar: () => aoTocar(d),
                  sobe: true,
                  raio: 16,
                  nome: tr('Desenho {0}', [d.nome]),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(height: w * 0.76, width: w, child: QuadroDesenho(d))),
                    const SizedBox(height: 8),
                    Text(d.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
                    Text(tr('{0} × {1}, {2}', [d.l, d.a, haQuanto(d.quando)]), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
                  ]),
                ),
              ),
            ),
        ]);
      });
}

/// Todos os desenhos, por tipo. Com [escolher], devolve o que for tocado.
class MeusDesenhos extends StatefulWidget {
  const MeusDesenhos({super.key, this.escolher = false});
  final bool escolher;

  @override
  State<MeusDesenhos> createState() => _MeusDesenhosState();
}

class _MeusDesenhosState extends State<MeusDesenhos> {
  int _aba = 0;

  @override
  void initState() {
    super.initState();
    Desenhos.i.carregar();
  }

  @override
  Widget build(BuildContext context) => Pagina(
        nome: widget.escolher ? tr('Escolher desenho') : tr('Meus desenhos'),
        largura: 1000,
        acao: widget.escolher ? null : Botao(tr('Novo'), icone: Ic.mais, altura: 42, aoTocar: () => abrir<void>(context, const NovoDesenho())),
        child: Column(children: [
          SizedBox(width: double.infinity, child: Abas([tr('Todos'), ...Desenhos.tipos], _aba, (n) => setState(() => _aba = n))),
          Expanded(
            child: ListenableBuilder(
              listenable: Desenhos.i,
              builder: (context, _) {
                final l = Desenhos.i.lista.where((d) => _aba == 0 || d.tipo == Desenhos.tipos[_aba - 1]).toList();
                if (l.isEmpty) return Vazio(titulo_: tr('Nada por aqui'), texto: tr('Os desenhos que você fizer aparecem nesta lista.'));
                return SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 18, 18, 40), child: GradeDesenhos(l, aoTocar: (d) => widget.escolher ? Navigator.of(context).pop(d) : abrirDesenho(context, d)));
              },
            ),
          ),
        ]),
      );
}

/// Nome, tamanho e por onde comecar.
class NovoDesenho extends StatefulWidget {
  const NovoDesenho({super.key});

  @override
  State<NovoDesenho> createState() => _NovoDesenhoState();
}

class _NovoDesenhoState extends State<NovoDesenho> {
  static const _dePixel = [(16, 16, 'Item', 'Objetos'), (24, 24, 'Personagem', 'Personagens'), (32, 32, 'Personagem', 'Personagens'), (64, 64, 'Chefe', 'Personagens'), (128, 72, 'Fundo', 'Fundos')];
  static const _normais = [(256, 256, 'Item', 'Objetos'), (512, 512, 'Personagem', 'Personagens'), (1024, 1024, 'Quadrado', 'Objetos'), (1280, 720, 'Fundo', 'Fundos'), (720, 1280, 'Em pé', 'Fundos')];
  bool _suave = false;
  List<(int, int, String, String)> get _tamanhos => _suave ? _normais : _dePixel;
  int get _maximo => Documento.maximoDe(_suave);
  final _nome = TextEditingController(), _l = TextEditingController(text: '48'), _a = TextEditingController(text: '48');
  int _t = 1;
  bool _ocupado = false;

  @override
  void dispose() {
    _nome.dispose();
    _l.dispose();
    _a.dispose();
    super.dispose();
  }

  (int, int, String)? get _medida {
    if (_t < _tamanhos.length) {
      final (l, a, _, tipo) = _tamanhos[_t];
      return (l, a, tipo);
    }
    final l = int.tryParse(_l.text) ?? 0, a = int.tryParse(_a.text) ?? 0;
    if (l < 1 || a < 1 || l > _maximo || a > _maximo) return null;
    return (l, a, 'Objetos'); // o tipo e um dado: traduz-se ao mostrar
  }

  Future<void> _comecar(Future<Uint8List?> Function()? imagem) async {
    final m = _medida;
    if (m == null) return aviso(context, tr('O tamanho vai de 1 a {0}.', [_maximo]));
    setState(() => _ocupado = true);
    try {
      final (l, a, tipo) = m;
      final b = imagem == null ? null : await imagem();
      if (imagem != null && b == null) return;
      final px = b == null ? null : await pixelsDe(b, l, a);
      final n = _nome.text.trim();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => EditorDesenho(Documento(n.isEmpty ? tr('Sem nome') : n, l, a, imagem: px, tipo: tipo, suave: _suave), Desenhos.novoId(), mudou: px != null)));
    } catch (e) {
      Registro.erro('Imagem para desenho: $e');
      if (mounted) aviso(context, tr('Não deu para abrir essa imagem.'));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _copia() async {
    final d = await abrir<Desenho>(context, const MeusDesenhos(escolher: true));
    if (d == null || !mounted) return;
    try {
      final doc = await Desenhos.i.abrir(d.id);
      final n = _nome.text.trim();
      doc.nome = n.isEmpty ? '${d.nome} 2' : n;
      if (mounted) await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => EditorDesenho(doc, Desenhos.novoId(), mudou: true)));
    } catch (e) {
      Registro.erro('Copiar desenho: $e');
      if (mounted) aviso(context, tr('Não deu para copiar este desenho.'));
    }
  }

  Widget _tamanho(int i, String nome, String texto) => Semantics(
        selected: _t == i,
        child: Toque(
          aoTocar: () => setState(() => _t = i),
          raio: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14), border: Border.all(width: 3, color: _t == i ? Cores.menta : Colors.transparent)),
            child: Column(children: [Text(nome, maxLines: 1, style: titulo(17)), Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))]),
          ),
        ),
      );

  Widget _tipo(bool suave, String nome, String texto) => Semantics(
        selected: _suave == suave,
        child: Toque(
          aoTocar: () => setState(() {
            if (_suave != suave) _l.text = _a.text = suave ? '800' : '48';
            _suave = suave;
          }),
          raio: 14,
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14), border: Border.all(width: 3, color: _suave == suave ? Cores.menta : Colors.transparent)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(height: 40, width: double.infinity, child: CustomPaint(painter: _Amostra(suave, Cores.menta))),
              const SizedBox(height: 10),
              Text(nome, style: titulo(17)),
              Text(texto, style: TextStyle(fontSize: 14, color: Cores.texto2)),
            ]),
          ),
        ),
      );

  Widget _inicio(String icone, String nome, VoidCallback f) => Toque(
        aoTocar: _ocupado ? null : f,
        child: SizedBox(
          height: 56,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [Icone(icone), const SizedBox(width: 14), Expanded(child: Text(nome, style: const TextStyle(fontWeight: FontWeight.w700))), Icone(Ic.seta, tamanho: 20, cor: Cores.texto2)])),
        ),
      );

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Novo desenho'),
        largura: 560,
        rodape: Padding(padding: const EdgeInsets.fromLTRB(18, 10, 18, 16), child: SizedBox(width: double.infinity, child: Botao(tr('Começar a desenhar'), altura: 54, ocupado: _ocupado, aoTocar: () => _comecar(null)))),
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 20), children: [
          Text(tr('Nome'), style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          TextField(controller: _nome, maxLength: 40, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: tr('Pode mudar depois'), counterText: '')),
          const SizedBox(height: 22),
          Text(tr('Tipo de desenho'), style: titulo(18)),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _tipo(false, 'Pixel', tr('Quadradinhos nítidos, para jogos em pixel art'))),
              const SizedBox(width: 10),
              Expanded(child: _tipo(true, tr('Normal'), tr('Traço liso, com pincel macio e imagem grande'))),
            ]),
          ),
          const SizedBox(height: 22),
          Text(tr('Tamanho'), style: titulo(18)),
          const SizedBox(height: 10),
          for (final linha in const [[0, 1, 2], [3, 4, 5]])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                for (final i in linha) ...[
                  if (i % 3 > 0) const SizedBox(width: 10),
                  Expanded(child: i < 5 ? _tamanho(i, '${_tamanhos[i].$1} × ${_tamanhos[i].$2}', tr(_tamanhos[i].$3)) : _tamanho(5, tr('Outro'), tr('Até {0}', [_maximo]))),
                ],
              ]),
            ),
          if (_t == 5)
            Row(children: [
              for (final (i, (n, c)) in [(tr('Largura'), _l), (tr('Altura'), _a)].indexed) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: TextField(controller: c, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: n))),
              ],
            ]),
          const SizedBox(height: 18),
          Text(tr('Ou comece com'), style: titulo(18)),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              _inicio(Ic.imagem, tr('Imagem do aparelho'), () => _comecar(() async => (await ImagePicker().pickImage(source: ImageSource.gallery))?.readAsBytes())),
              if (Desenhos.i.lista.isNotEmpty) _inicio(Ic.copiar, tr('Cópia de um desenho meu'), _copia),
            ]),
          ),
          const SizedBox(height: 10),
          Text(tr('A imagem é reduzida para caber no tamanho escolhido.'), style: TextStyle(fontSize: 14, color: Cores.texto2)),
        ]),
      );
}

/// O mesmo risco nos dois tipos: aos quadradinhos e liso.
class _Amostra extends CustomPainter {
  _Amostra(this.suave, this.cor);
  final bool suave;
  final Color cor;

  @override
  void paint(Canvas c, Size s) {
    double y(double x) => s.height / 2 - 12 * sin(x / s.width * 2 * pi);
    if (suave) {
      final p = Path()..moveTo(5, y(5));
      for (var x = 6.0; x < s.width - 5; x++) {
        p.lineTo(x, y(x));
      }
      c.drawPath(p, Paint()..color = cor..style = PaintingStyle.stroke..strokeWidth = 8..strokeCap = StrokeCap.round);
      return;
    }
    const q = 7.0;
    for (var x = 0; (x + 1) * q <= s.width; x++) {
      final l = (y((x + 0.5) * q) / q).floor();
      c.drawRect(Rect.fromLTWH(x * q, l * q, q, q), Paint()..color = cor..isAntiAlias = false);
    }
  }

  @override
  bool shouldRepaint(_Amostra o) => o.cor != cor;
}

/// O PNG para um post, aumentado sem borrar.
Future<File> arquivoParaPost(Documento d) async => File('${(await getTemporaryDirectory()).path}/desenho_${DateTime.now().millisecondsSinceEpoch}.png').writeAsBytes(await pngDe(d, vezes: d.suave ? 1 : d.vezesPara(1024)));

Future<void> publicarDesenho(BuildContext c, Documento d) async {
  final f = await arquivoParaPost(d);
  if (c.mounted) novoPost(c, arquivo: f, titulo: d.nome);
}

Future<void> usarComoFoto(BuildContext c, Documento d) async {
  final f = File('${(await getTemporaryDirectory()).path}/foto.png');
  await f.writeAsBytes(await pngDe(d, vezes: d.suave ? 1 : d.vezesPara(512)));
  if (!c.mounted) return;
  final deu = await tentar(c, () async {
    final url = await Nuvem.i.definirAvatar(f);
    Posts.i.trocouFoto(Nuvem.i.usuario!, url);
  });
  if (deu && c.mounted) aviso(c, tr('Esta é a sua foto de perfil agora.'));
}
