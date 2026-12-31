import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'avisos.dart';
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
import 'tema.dart';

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

class _CascaState extends State<Casca> with WidgetsBindingObserver {
  late int _aba = widget.aba;
  late final Set<int> _abertas = {_aba};

  static const _secoes = <(int, String, String)>[(0, 'Início', Ic.inicio), (1, 'Comunidade', Ic.comunidade), (6, 'Criar', Ic.criar), (2, 'Conversas', Ic.conversa), (3, 'Perfil', Ic.pessoa)];
  static const _doPc = <(int, String, String)>[(0, 'Início', Ic.inicio), (1, 'Comunidade', Ic.comunidade), (6, 'Criar', Ic.criar)];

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
    setState(() {
      if (n == Casca.avisos) _abertas.remove(n); // abre sempre com a lista nova
      _aba = n;
      _abertas.add(n);
    });
    _renovar(10);
  }

  Widget _tela(int i) => switch (i) { 0 => const Inicio(), 1 => const Comunidade(), 2 => const ConversasTela(naCasca: true), 3 => const MeuPerfil(), 4 => const Avisos(naCasca: true), 6 => const Criar(), _ => const Config(naCasca: true) };

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context);
    // Cada secao so e montada quando se abre, e depois guarda o lugar onde estava.
    final secoes = IndexedStack(index: _aba, sizing: StackFit.expand, children: [
      for (var i = 0; i < 7; i++) _abertas.contains(i) ? TickerMode(
              enabled: i == _aba,
              child: NotificationListener<ScrollNotification>(
                onNotification: (r) {
                  if (r.metrics.axis == Axis.vertical && r.depth == 0) r.metrics.pixels < 160 ? _noTopo.add(i) : _noTopo.remove(i);
                  return false;
                },
                child: _tela(i),
              ),
            ) : const SizedBox.shrink(),
    ]);
    final corpo = NavigatorPopHandler(
      onPopWithResult: (_) => _dentro.currentState?.maybePop(),
      child: Navigator(key: _dentro, onDidRemovePage: (_) {}, pages: [MaterialPage<void>(key: const ValueKey('secoes'), child: Material(color: Cores.fundo, child: secoes))]),
    );
    // Por cima da capa do perfil, as horas do celular ficam brancas em todos os temas.
    final claras = !Cores.claro || (_aba == 3 && Nuvem.i.logado);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (claras ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Cores.cartao, systemNavigationBarIconBrightness: Cores.claro ? Brightness.dark : Brightness.light),
      child: largo
          ? Scaffold(body: Row(children: [_Lateral(aba: _aba, secoes: _doPc, ir: _ir, dentro: _dentro), Expanded(child: corpo)]))
          : Scaffold(
              body: corpo,
              bottomNavigationBar: DecoratedBox(
                decoration: BoxDecoration(color: Cores.cartao, border: Border(top: BorderSide(color: Cores.linha))),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    height: 64,
                    child: Row(children: [for (final (i, nome, icone) in _secoes) Expanded(child: _Aba(tr(nome), icone, ligada: i == _aba, foto: i == 3, aoTocar: () => _ir(i)))]),
                  ),
                ),
              ),
            ),
    );
  }
}

class _Aba extends StatelessWidget {
  const _Aba(this.nome, this.icone, {required this.ligada, required this.foto, required this.aoTocar});
  final String nome, icone;
  final bool ligada, foto;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final cor = ligada ? Cores.menta : Cores.texto2;
    return Toque(
      aoTocar: aoTocar,
      nome: nome,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        foto
            ? ListenableBuilder(
                listenable: Listenable.merge([Nuvem.i, Posts.i]),
                builder: (_, __) {
                  final u = Nuvem.i.usuario;
                  return u == null ? Icone(icone, cor: cor) : Foto(u, Posts.i.fotoDe(u), tamanho: 24);
                },
              )
            : icone == Ic.conversa
                ? ListenableBuilder(
                    listenable: Nuvem.i.conversasNovas,
                    builder: (_, __) => Stack(clipBehavior: Clip.none, children: [Icone(icone, cor: cor), if (Nuvem.i.porVer > 0) Positioned(left: 13, top: -7, child: Conta(Nuvem.i.porVer))]),
                  )
                : Icone(icone, cor: cor, cheio: ligada && icone == Ic.inicio),
        const SizedBox(height: 4),
        // A barra tem altura fixa: aqui a letra grande nao pode crescer sem limite.
        ExcludeSemantics(child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: FittedBox(fit: BoxFit.scaleDown, child: Text(nome, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: cor)))))),
      ]),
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
          for (final (n, (i, nome, icone)) in secoes.indexed)
            Padding(padding: const EdgeInsets.only(bottom: 4), child: Entra(deLado: true, ordem: n + 1, child: _Item(nome: tr(nome), icone: icone, ligado: i == aba, aoTocar: () => ir(i)))),
          ListenableBuilder(listenable: Nuvem.i.conversasNovas, builder: (_, __) => Entra(deLado: true, ordem: 5, child: _Item(nome: tr('Conversas'), icone: Ic.conversa, conta: Nuvem.i.porVer, ligado: aba == Casca.conversas, aoTocar: () => ir(Casca.conversas)))),
          const Spacer(),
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
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('@$u', overflow: TextOverflow.ellipsis, style: forte), Text(tr('Ver perfil'), style: TextStyle(color: Cores.texto2, fontSize: 13))])),
                  ]),
                ),
              )), BotaoIcone(Ic.trocar, tr('Trocar de conta'), cor: Cores.texto2, aoTocar: () => trocarDeConta(context))]),
              );
            },
          ),
        ]),
      );
}

class _Item extends StatefulWidget {
  const _Item({required this.nome, required this.icone, required this.ligado, required this.aoTocar, this.conta = 0});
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
          decoration: BoxDecoration(color: widget.ligado ? Cores.mentaFundo : (_sobre ? Cores.cartao : Colors.transparent), borderRadius: BorderRadius.circular(12)),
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
