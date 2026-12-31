import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cartoes.dart';
import 'config.dart';
import 'icones.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'regras.dart';
import 'tema.dart';

const motivosDaDenuncia = {
  'sexual': 'Conteúdo sexual',
  'menor': 'Põe uma criança ou jovem em risco',
  'odio': 'Ódio, ofensas ou assédio',
  'violencia': 'Violência ou alguém em perigo',
  'golpe': 'Golpe, conta falsa ou link perigoso',
  'direitos': 'Copiou o meu trabalho',
  'dados': 'Mostra dados pessoais',
  'spam': 'Spam ou propaganda',
  'outro': 'Outra coisa',
};

/// [tipo]: post, jogo, comentario ou perfil. [oque]: como se diz na frase ("este post").
Future<void> denunciar(BuildContext context, String tipo, String id, String oque) async {
  if (!comConta(context, tr('denunciar'))) return;
  final foi = await folha<bool>(context, tr('Denunciar {0}', [oque]), (_) => _Pedido(tipo: tipo, id: id, motivos: motivosDaDenuncia, aviso_: tipo == 'conversa' ? tr('Só a equipe da Veyra vê, com as últimas 20 mensagens. A outra pessoa não sabe quem denunciou.') : tr('Só a equipe da Veyra vê. A outra pessoa não sabe quem denunciou.')));
  if (foi == true && context.mounted) aviso(context, tr('Denúncia enviada. Obrigado por avisar.'));
}

/// Falar com quem cuida da Veyra, sem precisar de um e-mail a parte.
Future<void> pedirAjuda(BuildContext context) async {
  if (!comConta(context, tr('pedir ajuda'))) return;
  final foi = await folha<bool>(context, tr('Pedir ajuda'), (_) => _Pedido(tipo: 'ajuda', id: 'app', escrever: true, aviso_: tr('A resposta chega em Conversas, na linha da Moderação da Veyra.'), motivos: {'dados': tr('Sobre os meus dados'), 'contestar': tr('Contestar uma decisão'), 'erro': tr('A app falhou'), 'outro': tr('Outra coisa')}));
  if (foi == true && context.mounted) aviso(context, tr('Pedido enviado.'));
}

class _Pedido extends StatefulWidget {
  const _Pedido({required this.tipo, required this.id, required this.motivos, required this.aviso_, this.escrever = false});
  final String tipo, id, aviso_;
  final Map<String, String> motivos;

  /// O texto e obrigatorio.
  final bool escrever;

  @override
  State<_Pedido> createState() => _PedidoState();
}

class _PedidoState extends State<_Pedido> {
  final _texto = TextEditingController();
  String? _motivo, _erro;
  bool _ocupado = false;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_motivo == null) return setState(() => _erro = tr('Escolha um motivo.'));
    if (widget.escrever && _texto.text.trim().length < 5) return setState(() => _erro = tr('Conte o que precisa.'));
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      await Nuvem.i.denunciar(widget.tipo, widget.id, _motivo!, _texto.text);
      if (mounted) Navigator.of(context).pop(true);
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final e in widget.motivos.entries)
          Semantics(
            selected: _motivo == e.key,
            child: Toque(
              aoTocar: () => setState(() => _motivo = e.key),
              child: Container(
                constraints: const BoxConstraints(minHeight: 46),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: _motivo == e.key ? Cores.mentaFundo : null, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(child: Text(tr(e.value), style: TextStyle(fontWeight: FontWeight.w700, color: _motivo == e.key ? Cores.menta : Cores.texto))),
                  if (_motivo == e.key) Icone(Ic.certo, tamanho: 21, cor: Cores.menta),
                ]),
              ),
            ),
          ),
        const SizedBox(height: 10),
        TextField(controller: _texto, maxLength: 1000, minLines: 2, maxLines: 5, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(fillColor: Cores.fundo, counterText: '', hintText: widget.escrever ? tr('O que precisa?') : tr('Quer contar mais? (opcional)'))),
        const SizedBox(height: 8),
        Text(widget.aviso_, style: apagado.copyWith(fontSize: 14)),
        if (_erro != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr(_erro!), style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700))),
        const SizedBox(height: 14),
        Botao(tr('Enviar'), aoTocar: _enviar, ocupado: _ocupado),
      ]);
}

