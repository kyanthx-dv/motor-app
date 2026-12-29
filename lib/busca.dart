import 'dart:async';

import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'icones.dart';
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
      final (a, b) = await (Nuvem.i.procurarPessoas(t), Posts.i.procurar(t)).wait;
      if (!mounted || t != _texto) return;
      setState(() {
        _pessoas = a;
        _posts = b;
        _carregando = false;
      });
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?)> catch (e) {
      if (!mounted || t != _texto) return;
      final x = (e.errors.$1 ?? e.errors.$2)?.error;
      setState(() {
        _erro = x is ErroNuvem ? x.msg : 'A busca falhou.';
        _carregando = false;
      });
    }
  }

  Widget _gente(Map<String, dynamic> g) => LinhaPessoa(id: g['id'] as String, usuario: g['usuario'] as String, nome: g['nome'] as String?, foto: g['avatar'] as String?);

  Widget _corpo() {
    if (_texto.length < 2) {
      if (_novas.isEmpty) return const Vazio(titulo_: 'Procure por pessoas ou posts', texto: 'Escreva pelo menos 2 letras.');
      return ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 32), children: [Text('Chegaram há pouco', style: titulo(19)), const SizedBox(height: 6), for (final g in _novas) _gente(g)]);
    }
    if (_carregando) return const Align(alignment: Alignment.topCenter, child: Carregando());
    if (_erro != null) return Falhou(_erro!, deNovo: _procurar);
    final pessoas = _aba == 2 ? const <Map<String, dynamic>>[] : _pessoas, posts = _aba == 1 ? const <Post>[] : _posts;
    if (pessoas.isEmpty && posts.isEmpty) return Vazio(triste: true, titulo_: 'Nada com "$_texto"', texto: 'Tente outra palavra ou só parte do nome.');
    return ListView(padding: const EdgeInsets.fromLTRB(18, 18, 18, 32), children: [
      if (pessoas.isNotEmpty) ...[
        if (_aba == 0) Text('Pessoas', style: titulo(19)),
        for (final g in pessoas) _gente(g),
        const SizedBox(height: 22),
      ],
      if (posts.isNotEmpty) ...[if (_aba == 0) Text('Posts', style: titulo(19)), for (final p in posts) LinhaPost(p)],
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
                    BotaoIcone(Ic.voltar, 'Voltar', aoTocar: () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        autofocus: true,
                        onChanged: _mudou,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(hintText: 'Nome, @usuário ou título', prefixIcon: Padding(padding: const EdgeInsets.all(12), child: Icone(Ic.buscar, cor: Cores.texto2))),
                      ),
                    ),
                  ]),
                ),
                if (_texto.length >= 2) SizedBox(width: double.infinity, child: Abas(const ['Tudo', 'Pessoas', 'Posts'], _aba, (n) => setState(() => _aba = n))),
                Expanded(child: _corpo()),
              ]),
            ),
          ),
        ),
      );
}
