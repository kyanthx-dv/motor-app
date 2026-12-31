import 'dart:async';

import 'package:flutter/material.dart';

import 'cargos.dart';
import 'cartoes.dart';
import 'icones.dart';
import 'imagem.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'oficial.dart';
import 'pecas.dart';
import 'posts.dart';
import 'privacidade.dart';
import 'regras.dart';
import 'tema.dart';
import 'visual.dart';
import 'topo.dart';

/// Uma linha da lista de conversas. Um amigo com quem ainda nao falei tem [em] nulo.
class ResumoConversa {
  ResumoConversa(Map j)
      : id = '${j['id']}',
        usuario = '${j['usuario']}',
        avatar = j['avatar'] as String?,
        texto = '${j['texto'] ?? ''}',
        jogo = j['jogo'] == true,
        minha = j['minha'] == true,
        naApp = j['na_app'] == true,
        silenciada = j['silenciada'] == true,
        amigos = j['amigos'] != false,
        cargo = j['cargo'] as String?,
        novas = (j['novas'] as num?)?.toInt() ?? 0,
        jogando = (j['jogando'] as Map?)?['titulo'] as String?,
        jogandoId = (j['jogando'] as Map?)?['id'] as String?,
        em = DateTime.tryParse('${j['em']}');
  final String id, usuario, texto;
  final String? avatar, cargo;

  /// O jogo publico em que esta agora. Nulo tambem para quem esconde a presenca.
  final String? jogando, jogandoId;
  final bool jogo, minha, naApp, silenciada, amigos;
  final int novas;
  final DateTime? em;

  String get resumo {
    if (em == null) return amigos ? tr('Agora vocês são amigos') : tr('Você abriu esta conversa');
    final t = jogo && texto.isEmpty ? tr('Mandou um jogo') : texto.replaceAll('\n', ' ');
    return minha ? tr('Você: {0}', [jogo && texto.isEmpty ? tr('um jogo') : t]) : t;
  }
}

class Mensagem {
  Mensagem(Map j)
      : id = '${j['id']}',
        minha = j['minha'] == true,
        texto = '${j['texto'] ?? ''}',
        em = (DateTime.tryParse('${j['em']}') ?? DateTime.now()).toLocal(),
        temJogo = j['tem_jogo'] == true,
        jogo = j['jogo'] as Map?,
        jogoId = null,
        estado = 0;
  Mensagem.nova(this.texto, Jogo? j)
      : id = novoId(),
        minha = true,
        em = DateTime.now(),
        temJogo = j != null,
        jogoId = j?.id,
        jogo = j == null ? null : {'codigo': j.codigo, 'titulo': j.titulo, 'capa': j.midia, 'autor': j.autor},
        estado = 1;
  final String id, texto;
  final bool minha, temJogo;
  final Map? jogo;
  final String? jogoId;
  DateTime em;

  /// 0 = no servidor, 1 = a enviar, 2 = falhou.
  int estado;
}