/// Pergunta e bloqueia. true = ficou bloqueada.
Future<bool> bloquearPessoa(BuildContext context, String id, String usuario) async {
  if (!comConta(context, tr('bloquear'))) return false;
  if (!await confirmar(context, tr('Bloquear @{0}?', [usuario]), tr('Você deixa de ver os jogos, posts e comentários desta pessoa, e ela não pode comentar, curtir nem seguir você. Ela não é avisada. Pode desfazer em Configurações.'), tr('Bloquear')) || !context.mounted) return false;
  final deu = await tentar(context, () => Nuvem.i.bloquear(id, true));
  if (deu) {
    Posts.i.sigo.remove(id);
    Posts.i.carregar();
    Jogos.i.carregar();
    if (context.mounted) aviso(context, tr('@{0} foi bloqueada.', [usuario]));
  }
  return deu;
}

class Bloqueados extends StatefulWidget {
  const Bloqueados({super.key});

  @override
  State<Bloqueados> createState() => _BloqueadosState();
}

class _BloqueadosState extends State<Bloqueados> {
  List<Map<String, dynamic>>? _l;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final l = await Nuvem.i.bloqueados();
      if (mounted) setState(() => (_l = l, _erro = null));
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('Pessoas bloqueadas'),
        largura: 620,
        child: _erro != null
            ? Falhou(_erro!, deNovo: _ler)
            : _l == null
                ? const Carregando()
                : _l!.isEmpty
                    ? Vazio(titulo_: tr('Ninguém bloqueado'), texto: tr('Para bloquear alguém, abra o perfil da pessoa e toque nos três pontinhos.'))
                    : ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 32), children: [
                        for (final g in _l!)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(children: [
                              Foto(g['usuario'] as String, g['avatar'] as String?, tamanho: 46),
                              const SizedBox(width: 12),
                              Expanded(child: Text('@${g['usuario']}', overflow: TextOverflow.ellipsis, style: forte)),
                              Botao(tr('Desbloquear'), principal: false, altura: 44, aoTocar: () async {
                                if (!await tentar(context, () => Nuvem.i.bloquear(g['id'] as String, false))) return;
                                Posts.i.carregar();
                                Jogos.i.carregar();
                                _ler();
                              }),
                            ]),
                          ),
                      ]),
      );
}

class SeusDados extends StatefulWidget {
  const SeusDados({super.key});

  @override
  State<SeusDados> createState() => _SeusDadosState();
}

class _SeusDadosState extends State<SeusDados> {
  Map<String, dynamic>? _d;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    setState(() => _erro = null);
    try {
      final d = await Nuvem.i.meusDados();
      if (mounted) setState(() => _d = d);
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  String get _texto => const JsonEncoder.withIndent('  ').convert(_d);

  Future<void> _copiar() async {
    if (Platform.isWindows || Platform.isLinux) {
      final onde = await getSaveLocation(suggestedName: 'os-meus-dados-veyra.json');
      if (onde == null) return;
      await File(onde.path).writeAsString(_texto);
    } else {
      await Clipboard.setData(ClipboardData(text: _texto));
    }
    if (mounted) aviso(context, Platform.isAndroid ? tr('Copiado. Cole onde quiser guardar.') : tr('Guardado.'));
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    Widget linha(String n, String v) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13), child: Row(children: [Expanded(child: Text(n, style: const TextStyle(fontWeight: FontWeight.w700))), const SizedBox(width: 12), Expanded(child: Text(v, textAlign: TextAlign.end, style: apagado))]));
    return Pagina(
      nome: tr('Os seus dados'),
      largura: 620,
      child: _erro != null
          ? Falhou(_erro!, deNovo: _ler)
          : d == null
              ? const Carregando()
              : ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 32), children: [
                  Text(tr('O que a Veyra guarda sobre você no servidor.'), style: apagado.copyWith(fontSize: 16)),
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
                    child: Column(children: [
                      linha(tr('E-mail'), '${(d['conta'] as Map)['email'] ?? ''}'),
                      for (final (n, k) in [(tr('Posts'), 'posts'), (tr('Jogos'), 'jogos'), (tr('Comentários'), 'comentarios'), (tr('Curtidas e guardados'), 'curtidas_e_guardados'), (tr('Pessoas que segue'), 'quem_sigo'), (tr('Pessoas bloqueadas'), 'bloqueados'), (tr('Denúncias e pedidos'), 'denuncias'), (tr('Mensagens'), 'mensagens')]) linha(n, '${(d[k] as List).length}'),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  Botao(Platform.isAndroid ? tr('Copiar tudo') : tr('Guardar tudo num arquivo'), icone: Platform.isAndroid ? Ic.copiar : Ic.baixar, principal: false, aoTocar: _copiar),
                  const SizedBox(height: 36),
                  Text(tr('Apagar a conta'), style: titulo(20)),
                  const SizedBox(height: 4),
                  Text(tr('Apaga o perfil, os posts, os jogos e os arquivos que enviou. Os comentários e as mensagens que mandou a outros ficam, com o nome “user” e um número, sem a sua foto. Não dá para desfazer. Os desenhos ficam no aparelho.'), style: apagado.copyWith(height: 1.4)),
                  const SizedBox(height: 14),
                  Align(alignment: Alignment.centerLeft, child: TextButton.icon(style: TextButton.styleFrom(foregroundColor: Cores.erro, backgroundColor: Cores.cartao, padding: const EdgeInsets.symmetric(horizontal: 18)), onPressed: () => folha<void>(context, tr('Apagar a conta'), (_) => const _Apagar()), icon: Icone(Ic.lixo, tamanho: 20, cor: Cores.erro), label: Text(tr('Apagar a minha conta')))),
                ]),
    );
  }
}

