import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cartoes.dart';
import 'entrar.dart';
import 'icones.dart';
import 'imagem.dart';
import 'nuvem.dart';
import 'paisagem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'prefs.dart';
import 'registro.dart';
import 'tema.dart';

const versaoApp = '0.3.0';

Future<void> sairDaConta(BuildContext context) async {
  await Nuvem.i.sair();
  Posts.i.limpar();
  if (context.mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const Entrar()), (_) => false);
}

/// Configuracoes. So tem o que funciona. No PC fica dentro da moldura, com o indice ao lado.
class Config extends StatefulWidget {
  const Config({super.key, this.naCasca = false});
  final bool naCasca;

  @override
  State<Config> createState() => _ConfigState();
}

class _ConfigState extends State<Config> {
  int _parte = 0;
  int? _bytes;
  static const _partes = [('Aparência', Ic.paleta), ('Conta', Ic.pessoa), ('Armazenamento', Ic.imagem), ('Ajuda', Ic.ajuda)];

  @override
  void initState() {
    super.initState();
    _medir();
  }

  Future<void> _medir() async {
    final b = await ImagemNuvem.tamanho();
    if (mounted) setState(() => _bytes = b);
  }

  Widget _titulo(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 26, 2, 10), child: Semantics(header: true, child: Text(t, style: titulo(telaLarga(context) ? 20 : 17).copyWith(color: telaLarga(context) ? null : Cores.texto2))));

  Widget _caixa(List<Widget> l) => Container(clipBehavior: Clip.antiAlias, decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)), child: Column(children: l));

  Widget _linha(String icone, String nome, {String? texto, String? valor, Widget? fim, VoidCallback? aoTocar, Color? cor}) {
    final corpo = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        Icone(icone, cor: cor),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(nome, style: TextStyle(fontWeight: FontWeight.w700, color: cor)),
            if (texto != null) Text(texto, style: TextStyle(fontSize: 14, color: Cores.texto2)),
          ]),
        ),
        if (valor != null) Padding(padding: const EdgeInsets.only(left: 10), child: Text(valor, style: TextStyle(fontSize: 14, color: Cores.texto2))),
        if (fim != null) fim else if (aoTocar != null) Padding(padding: const EdgeInsets.only(left: 8), child: Icone(Ic.seta, tamanho: 20, cor: Cores.texto2)),
      ]),
    );
    return aoTocar == null ? corpo : Toque(aoTocar: aoTocar, child: corpo);
  }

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

  List<Widget> _aparencia() {
    final p = Prefs.i;
    return [
      _titulo('Tema'),
      Row(children: [
        for (final (i, t) in Tema.values.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          _escolha(ligada: p.tema == t, nome: const ['Noite', 'Escuro', 'Claro'][i], child: _amostra(Paleta.de[t]!), aoTocar: () => p.mudar(() => p.tema = t)),
        ],
      ]),
      _titulo('Leitura e movimento'),
      _caixa([
        _linha(Ic.animar, 'Menos animações',
            texto: 'Para a paisagem e poupa bateria',
            aoTocar: () => p.mudar(() => p.menosAnimacoes = !p.menosAnimacoes),
            fim: ExcludeSemantics(child: IgnorePointer(child: Switch(value: p.menosAnimacoes, onChanged: (_) {})))),
        _linha(Ic.letra, 'Tamanho da letra', valor: Prefs.letras[p.letra], aoTocar: () async {
          final v = await showDialog<double>(
            context: context,
            builder: (d) => SimpleDialog(title: Text('Tamanho da letra', style: titulo(20)), children: [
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
      _titulo('Paisagem do topo e da abertura'),
      Row(children: [
        for (final (i, h) in const <Hora?>[null, Hora.amanhecer, Hora.dia, Hora.entardecer, Hora.noite].indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          _escolha(
            ligada: p.hora == h,
            nome: const ['Pela hora', 'Manhã', 'Dia', 'Tarde', 'Noite'][i],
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
        _titulo('Conta'),
        _caixa([_linha(Ic.pessoa, 'Entrar ou criar conta', texto: 'A mesma conta serve no PC e no celular', aoTocar: () => abrir<void>(context, const Entrar()))]),
      ];
    }
    return [
      _titulo('Conta'),
      _caixa([
        _linha(Ic.cadeado, 'E-mail e senha', aoTocar: () => abrir<void>(context, const _Senha())),
        _linha(Ic.sair, 'Sair da conta', cor: Cores.erro, fim: const SizedBox.shrink(), aoTocar: () => sairDaConta(context)),
      ]),
    ];
  }

  List<Widget> _armazenamento() => [
        _titulo('Armazenamento'),
        _caixa([
          _linha(Ic.imagem, 'Imagens guardadas',
              texto: 'Deixam a app abrir mais depressa',
              valor: _bytes == null ? '…' : (_bytes! < 100000 ? '${(_bytes! / 1000).round()} KB' : '${(_bytes! / 1e6).toStringAsFixed(1).replaceAll('.', ',')} MB'),
              fim: _bytes == null || _bytes == 0
                  ? null
                  : TextButton(
                      onPressed: () async {
                        await ImagemNuvem.limpar();
                        await _medir();
                      },
                      child: const Text('Limpar'))),
        ]),
      ];

  List<Widget> _ajuda() => [
        _titulo('Ajuda'),
        _caixa([_linha(Ic.aviso, 'Erros da app', texto: 'O que falhou desde que abriu', aoTocar: () => abrir<void>(context, const _Erros()))]),
        const SizedBox(height: 14),
        Center(child: Text('Veyra $versaoApp', style: TextStyle(fontSize: 14, color: Cores.texto2))),
      ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Prefs.i, Nuvem.i, Posts.i]),
        builder: (context, _) {
          final partes = [_aparencia, _conta, _armazenamento, _ajuda];
          if (widget.naCasca && telaLarga(context)) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(36, 30, 36, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Configurações', style: titulo(32)),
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
                                  Expanded(child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: i == _parte ? Cores.menta : Cores.texto2))),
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
          final u = Nuvem.i.usuario;
          final lista = ListView(padding: const EdgeInsets.fromLTRB(18, 6, 18, 40), children: [
            if (widget.naCasca) Padding(padding: const EdgeInsets.only(top: 6, bottom: 12), child: Text('Configurações', style: titulo(25))),
            if (u != null)
              Toque(
                aoTocar: () => abrirPerfil(context, u),
                nome: 'Ver o seu perfil',
                child: Row(children: [
                  Foto(u, Posts.i.fotoDe(u), tamanho: 56),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('@$u', style: forte.copyWith(fontSize: 17)), Text('Ver perfil', style: apagado)])),
                ]),
              ),
            for (final f in partes) ...f(),
          ]);
          return widget.naCasca ? SafeArea(child: lista) : Pagina(nome: 'Configurações', largura: 680, child: lista);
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
      final e = await Nuvem.i.meuEmail();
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
    if (_atual.text.isEmpty || _nova.text.isEmpty) return setState(() => _erro = 'Preencha as duas senhas.');
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      await Nuvem.i.trocarSenha(_email!, _atual.text, _nova.text);
      if (!mounted) return;
      aviso(context, 'Senha trocada.');
      Navigator.of(context).pop();
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Pagina(
        nome: 'E-mail e senha',
        largura: 520,
        child: AutofillGroup(
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 10, 18, 32), children: [
            const Text('E-mail', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            SelectableText(_email ?? '…', style: apagado.copyWith(fontSize: 16)),
            const SizedBox(height: 24),
            const Text('Senha atual', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _atual, obscureText: true, autofillHints: const [AutofillHints.password]),
            const SizedBox(height: 16),
            const Text('Senha nova', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _nova, obscureText: true, autofillHints: const [AutofillHints.newPassword], decoration: const InputDecoration(hintText: '8 caracteres ou mais'), onSubmitted: (_) => _trocar()),
            if (_erro != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_erro!, style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700))),
            const SizedBox(height: 22),
            Botao('Trocar senha', aoTocar: _email == null ? null : _trocar, ocupado: _ocupado, altura: 52),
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
          nome: 'Erros da app',
          acao: l.isEmpty
              ? null
              : BotaoIcone(Ic.copiar, 'Copiar tudo', aoTocar: () {
                  Clipboard.setData(ClipboardData(text: 'Veyra $versaoApp\n${l.join('\n')}'));
                  aviso(context, 'Copiado.');
                }),
          child: l.isEmpty
              ? const Vazio(titulo_: 'Nenhum erro', texto: 'Se algo falhar, aparece aqui para você copiar e enviar.')
              : ListView.separated(padding: const EdgeInsets.fromLTRB(18, 8, 18, 32), itemCount: l.length, separatorBuilder: (_, __) => const Divider(height: 24), itemBuilder: (_, i) => SelectableText(l[i])),
        ),
      );
}
