import 'dart:async';

import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'icones.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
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
      if (_novas.isEmpty) return Vazio(titulo_: tr('Procure jogos, pessoas ou posts'), texto: tr('Escreva pelo menos 2 letras, ou o código que recebeu.'));
      return ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 32), children: [Text(tr('Chegaram há pouco'), style: titulo(19)), const SizedBox(height: 6), for (final g in _novas) _gente(g)]);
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
                        onChanged: _mudou,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(hintText: tr('Jogo, @usuário, ID ou código'), prefixIcon: Padding(padding: const EdgeInsets.all(12), child: Icone(Ic.buscar, cor: Cores.texto2))),
                      ),
                    ),
                  ]),
                ),
                if (_texto.length >= 2) SizedBox(width: double.infinity, child: Abas([tr('Tudo'), tr('Jogos'), tr('Pessoas'), tr('Posts')], _aba, (n) => setState(() => _aba = n))),
                Expanded(child: _corpo()),
              ]),
            ),
          ),
        ),
      );
}