String _hora(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String _dia(DateTime d) {
  final h = DateTime.now(), n = DateTime(h.year, h.month, h.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  return n <= 0 ? tr('Hoje') : (n == 1 ? tr('Ontem') : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}');
}

void abrirConversa(BuildContext c, String id, String usuario) {
  if (comConta(c, tr('conversar'))) abrir<void>(c, ConversaTela(id, usuario));
}

/// Esta na app agora.
class Bolinha extends StatelessWidget {
  const Bolinha({super.key});

  @override
  Widget build(BuildContext context) => Container(width: 16, height: 16, decoration: BoxDecoration(color: Cores.menta, shape: BoxShape.circle, border: Border.all(width: 3, color: Cores.fundo)));
}

// ------------------------------------------------------------------ lista
/// No celular, a lista; no PC, a lista e a conversa lado a lado.
class ConversasTela extends StatefulWidget {
  const ConversasTela({super.key, this.naCasca = false});
  final bool naCasca;

  @override
  State<ConversasTela> createState() => _ConversasTelaState();
}

class _ConversasTelaState extends State<ConversasTela> {
  List<ResumoConversa>? _l;
  String? _erro;
  String _filtro = '';
  ResumoConversa? _aberta;
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _ler();
    Nuvem.i.mensagemDe.addListener(_ler);
    _relogio = Timer.periodic(const Duration(seconds: 25), (_) {
      if (TickerMode.of(context)) _ler();
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    Nuvem.i.mensagemDe.removeListener(_ler);
    super.dispose();
  }

  Future<void> _ler() async {
    if (!Nuvem.i.logado) return;
    try {
      final l = await Nuvem.i.conversas();
      if (mounted) setState(() => (_l = l, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted && _l == null) setState(() => _erro = e.msg);
    }
  }

  Future<void> _abrir(ResumoConversa c) async {
    if (telaLarga(context)) return setState(() => _aberta = c);
    await abrir<void>(context, ConversaTela(c.id, c.usuario));
    await _ler();
  }

  Widget _linha(ResumoConversa c) {
    final sim = telaLarga(context) && _aberta?.id == c.id, nova = c.novas > 0 && !sim;
    return Toque(
      aoTocar: () => _abrir(c),
      nome: nova ? tr('Conversa com @{0}, {1} por ler', [c.usuario, c.novas]) : tr('Conversa com @{0}', [c.usuario]),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        color: sim ? Cores.cartao : null,
        child: Row(children: [
          Stack(children: [
            Foto(c.usuario, c.avatar, tamanho: 52),
            if (c.naApp) const Positioned(right: 0, bottom: 0, child: Bolinha()),
          ]),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: NomeDe(c.usuario, estilo: forte.copyWith(fontSize: 16))),
                if (c.cargo != null) Padding(padding: const EdgeInsets.only(left: 6), child: Icone(Cargo.todos[c.cargo]?.icone ?? Ic.escudo, tamanho: 17, cor: Cargo.todos[c.cargo]?.cor)),
              ]),
              Text(c.resumo, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: nova ? FontWeight.w700 : FontWeight.w400, color: nova ? Cores.texto : Cores.texto2)),
            ]),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (c.em != null) Text(haQuanto(c.em!), style: TextStyle(fontSize: 13, color: Cores.texto2)),
            const SizedBox(height: 4),
            if (nova)
              Conta(c.novas, calma: c.silenciada)
            else if (c.silenciada)
              Icone(Ic.mudo, tamanho: 17, cor: Cores.texto2),
          ]),
        ]),
      ),
    );
  }

  Widget _lista() {
    if (!Nuvem.i.logado) return Vazio(titulo_: tr('Entre para conversar'), texto: tr('Fale com quem você segue e também segue você.'), acao: tr('Entrar ou criar conta'), aoTocar: () => entrarNaConta(context));
    if (_erro != null) return Falhou(_erro!, deNovo: _ler);
    final todas = _l;
    if (todas == null) return const Align(alignment: Alignment.topCenter, child: Carregando());
    if (todas.isEmpty) {
      return ListView(padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom), children: [
        const LinhasOficiais(),
        Nuvem.i.oficial
            ? Vazio(titulo_: tr('A conta Veyra não conversa'), texto: tr('Para falar com alguém, use a sua conta da equipe. Para falar com todos, mande um aviso no Painel da equipe.'))
            : Vazio(titulo_: tr('Ainda não tem com quem falar'), texto: tr('Só conversam pessoas que se seguem uma à outra. Siga alguém e espere que siga você de volta.')),
      ]);
    }
    final l = [for (final c in todas) if (c.usuario.contains(_filtro)) c];
    return ListView(padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom), children: [
      const LinhasOficiais(),
      if (todas.length > 5)
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
          child: TextField(onChanged: (t) => setState(() => _filtro = t.trim().replaceFirst('@', '').toLowerCase()), decoration: InputDecoration(hintText: tr('Procurar amigo'), prefixIcon: Padding(padding: const EdgeInsets.all(12), child: Icone(Ic.buscar, tamanho: 20, cor: Cores.texto2)))),
        ),
      for (final c in l) KeyedSubtree(key: ValueKey(c.id), child: _linha(c)),
      Padding(padding: const EdgeInsets.fromLTRB(30, 22, 30, 0), child: Text(tr('Só conversam pessoas que se seguem uma à outra.'), textAlign: TextAlign.center, style: apagado.copyWith(fontSize: 14))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (!telaLarga(context)) return widget.naCasca ? Column(children: [Topo(tr('Conversas')), const SizedBox(height: 6), Expanded(child: RefreshIndicator(onRefresh: _ler, child: _lista()))]) : Pagina(nome: tr('Conversas'), child: _lista());
    final a = _aberta;
    final corpo = Row(children: [
      SizedBox(
        width: 380,
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border(right: BorderSide(color: Cores.linha))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(18, 24, 18, 10), child: Text(tr('Conversas'), style: titulo(28))),
            Expanded(child: _lista()),
          ]),
        ),
      ),
      Expanded(child: a == null ? (_l?.isEmpty ?? true ? const SizedBox.shrink() : Center(child: Text(tr('Escolha uma conversa.'), style: apagado))) : PainelConversa(a.id, a.usuario, key: ValueKey(a.id), aoMudar: _ler, aoFechar: () => setState(() => _aberta = null))),
    ]);
    return widget.naCasca ? corpo : Scaffold(body: SafeArea(child: corpo));
  }
}

