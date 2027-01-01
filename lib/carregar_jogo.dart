import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'icones.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'motor.dart';
import 'nuvem.dart';
import 'partida.dart';
import 'pecas.dart';
import 'tema.dart';

/// Abre um jogo com a tela de carregamento a frente. Acaba quando se volta a app.
Future<void> jogar(BuildContext c, Jogo j) async {
  // Dois aparelhos no mesmo jogo gravam um por cima do outro.
  if (await Nuvem.i.jogoNoutroAparelho(j.id)) {
    if (!c.mounted || !await confirmar(c, tr('Já está aberto noutro aparelho'), tr('{0} está aberto na sua conta noutro aparelho. Se jogar nos dois, o progresso de um pode apagar o do outro. Feche lá primeiro.', [j.titulo]), tr('Jogar aqui'))) return;
    await Nuvem.i.jogoNoutroAparelho(j.id, forcar: true);
  }
  if (!c.mounted) return;
  // A nuvem do jogo vem ao mesmo tempo que o arquivo.
  final p = Partida.preparar(j.id);
  // Se o arquivo falhar antes, o erro daqui nao fica sem dono.
  unawaited(p.then<void>((_) {}, onError: (_) {}));
  return _abrir(
      c,
      nome: j.titulo,
      capa: CapaPost(j, largura: 900),
      megas: j.megas,
      obter: (andar) => Motor.obter(j.arquivo, andar),
      abrir: (f, aoVer) async {
        unawaited(Jogos.i.joguei(j));
        unawaited(Nuvem.i.contar('joguei', j.id));
        final partida = await p;
        partida.comecar();
        try {
          await Motor.abrir(arquivo: f, nome: j.titulo, id: j.id, vertical: j.vertical, convite: j.convite, canal: partida.pasta.path, aoVer: aoVer);
        } catch (_) {
          await partida.acabar();
          rethrow;
        }
        // No celular acaba quando a app volta a frente.
        if (!Platform.isAndroid) await partida.acabar();
      },
    );
}

/// O mesmo para um jogo que ainda nao foi publicado.
Future<void> testarJogo(BuildContext c, {required String nome, required Widget capa, required Future<File> Function() obter, required Future<void> Function(File, void Function() aoVer) abrir}) =>
    _abrir(c, nome: nome, capa: capa, obter: (_) => obter(), abrir: abrir);

Future<void> _abrir(BuildContext c, {required String nome, required Widget capa, String? megas, required Future<File> Function(void Function(double)) obter, required Future<void> Function(File, void Function() aoVer) abrir}) async {
  final erro = await Navigator.of(c, rootNavigator: true).push<String>(PageRouteBuilder<String>(
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, __, ___) => CarregarJogo(nome: nome, capa: capa, megas: megas, obter: obter, abrir: abrir),
    transitionsBuilder: (_, a, __, filho) => FadeTransition(opacity: a, child: filho),
  ));
  if (erro != null && c.mounted) aviso(c, erro);
}

class CarregarJogo extends StatefulWidget {
  const CarregarJogo({super.key, required this.nome, required this.capa, this.megas, required this.obter, required this.abrir});
  final String nome;
  final Widget capa;
  final String? megas;
  final Future<File> Function(void Function(double)) obter;
  final Future<void> Function(File, void Function() aoVer) abrir;

  @override
  State<CarregarJogo> createState() => _CarregarJogoState();
}

class _CarregarJogoState extends State<CarregarJogo> {
  double _por = 0;
  bool _abrindo = false;

  /// O jogo ja tapou esta tela: a barra para, para a app nao gastar a trabalhar por baixo dele.
  bool _aVista = false;

  @override
  void initState() {
    super.initState();
    _ir();
  }

  Future<void> _ir() async {
    String? erro;
    try {
      final f = await widget.obter((x) {
        if (mounted && (x - _por).abs() > 0.004) setState(() => _por = x);
      });
      if (!mounted) return; // cancelou: o jogo nao salta para a frente
      setState(() => _abrindo = true);
      await widget.abrir(f, () {
        if (mounted) setState(() => _aVista = true);
      });
      // No celular o jogo abre por cima: esta tela so sai depois de ele a tapar, para nao se ver a pagina a piscar.
      if (Platform.isAndroid) await Future<void>.delayed(const Duration(milliseconds: 1200));
    } on ErroNuvem catch (e) {
      erro = e.msg;
    }
    if (mounted) Navigator.of(context).pop(erro);
  }

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context);
    return PopScope(
      canPop: !_abrindo,
      child: Scaffold(
        backgroundColor: const Color(0xFF0B1220),
        body: Stack(fit: StackFit.expand, children: [
          ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.clamp), child: ExcludeSemantics(child: widget.capa)),
          const ColoredBox(color: Color(0xB3080D18)),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ClipRRect(borderRadius: BorderRadius.circular(18), child: AspectRatio(aspectRatio: 16 / 9, child: ExcludeSemantics(child: widget.capa))),
                    const SizedBox(height: 24),
                    Text(widget.nome, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: titulo(largo ? 32 : 27).copyWith(color: Colors.white)),
                    const SizedBox(height: 22),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(value: _abrindo || _por == 0 ? (_aVista || semMovimento(context) ? 1 : null) : _por, minHeight: 7, color: Paleta.de[Tema.noite]!.menta, backgroundColor: const Color(0x33FFFFFF)),
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(_abrindo || _por == 0 ? tr('Carregando') : tr('Carregando {0}%{1}', [(_por * 100).floor(), widget.megas == null ? '' : tr(' de {0}', [widget.megas])]), style: const TextStyle(color: Color(0xFFC3CCDC), fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          if (!_abrindo) SafeArea(child: Align(alignment: Alignment.topLeft, child: Padding(padding: const EdgeInsets.all(12), child: BotaoIcone(Ic.fechar, tr('Cancelar'), sobreImagem: true, aoTocar: () => Navigator.of(context).maybePop())))),
        ]),
      ),
    );
  }
}
