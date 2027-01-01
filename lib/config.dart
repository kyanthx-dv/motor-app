import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cargos.dart';
import 'entrar.dart';
import 'icones.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'motor.dart';
import 'imagem.dart';
import 'nuvem.dart';
import 'paisagem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'prefs.dart';
import 'privacidade.dart';
import 'registro.dart';
import 'regras.dart';
import 'tema.dart';
import 'visual.dart';

const versaoApp = '0.12.10';

/// As paginas oficiais da Veyra. O convite do Discord nao expira; se for apagado la, muda-se aqui.
const discordVeyra = 'https://discord.gg/rZAhG6cr5K';
const youtubeVeyra = 'https://www.youtube.com/channel/UC387rSdhx-6kWI6JaOmambw';
const tiktokVeyra = 'https://www.tiktok.com/@veyra.editor';

Future<void> _abrirFora(BuildContext c, String endereco) async {
  if (!await launchUrl(Uri.parse(endereco), mode: LaunchMode.externalApplication) && c.mounted) aviso(c, tr('Não deu para abrir o navegador.'));
}

Future<void> sairDaConta(BuildContext context) async {
  await Nuvem.i.sair();
  Posts.i.limpar();
  unawaited(Jogos.i.carregar());
  if (context.mounted) Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const Entrar()), (_) => false);
}

Future<void> abrirEndereco(BuildContext c, String endereco) => _abrirFora(c, endereco);
Future<void> abrirDiscord(BuildContext c) => _abrirFora(c, discordVeyra);

/// Configuracoes. So tem o que funciona. No PC fica dentro da moldura, com o indice ao lado.
class Config extends StatefulWidget {
  const Config({super.key, this.naCasca = false, this.parte});
  final bool naCasca;

  /// So uma parte, numa tela dela.
  final int? parte;

  @override
  State<Config> createState() => _ConfigState();
}

class _ConfigState extends State<Config> {
  int _parte = 0;
  int? _bytes, _dosJogos;
  static const _partes = [('Aparência', Ic.paleta), ('Conta', Ic.pessoa), ('Privacidade, regras e dados', Ic.escudo), ('Espaço ocupado', Ic.imagem), ('Ajuda e Discord', Ic.ajuda), ('Que avisos receber', Ic.sino)];

  @override
  void initState() {
    super.initState();
    _medir();
    _lerCargos();
  }

  Future<void> _medir() async {
    final b = await ImagemNuvem.tamanho(), j = await Motor.tamanho();
    if (mounted) setState(() {
        _bytes = b;
        _dosJogos = j;
      });
  }

