import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'avisos.dart';
import 'barra.dart';
import 'bemvindo.dart';
import 'comunidade.dart';
import 'config.dart';
import 'contas.dart';
import 'conversas.dart';
import 'criar.dart';
import 'entrar.dart';
import 'icones.dart';
import 'inicio.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'equipe.dart';
import 'nuvem.dart';
import 'oficial.dart';
import 'pecas.dart';
import 'perfil.dart';
import 'plumas.dart';
import 'posts.dart';
import 'subabas.dart';
import 'tema.dart';
import 'visual.dart';

/// Um valor que outra animacao empurra: nunca anda sozinho.
class _SemRelogio implements TickerProvider {
  const _SemRelogio();
  @override
  Ticker createTicker(TickerCallback f) => Ticker(f);
}

/// A moldura da app: barra lateral no PC, barra de baixo no celular.
/// So entram aqui secoes que ja funcionam; os jogos chegam a Criar com o editor de jogos.
class Casca extends StatefulWidget {
  const Casca({super.key, this.aba = 0});
  final int aba;

  static const inicio = 0, comunidade = 1, conversas = 2, perfil = 3, avisos = 4, config = 5, criar = 6;

  static void irPara(BuildContext c, int aba) => c.findAncestorStateOfType<_CascaState>()?._ir(aba);

  @override
  State<Casca> createState() => _CascaState();
}