class ConversaTela extends StatelessWidget {
  const ConversaTela(this.id, this.usuario, {super.key});
  final String id, usuario;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: PainelConversa(id, usuario, voltar: true, aoFechar: () => Navigator.of(context).maybePop()))),
        ),
      );
}

// ------------------------------------------------------------------ uma conversa
class PainelConversa extends StatefulWidget {
  const PainelConversa(this.id, this.usuario, {super.key, this.voltar = false, this.aoMudar, required this.aoFechar});
  final String id, usuario;
  final bool voltar;
  final VoidCallback? aoMudar;
  final VoidCallback aoFechar;

  @override
  State<PainelConversa> createState() => _PainelConversaState();
}

class _PainelConversaState extends State<PainelConversa> with WidgetsBindingObserver {
  final _campo = TextEditingController();
  final _foco = FocusNode();
  final _rolo = ScrollController();

  /// Da mais antiga para a mais nova.
  List<Mensagem> _l = [];
  /// [_amigos]: podem conversar. [_mesmoAmigos]: seguem-se. [_porEquipe]: a equipe abriu a conversa.
  bool _mesmoAmigos = false, _porEquipe = false;
  String? _cargo;
  bool _pronto = false, _apagada = false, _amigos = true, _naApp = false, _silenciada = false, _haMais = false, _antigas = false;
  DateTime? _vista;
  /// [_nota] e o motivo de nao ter ido, por cima do campo: em baixo tapava o Enviar.
  String? _erro, _nota;
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    Nuvem.i.conversaAberta = widget.id;
    Nuvem.i.mensagemDe.addListener(_chegou);
    WidgetsBinding.instance.addObserver(this);
    Posts.i.buscarFotos({widget.usuario}).then((_) {
      if (mounted) setState(() {});
    }, onError: (Object _) {});
    _ler(true);
    _relogio = Timer.periodic(const Duration(seconds: 12), (_) => _ler());
    _rolo.addListener(() {
      if (_rolo.position.pixels > _rolo.position.maxScrollExtent - 300) _lerAntigas();
    });
  }

  @override
  void dispose() {
    if (Nuvem.i.conversaAberta == widget.id) Nuvem.i.conversaAberta = null;
    Nuvem.i.mensagemDe.removeListener(_chegou);
    WidgetsBinding.instance.removeObserver(this);
    _relogio?.cancel();
    _campo.dispose();
    _foco.dispose();
    _rolo.dispose();
    super.dispose();
  }

  bool _aVista = true;
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    _aVista = s == AppLifecycleState.resumed;
    if (_aVista) _ler();
  }

  void _chegou() {
    if (Nuvem.i.mensagemDe.value?.$1 == widget.id) _ler();
  }

  /// Ler conta como visto: com a app escondida nao se le.
  Future<void> _ler([bool primeira = false]) async {
    if (!_aVista || !mounted) return;
    // Ao abrir ainda nao se pode perguntar a rota (e e sempre a da frente).
    if (!primeira && (!(ModalRoute.of(context)?.isCurrent ?? true) || !TickerMode.of(context))) return;
    try {
      final r = await Nuvem.i.lerConversa(widget.id);
      if (!mounted) return;
      if (r == null) return setState(() => (_pronto = true, _amigos = false));
      final l = [for (final m in r['mensagens'] as List) Mensagem(m as Map)], ids = {for (final m in l) m.id};
      final novas = l.any((m) => !m.minha && !_l.any((x) => x.id == m.id));
      setState(() {
        // As que ja se tinham de tras ficam; as que estao a sair ou falharam tambem.
        final corte = l.isEmpty ? null : l.first.em;
        _haMais = _pronto ? _haMais : l.length >= 50;
        _l = [
          if (corte != null) for (final m in _l) if (m.estado == 0 && m.em.isBefore(corte)) m,
          ...l,
          for (final m in _l) if (m.estado != 0 && !ids.contains(m.id)) m,
        ];
        _amigos = r['amigos'] == true;
        _apagada = r['apagada'] == true;
        _mesmoAmigos = r['sao_amigos'] == true;
        _porEquipe = r['por_equipe'] == true;
        _cargo = Cargo.daEquipe.contains(r['cargo']) ? '${r['cargo']}' : null;
        _naApp = r['na_app'] == true;
        _silenciada = r['silenciada'] == true;
        _vista = DateTime.tryParse('${r['vista']}')?.toLocal();
        _pronto = true;
        _erro = null;
      });
      if (novas) {
        widget.aoMudar?.call();
        unawaited(Nuvem.i.atualizarNaoLidas());
      }
    } on ErroNuvem catch (e) {
      if (mounted && !_pronto) setState(() => _erro = e.msg);
    }
  }

  Future<void> _lerAntigas() async {
    if (_antigas || !_haMais || _l.isEmpty) return;
    _antigas = true;
    try {
      final r = await Nuvem.i.lerConversa(widget.id, _l.first.em);
      final l = [for (final m in r?['mensagens'] as List? ?? const []) Mensagem(m as Map)];
      if (mounted) setState(() => (_haMais = l.length >= 50, _l = [...l, ..._l]));
    } on ErroNuvem {
      // tenta outra vez ao rolar
    }
    _antigas = false;
  }

  Future<void> _mandar([Jogo? j]) async {
    final t = _campo.text.trim();
    if (j == null && t.isEmpty) return;
    if (j == null && temLink(t)) return setState(() => _nota = tr('As mensagens não podem ter links.'));
    final m = Mensagem.nova(j == null ? t : '', j);
    if (j == null) _campo.clear();
    setState(() => _l = [..._l, m]);
    if (_rolo.hasClients) _rolo.jumpTo(0);
    _foco.requestFocus();
    await _enviar(m);
  }

  Future<void> _enviar(Mensagem m) async {
    setState(() => (m.estado = 1, _nota = null));
    try {
      final em = await Nuvem.i.mandar(m.id, widget.id, m.texto, m.jogoId);
      if (!mounted) return;
      setState(() {
        m
          ..estado = 0
          ..em = em.toLocal();
      });
      widget.aoMudar?.call();
    } on ErroNuvem catch (e) {
      if (!mounted) return;
      setState(() => (m.estado = 2, _nota = e.msg));
    }
  }

  Future<void> _escolherJogo() async {
    final j = await folha<Jogo>(context, tr('Enviar um jogo'), (_) => const EscolherJogo());
    if (j != null && mounted) await _mandar(j);
  }

  void _opcoes() => folha<void>(context, '@${widget.usuario}', (d) {
        Widget o(String ic, String n, String? t, VoidCallback f, {bool perigo = false}) => LinhaMenu(ic, n, texto: t, margem: 2, cor: perigo ? Cores.erro : null, fim: const SizedBox.shrink(), aoTocar: () {
              Navigator.pop(d);
              f();
            });
        return Column(children: [
          o(Ic.pessoa, tr('Ver o perfil'), null, () => abrirPerfil(context, widget.usuario)),
          o(Ic.mudo, _silenciada ? tr('Ligar os avisos') : tr('Silenciar'), _silenciada ? null : tr('Sem avisos desta pessoa'), () async {
            if (await tentar(context, () => Nuvem.i.mudarConversa(widget.id, silenciar: !_silenciada)) && mounted) {
              setState(() => _silenciada = !_silenciada);
              widget.aoMudar?.call();
            }
          }),
          o(Ic.lixo, tr('Apagar a conversa'), tr('Só para você'), () async {
            if (!await confirmar(context, tr('Apagar a conversa?'), tr('As mensagens somem para você. @{0} continua a vê-las.', [widget.usuario]), tr('Apagar')) || !mounted) return;
            if (await tentar(context, () => Nuvem.i.mudarConversa(widget.id, apagar: true)) && mounted) {
              widget.aoMudar?.call();
              widget.aoFechar();
            }
          }),
          o(Ic.bandeira, tr('Denunciar'), tr('Envia as últimas 20 mensagens à equipe'), () => denunciar(context, 'conversa', widget.id, tr('esta conversa')), perigo: true),
          o(Ic.bloquear, tr('Bloquear @{0}', [widget.usuario]), tr('Deixa de poder escrever a você'), () async {
            if (await bloquearPessoa(context, widget.id, widget.usuario) && mounted) {
              widget.aoMudar?.call();
              widget.aoFechar();
            }
          }, perigo: true),
        ]);
      });

  Widget _balao(Mensagem m, bool ultimaMinha) {
    final j = m.jogo;
    final conteudo = m.temJogo
        ? Toque(
            raio: 18,
            aoTocar: j == null
                ? null
                : () => tentar(context, () async {
                      final x = await Jogos.i.porCodigo('${j['codigo']}');
                      if (!mounted) return;
                      x == null ? aviso(context, tr('Este jogo já não está na Veyra.')) : abrirJogo(context, x);
                    }),
            nome: j == null ? null : tr('Jogo {0}, de @{1}', [j['titulo'], j['autor']]),
            child: Container(
              width: 250,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(18)),
              child: j == null
                  ? Padding(padding: const EdgeInsets.all(14), child: Text(tr('Este jogo já não está na Veyra.'), style: apagado))
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(
                        height: 130,
                        child: '${j['capa']}'.startsWith(Nuvem.pastaPublica) ? Image(image: ResizeImage(ImagemNuvem('${j['capa']}'), width: 600), fit: BoxFit.cover, excludeFromSemantics: true, errorBuilder: (_, __, ___) => ColoredBox(color: Cores.cartao2)) : ColoredBox(color: Cores.cartao2),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
                        child: Row(children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${j['titulo']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: forte), Text('@${j['autor']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))])),
                          Icone(Ic.tocar, cor: Cores.menta, cheio: true),
                        ]),
                      ),
                    ]),
            ),
          )
        : Container(
            constraints: BoxConstraints(maxWidth: telaLarga(context) ? 460 : 284),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: m.minha ? Cores.mentaFundo : Cores.cartao,
              borderRadius: BorderRadius.circular(18).copyWith(bottomRight: m.minha ? const Radius.circular(6) : null, bottomLeft: m.minha ? null : const Radius.circular(6)),
            ),
            child: SelectableText(m.texto, style: const TextStyle(fontSize: 16, height: 1.36)),
          );
    final vista = ultimaMinha && _vista != null && !_vista!.isBefore(m.em);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 9),
      child: Column(crossAxisAlignment: m.minha ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        Opacity(opacity: m.estado == 1 ? 0.6 : 1, child: conteudo),
        if (m.estado == 2)
          TextButton(style: TextButton.styleFrom(foregroundColor: Cores.erro, minimumSize: const Size(44, 36)), onPressed: () => _enviar(m), child: Text(tr('Não foi. Tentar de novo')))
        else if (ultimaMinha || m == _l.last)
          Padding(padding: const EdgeInsets.fromLTRB(6, 4, 6, 0), child: Text(m.estado == 1 ? tr('Enviando…') : (vista ? tr('{0}, vista', [_hora(m.em)]) : _hora(m.em)), style: TextStyle(fontSize: 13, color: Cores.texto2))),
      ]),
    );
  }

  Widget _novosAmigos() {
    final eu = Nuvem.i.usuario ?? '';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 152,
              height: 84,
              child: Stack(children: [
                Foto(eu, Posts.i.fotoDe(eu), tamanho: 84),
                Positioned(right: 0, child: Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(color: Cores.fundo, shape: BoxShape.circle), child: Foto(widget.usuario, Posts.i.fotoDe(widget.usuario), tamanho: 76))),
              ]),
            ),
            const SizedBox(height: 16),
            Text(tr('Agora vocês são amigos'), textAlign: TextAlign.center, style: titulo(22)),
            const SizedBox(height: 6),
            Text(tr('Você e @{0} seguem-se um ao outro. Já podem conversar e mandar jogos.', [widget.usuario]), textAlign: TextAlign.center, style: apagado.copyWith(fontSize: 15.5, height: 1.4)),
            const SizedBox(height: 18),
            Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
              Botao(tr('Dizer olá'), principal: false, altura: 46, aoTocar: () {
                _campo.text = tr('Olá!');
                _mandar();
              }),
              Botao(tr('Mandar um jogo'), icone: Ic.controle, principal: false, altura: 46, aoTocar: _escolherJogo),
            ]),
          ]),
        ),
      ),
    );
  }

  /// Quem e da equipe diz sempre que e, e lembra que nunca pede senhas.
  Widget _daEquipe() => Padding(
        padding: const EdgeInsets.fromLTRB(28, 14, 28, 6),
        child: Text(
          _cargo != null && !(_porEquipe && Nuvem.i.nivel >= 1)
              ? (_porEquipe && !_mesmoAmigos ? tr('@{0} é da equipe da Veyra e abriu esta conversa. A equipe nunca pede senhas nem códigos.', [widget.usuario]) : tr('@{0} é da equipe da Veyra. A equipe nunca pede senhas nem códigos.', [widget.usuario]))
              : tr('Você abriu esta conversa como equipe. A pessoa vê o seu cargo.'),
          textAlign: TextAlign.center,
          style: apagado.copyWith(fontSize: 14, height: 1.4),
        ),
      );

  Widget _mensagens() {
    if (_erro != null) return Falhou(_erro!, deNovo: _ler);
    if (!_pronto) return const Center(child: Carregando());
    if (_l.isEmpty) return _mesmoAmigos && _amigos ? _novosAmigos() : Center(child: Padding(padding: const EdgeInsets.all(30), child: Text(_amigos ? tr('Diga olá a @{0}.', [widget.usuario]) : '', textAlign: TextAlign.center, style: apagado.copyWith(fontSize: 16))));
    final minha = _l.lastIndexWhere((m) => m.minha);
    return ListView.builder(
      controller: _rolo,
      reverse: true,
      padding: const EdgeInsets.only(top: 16, bottom: 6),
      itemCount: _l.length,
      itemBuilder: (_, r) {
        final i = _l.length - 1 - r, m = _l[i];
        final dia = i == 0 || _dia(_l[i - 1].em) != _dia(m.em);
        return Column(key: ValueKey(m.id), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (dia) Padding(padding: const EdgeInsets.fromLTRB(0, 8, 0, 14), child: Text(_dia(m.em), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Cores.texto2))),
          _balao(m, i == minha),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          padding: EdgeInsets.fromLTRB(widget.voltar ? 8 : 20, 10, 12, 10),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Cores.linha))),
          child: Row(children: [
            if (widget.voltar) ...[BotaoIcone(Ic.voltar, tr('Voltar'), aoTocar: widget.aoFechar), const SizedBox(width: 4)],
            Expanded(
              child: Toque(
                aoTocar: () => abrirPerfil(context, widget.usuario),
                nome: tr('Perfil de @{0}', [widget.usuario]),
                child: Row(children: [
                  Foto(widget.usuario, Posts.i.fotoDe(widget.usuario), tamanho: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(child: NomeDe(widget.usuario, estilo: forte.copyWith(fontSize: 16), mexe: true)),
                        if (_cargo != null) Padding(padding: const EdgeInsets.only(left: 8), child: EtiquetaCargo(_cargo!, toca: false)),
                      ]),
                      if (_naApp) Text(tr('Na app agora'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Cores.menta)),
                    ]),
                  ),
                ]),
              ),
            ),
            BotaoIcone(Ic.pontos, tr('Mais opções'), aoTocar: _opcoes),
          ]),
        ),
        if (_pronto && (_cargo != null || (_porEquipe && Nuvem.i.nivel >= 1 && !_mesmoAmigos))) _daEquipe(),
        Expanded(child: _mensagens()),
        if (_nota != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Semantics(liveRegion: true, child: Align(alignment: Alignment.centerLeft, child: Text(_nota!, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Cores.erro)))),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: Cores.linha))),
          child: !_amigos && _pronto
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                  child: Row(children: [Expanded(child: Text(_apagada ? tr('Esta conta foi apagada.') : tr('Para conversar, vocês têm de se seguir um ao outro.'), style: apagado)), const SizedBox(width: 12), if (!_apagada) BotaoSeguir(id: widget.id, usuario: widget.usuario, principal: true, aoMudar: (_) => _ler())]),
                )
              : Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  SizedBox(height: 48, child: BotaoIcone(Ic.controle, tr('Enviar um jogo'), aoTocar: _escolherJogo)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _campo,
                      focusNode: _foco,
                      maxLength: 1000,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: telaLarga(context) ? TextInputAction.send : TextInputAction.newline,
                      onChanged: (_) {
                        if (_nota != null) setState(() => _nota = null);
                      },
                      onSubmitted: (_) => _mandar(),
                      decoration: InputDecoration(hintText: tr('Mensagem'), counterText: ''),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Toque(
                    aoTocar: _mandar,
                    nome: tr('Enviar'),
                    child: Container(width: 48, height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.menta, borderRadius: BorderRadius.circular(12)), child: Icone(Ic.enviar, cor: Cores.sobreMenta)),
                  ),
                ]),
        ),
      ]);
}

