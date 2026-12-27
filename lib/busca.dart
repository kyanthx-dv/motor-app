import 'dart:async';

import 'package:flutter/material.dart';

import 'cartoes.dart';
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

  Widget _corpo() {
    if (_texto.length < 2) return const Vazio(icone: Icons.search_rounded, titulo_: 'Procure por pessoas ou posts', texto: 'Escreva pelo menos 2 letras.');
    if (_carregando) return const Carregando();
    if (_erro != null) return Falhou(_erro!, deNovo: _procurar);
    if (_pessoas.isEmpty && _posts.isEmpty) return Vazio(icone: Icons.search_off_rounded, titulo_: 'Nada com "$_texto"', texto: 'Tente outra palavra ou só parte do nome.');
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      if (_pessoas.isNotEmpty) ...[
        Text('Pessoas', style: titulo(19)),
        const SizedBox(height: 6),
        for (final g in _pessoas) LinhaPessoa(id: g['id'] as String, usuario: g['usuario'] as String, nome: g['nome'] as String?, foto: g['avatar'] as String?),
        const SizedBox(height: 22),
      ],
      if (_posts.isNotEmpty) ...[Text('Posts', style: titulo(19)), const SizedBox(height: 10), GradePosts(_posts)],
    ]);
  }

  @override
  Widget build(BuildContext context) => Pagina(
        nome: 'Buscar',
        largura: 860,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(autofocus: true, onChanged: _mudou, textInputAction: TextInputAction.search, decoration: const InputDecoration(hintText: 'Nome, @usuário ou título', prefixIcon: Icon(Icons.search_rounded, color: Cores.texto2))),
          ),
          Expanded(child: _corpo()),
        ]),
      );
}