class _CascaState extends State<Casca> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late int _aba = widget.aba;
  late final Set<int> _abertas = {_aba};

  static const _secoes = <(int, String, String)>[(0, 'Início', Ic.inicio), (1, 'Comunidade', Ic.comunidade), (6, 'Criar', Ic.criar), (2, 'Conversas', Ic.conversa), (3, 'Perfil', Ic.pessoa)];
  static const _doPc = <(int, String, String)>[(0, 'Início', Ic.inicio), (1, 'Comunidade', Ic.comunidade), (2, 'Conversas', Ic.conversa)];

  // ------------------------------------------------------------ passar de uma seccao a outra (celular)
  /// O lugar na barra; -1 para as que nao estao nela.
  static int _lugar(int aba) => _secoes.indexWhere((x) => x.$1 == aba);

  /// 0 = ainda na seccao aberta, 1 = ja na [_para].
  late final _passo = AnimationController.unbounded(vsync: this, value: 0)
    ..addListener(_moverMarca)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _assentar();
    });
  int? _para;
  double _puxei = 0;
  late final _marca = AnimationController.unbounded(vsync: const _SemRelogio(), value: _lugar(widget.aba).toDouble());
  final _encolhida = ValueNotifier(false);
  final _rolos = {for (var i = 0; i < 7; i++) i: ScrollController()};

  void _moverMarca() {
    final a = _lugar(_aba), b = _para == null ? a : _lugar(_para!);
    _marca.value = a + (b - a) * _passo.value.clamp(0.0, 1.0);
  }

  /// A passagem acabou: fica na seccao nova, ou volta a de antes.
  void _assentar() {
    final p = _para;
    if (p == null) return;
    final fica = _passo.value > 0.5;
    setState(() {
      if (fica) _aba = p;
      _para = null;
      _passo.value = 0;
    });
    _moverMarca();
    if (fica) {
      _descendo = _encolhida.value = false;
      _renovar(10);
    }
  }

  void _soltar(double fim, [double velocidade = 0]) => _passo.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 420, damping: 41), _passo.value, fim, velocidade, tolerance: const Tolerance(distance: 0.002, velocity: 0.02)));

  /// As subabas de cada secao. A que esta a ser puxada, enquanto dura o gesto.
  final _vagas = {for (var i = 0; i < 7; i++) i: VagaSub()};
  DeslizavelState? _sub;
  bool _decidiu = false;

  void _comecarAPuxar(DragStartDetails d) {
    _sub = null;
    _decidiu = false;
    if (_para != null) {
      _passo.stop();
      _assentar();
    }
    _puxei = 0;
  }

  void _puxar(DragUpdateDetails d, double largura) {
    final aqui = _lugar(_aba);
    if (aqui < 0) return;
    _puxei += d.delta.dx;
    if (!_decidiu && _puxei != 0) {
      _decidiu = true;
      final t = _vagas[_aba]!.tela;
      if (t != null && t.pode(_puxei < 0 ? 1 : -1)) _sub = t;
    }
    if (_sub != null) return _sub!.arrastar(_puxei / largura);
    final alvo = aqui + (_puxei < 0 ? 1 : -1);
    final para = _puxei == 0 || alvo < 0 || alvo >= _secoes.length ? null : _secoes[alvo].$1;
    if (para != _para) {
      setState(() {
        _para = para;
        if (para != null) _abertas.add(para);
      });
    }
    _passo.value = para == null ? 0 : (_puxei.abs() / largura).clamp(0.0, 1.0);
  }

  void _largar(double velocidade, double largura) {
    if (_sub case final s?) {
      _sub = null;
      s.largar(velocidade / largura);
      return;
    }
    if (_para == null) return;
    // Para a frente e no sentido em que se puxou.
    final v = velocidade * (_puxei < 0 ? -1 : 1) / largura;
    final vai = v > 0.9 || (_passo.value > 0.38 && v > -0.6);
    if (vai) HapticFeedback.selectionClick();
    _soltar(vai ? 1 : 0, v.clamp(-6, 6));
  }

  void _aoTopo() {
    _descendo = _encolhida.value = false;
    for (final p in _rolos[_aba]!.positions) {
      if (p.axis == Axis.vertical && p.pixels > 0) semMovimento(context) ? p.jumpTo(0) : p.animateTo(0, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
  }

  bool _descendo = false;
  void _verRolar(ScrollNotification r) {
    // Sem mais nada para ler nao vale a pena encolher.
    if (r is UserScrollNotification && r.direction != ScrollDirection.idle) _descendo = r.direction == ScrollDirection.reverse && r.metrics.maxScrollExtent > 140;
    _encolhida.value = _descendo && r.metrics.pixels > 30;
  }

  @override
  void initState() {
    super.initState();
    // Depois deste quadro: a lista avisa as telas, e nao pode avisar enquanto elas se montam.
    // Se a abertura ja comecou a carregar, aproveita-se esse pedido.
    WidgetsBinding.instance.addPostFrameCallback((_) => _receber());
    Nuvem.i.avisosNovos.addListener(_verAvisos);
    Future<void>.microtask(() {
      if (!Posts.i.carregando && !Posts.i.carregou) Posts.i.abrir();
      if (!Jogos.i.carregando && !Jogos.i.carregou) Jogos.i.abrir();
    });
    WidgetsBinding.instance.addObserver(this);
    if (Nuvem.i.logado) unawaited(Nuvem.i.carteira().then((_) => _saldoEm = DateTime.now(), onError: (Object _) => _saldoEm = null));
    _relogio = Timer.periodic(const Duration(seconds: 45), (_) {
      if (_aVista && _noTopo.contains(_aba)) _renovar(40);
      _verAvisos();
      // No PC os amigos ficam sempre a vista, seja qual for a seccao.
      if (_aVista && _aba != Casca.inicio && Nuvem.i.logado && mounted && telaLarga(context)) unawaited(Nuvem.i.conversas().then((_) {}, onError: (Object _) {}));
    });
  }

  /// Primeiro as regras; quem acabou de criar a conta ve depois a app em tres passos; so entao os avisos.
  Future<void> _receber() async {
    await receberPessoa(context);
    _recebida = true;
    if (mounted) _verAvisos();
  }

  bool _recebida = false, _comAviso = false;

  /// Um aviso oficial aparece uma vez, e so com a app a vista: nunca por cima de um jogo ou de outra tela.
  Future<void> _verAvisos() async {
    if (!_recebida || _comAviso || !_aVista || !mounted || Nuvem.i.avisosNovos.value == 0) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true) || (_dentro.currentState?.canPop() ?? false)) return;
    _comAviso = true;
    try {
      await mostrarAvisoNovo(context, _ir);
    } finally {
      _comAviso = false;
    }
  }

  late final Timer _relogio;
  bool _aVista = true;

  /// As telas que estao no topo: so essas mudam sozinhas, para nada saltar a meio da leitura.
  final _noTopo = {0, 1, 2, 3, 4, 5, 6};

  @override
  void dispose() {
    _relogio.cancel();
    _passo.dispose();
    _marca.dispose();
    _encolhida.dispose();
    for (final r in _rolos.values) {
      r.dispose();
    }
    Nuvem.i.avisosNovos.removeListener(_verAvisos);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    _aVista = s == AppLifecycleState.resumed;
    if (!_aVista) return;
    Nuvem.i.aoVivo.acordar();
    _renovar(20);
  }

  /// Pede de novo as listas que tem mais de [segundos]. A tela mostra as antigas ate chegarem as novas.
  void _renovar(int segundos) {
    bool velha(DateTime? t) => t == null || DateTime.now().difference(t).inSeconds >= segundos;
    if (!Posts.i.carregando && velha(Posts.i.lidoEm)) Posts.i.carregar();
    if (!Jogos.i.carregando && velha(Jogos.i.lidoEm)) Jogos.i.carregar();
    if (Nuvem.i.logado && velha(_saldoEm)) {
      _saldoEm = DateTime.now();
      unawaited(Nuvem.i.carteira().then((_) {}, onError: (Object _) {}));
    }
  }

  DateTime? _saldoEm;

  /// As telas abertas no PC ficam aqui dentro, com o menu ao lado.
  final _dentro = GlobalKey<NavigatorState>();

  void _ir(int n) {
    final nav = _dentro.currentState;
    if (nav != null && nav.canPop()) {
      Route<Object?>? deCima;
      nav.popUntil((r) {
        deCima = r;
        return true;
      });
      // Com algo por guardar, e a propria tela que pergunta.
      if (deCima?.popDisposition == RoutePopDisposition.doNotPop) {
        nav.maybePop();
        return;
      }
      nav.popUntil((r) => r.isFirst);
    }
    if (!telaLarga(context) && _lugar(n) >= 0 && _lugar(_aba) >= 0 && !semMovimento(context)) {
      if (_para != null) {
        _passo.stop();
        if (_para == n) return _soltar(1);
        _passo.value = 1;
        _assentar();
      }
      if (n == _aba) return _aoTopo();
      setState(() {
        _para = n;
        _abertas.add(n);
      });
      return _soltar(1);
    }
    if (n == _aba) _aoTopo();
    setState(() {
      if (n == Casca.avisos) _abertas.remove(n); // abre sempre com a lista nova
      _aba = n;
      _abertas.add(n);
    });
    _moverMarca();
    _renovar(10);
  }

  Widget _tela(int i) => switch (i) { 0 => const Inicio(), 1 => const Comunidade(), 2 => const ConversasTela(naCasca: true), 3 => const MeuPerfil(), 4 => const Avisos(naCasca: true), 6 => const Criar(), _ => const Config(naCasca: true) };

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context);
    // Cada secao so e montada quando se abre, e depois guarda o lugar onde estava.
    final secoes = LayoutBuilder(builder: (context, c) {
      final l = c.maxWidth, aqui = _lugar(_aba), ali = _para == null ? aqui : _lugar(_para!);
      final pilha = Stack(fit: StackFit.expand, children: [
        for (var i = 0; i < 7; i++)
          _abertas.contains(i)
              ? Offstage(
                  offstage: i != _aba && i != _para,
                  child: TickerMode(
                    enabled: i == _aba || i == _para,
                    child: ExcludeFocus(
                      excluding: i != _aba,
                      child: AnimatedBuilder(
                        animation: _passo,
                        builder: (_, filho) {
                          final t = _para == null ? 0.0 : _passo.value.clamp(0.0, 1.0), lado = ali > aqui ? 1.0 : -1.0;
                          return Transform.translate(offset: Offset(i == _para ? lado * (1 - t) * l : (i == _aba ? -lado * t * l : 0), 0), child: filho);
                        },
                        child: RepaintBoundary(
                          child: PrimaryScrollController(
                            controller: _rolos[i]!,
                            child: NotificationListener<ScrollNotification>(
                              onNotification: (r) {
                                if (r.metrics.axis == Axis.vertical && r.depth == 0) {
                                  r.metrics.pixels < 160 ? _noTopo.add(i) : _noTopo.remove(i);
                                  if (i == _aba) _verRolar(r);
                                }
                                return false;
                              },
                              child: CascaSub(vaga: _vagas[i]!, child: _tela(i)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
      ]);
      // Uma fila que ja rola para o lado ganha: so se passa de seccao puxando fora dela. O mesmo ninho no PC, para as telas nao recomecarem ao mudar de tamanho.
      return GestureDetector(
        supportedDevices: const {PointerDeviceKind.touch},
        onHorizontalDragStart: largo || aqui < 0 ? null : _comecarAPuxar,
        onHorizontalDragUpdate: largo || aqui < 0 ? null : (d) => _puxar(d, l),
        onHorizontalDragEnd: largo || aqui < 0 ? null : (d) => _largar(d.primaryVelocity ?? 0, l),
        onHorizontalDragCancel: largo || aqui < 0 ? null : () => _largar(0, l),
        child: pilha,
      );
    });
    final corpo = NavigatorPopHandler(
      onPopWithResult: (_) => _dentro.currentState?.maybePop(),
      child: Navigator(key: _dentro, onDidRemovePage: (_) {}, pages: [MaterialPage<void>(key: const ValueKey('secoes'), child: Material(color: Cores.fundo, child: secoes))]),
    );
    // Por cima da capa do perfil, as horas do celular ficam brancas em todos os temas.
    final claras = !Cores.claro || (_aba == 3 && Nuvem.i.logado);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (claras ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Cores.fundo, systemNavigationBarIconBrightness: Cores.claro ? Brightness.dark : Brightness.light),
      child: largo
          ? Scaffold(body: Row(children: [_Lateral(aba: _aba, secoes: _doPc, ir: _ir, dentro: _dentro), Expanded(child: corpo)]))
          : Scaffold(
              body: corpo,
              // A barra flutua: as telas passam por tras dela e contam com ela no espaco de baixo.
              extendBody: true,
              bottomNavigationBar: BarraFlutuante(secoes: [for (final (_, nome, icone) in _secoes) (tr(nome), icone)], atual: _lugar(_aba), marca: _marca, encolhida: _encolhida, aoIr: (i) => _ir(_secoes[i].$1)),
            ),
    );
  }
}

class _Lateral extends StatelessWidget {
  const _Lateral({required this.aba, required this.secoes, required this.ir, required this.dentro});
  final GlobalKey<NavigatorState> dentro;
  final int aba;
  final List<(int, String, String)> secoes;
  final void Function(int) ir;

  @override
  Widget build(BuildContext context) => Container(
        width: 224,
        padding: const EdgeInsets.fromLTRB(14, 22, 14, 14),
        decoration: BoxDecoration(border: Border(right: BorderSide(color: Cores.linha))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Entra(
            deLado: true,
            child: Row(children: [
              const SizedBox(width: 8),
              Image.asset('assets/logo.png', width: 54),
              const SizedBox(width: 10),
              Flexible(child: Text('veyra', maxLines: 1, overflow: TextOverflow.clip, style: titulo(26))),
            ]),
          ),
          const SizedBox(height: 22),
          Entra(deLado: true, ordem: 1, child: Botao(tr('Criar'), icone: Ic.mais, principal: aba != Casca.criar, altura: 46, aoTocar: () => ir(Casca.criar))),
          const SizedBox(height: 16),
          Entra(
            deLado: true,
            ordem: 2,
            child: Stack(children: [
              // A mesma marca do celular: desliza de um item para o outro.
              AnimatedPositioned(
                duration: Duration(milliseconds: semMovimento(context) ? 0 : 280),
                curve: Curves.easeOutBack,
                left: 0,
                right: 0,
                height: 46,
                top: 50.0 * math.max(0, secoes.indexWhere((x) => x.$1 == aba)),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: secoes.any((x) => x.$1 == aba) ? 1 : 0,
                  child: DecoratedBox(decoration: BoxDecoration(color: Cores.mentaFundo, borderRadius: BorderRadius.circular(12))),
                ),
              ),
              Column(children: [
                for (final (i, nome, icone) in secoes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: ListenableBuilder(listenable: Nuvem.i.conversasNovas, builder: (_, __) => _Item(nome: tr(nome), icone: icone, conta: i == Casca.conversas ? Nuvem.i.porVer : 0, ligado: i == aba, semFundo: true, aoTocar: () => ir(i))),
                  ),
              ]),
            ]),
          ),
          Expanded(child: _AmigosNaApp(dentro: dentro)),
          ValueListenableBuilder<int?>(valueListenable: Nuvem.i.moderador, builder: (context, n, _) => n == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(bottom: 4), child: _Item(nome: tr('Equipe'), icone: Ic.escudo, conta: n, ligado: false, aoTocar: () => abrirPainel(dentro.currentContext!)))),
          ListenableBuilder(listenable: Nuvem.i, builder: (context, _) => Nuvem.i.logado ? Padding(padding: const EdgeInsets.only(bottom: 4), child: _Item(nome: tr('Carteira'), icone: Ic.pluma, ligado: false, aoTocar: () => abrirCarteira(dentro.currentContext!))) : const SizedBox.shrink()),
          ValueListenableBuilder<int>(
            valueListenable: Nuvem.i.naoLidas,
            builder: (context, n, _) => _Item(
              nome: tr('Notificações'),
              icone: Ic.sino,
              conta: n,
              ligado: aba == Casca.avisos,
              aoTocar: () {
                ir(Casca.avisos);
              },
            ),
          ),
          const SizedBox(height: 4),
          _Item(nome: tr('Configurações'), icone: Ic.config, ligado: aba == Casca.config, aoTocar: () => ir(Casca.config)),
          const SizedBox(height: 6),
          ListenableBuilder(
            listenable: Listenable.merge([Nuvem.i, Posts.i]),
            builder: (context, _) {
              final u = Nuvem.i.usuario;
              if (!Nuvem.i.logado || u == null) return Botao(tr('Entrar'), principal: false, aoTocar: () => abrir<void>(context, const Entrar(), inteira: true));
              return Container(
                decoration: BoxDecoration(color: aba == Casca.perfil ? Cores.mentaFundo : null, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [Expanded(child: Toque(
                aoTocar: () => ir(Casca.perfil),
                nome: tr('Ver o seu perfil'),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(children: [
                    Foto(u, Posts.i.fotoDe(u), tamanho: 38),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('$u', overflow: TextOverflow.ellipsis, style: forte), Text(tr('Ver perfil'), style: TextStyle(color: Cores.texto2, fontSize: 13))])),
                  ]),
                ),
              )), BotaoIcone(Ic.trocar, tr('Trocar de conta'), cor: Cores.texto2, aoTocar: () => trocarDeConta(context))]),
              );
            },
          ),
        ]),
      );
}

