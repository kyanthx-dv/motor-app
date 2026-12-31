import 'package:flutter/material.dart';

import 'icones.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'paisagem.dart';
import 'pecas.dart';
import 'regras.dart';
import 'tema.dart';

/// As regras, se ainda nao aceitou as que estao em vigor. Quem nunca aceitou nenhuma acabou de criar a conta, e ve a app em tres passos.
Future<void> receberPessoa(BuildContext context) async {
  if (!await Nuvem.i.faltaAceitar()) return;
  final nova = await Nuvem.i.contaNova();
  if (!context.mounted) return;
  await abrir<void>(context, const Regras(aceitar: true), inteira: true);
  if (nova && Nuvem.i.logado && context.mounted) await abrir<void>(context, const BemVindo(), inteira: true);
}

/// O que a Veyra faz, em tres passos. So para contas novas, e pode-se pular.
class BemVindo extends StatefulWidget {
  const BemVindo({super.key, this.passo = 0});
  final int passo;

  @override
  State<BemVindo> createState() => _BemVindoState();
}

class _BemVindoState extends State<BemVindo> {
  late int _n = widget.passo;
  late final _folhas = PageController(initialPage: _n);

  @override
  void dispose() {
    _folhas.dispose();
    super.dispose();
  }

  void _seguinte() {
    if (_n == 2) return Navigator.of(context).pop();
    semMovimento(context) ? _folhas.jumpToPage(_n + 1) : _folhas.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  static Widget _quadro(Widget filho) => Container(
        width: 330,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: const Color(0xFF14161B), borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10))]),
        child: filho,
      );

  static const _branco = TextStyle(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 15);

  Widget _jogos() => _quadro(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(borderRadius: BorderRadius.circular(13), child: Image.asset('assets/banners/noite.jpg', height: 150, fit: BoxFit.cover, alignment: const Alignment(0, 0.75))),
        const SizedBox(height: 14),
        Row(children: [
          for (final (i, h) in const ['dia', 'entardecer', 'amanhecer'].indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset('assets/banners/$h.jpg', height: 66, fit: BoxFit.cover, alignment: const Alignment(0, 0.75)))),
          ],
        ]),
        const SizedBox(height: 14),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            decoration: BoxDecoration(color: const Color(0xFF6BE8BB), borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [const Icone(Ic.tocar, tamanho: 19, cor: Color(0xFF062A1E), cheio: true), const SizedBox(width: 8), Text(tr('Jogar'), style: _branco.copyWith(color: const Color(0xFF062A1E)))]),
          ),
        ),
      ]));

  Widget _blocos() {
    Widget bloco(Color c, String t, {String? valor, bool chapeu = false}) => Container(
          margin: const EdgeInsets.only(bottom: 2),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(9).copyWith(topLeft: Radius.circular(chapeu ? 18 : 9), topRight: Radius.circular(chapeu ? 18 : 9))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: Text(t, style: _branco)),
            if (valor != null) Container(margin: const EdgeInsets.only(left: 9), padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 2), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)), child: Text(valor, style: _branco.copyWith(color: const Color(0xFF14161B)))),
          ]),
        );
    return _quadro(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      bloco(const Color(0xFF4F8F5F), tr('Quando tocar na moeda'), chapeu: true),
      bloco(const Color(0xFFB9605A), tr('somar em pontos'), valor: '1'),
      bloco(const Color(0xFFA6618F), tr('tocar o som')),
      bloco(const Color(0xFF7A68B0), tr('destruir a moeda')),
      const SizedBox(height: 18),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const CustomPaint(size: Size(76, 76), painter: _PintaBoneco()),
        const SizedBox(width: 34),
        Container(width: 44, height: 44, decoration: BoxDecoration(color: const Color(0xFFF2AE3B), shape: BoxShape.circle, border: Border.all(width: 7, color: const Color(0xFFFFC857)))),
      ]),
    ]));
  }

  Widget _amigos() => _quadro(Column(children: [
        SizedBox(
          height: 92,
          child: Stack(alignment: Alignment.center, children: [
            for (final (i, u) in const ['nia', 'veyra', 'luma'].indexed) Positioned(left: 22.0 + i * 84, child: Container(padding: const EdgeInsets.all(4), decoration: const BoxDecoration(color: Color(0xFF14161B), shape: BoxShape.circle), child: Foto(u, null, tamanho: 84))),
          ]),
        ),
        const SizedBox(height: 18),
        for (final (t, meu) in [(tr('Joguei o seu jogo, ficou incrível!'), false), (tr('Obrigado! Já estou fazendo a fase 2'), true)])
          Align(
            alignment: meu ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.only(bottom: 9),
              constraints: const BoxConstraints(maxWidth: 240),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: meu ? const Color(0xFF15382D) : const Color(0xFF262A33), borderRadius: BorderRadius.circular(16)),
              child: Text(t, style: _branco.copyWith(fontWeight: FontWeight.w600)),
            ),
          ),
      ]));

  @override
  Widget build(BuildContext context) {
    final passos = [
      (_jogos(), tr('Jogue o que outras pessoas criaram'), tr('No Início estão os jogos de quem usa a Veyra. É só tocar em Jogar.')),
      (_blocos(), tr('Faça um jogo sem escrever código'), tr('Junte objetos ao mapa e encaixe blocos para dizer o que acontece.')),
      (_amigos(), tr('Mostre e faça amigos'), tr('Publique na Comunidade. Quem segue você e você segue de volta pode conversar com você.')),
    ];
    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),
      body: Stack(fit: StackFit.expand, children: [
        const ExcludeSemantics(child: Paisagem(hora: Hora.noite)),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x660B1220), Color(0xF20B1220)]))),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(children: [
                Align(alignment: Alignment.centerRight, child: TextButton(style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(72, 48)), onPressed: () => Navigator.of(context).pop(), child: Text(tr('Pular')))),
                Expanded(
                  child: PageView(controller: _folhas, onPageChanged: (n) => setState(() => _n = n), children: [
                    for (final (desenho, t, x) in passos)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          // Num celular baixo o desenho encolhe, e o texto fica inteiro.
                          Expanded(child: ExcludeSemantics(child: FittedBox(fit: BoxFit.scaleDown, child: MediaQuery.withNoTextScaling(child: Padding(padding: const EdgeInsets.all(12), child: desenho))))),
                          Text(t, style: titulo(27).copyWith(color: Colors.white)),
                          const SizedBox(height: 8),
                          Text(x, style: const TextStyle(fontSize: 16, height: 1.45, color: Color(0xFFC3CCDC))),
                          const SizedBox(height: 18),
                        ]),
                      ),
                  ]),
                ),
                Semantics(
                  label: tr('Passo {0} de {1}', [_n + 1, 3]),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 18),
                    child: Row(children: [
                      for (var i = 0; i < 3; i++) AnimatedContainer(duration: const Duration(milliseconds: 200), width: i == _n ? 30 : 13, height: 6, margin: const EdgeInsets.only(right: 7), decoration: BoxDecoration(color: i == _n ? const Color(0xFF6BE8BB) : const Color(0x55FFFFFF), borderRadius: BorderRadius.circular(3))),
                    ]),
                  ),
                ),
                Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 20), child: SizedBox(width: double.infinity, child: Botao(_n == 2 ? tr('Começar') : tr('Continuar'), sobreImagem: true, altura: 54, aoTocar: _seguinte))),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _PintaBoneco extends CustomPainter {
  const _PintaBoneco();

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 10);
    void r(double x, double y, double w, double h, int cor) => c.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = Color(cor));
    r(2, 0, 6, 2, 0xFFF2AE3B);
    r(1, 2, 8, 6, 0xFFF2AE3B);
    r(2, 8, 2, 2, 0xFFF2AE3B);
    r(6, 8, 2, 2, 0xFFF2AE3B);
    r(2.6, 3, 1.5, 2, 0xFF1B1330);
    r(6, 3, 1.5, 2, 0xFF1B1330);
  }

  @override
  bool shouldRepaint(_PintaBoneco o) => false;
}
