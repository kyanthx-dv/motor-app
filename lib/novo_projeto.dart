import 'package:flutter/material.dart';

import 'editor.dart';
import 'icones.dart';
import 'lingua.dart';
import 'nucleo/ffi.dart';
import 'nucleo/modelos_projeto.dart';
import 'pecas.dart';
import 'projetos.dart';
import 'registro.dart';
import 'regras.dart' show LinhaMenu;
import 'tema.dart';

/// Comecar um jogo no celular: de lado, de cima ou do zero.
class NovoProjeto extends StatefulWidget {
  const NovoProjeto({super.key});

  @override
  State<NovoProjeto> createState() => _NovoProjetoState();
}

class _NovoProjetoState extends State<NovoProjeto> {
  final _nome = TextEditingController();
  String _modelo = 'plataforma';
  bool _emPe = false, _ocupado = false;

  static const _ordem = ['plataforma', 'cima', 'guarda', 'vazio'];
  static const _textos = {
    'plataforma': ('De lado', 'Correr, pular e juntar moedas'),
    'cima': ('Visto de cima', 'Andar para todos os lados'),
    'guarda': ('Guarda-Noturno', 'Jogo pronto: lanterna, lobos e moedas'),
    'vazio': ('Vazio', 'Você põe tudo'),
  };

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _criar() async {
    setState(() => _ocupado = true);
    final m = modelosDeProjeto.firstWhere((m) => m.id == _modelo);
    try {
      final p = await Projetos.i.criar(_nome.text.trim().isEmpty ? tr('Meu jogo') : _nome.text, m, vertical: _emPe && m.emPe);
      if (!mounted) return;
      final nav = Navigator.of(context), c = nav.context;
      nav.pop();
      await abrirEditor(c, p);
    } catch (e) {
      Registro.erro('Criar projeto: $e');
      if (!mounted) return;
      setState(() => _ocupado = false);
      aviso(context, e is ErroEditor ? e.mensagem : tr('Não deu para criar o jogo. Veja se há espaço no aparelho.'));
    }
  }

  Widget _tela(String nome, bool emPe) {
    final sim = _emPe == emPe;
    return Expanded(
      child: Semantics(
        selected: sim,
        child: Toque(
          aoTocar: () => setState(() => _emPe = emPe),
          raio: 14,
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: sim ? Cores.mentaFundo : Cores.cartao, borderRadius: BorderRadius.circular(14), border: Border.all(width: 2, color: sim ? Cores.menta : Colors.transparent)),
            child: Row(children: [
              SizedBox(width: 34, child: Center(child: Container(width: emPe ? 18 : 32, height: emPe ? 32 : 18, decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), border: Border.all(width: 2, color: sim ? Cores.menta : Cores.texto2))))),
              const SizedBox(width: 11),
              Expanded(child: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Novo jogo'),
        largura: 620,
        rodape: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(18, 8, 18, 16), child: SizedBox(width: double.infinity, child: Botao(tr('Criar'), ocupado: _ocupado, altura: 54, aoTocar: _criar)))),
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 24), children: [
          TextField(controller: _nome, maxLength: 40, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: tr('Nome do jogo'), counterText: '')),
          const SizedBox(height: 22),
          Text(tr('Como começa'), style: titulo(19)),
          const SizedBox(height: 10),
          for (final id in _ordem)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(
                selected: _modelo == id,
                child: Toque(
                  aoTocar: () => setState(() => _modelo = id),
                  raio: 16,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: _modelo == id ? Cores.mentaFundo : Cores.cartao, borderRadius: BorderRadius.circular(16), border: Border.all(width: 2, color: _modelo == id ? Cores.menta : Colors.transparent)),
                    child: Row(children: [
                      ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 92, height: 56, child: CustomPaint(painter: _Amostra(id)))),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr(_textos[id]!.$1), style: titulo(17)), Text(tr(_textos[id]!.$2), style: apagado)])),
                    ]),
                  ),
                ),
              ),
            ),
          if (modelosDeProjeto.firstWhere((m) => m.id == _modelo).emPe) ...[
            const SizedBox(height: 14),
            Text(tr('A tela do jogo'), style: titulo(19)),
            const SizedBox(height: 10),
            Row(children: [_tela(tr('Deitada'), false), const SizedBox(width: 10), _tela(tr('Em pé'), true)]),
          ],
        ]),
      );
}

/// Um esboco de cada comeco.
class _Amostra extends CustomPainter {
  _Amostra(this.id);
  final String id;

