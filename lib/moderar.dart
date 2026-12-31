import 'dart:async';

import 'package:flutter/material.dart';

import 'cartoes.dart';
import 'equipe.dart';
import 'icones.dart';
import 'imagem.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'privacidade.dart';
import 'tema.dart';

void abrirModeracao(BuildContext c) => abrir<void>(c, const Moderacao());

/// As denuncias. So a equipe chega aqui, e o servidor confirma cada pedido.
class Moderacao extends StatefulWidget {
  const Moderacao({super.key});

  @override
  State<Moderacao> createState() => _ModeracaoState();
}

class _ModeracaoState extends State<Moderacao> {
  int _aba = 0, _vez = 0;
  List<Map<String, dynamic>>? _l;
  String? _erro;
  final _ocupadas = <String>{};

  @override
  void initState() {
    super.initState();
    // Se um arquivo de antes ficou por apagar, vai agora.
    unawaited(Nuvem.i.apagarRemovidos());
    _ler();
  }

  Future<void> _ler() async {
    final vez = ++_vez;
    try {
      final l = await Nuvem.i.denuncias(_aba == 0);
      if (mounted && vez == _vez) setState(() => (_l = l, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted && vez == _vez) setState(() => _erro = e.msg);
    }
  }

  Future<void> _fazer(Map<String, dynamic> d, String acao) async {
    final u = '@${d['dono_nome'] ?? '?'}';
    if (acao != 'bem') {
      final (t, x, s) = acao == 'suspender'
          ? (tr('Suspender {0} por 7 dias?', [u]), tr('O que foi denunciado sai, e a pessoa não pode publicar, comentar nem conversar durante 7 dias. Ela é avisada.'), tr('Suspender'))
          : (tr('Remover?'), switch (d['alvo_tipo']) {
              'jogo' => tr('O jogo sai do ar para todos. {0} é avisado.', [u]),
              'perfil' => tr('O nome, a foto, o texto e as redes do perfil voltam ao começo. {0} é avisado.', [u]),
              'conversa' => tr('As mensagens de {0} que vieram na denúncia são apagadas. {0} é avisado.', [u]),
              _ => tr('É apagado para todos e não dá para desfazer. {0} é avisado.', [u]),
            }, tr('Remover'));
      if (!await confirmar(context, t, x, s) || !mounted) return;
    }
    final id = '${d['id']}';
    setState(() => _ocupadas.add(id));
    final deu = await tentar(context, () => Nuvem.i.moderar(id, acao));
    if (!mounted) return;
    setState(() => _ocupadas.remove(id));
    // O que saiu do servidor sai tambem das listas deste aparelho, sem esperar pela proxima leitura.
    if (deu && acao != 'bem') {
      if (d['alvo_tipo'] == 'post') unawaited(Posts.i.tirar('${d['alvo_id']}').then((_) => Posts.i.carregar()));
      if (d['alvo_tipo'] == 'jogo') unawaited(Jogos.i.carregar());
    }
    if (deu) aviso(context, acao == 'bem' ? tr('Fechada, sem mexer em nada.') : tr('Feito. A pessoa foi avisada.'));
    await _ler();
  }

  /// Na ficha escreve-se a pessoa, e ve-se o que ja teve.
  void _ficha(String usuario) => abrir<void>(context, PessoasTela(texto: usuario));

  static String _onde(Object? t) => switch (t) {
        'post' => tr('num post'),
        'jogo' => tr('num jogo'),
        'comentario' => tr('num comentário'),
        'conversa' => tr('numa conversa'),
        'perfil' => tr('no perfil'),
        _ => tr('pedido de ajuda'),
      };

  Widget _conteudo(Map<String, dynamic> d) {
    final c = d['copia'] as Map? ?? const {};
    Widget t(Object? x, {TextStyle? s}) => '${x ?? ''}'.trim().isEmpty ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(top: 4), child: SelectableText('$x', style: s ?? const TextStyle(fontSize: 15.5, height: 1.4)));
    if (d['alvo_tipo'] == 'conversa') {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final m in (c['mensagens'] as List? ?? const []).cast<Map>())
          Align(
            alignment: m['dono'] == true ? Alignment.centerLeft : Alignment.centerRight,
            child: Container(
              margin: const EdgeInsets.only(top: 6),
              constraints: const BoxConstraints(maxWidth: 300),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: m['dono'] == true ? Cores.cartao2 : Cores.fundo, borderRadius: BorderRadius.circular(12)),
              child: SelectableText('${m['texto']}'.isEmpty ? tr('Mandou um jogo') : '${m['texto']}'),
            ),
          ),
      ]);
    }
    final m = (c['extras'] as Map?)?['m'] ?? c['avatar'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      t(c['titulo'] ?? c['nome'], s: forte.copyWith(fontSize: 16)),
      t(c['texto'] ?? c['bio']),
      t(c['agradecimento']),
      if (m is String && m.startsWith(Nuvem.pastaPublica) && !m.endsWith('.mp4') && !m.endsWith('.webm') && !m.endsWith('.mov'))
        Padding(padding: const EdgeInsets.only(top: 10), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(height: 150, child: Image(image: ResizeImage(ImagemNuvem(m), width: 600), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())))),
      if (d['alvo_tipo'] == 'jogo' && c['codigo'] != null)
        TextButton(
          onPressed: () => tentar(context, () async {
            final j = await Jogos.i.porCodigo('${c['codigo']}');
            if (!mounted) return;
            j == null ? aviso(context, tr('Este jogo já não está na Veyra.')) : abrirJogo(context, j);
          }),
          child: Text(tr('Abrir o jogo')),
        ),
    ]);
  }

  Widget _cartao(Map<String, dynamic> d) {
    final u = d['dono_nome'] as String?, ocupada = _ocupadas.contains('${d['id']}'), aberta = d['estado'] == 'aberta', ajuda = d['alvo_tipo'] == 'ajuda';
    final antes = (d['antes'] as num?)?.toInt() ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr(motivosDaDenuncia[d['motivo']] ?? (d['motivo'] == 'contestar' ? 'Contestar uma decisão' : (d['motivo'] == 'erro' ? 'A app falhou' : 'Outra coisa'))), style: TextStyle(fontWeight: FontWeight.w800, color: ajuda ? Cores.menta : Cores.erro))),
          Text(haQuanto(DateTime.tryParse('${d['criado_em']}') ?? DateTime.now()), style: TextStyle(fontSize: 13.5, color: Cores.texto2)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          if (u != null) ...[Toque(aoTocar: () => abrirPerfil(context, u), nome: tr('Perfil de @{0}', [u]), child: Foto(u, d['dono_avatar'] as String?, tamanho: 38)), const SizedBox(width: 11)],
          Expanded(child: Text.rich(TextSpan(text: ajuda ? '@${d['autor'] ?? '?'} ' : '@${u ?? '?'} ', style: forte, children: [TextSpan(text: _onde(d['alvo_tipo']), style: TextStyle(fontWeight: FontWeight.w400, color: Cores.texto2))]))),
        ]),
        if (antes > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text(antes == 1 ? tr('Já teve 1 caso antes.') : tr('Já teve {0} casos antes.', [antes]), style: const TextStyle(fontWeight: FontWeight.w700))),
        if (d['suspenso_ate'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(tr('Está suspenso.'), style: TextStyle(fontWeight: FontWeight.w700, color: Cores.erro))),
        _conteudo(d),
        if ('${d['texto'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(ajuda ? '${d['texto']}' : tr('Quem denunciou escreveu: {0}', [d['texto']]), style: ajuda ? const TextStyle(fontSize: 15.5, height: 1.4) : apagado)),
        const SizedBox(height: 14),
        if (!aberta)
          Text(d['estado'] == 'aceite' ? tr('Removido') : tr('Estava tudo bem'), style: apagado.copyWith(fontWeight: FontWeight.w700))
        else if (ajuda)
          Row(children: [
            if (d['autor'] != null) ...[Expanded(child: Botao(tr('Responder'), principal: false, altura: 44, compacto: true, aoTocar: () => _ficha('${d['autor']}'))), const SizedBox(width: 9)],
            Expanded(child: Botao(tr('Marcar como tratado'), principal: false, altura: 44, compacto: true, ocupado: ocupada, aoTocar: () => _fazer(d, 'bem'))),
          ])
        else
          Row(children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Cores.erro, foregroundColor: Cores.fundo, minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800, fontSize: 15)),
                onPressed: ocupada ? null : () => _fazer(d, 'remover'),
                child: Text(tr('Remover')),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(child: Botao(tr('Está tudo bem'), principal: false, altura: 44, compacto: true, aoTocar: ocupada ? null : () => _fazer(d, 'bem'))),
            BotaoOpcoes([if (u != null) (Ic.pessoa, tr('Ver a ficha'), () => _ficha(u), false), (Ic.bloquear, tr('Remover e suspender 7 dias'), () => _fazer(d, 'suspender'), true)]),
          ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return Pagina(
      nome: tr('Denúncias'),
      largura: 680,
      child: Column(children: [
        SizedBox(width: double.infinity, child: Abas([tr('Abertas'), tr('Resolvidas')], _aba, (n) {
          setState(() => (_aba = n, _l = null, _erro = null));
          _ler();
        })),
        Expanded(
          child: _erro != null
              ? Falhou(_erro!, deNovo: _ler)
              : l == null
                  ? const Align(alignment: Alignment.topCenter, child: Carregando())
                  : l.isEmpty
                      ? Vazio(titulo_: _aba == 0 ? tr('Nada por tratar') : tr('Ainda nada'), texto: _aba == 0 ? tr('As denúncias e os pedidos de ajuda aparecem aqui.') : tr('O que tratar fica aqui.'))
                      : RefreshIndicator(onRefresh: _ler, child: ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 32), children: [for (final d in l) KeyedSubtree(key: ValueKey(d['id']), child: _cartao(d))])),
        ),
      ]),
    );
  }
}
