import 'package:flutter/material.dart';

import 'busca.dart';
import 'cartoes.dart';
import 'icones.dart';
import 'lingua.dart';
import 'novo_post.dart';
import 'pecas.dart';
import 'posts.dart';
import 'subabas.dart';
import 'tema.dart';
import 'topo.dart';
import 'video.dart';

class Comunidade extends StatefulWidget {
  const Comunidade({super.key});

  @override
  State<Comunidade> createState() => _ComunidadeState();
}

class _ComunidadeState extends State<Comunidade> {
  int _filtro = 0;

  bool _passa(Post p) => switch (_filtro) {
        1 => p.video,
        2 => !p.video && p.midia != null,
        3 => Posts.i.sigo.contains(p.autorId),
        _ => true,
      };

  Widget _lista() {
    final p = Posts.i;
    if (p.carregando && !p.carregou) return const MuralVazio();
    if (p.erro != null && !p.carregou) return Falhou(p.erro!, deNovo: p.carregar);
    final l = p.lista.where(_passa).toList();
    if (l.isNotEmpty) return Mural(l, aoTocar: _filtro == 1 ? (p) => abrir<void>(context, Videos(primeiro: p.id)) : null);
    void novo() => novoPost(context);
    return switch (_filtro) {
      3 => Vazio(titulo_: tr('Nada de quem você segue'), texto: tr('Siga pessoas e o que elas publicarem aparece aqui.'), acao: tr('Encontrar pessoas'), aoTocar: () => abrir<void>(context, const Busca())),
      1 => Vazio(titulo_: tr('Ainda não há vídeos'), texto: tr('Mostre um pedaço do seu jogo em vídeo.'), acao: tr('Publicar vídeo'), aoTocar: novo),
      2 => Vazio(titulo_: tr('Ainda não há imagens'), texto: tr('Mostre uma imagem do que você está fazendo.'), acao: tr('Publicar imagem'), aoTocar: novo),
      _ => Vazio(titulo_: tr('A comunidade está começando'), texto: tr('Seja a primeira pessoa a publicar.'), acao: tr('Publicar o primeiro post'), aoTocar: novo),
    };
  }

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context), m = largo ? 36.0 : 18.0;
    return Stack(children: [
      Column(children: [
        if (!largo)
          Topo(tr('Comunidade'))
        else
          Padding(
            padding: EdgeInsets.fromLTRB(m, 24, m, 8),
            child: Row(children: [
              Expanded(child: Semantics(header: true, child: Text(tr('Comunidade'), style: titulo(32)))),
              BotaoIcone(Ic.buscar, tr('Buscar'), aoTocar: () => abrir<void>(context, const Busca())),
              const SizedBox(width: 12),
              Botao(tr('Publicar'), icone: Ic.mais, altura: 48, aoTocar: () => novoPost(context)),
            ]),
          ),
        SizedBox(width: double.infinity, child: Abas([tr('Para você'), tr('Vídeos'), tr('Imagens'), tr('Seguindo')], _filtro, (n) => setState(() => _filtro = n), margem: m)),
        Expanded(
          child: Deslizavel(total: 4, atual: _filtro, mudar: (n) => setState(() => _filtro = n), child: ListenableBuilder(
            listenable: Posts.i,
            builder: (_, __) => RefreshIndicator(onRefresh: Posts.i.carregar, child: ListView(key: PageStorageKey(_filtro), padding: EdgeInsets.fromLTRB(m, largo ? 24 : 16, m, 96 + MediaQuery.paddingOf(context).bottom), children: [_lista()])),
          )),
        ),
      ]),
      if (!largo) Positioned(right: 16, bottom: 10 + MediaQuery.paddingOf(context).bottom, child: Toque(aoTocar: () => novoPost(context), nome: tr('Publicar'), raio: 18, child: Container(width: 58, height: 58, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.menta, borderRadius: BorderRadius.circular(18), boxShadow: [BoxShadow(color: Cores.mentaEscura, offset: const Offset(0, 3))]), child: Icone(Ic.mais, tamanho: 28, cor: Cores.sobreMenta)))),
    ]);
  }
}