  @override
  void paint(Canvas c, Size s) {
    void r(double x, double y, double w, double h, int cor) => c.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = Color(0xFF000000 | cor));
    void o(double x, double y, double raio, int cor) => c.drawCircle(Offset(x, y), raio, Paint()..color = Color(0xFF000000 | cor));
    switch (id) {
      case 'plataforma':
        r(0, 0, s.width, s.height, 0x70ACD6);
        o(20, 60, 24, 0x588C96);
        o(76, 62, 28, 0x588C96);
        r(0, 46, s.width, 10, 0x624C3E);
        r(52, 28, 26, 5, 0x80644E);
        o(65, 20, 4, 0xFFD640);
        r(16, 33, 9, 13, 0xF2913D);
      case 'cima':
        r(0, 0, s.width, s.height, 0x568054);
        r(0, 0, s.width, 5, 0x5C6276);
        r(0, 51, s.width, 5, 0x5C6276);
        o(20, 20, 6, 0x2F5E38);
        o(74, 34, 6, 0x2F5E38);
        o(66, 16, 4, 0xFFD640);
        r(42, 24, 9, 11, 0xF2913D);
      case 'guarda':
        r(0, 0, s.width, s.height, 0x0B0F1A);
        c.drawPath(
            Path()
              ..moveTo(26, 30)
              ..lineTo(78, 12)
              ..lineTo(78, 48)
              ..close(),
            Paint()..color = const Color(0x66FFE9A8));
        r(20, 24, 9, 12, 0xF2913D);
        o(66, 28, 4, 0xFFD640);
      default:
        r(0, 0, s.width, s.height, 0x2B2D31);
        for (var x = 0.0; x < s.width; x += 12) {
          r(x, 0, 1, s.height, 0x3F4247);
        }
        for (var y = 4.0; y < s.height; y += 12) {
          r(0, y, s.width, 1, 0x3F4247);
        }
    }
  }

  @override
  bool shouldRepaint(_Amostra o) => o.id != id;
}

/// Os jogos a ser feitos neste aparelho, em fila.
class OsProjetos extends StatelessWidget {
  const OsProjetos({super.key});

  Future<void> _opcoes(BuildContext context, Projeto p) async {
    final f = await folha<String>(context, p.nome, (d) => Column(children: [
          LinhaMenu(Ic.lapis, tr('Mudar o nome'), margem: 2, aoTocar: () => Navigator.pop(d, 'nome')),
          LinhaMenu(Ic.lixo, tr('Apagar'), margem: 2, cor: Cores.erro, aoTocar: () => Navigator.pop(d, 'apagar')),
        ]));
    if (f == null || !context.mounted) return;
    if (f == 'apagar') {
      if (await confirmar(context, tr('Apagar {0}?', [p.nome]), tr('O jogo que está a fazer some deste aparelho. Não dá para desfazer.'), tr('Apagar'))) Projetos.i.apagar(p);
      return;
    }
    final c = TextEditingController(text: p.nome);
    final n = await folha<String>(context, tr('Nome do jogo'), (d) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(d).bottom),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: c, autofocus: true, maxLength: 40, onSubmitted: (t) => Navigator.pop(d, t)),
            const SizedBox(height: 8),
            Botao(tr('Guardar'), aoTocar: () => Navigator.pop(d, c.text)),
          ]),
        ));
    if (n != null) Projetos.i.mudou(p, nome: n);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 164,
        child: ListView(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, children: [
          for (final p in Projetos.i.lista)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SizedBox(
                width: 190,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Toque(
                    aoTocar: () => abrirEditor(context, p),
                    raio: 14,
                    nome: tr('Continuar {0}', [p.nome]),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 190,
                        height: 107,
                        // A capa muda sempre no mesmo arquivo: a chave com a hora faz a imagem nova aparecer.
                        child: p.capa.existsSync() ? Image.memory(p.capa.readAsBytesSync(), key: ValueKey(p.mudou), fit: BoxFit.cover, gaplessPlayback: true, excludeFromSemantics: true) : ColoredBox(color: Cores.cartao, child: Center(child: Icone(Ic.controle, tamanho: 34, cor: Cores.texto2))),
                      ),
                    ),
                  ),
                  Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte), Text(haQuanto(p.mudou), maxLines: 1, style: TextStyle(fontSize: 13.5, color: Cores.texto2))])),
                    BotaoIcone(Ic.pontos, tr('Opções de {0}', [p.nome]), aoTocar: () => _opcoes(context, p)),
                  ]),
                ]),
              ),
            ),
        ]),
      );
}