  Widget _titulo(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 26, 2, 10), child: Semantics(header: true, child: Text(t, style: titulo(telaLarga(context) ? 20 : 17).copyWith(color: telaLarga(context) ? null : Cores.texto2))));

  Widget _caixa(List<Widget> l) => Container(clipBehavior: Clip.antiAlias, decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)), child: Column(children: l));

  Widget _escolha({required bool ligada, required String nome, required Widget child, required VoidCallback aoTocar}) => Expanded(
        child: Semantics(
          selected: ligada,
          child: Toque(
            aoTocar: aoTocar,
            raio: 16,
            nome: nome,
            child: Column(children: [
              Container(
                height: 92,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
                foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(width: ligada ? 3 : 1, color: ligada ? Cores.menta : Cores.linha)),
                child: child,
              ),
              const SizedBox(height: 7),
              ExcludeSemantics(child: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: ligada ? Cores.texto : Cores.texto2))),
            ]),
          ),
        ),
      );

  Widget _amostra(Paleta p) {
    Widget barra(double w, double h, Color c) => Container(width: w, height: h, margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(5)));
    return Container(
      color: p.fundo,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [barra(double.infinity, 24, p.cartao2), barra(56, 6, p.texto), barra(38, 11, p.menta)]),
    );
  }

  Widget _temas() => Row(children: [
        for (final (i, t) in Tema.values.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          _escolha(ligada: Prefs.i.tema == t, nome: [tr('Noite'), tr('Escuro'), tr('Claro')][i], child: _amostra(Paleta.de[t]!), aoTocar: () => Prefs.i.mudar(() => Prefs.i.tema = t)),
        ],
      ]);

  /// O menu curto: o tema a mao e o resto a um toque.
  List<Widget> _menu() {
    void ver(int n) => abrir<void>(context, Config(parte: n));
    final logado = Nuvem.i.logado;
    return [
      TituloCaixa(tr('Aparência')),
      _temas(),
      const SizedBox(height: 14),
      CaixaLinhas([
        LinhaMenu(Ic.letra, tr('Letra, animações e paisagem'), aoTocar: () => ver(0)),
        LinhaMenu(Ic.globo, tr('Língua'), valor: _lingua, aoTocar: _trocarLingua),
      ]),
      TituloCaixa(tr('Conta')),
      CaixaLinhas([
        if (logado) LinhaMenu(Ic.pessoa, tr('E-mail e senha'), aoTocar: () => abrir<void>(context, const _Senha())) else LinhaMenu(Ic.pessoa, tr('Entrar ou criar conta'), aoTocar: () => abrir<void>(context, const Entrar(), inteira: true)),
        if (logado) LinhaMenu(Ic.sino, tr('Que avisos receber'), aoTocar: () => ver(5)),
        LinhaMenu(Ic.escudo, tr('Privacidade, regras e dados'), aoTocar: () => ver(2)),
      ]),
      TituloCaixa(tr('Neste aparelho')),
      CaixaLinhas([LinhaMenu(Ic.imagem, tr('Espaço ocupado'), valor: _mb(_bytes == null ? null : _bytes! + (_dosJogos ?? 0)), aoTocar: () => ver(3))]),
      if (logado) ...[
        const SizedBox(height: 20),
        CaixaLinhas([LinhaMenu(Ic.sair, tr('Sair da conta'), cor: Cores.erro, fim: const SizedBox.shrink(), aoTocar: () => sairDaConta(context))]),
      ],
    ];
  }

  /// O sinal de que a linha abre fora da app.
  Widget get _sai => Padding(padding: const EdgeInsets.only(left: 8), child: Icone(Ic.abrir, tamanho: 18, cor: Cores.texto2));

  static String _mb(int? n) => n == null ? '…' : (n < 100000 ? '${(n / 1000).round()} KB' : '${(n / 1e6).toStringAsFixed(1).decimal} MB');

  String get _lingua => Prefs.i.lingua.isEmpty ? tr('A do aparelho') : linguas[Prefs.i.lingua]!;

  Future<void> _trocarLingua() async {
    final v = await folha<String>(
      context,
      tr('Língua da app'),
      (d) => Column(children: [
        for (final e in {'': tr('A do aparelho'), ...linguas}.entries)
          LinhaMenu(Ic.globo, e.value, margem: 2, fim: e.key == Prefs.i.lingua ? Icone(Ic.certo, cor: Cores.menta) : const SizedBox.shrink(), aoTocar: () => Navigator.pop(d, e.key)),
      ]),
    );
    if (v != null) await Prefs.i.mudar(() => Prefs.i.lingua = v);
  }

  bool _ocupado = false;

  Future<void> _esconder() async {
    setState(() => _ocupado = true);
    await tentar(context, () => Nuvem.i.esconderPresenca(!Nuvem.i.oculto));
    if (mounted) setState(() => _ocupado = false);
  }

  /// Os meus cargos e o selo. Nulo = ainda nao se sabe.
  List<Map<String, dynamic>>? _cargos;

  Future<void> _lerCargos() async {
    if (!Nuvem.i.logado) return;
    try {
      final l = await Nuvem.i.meusCargos();
      if (mounted) setState(() => _cargos = l);
    } on ErroNuvem {
      // sem internet nao aparecem as chaves
    }
  }

  Future<void> _mostrar(Map<String, dynamic> c) async {
    setState(() => _ocupado = true);
    final deu = await tentar(context, () => Nuvem.i.mostrarCargo('${c['cargo']}', c['mostra'] != true));
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!deu) return;
    setState(() => c['mostra'] = c['mostra'] != true);
    Visuais.i.limpar();
  }

  Widget _chave(bool ligada) => ExcludeSemantics(child: IgnorePointer(child: Switch(value: ligada, onChanged: (_) {})));

  List<Widget> _regras() => [
        if (Nuvem.i.logado) ...[
          _titulo(tr('Quem me vê')),
          _caixa([
            Semantics(
              toggled: !Nuvem.i.oculto,
              child: LinhaMenu(Ic.olho, tr('Mostrar quando estou na app'), texto: tr('Só os seus amigos veem a bolinha verde'), aoTocar: _ocupado ? null : _esconder, fim: _chave(!Nuvem.i.oculto)),
            ),
          ]),
        ],
        if (_cargos case final l? when l.isNotEmpty) ...[
          _titulo(tr('O que mostrar no perfil')),
          _caixa([
            for (final c in l)
              if (Cargo.todos[c['cargo']] case final x?)
                Semantics(
                  toggled: c['mostra'] == true,
                  child: LinhaMenu(x.icone, tr(x.nome), texto: Cargo.daEquipe.contains(c['cargo']) ? tr('Nas conversas o cargo da equipe aparece sempre') : null, aoTocar: _ocupado ? null : () => _mostrar(c), fim: _chave(c['mostra'] == true)),
                ),
          ]),
        ],
        _titulo(tr('Regras e dados')),
        _caixa(linhasPrivacidade(context)),
      ];

  /// As faixas que aparecem no topo enquanto se usa a app. O sino e as conversas guardam sempre tudo.
  List<Widget> _avisos() {
    final p = Prefs.i;
    return [
      Row(children: [Flexible(child: _titulo(tr('Que avisos receber'))), Duvida(tr('Que avisos receber'), tr('Desligar só tira a faixa: continua tudo em Notificações e em Conversas. Para calar uma pessoa, use Silenciar na conversa dela.'))]),
      _caixa([
        Semantics(toggled: p.avisoMensagens, child: LinhaMenu(Ic.conversa, tr('Mensagens dos amigos'), texto: tr('Uma faixa no topo, com a app aberta'), aoTocar: () => p.mudar(() => p.avisoMensagens = !p.avisoMensagens), fim: _chave(p.avisoMensagens))),
        Semantics(toggled: p.avisoPlumas, child: LinhaMenu(Ic.pluma, tr('Plumas que recebo'), texto: tr('Uma faixa no topo, com a app aberta'), aoTocar: () => p.mudar(() => p.avisoPlumas = !p.avisoPlumas), fim: _chave(p.avisoPlumas))),
      ]),
    ];
  }

  List<Widget> _aparencia() {
    final p = Prefs.i;
    return [
      if (telaLarga(context)) ...[_titulo(tr('Tema')), _temas()],
      _titulo(tr('Leitura e movimento')),
      _caixa([
        LinhaMenu(Ic.animar, tr('Menos animações'),
            texto: tr('Para a paisagem e poupa bateria'),
            aoTocar: () => p.mudar(() => p.menosAnimacoes = !p.menosAnimacoes),
            fim: ExcludeSemantics(child: IgnorePointer(child: Switch(value: p.menosAnimacoes, onChanged: (_) {})))),
        LinhaMenu(Ic.letra, tr('Tamanho da letra'), valor: Prefs.letras[p.letra], aoTocar: () async {
          final v = await showDialog<double>(
            context: context,
            builder: (d) => SimpleDialog(title: Text(tr('Tamanho da letra'), style: titulo(20)), children: [
              for (final e in Prefs.letras.entries)
                SimpleDialogOption(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
                  onPressed: () => Navigator.pop(d, e.key),
                  child: Row(children: [Expanded(child: Text(e.value, textScaler: TextScaler.linear(e.key), style: const TextStyle(fontWeight: FontWeight.w700))), if (e.key == p.letra) Icone(Ic.certo, cor: Cores.menta)]),
                ),
            ]),
          );
          if (v != null) await p.mudar(() => p.letra = v);
        }),
      ]),
      _titulo(tr('Língua')),
      _caixa([LinhaMenu(Ic.globo, tr('Língua da app'), valor: _lingua, aoTocar: _trocarLingua)]),
      _titulo(tr('Paisagem do topo e da abertura')),
      Row(children: [
        for (final (i, h) in const <Hora?>[null, Hora.amanhecer, Hora.dia, Hora.entardecer, Hora.noite].indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          _escolha(
            ligada: p.hora == h,
            nome: [tr('Pela hora'), tr('Manhã'), tr('Dia'), tr('Tarde'), tr('Noite')][i],
            child: Image.asset('assets/banners/${(h ?? Hora.agora()).name}.jpg', fit: BoxFit.cover, excludeFromSemantics: true),
            aoTocar: () => p.mudar(() => p.hora = h),
          ),
        ],
      ]),
    ];
  }

  List<Widget> _conta() {
    final u = Nuvem.i.usuario;
    if (!Nuvem.i.logado || u == null) {
      return [
        _titulo(tr('Conta')),
        _caixa([LinhaMenu(Ic.pessoa, tr('Entrar ou criar conta'), texto: tr('A mesma conta serve no PC e no celular'), aoTocar: () => abrir<void>(context, const Entrar(), inteira: true))]),
      ];
    }
    return [
      _titulo(tr('Conta')),
      _caixa([
        LinhaMenu(Ic.cadeado, tr('E-mail e senha'), aoTocar: () => abrir<void>(context, const _Senha())),
        LinhaMenu(Ic.sair, tr('Sair da conta'), cor: Cores.erro, fim: const SizedBox.shrink(), aoTocar: () => sairDaConta(context)),
      ]),
    ];
  }

  List<Widget> _armazenamento() => [
        _titulo(tr('Espaço ocupado')),
        _caixa([
          LinhaMenu(Ic.imagem, tr('Imagens guardadas'),
              texto: tr('Deixam a app abrir mais depressa'),
              valor: _mb(_bytes),
              fim: _bytes == null || _bytes == 0
                  ? null
                  : TextButton(
                      onPressed: () async {
                        await ImagemNuvem.limpar();
                        await _medir();
                      },
                      child: Text(tr('Limpar')))),
          LinhaMenu(Ic.controle, tr('Jogos baixados'),
              texto: tr('Abrem sem internet. O seu progresso não se apaga'),
              valor: _mb(_dosJogos),
              fim: _dosJogos == null || _dosJogos == 0
                  ? null
                  : TextButton(
                      onPressed: () async {
                        await Motor.limpar();
                        await _medir();
                      },
                      child: Text(tr('Limpar')))),
        ]),
      ];

  List<Widget> _ajuda() => [
        _titulo(tr('Ajuda')),
        _caixa([
          LinhaMenu(Ic.comentar, tr('Pedir ajuda'), texto: tr('Falar com quem cuida da Veyra'), aoTocar: () => pedirAjuda(context)),
          LinhaMenu(Ic.aviso, tr('Erros da app'), texto: tr('O que falhou desde que abriu'), aoTocar: () => abrir<void>(context, const _Erros())),
        ]),
        _titulo(tr('Siga a Veyra')),
        _caixa([
          for (final (ic, nome, texto, endereco) in [
            (Ic.comunidade, 'Discord', tr('Novidades, ideias e conversa'), discordVeyra),
            (Ic.videos, 'YouTube', '@VeyraEditor', youtubeVeyra),
            (Ic.tocar, 'TikTok', '@veyra.editor', tiktokVeyra),
          ])
            LinhaMenu(ic, nome, texto: texto, fim: _sai, aoTocar: () => _abrirFora(context, endereco)),
        ]),
      ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Prefs.i, Nuvem.i, Posts.i]),
        builder: (context, _) {
          final partes = [_aparencia, _conta, _regras, _armazenamento, _ajuda, _avisos];
          if (widget.parte != null) return Pagina(nome: tr(_partes[widget.parte!].$1), largura: 680, child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 40), children: partes[widget.parte!]()));
          if (widget.naCasca && telaLarga(context)) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(36, 30, 36, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Configurações'), style: titulo(32)),
                const SizedBox(height: 14),
                Expanded(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 230,
                      child: Column(children: [
                        for (final (i, (n, ic)) in _partes.indexed)
                          Semantics(
                            selected: i == _parte,
                            child: Toque(
                              aoTocar: () => setState(() => _parte = i),
                              child: Container(
                                height: 46,
                                margin: const EdgeInsets.only(bottom: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(color: i == _parte ? Cores.mentaFundo : null, borderRadius: BorderRadius.circular(12)),
                                child: Row(children: [
                                  Icone(ic, cor: i == _parte ? Cores.menta : Cores.texto2),
                                  const SizedBox(width: 14),
                                  Expanded(child: Text(tr(n), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: i == _parte ? Cores.menta : Cores.texto2))),
                                ]),
                              ),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(width: 44),
                    Flexible(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 40), child: Transform.translate(offset: const Offset(0, -22), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: partes[_parte]()))))),
                  ]),
                ),
              ]),
            );
          }
          // Aberta pelo menu do Perfil: uma tela so dela, com o voltar.
          if (!widget.naCasca) return Pagina(nome: tr('Configurações'), largura: 680, child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 40), children: _menu()));
          // Uma janela de PC que ficou estreita: o mesmo menu do celular.
          return SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 40), children: [Text(tr('Configurações'), style: titulo(25)), const SizedBox(height: 16), ..._menu()]));
        },
      );
}

