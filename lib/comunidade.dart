import 'package:flutter/material.dart';

import 'busca.dart';
import 'cartoes.dart';
import 'config.dart';
import 'icones.dart';
import 'novo_post.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

class Comunidade extends StatefulWidget {
  const Comunidade({super.key});

  @override
  State<Comunidade> createState() => _ComunidadeState();
}

class _ComunidadeState extends State<Comunidade> {
  int _filtro = 0;

  bool _passa(Post p) => switch (_filtro) {
        1 => Posts.i.sigo.contains(p.autorId),
        2 => p.video,
        3 => !p.video && p.midia != null,
        _ => true,
      };

  Widget _lista() {
    final p = Posts.i;
    if (p.carregando && !p.carregou) return const MuralVazio();
    if (p.erro != null && !p.carregou) return Falhou(p.erro!, deNovo: p.carregar);
    final l = p.lista.where(_passa).toList();
    if (l.isNotEmpty) return Mural(l);
    void novo() => novoPost(context);
    return switch (_filtro) {
      1 => Vazio(titulo_: 'Nada de quem você segue', texto: 'Siga pessoas e o que elas publicarem aparece aqui.', acao: 'Encontrar pessoas', aoTocar: () => abrir<void>(context, const Busca())),
      2 => Vazio(titulo_: 'Ainda não há vídeos', texto: 'Mostre um pedaço do seu jogo em vídeo.', acao: 'Publicar vídeo', aoTocar: novo),
      3 => Vazio(titulo_: 'Ainda não há imagens', texto: 'Mostre uma imagem do que você está fazendo.', acao: 'Publicar imagem', aoTocar: novo),
      _ => Vazio(titulo_: 'A comunidade está começando', texto: 'Seja a primeira pessoa a publicar.', acao: 'Publicar o primeiro post', aoTocar: novo),
    };
  }

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context), m = largo ? 36.0 : 18.0;
    final publicar = Botao('Publicar', icone: Ic.mais, altura: largo ? 48 : 54, aoTocar: () => novoPost(context));
    return Stack(children: [
      Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(m, (largo ? 24 : 8) + MediaQuery.paddingOf(context).top, largo ? m : 8, largo ? 8 : 2),
          child: Row(children: [
            Expanded(child: Semantics(header: true, child: Text('Comunidade', style: titulo(largo ? 32 : 25)))),
            if (largo) ...[BotaoIcone(Ic.buscar, 'Buscar', aoTocar: () => abrir<void>(context, const Busca())), const SizedBox(width: 12), publicar] else ...[
              BotaoIcone(Ic.buscar, 'Buscar', aoTocar: () => abrir<void>(context, const Busca())),
              BotaoIcone(Ic.config, 'Configurações', aoTocar: () => abrir<void>(context, const Config())),
            ],
          ]),
        ),
        SizedBox(width: double.infinity, child: Abas(const ['Para você', 'Seguindo', 'Vídeos', 'Imagens'], _filtro, (n) => setState(() => _filtro = n), margem: m)),
        Expanded(
          child: ListenableBuilder(
            listenable: Posts.i,
            builder: (_, __) => RefreshIndicator(onRefresh: Posts.i.carregar, child: ListView(key: PageStorageKey(_filtro), padding: EdgeInsets.fromLTRB(m, largo ? 24 : 16, m, 96), children: [_lista()])),
          ),
        ),
      ]),
      if (!largo) Positioned(right: 18, bottom: 18, child: publicar),
    ]);
  }
}
