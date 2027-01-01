import 'dart:async';

import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'etiquetas.dart';
import 'icones.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'prefs.dart';
import 'tema.dart';

class Busca extends StatefulWidget {
  const Busca({super.key});

  @override
  State<Busca> createState() => _BuscaState();
}

class _BuscaState extends State<Busca> {
  Timer? _espera;
  int _aba = 0;
  List<Map<String, dynamic>> _novas = [];

  @override
  void initState() {
    super.initState();
    Nuvem.i.pessoasNovas().then((l) {
      if (mounted) setState(() => _novas = [for (final g in l) if (g['id'] != Nuvem.i.usuarioId) g]);
    }, onError: (Object _) {}); // sem internet fica so o convite; a busca mostra o erro
    Jogos.i.buscar('publico=is.true&no_ar=is.true&retirado=is.false', ordem: 'jogadas.desc').then((l) {
      if (mounted) setState(() => _mais = l.where((j) => j.jogadas > 0).take(5).toList());
    }, onError: (Object _) {});
    _verGente();
  }

  /// Os mais jogados, e os que tem gente agora.
  List<Jogo> _mais = [], _vivos = [];
  Map<String, int> _gentes = {};
  final _campo = TextEditingController();

  Future<void> _verGente() async {
    try {
      final g = await Nuvem.i.comGente();
      if (g.isEmpty) return;
      final l = await Jogos.i.buscar('id=in.(${g.keys.join(',')})')
        ..sort((a, b) => (g[b.id] ?? 0) - (g[a.id] ?? 0));
      if (mounted) setState(() => (_gentes = g, _vivos = l));
    } on ErroNuvem {
      // sem internet, esta parte nao aparece
    }
  }

  /// So fica guardada a busca que levou a algum lado.
  void _lembrar() {
    final t = _texto;
    if (t.length < 2 || Prefs.i.buscas.firstOrNull == t) return;
    Prefs.i.mudar(() => Prefs.i.buscas = [t, ...Prefs.i.buscas.where((x) => x.toLowerCase() != t.toLowerCase())].take(6).toList());
  }

  void _repetir(String t) {
    _campo.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    _mudou(t);
  }

  String _texto = '';
  bool _carregando = false;
  String? _erro;
  List<Map<String, dynamic>> _pessoas = [];
  List<Post> _posts = [];
  List<Jogo> _jogos = [];

  @override
  void dispose() {
    _espera?.cancel();
    _campo.dispose();
    super.dispose();
  }

  void _mudou(String t) {
    _espera?.cancel();
    setState(() {
      _texto = t.trim();
      _carregando = _texto.length >= 2;
    });
    // Espera a pessoa parar de escrever, para nao pedir a cada letra.
    if (_texto.length >= 2) _espera = Timer(const Duration(milliseconds: 350), _procurar);
  }

  Future<void> _procurar() async {
    final t = _texto;
    setState(() {
      _erro = null;
      _carregando = true;
    });
    try {
      // Com # so o que tem essa hashtag.
      if (reEtiqueta.firstMatch(t) case final m? when m.start == 0 && m.end == t.length) {
        final f = 'etiquetas=cs.${Uri.encodeQueryComponent('{${m.group(1)!.toLowerCase()}}')}';
        final j = await Jogos.i.buscar('publico=is.true&no_ar=is.true&retirado=is.false&$f'), p = await Posts.i.buscar(f);
        if (!mounted || t != _texto) return;
        setState(() => (_pessoas = [], _posts = p, _jogos = j, _carregando = false));
        return;
      }
      // Um codigo abre logo o jogo, mesmo os que so se jogam com ele.
      if (Nuvem.reCodigo.hasMatch(t.toUpperCase())) {
        final j = await Jogos.i.porCodigo(t);
        if (!mounted || t != _texto) return;
        if (j != null) {
          setState(() {
            _pessoas = [];
            _posts = [];
            _jogos = [j];
            _carregando = false;
          });
          return;
        }
      }
      final (a, b, c) = await (Nuvem.i.procurarPessoas(t), Posts.i.procurar(t), Jogos.i.procurar(t)).wait;
      if (!mounted || t != _texto) return;
      setState(() {
        _pessoas = a;
        _posts = b;
        _jogos = c;
        _carregando = false;
      });
    } on ErroNuvem catch (e) {
      if (!mounted || t != _texto) return;
      setState(() {
        _erro = e.msg;
        _carregando = false;
      });
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?, AsyncError?)> catch (e) {
      if (!mounted || t != _texto) return;
      final x = (e.errors.$1 ?? e.errors.$2 ?? e.errors.$3)?.error;
      setState(() {
        _erro = x is ErroNuvem ? x.msg : tr('A busca falhou.');
        _carregando = false;
      });
    }
  }