class _Senha extends StatefulWidget {
  const _Senha();

  @override
  State<_Senha> createState() => _SenhaState();
}

class _SenhaState extends State<_Senha> {
  final _atual = TextEditingController(), _nova = TextEditingController();
  String? _email, _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    try {
      final (e, _) = await Nuvem.i.minhaConta();
      if (mounted) setState(() => _email = e);
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  @override
  void dispose() {
    _atual.dispose();
    _nova.dispose();
    super.dispose();
  }

  Future<void> _trocar() async {
    if (_email == null) return;
    if (_atual.text.isEmpty || _nova.text.isEmpty) return setState(() => _erro = tr('Preencha as duas senhas.'));
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      await Nuvem.i.trocarSenha(_email!, _atual.text, _nova.text);
      if (!mounted) return;
      aviso(context, tr('Senha trocada.'));
      Navigator.of(context).pop();
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Pagina(
        nome: tr('E-mail e senha'),
        largura: 520,
        child: AutofillGroup(
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 32), children: [
            Text(tr('E-mail'), style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            SelectableText(_email ?? '…', style: apagado.copyWith(fontSize: 16)),
            const SizedBox(height: 24),
            Text(tr('Senha atual'), style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _atual, obscureText: true, autofillHints: const [AutofillHints.password]),
            const SizedBox(height: 16),
            Text(tr('Senha nova'), style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _nova, obscureText: true, autofillHints: const [AutofillHints.newPassword], decoration: InputDecoration(hintText: tr('8 caracteres ou mais')), onSubmitted: (_) => _trocar()),
            if (_erro != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(tr(_erro!), style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700))),
            const SizedBox(height: 22),
            Botao(tr('Trocar senha'), aoTocar: _email == null ? null : _trocar, ocupado: _ocupado, altura: 52),
          ]),
        ),
      );
}

class _Erros extends StatelessWidget {
  const _Erros();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<String>>(
        valueListenable: Registro.linhas,
        builder: (context, l, _) => Pagina(
          nome: tr('Erros da app'),
          acao: l.isEmpty
              ? null
              : BotaoIcone(Ic.copiar, tr('Copiar tudo'), aoTocar: () {
                  Clipboard.setData(ClipboardData(text: 'Veyra $versaoApp\n${l.join('\n')}'));
                  aviso(context, tr('Copiado.'));
                }),
          child: l.isEmpty
              ? Vazio(titulo_: tr('Nenhum erro'), texto: tr('Se algo falhar, aparece aqui para você copiar e enviar.'))
              : ListView.separated(padding: const EdgeInsets.fromLTRB(18, 8, 18, 32), itemCount: l.length, separatorBuilder: (_, __) => const Divider(height: 24), itemBuilder: (_, i) => SelectableText(l[i])),
        ),
      );
}