/// Os meus jogos no ar, os que joguei e os guardados. Devolve o escolhido.
class EscolherJogo extends StatefulWidget {
  const EscolherJogo({super.key, this.soMeus = false});
  final bool soMeus;

  @override
  State<EscolherJogo> createState() => _EscolherJogoState();
}

class _EscolherJogoState extends State<EscolherJogo> {
  List<Jogo>? _l;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final meus = await Jogos.i.buscar('autor=eq.${Nuvem.i.usuarioId}&no_ar=is.true&retirado=is.false${widget.soMeus ? '&publico=is.true' : ''}');
      final l = [...meus];
      if (!widget.soMeus) {
        for (final j in [...Jogos.i.continuar.where((j) => j.publico), ...await Jogos.i.guardados()]) {
          if (!l.any((x) => x.id == j.id)) l.add(j);
        }
      }
      if (mounted) setState(() => _l = l);
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    if (_erro != null) return Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Text(tr(_erro!), style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700)));
    if (l == null) return const Carregando();
    if (l.isEmpty) return Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(widget.soMeus ? tr('Ainda não tem jogos públicos.') : tr('Os jogos que publicar, jogar ou guardar aparecem aqui.'), style: apagado));
    return Column(children: [
      for (final j in l.take(20))
        Toque(
          aoTocar: () => Navigator.of(context).pop(j),
          nome: j.titulo,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(11), child: SizedBox(width: 92, height: 58, child: CapaPost(j, largura: 300, sinal: 22))),
              const SizedBox(width: 13),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(j.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte), Text('@${j.autor}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2))])),
            ]),
          ),
        ),
    ]);
  }
}