  Widget _gente(Map<String, dynamic> g) => LinhaPessoa(id: g['id'] as String, usuario: g['usuario'] as String, nome: g['nome'] as String?, foto: g['avatar'] as String?);

  Widget _corpo() {
    if (_texto.length < 2) {
      final antes = Prefs.i.buscas;
      if (_novas.isEmpty && _mais.isEmpty && _vivos.isEmpty && antes.isEmpty) return Vazio(titulo_: tr('Procure jogos, pessoas ou posts'), texto: tr('Escreva pelo menos 2 letras, ou o código que recebeu.'));
      return ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 32), children: [
        if (antes.isNotEmpty) ...[
          Row(children: [
            Expanded(child: Text(tr('Buscas recentes'), style: titulo(19))),
            TextButton(onPressed: () => setState(() => Prefs.i.mudar(() => Prefs.i.buscas = [])), child: Text(tr('Limpar'))),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 9, runSpacing: 9, children: [
            for (final t in antes)
              Toque(
                aoTocar: () => _repetir(t),
                raio: 21,
                nome: tr('Buscar {0}', [t]),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 42),
                  padding: const EdgeInsets.fromLTRB(13, 9, 16, 9),
                  decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(21)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [Icone(Ic.relogio, tamanho: 18, cor: Cores.texto2), const SizedBox(width: 8), Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte))]),
                ),
              ),
          ]),
          const SizedBox(height: 24),
        ],
        if ([for (final j in _vivos) if (!_mais.any((x) => x.id == j.id)) j] case final vivos when vivos.isNotEmpty) ...[Text(tr('Com gente jogando'), style: titulo(19)), for (final j in vivos) LinhaJogo(j, agora: _gentes[j.id] ?? 0), const SizedBox(height: 22)],
        if (_mais.isNotEmpty) ...[
          Text(tr('Mais jogados'), style: titulo(19)),
          for (final (i, j) in _mais.indexed)
            Row(children: [
              SizedBox(width: 34, child: Text('${i + 1}', style: titulo(20).copyWith(color: i == 0 ? Cores.ambar : Cores.texto2))),
              Expanded(child: LinhaJogo(j, agora: _gentes[j.id] ?? 0)),
            ]),
          const SizedBox(height: 22),
        ],
        if (_novas.isNotEmpty) ...[Text(tr('Chegaram há pouco'), style: titulo(19)), const SizedBox(height: 6), for (final g in _novas) _gente(g)],
      ]);
    }
    if (_carregando) return const Align(alignment: Alignment.topCenter, child: Carregando());
    if (_erro != null) return Falhou(_erro!, deNovo: _procurar);
    final pessoas = _aba == 0 || _aba == 2 ? _pessoas : const <Map<String, dynamic>>[], posts = _aba == 0 || _aba == 3 ? _posts : const <Post>[], jogos = _aba <= 1 ? _jogos : const <Jogo>[];
    if (pessoas.isEmpty && posts.isEmpty && jogos.isEmpty) return Vazio(triste: true, titulo_: tr('Nada com "{0}"', [_texto]), texto: tr('Tente outra palavra ou só parte do nome.'));
    return ListView(padding: const EdgeInsets.fromLTRB(18, 18, 18, 32), children: [
      if (jogos.isNotEmpty) ...[if (_aba == 0) Text(tr('Jogos'), style: titulo(19)), for (final j in jogos) LinhaJogo(j), const SizedBox(height: 22)],
      if (pessoas.isNotEmpty) ...[
        if (_aba == 0) Text(tr('Pessoas'), style: titulo(19)),
        for (final g in pessoas) _gente(g),
        const SizedBox(height: 22),
      ],
      if (posts.isNotEmpty) ...[if (_aba == 0) Text(tr('Posts'), style: titulo(19)), for (final p in posts) LinhaPost(p)],
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 18, 6),
                  child: Row(children: [
                    BotaoIcone(Ic.voltar, tr('Voltar'), aoTocar: () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        autofocus: true,
                        controller: _campo,
                        onSubmitted: (_) => _lembrar(),
                        onChanged: _mudou,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(hintText: tr('Jogo, pessoa, ID ou código'), prefixIcon: Padding(padding: const EdgeInsets.all(12), child: Icone(Ic.buscar, cor: Cores.texto2))),
                      ),
                    ),
                  ]),
                ),
                if (_texto.length >= 2) SizedBox(width: double.infinity, child: Abas([tr('Tudo'), tr('Jogos'), tr('Pessoas'), tr('Posts')], _aba, (n) => setState(() => _aba = n))),
                Expanded(child: Listener(onPointerUp: (_) => _lembrar(), child: _corpo())),
              ]),
            ),
          ),
        ),
      );
}
