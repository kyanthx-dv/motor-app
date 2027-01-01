import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'caixas.dart';
import 'icones.dart';
import 'lingua.dart';
import 'mesa.dart';
import 'nucleo/ui_modelo.dart' show arrumarNome;
import 'pecas.dart';
import 'registro.dart';
import 'sons.dart';
import 'tema.dart';

/// Sons feitos por nos (`ferramentas/sons_jogo.py`), para quem nao tem nenhum: (nome do ficheiro, como se chama).
const sonsProntos = [
  ('moeda', 'Moeda'), ('pulo', 'Pulo'), ('dano', 'Dano'), ('explosao', 'Explosão'), ('tiro', 'Tiro'), ('espada', 'Espada'), ('clique', 'Clique'), ('porta', 'Porta'), //
  ('passo', 'Passo'), ('poder', 'Poder'), ('vida', 'Vida'), ('vitoria', 'Vitória'), ('derrota', 'Derrota'), ('erro', 'Erro'), ('magia', 'Magia'), ('agua', 'Água'),
];

/// Um som pronto como ficheiro: o nucleo e o aparelho so leem do disco.
Future<File> _doPronto(String n) async {
  final f = File('${(await getTemporaryDirectory()).path}/$n.wav');
  if (!f.existsSync()) {
    final b = await rootBundle.load('assets/jogo_sons/$n.wav');
    await f.writeAsBytes(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
  }
  return f;
}

/// Um som do aparelho. O motor le WAV e OGG.
Future<File?> _doAparelho(BuildContext c) async {
  try {
    final x = await openFile(acceptedTypeGroups: Platform.isAndroid ? const [] : [const XTypeGroup(label: 'WAV, OGG', extensions: ['wav', 'ogg'])]);
    if (x == null) return null;
    final n = x.name.contains('.') ? x.name : x.path.split('/').last, ext = n.split('.').last.toLowerCase();
    if (ext != 'wav' && ext != 'ogg') {
      if (c.mounted) aviso(c, tr('O jogo só lê sons WAV e OGG. Converta este e tente de novo.'));
      return null;
    }
    final base = arrumarNome(n.substring(0, n.length - ext.length - 1));
    final f = File('${(await getTemporaryDirectory()).path}/${base.isEmpty ? 'som' : base}.$ext');
    await f.writeAsBytes(await x.readAsBytes());
    return f;
  } catch (e) {
    Registro.erro('Som para o jogo: $e');
    if (c.mounted) aviso(c, tr('Não deu para abrir esse arquivo.'));
    return null;
  }
}

/// Os sons do jogo: ouvir, juntar e tirar. Com [escolher], tocar num devolve o nome dele.
Future<String?> folhaSons(BuildContext context, Mesa m, {bool escolher = false}) => folhaEd<String>(context, tr('Sons do jogo'), (d) => _SonsDoJogo(m, escolher)).whenComplete(Sons.calar);

class _SonsDoJogo extends StatelessWidget {
  const _SonsDoJogo(this.m, this.escolher);
  final Mesa m;
  final bool escolher;

  void _juntar(BuildContext c, File f) {
    final n = m.porSom(f);
    if (n == null) return;
    Sons.tocar(Som.encaixar);
    escolher ? Navigator.pop(c, n) : aviso(c, tr('Entrou. Use o bloco "tocar o som" e escolha {0}.', [n]));
  }

  Widget _ouvir(Future<File> Function() f, String nome) => BotaoIcone(Ic.tocar, tr('Ouvir {0}', [nome]), cor: Cores.menta, aoTocar: () async => Sons.ouvir(await f()));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: m,
        builder: (context, _) {
          final l = m.sons;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (l.isNotEmpty)
              Secao(Ch.som, Cx.rosa, tr('Neste jogo'), fixa: true, [
                for (final e in l.entries)
                  Linha(
                    e.key,
                    aoTocar: escolher ? () => Navigator.pop(context, e.key) : null,
                    fim: Row(mainAxisSize: MainAxisSize.min, children: [
                      _ouvir(() async => File('${m.projeto.raiz}/assets/${e.value}'), e.key),
                      if (!escolher)
                        BotaoIcone(Ic.lixo, tr('Tirar {0}', [e.key]), cor: Cores.erro, aoTocar: () {
                          if (m.usadosNoJogo('som').contains(e.key)) return aviso(context, tr('Há blocos que tocam este som. Mude-os primeiro.'));
                          m.tirarSom(e.key);
                          Sons.tocar(Som.apagar);
                        }),
                    ]),
                  ),
              ]),
            Secao(Ch.estrela, Cx.agua, tr('Prontos'), fixa: true, [
              for (final (f, n) in sonsProntos)
                Linha(
                  tr(n),
                  aoTocar: () async {
                    final x = await _doPronto(f);
                    if (context.mounted) _juntar(context, x);
                  },
                  fim: Row(mainAxisSize: MainAxisSize.min, children: [_ouvir(() => _doPronto(f), tr(n)), const Icone(Ic.mais, tamanho: 20, cor: Cx.fraco), const SizedBox(width: 8)]),
                ),
            ]),
            Linha(
              tr('Do aparelho'),
              texto: tr('Um arquivo WAV ou OGG seu, ou com licença'),
              inicio: const IconeCheio(Ch.som, cor: Cx.rosa),
              fim: const Icone(Ic.mais, tamanho: 20, cor: Cx.fraco),
              aoTocar: () async {
                final f = await _doAparelho(context);
                if (f != null && context.mounted) _juntar(context, f);
              },
            ),
          ]);
        },
      );
}
