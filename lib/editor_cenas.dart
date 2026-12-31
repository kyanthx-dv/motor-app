import 'dart:async';
import 'package:flutter/material.dart';

import 'caixas.dart';
import 'editor_folhas.dart';
import 'icones.dart';
import 'lingua.dart';
import 'mesa.dart';
import 'pecas.dart';
import 'tema.dart';

/// Todas as cenas do jogo: abrir, criar, duplicar, dizer qual comeca e configurar sem sair daqui.
class GerenteCenas extends StatefulWidget {
  const GerenteCenas(this.m, {super.key});
  final Mesa m;

  @override
  State<GerenteCenas> createState() => _GerenteCenasState();
}

class _GerenteCenasState extends State<GerenteCenas> {
  bool _ocupado = false;
  Mesa get m => widget.m;

  @override
  void initState() {
    super.initState();
    // A fotografia da cena aberta ainda e a da ultima vez.
    m.fotografar().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _fila = Future.value();

  /// Uma acao de cada vez: a que chega enquanto a cena ainda se guarda espera a sua vez, nao se perde.
  Future<bool> _fazer(Future<bool> Function() f) async {
    final antes = _fila, fim = Completer<void>();
    _fila = fim.future;
    await antes;
    try {
      if (!mounted) return false;
      setState(() => _ocupado = true);
      return await f();
    } finally {
      fim.complete();
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _abrir(String n) async {
    if (_ocupado) return; // dois toques nao fecham duas telas
    if (await _fazer(() => m.abrirCena(n)) && mounted) Navigator.of(context).pop();
  }

  Future<void> _configurar(String n) async {
    if (await _fazer(() => m.abrirCena(n)) && mounted) {
      await folhaCena(context, m);
      await m.fotografar();
      if (mounted) setState(() {});
    }
  }

  Future<String?> _nome(String titulo, String antes) => folhaEd<String>(context, titulo, (d) {
        final c = TextEditingController(text: antes);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(controller: c, autofocus: true, maxLength: 30, onSubmitted: (t) => Navigator.pop(d, t.trim())),
          const SizedBox(height: 8),
          Botao(tr('Guardar'), aoTocar: () => Navigator.pop(d, c.text.trim())),
        ]);
      });

  Future<void> _nova() async {
    final usados = {for (final c in m.cenas) c.nome};
    var i = usados.length + 1;
    while (usados.contains('fase $i')) {
      i++;
    }
    final n = await _nome(tr('Nova cena'), 'fase $i');
    if (n == null || n.isEmpty || !mounted) return;
    if (await _fazer(() => m.criarCena(n)) && mounted) Navigator.of(context).pop();
  }

  Future<void> _opcoes(InfoCena c) async {
    final f = await folhaEd<String>(context, c.nome, (d) {
      Widget o(String ic, String n, String v, {bool perigo = false}) => Padding(padding: const EdgeInsets.only(bottom: 3), child: Linha(n, inicio: Icone(ic, tamanho: 21, cor: perigo ? Cores.erro : Cx.fraco), aoTocar: () => Navigator.pop(d, v)));
      return Column(children: [
        o(Ic.config, tr('Configurar'), 'configurar'),
        if (!c.primeira) o(Ic.tocar, tr('O jogo começa aqui'), 'primeira'),
        o(Ic.lapis, tr('Mudar o nome'), 'nome'),
        o(Ic.copiar, tr('Duplicar'), 'duplicar'),
        if (m.cenas.length > 1 && !c.primeira && !c.aberta) o(Ic.lixo, tr('Apagar'), 'apagar', perigo: true),
      ]);
    });
    if (f == null || !mounted) return;
    switch (f) {
      case 'configurar':
        await _configurar(c.nome);
      case 'primeira':
        await _fazer(() => m.comecarPor(c.nome));
      case 'duplicar':
        await _fazer(() => m.duplicarCena(c.nome));
      case 'nome':
        final n = await _nome(tr('Nome da cena'), c.nome);
        if (n != null && n.isNotEmpty && n != c.nome) await _fazer(() => m.renomearCena(c.nome, n));
      case 'apagar':
        if (await confirmar(context, tr('Apagar {0}?', [c.nome]), tr('A cena e os objetos dela somem. Não dá para desfazer.'), tr('Apagar'))) await _fazer(() => m.apagarCena(c.nome));
    }
  }

  Widget _cartao(InfoCena c, double w) {
    final f = m.miniatura(c.nome), alto = w * (m.telaH > m.telaW ? 1.1 : 0.5625);
    final cor = c.cor == null ? Cores.cartao2 : Color.fromARGB(255, c.cor![0], c.cor![1], c.cor![2]);
    return SizedBox(
      width: w,
      child: Container(
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
        foregroundDecoration: c.aberta ? BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(width: 2.5, color: Cores.menta)) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Toque(
            aoTocar: () => _abrir(c.nome),
            raio: 16,
            nome: tr('Abrir a cena {0}', [c.nome]),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: SizedBox(
                height: alto,
                child: Stack(fit: StackFit.expand, children: [
                  if (f.existsSync()) Image.memory(f.readAsBytesSync(), fit: BoxFit.cover, gaplessPlayback: true, excludeFromSemantics: true, errorBuilder: (_, __, ___) => ColoredBox(color: cor)) else ColoredBox(color: cor),
                  if (c.primeira)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: Cores.menta, borderRadius: BorderRadius.circular(8)), child: Text(tr('Começa aqui'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Cores.sobreMenta))),
                    ),
                ]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 2, 6),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte), Text('${c.mapa.width.round()} × ${c.mapa.height.round()}', maxLines: 1, style: TextStyle(fontSize: 13, color: Cores.texto2))])),
              BotaoIcone(Ic.pontos, tr('Opções de {0}', [c.nome]), aoTocar: () => _opcoes(c)),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Cenas'),
        largura: 900,
        acao: Botao(tr('Nova'), icone: Ic.mais, altura: 42, ocupado: _ocupado, aoTocar: _nova),
        child: LayoutBuilder(builder: (context, c) {
          final n = (c.maxWidth / 230).round().clamp(2, 4), w = (c.maxWidth - 32 - 12 * (n - 1)) / n - 0.01;
          return SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), child: Wrap(spacing: 12, runSpacing: 12, children: [for (final x in m.cenas) _cartao(x, w)]));
        }),
      );
}