/// Quem esta na app agora, sempre a vista no PC. Um toque abre a conversa.
class _AmigosNaApp extends StatelessWidget {
  const _AmigosNaApp({required this.dentro});
  final GlobalKey<NavigatorState> dentro;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<ResumoConversa>>(
        valueListenable: Nuvem.i.amigos,
        builder: (context, todos, _) {
          final l = [for (final c in todos) if (c.naApp || c.jogando != null) c];
          if (l.isEmpty) return const SizedBox.shrink();
          return ListView(primary: false, padding: const EdgeInsets.only(top: 10, bottom: 10), children: [
            Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 6), child: Text(tr('Amigos na app'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Cores.texto2))),
            for (final c in l)
              Toque(
                aoTocar: () => abrir<void>(dentro.currentContext!, ConversaTela(c.id, c.usuario)),
                nome: tr('Conversa com {0}', [c.usuario]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Row(children: [
                    Stack(clipBehavior: Clip.none, children: [Foto(c.usuario, c.avatar, tamanho: 32), const Positioned(right: -1, bottom: -1, child: Bolinha())]),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        NomeDe(c.usuario, texto: c.usuario, estilo: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                        if (c.jogando != null) Text(c.jogando!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: Cores.menta)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ]);
        },
      );
}

class _Item extends StatefulWidget {
  const _Item({required this.nome, required this.icone, required this.ligado, required this.aoTocar, this.conta = 0, this.semFundo = false});

  /// A marca que desliza ja lhe da o fundo.
  final bool semFundo;
  final String nome, icone;
  final int conta;
  final bool ligado;
  final VoidCallback aoTocar;

  @override
  State<_Item> createState() => _ItemState();
}

class _ItemState extends State<_Item> {
  bool _sobre = false;

  @override
  Widget build(BuildContext context) {
    final cor = widget.ligado ? Cores.menta : (_sobre ? Cores.texto : Cores.texto2);
    return MouseRegion(
      onEnter: (_) => setState(() => _sobre = true),
      onExit: (_) => setState(() => _sobre = false),
      child: Toque(
        aoTocar: widget.aoTocar,
        nome: widget.conta > 0 ? tr('{0}, {1} por ler', [widget.nome, widget.conta]) : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: widget.ligado ? (widget.semFundo ? Colors.transparent : Cores.mentaFundo) : (_sobre ? Cores.cartao : Colors.transparent), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            AnimatedScale(scale: _sobre && !semMovimento(context) ? 1.12 : 1, duration: const Duration(milliseconds: 200), curve: Curves.easeOutBack, child: Icone(widget.icone, cor: cor, cheio: widget.ligado && widget.icone == Ic.inicio)),
            const SizedBox(width: 14),
            Expanded(child: Text(widget.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: cor))),
            if (widget.conta > 0)
              ExcludeSemantics(
                child: Conta(widget.conta),
              ),
          ]),
        ),
      ),
    );
  }
}