class _Apagar extends StatefulWidget {
  const _Apagar();

  @override
  State<_Apagar> createState() => _ApagarState();
}

class _ApagarState extends State<_Apagar> {
  final _nome = TextEditingController(), _senha = TextEditingController();
  (String, bool)? _conta;
  String? _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    Nuvem.i.minhaConta().then((c) {
      if (mounted) setState(() => _conta = c);
    }, onError: (Object e) {
      if (mounted) setState(() => _erro = '$e');
    });
  }

  @override
  void dispose() {
    _nome.dispose();
    _senha.dispose();
    super.dispose();
  }

  Future<void> _apagar() async {
    final (email, temSenha) = _conta!;
    if (_nome.text.trim().replaceFirst('@', '').toLowerCase() != Nuvem.i.usuario) return setState(() => _erro = tr('O nome não é igual ao da conta.'));
    if (temSenha && _senha.text.isEmpty) return setState(() => _erro = tr('Escreva a sua senha.'));
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      await Nuvem.i.apagarConta(email, temSenha ? _senha.text : null);
      if (mounted) await sairDaConta(context);
    } on ErroNuvem catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.msg;
          _ocupado = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => _conta == null && _erro == null
      ? const Carregando()
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(tr('Para confirmar, escreva {0}{1}.', [Nuvem.i.usuario, _conta?.$2 == true ? tr(' e a sua senha') : '']), style: const TextStyle(height: 1.4)),
          const SizedBox(height: 14),
          TextField(controller: _nome, autocorrect: false, decoration: InputDecoration(fillColor: Cores.fundo, hintText: tr('Nome de usuário'))),
          if (_conta?.$2 == true) ...[const SizedBox(height: 10), TextField(controller: _senha, obscureText: true, autofillHints: const [AutofillHints.password], decoration: InputDecoration(fillColor: Cores.fundo, hintText: tr('Senha')))],
          if (_erro != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(tr(_erro!), style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700))),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Cores.erro, foregroundColor: Cores.fundo, minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800, fontSize: 16)),
            onPressed: _ocupado || _conta == null ? null : _apagar,
            child: Text(_ocupado ? tr('Apagando…') : tr('Apagar para sempre')),
          ),
        ]);
}

/// Regras, bloqueios e dados: as linhas que Configuracoes mostra.
List<Widget> linhasPrivacidade(BuildContext context) => [
      LinhaMenu(Ic.escudo, tr('Regras da Veyra'), aoTocar: () => abrir<void>(context, const Regras())),
      LinhaMenu(Ic.documento, tr('Termos de uso'), aoTocar: () => verTermos(context)),
      LinhaMenu(Ic.cadeado, tr('Privacidade'), aoTocar: () => verPrivacidade(context)),
      if (Nuvem.i.logado) ...[
        LinhaMenu(Ic.bloquear, tr('Pessoas bloqueadas'), aoTocar: () => abrir<void>(context, const Bloqueados())),
        LinhaMenu(Ic.baixar, tr('Os seus dados'), texto: tr('Ver, copiar ou apagar a conta'), aoTocar: () => abrir<void>(context, const SeusDados())),
      ],
    ];
