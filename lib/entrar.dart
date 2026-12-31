import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'casca.dart';
import 'contas.dart';
import 'icones.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'marcas.dart';
import 'nuvem.dart';
import 'paisagem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'regras.dart';
import 'tema.dart';

class Entrar extends StatefulWidget {
  const Entrar({super.key, this.criar = false, this.confirmar});
  final bool criar;

  /// Um e-mail que ja se sabe que falta confirmar.
  final String? confirmar;

  @override
  State<Entrar> createState() => _EntrarState();
}

class _EntrarState extends State<Entrar> {
  final _email = TextEditingController(), _senha = TextEditingController(), _nome = TextEditingController(), _codigo = TextEditingController();
  late bool _criar = widget.criar;
  bool _ver = false, _idade = false, _ocupado = false;
  String? _erro, _recado;

  /// O e-mail que falta confirmar: a tela passa a pedir o codigo.
  late String? _confirmar = widget.confirmar;
  List<String> _contas = [];

  @override
  void initState() {
    super.initState();
    // Os botoes so aparecem para as contas ligadas no servidor. Sem resposta, fica o e-mail.
    Nuvem.i.contasLigadas().then((l) {
      if (mounted) setState(() => _contas = l);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    Nuvem.i.cancelarEntrada();
    _email.dispose();
    _senha.dispose();
    _nome.dispose();
    _codigo.dispose();
    super.dispose();
  }

  void _seguir() {
    Posts.i.limpar();
    Jogos.i.carregar();
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const Casca()), (_) => false);
  }

  Future<void> _comConta(String conta) async {
    setState(() {
      _ocupado = true;
      _erro = null;
      _recado = tr('Continue no navegador e depois volte aqui.');
    });
    try {
      final tem = await Nuvem.i.entrarCom(conta, (u) => launchUrl(u, mode: LaunchMode.externalApplication));
      if (!mounted) return;
      if (tem || await abrir<bool>(context, const EscolherNome()) == true) {
        if (mounted) _seguir();
      }
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    } finally {
      if (mounted) {
        setState(() {
          _ocupado = false;
          _recado = null;
        });
      }
    }
  }

  Future<void> _enviar() async {
    if (_ocupado) return;
    final falta = _email.text.trim().isEmpty || _senha.text.isEmpty || (_criar && _nome.text.trim().isEmpty);
    if (falta || (_criar && !_idade)) {
      setState(() => _erro = falta ? tr('Preencha todos os campos.') : tr('Confirme que você tem 13 anos ou mais.'));
      return;
    }
    setState(() {
      _ocupado = true;
      _erro = _recado = null;
    });
    try {
      if (_criar) {
        final entrou = await Nuvem.i.criarConta(_email.text, _senha.text, _nome.text);
        if (!entrou) {
          _pedirCodigo();
          return;
        }
      } else {
        await Nuvem.i.entrar(_email.text, _senha.text);
      }
      if (mounted) _seguir();
    } on ErroNuvem catch (e) {
      if (!mounted) return;
      e.msg == Nuvem.faltaConfirmar ? _pedirCodigo() : setState(() => _erro = e.msg);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _pedirCodigo() {
    if (!mounted) return;
    setState(() {
      _confirmar = _email.text.trim();
      _codigo.clear();
      _erro = _recado = null;
    });
  }

  Future<void> _comCodigo(Future<void> Function() f) async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _erro = _recado = null;
    });
    try {
      await f();
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _valer() {
    if (_codigo.text.length < 6) return setState(() => _erro = 'Escreva os números do código.');
    _comCodigo(() async {
      await Nuvem.i.confirmarEmail(_confirmar!, _codigo.text);
      if (mounted) _seguir();
    });
  }

  List<Widget> _pedido(bool largo) => [
        Text(tr('Confirme o seu e-mail'), style: titulo(largo ? 34 : 28)),
        const SizedBox(height: 6),
        Text(tr('Mandámos um e-mail para {0}. Escreva aqui o código que está nele. Se vier um link, toque no link e depois entre com a senha.', [_confirmar]), style: apagado.copyWith(height: 1.45)),
        const SizedBox(height: 22),
        if (_recado != null) _faixa(_recado!, Cores.menta, Ic.certo),
        TextField(
          controller: _codigo,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
          autofillHints: const [AutofillHints.oneTimeCode],
          textAlign: TextAlign.center,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _valer(),
          style: titulo(30).copyWith(letterSpacing: 8),
          decoration: InputDecoration(hintText: '000000', hintStyle: titulo(30).copyWith(letterSpacing: 8, color: Cores.linha), semanticCounterText: '', labelText: null),
        ),
        const SizedBox(height: 16),
        if (_erro != null) _faixa(tr(_erro!), Cores.erro, Ic.aviso),
        Botao(tr('Confirmar'), aoTocar: _valer, ocupado: _ocupado, altura: 54),
        const SizedBox(height: 8),
        TextButton(
            onPressed: _ocupado
                ? null
                : () => _comCodigo(() async {
                      await Nuvem.i.outroCodigo(_confirmar!);
                      if (mounted) setState(() => _recado = tr('Mandámos outro. Veja também a pasta de spam.'));
                    }),
            child: Text(tr('Não chegou? Mandar outro'))),
        TextButton(
            style: TextButton.styleFrom(foregroundColor: Cores.texto2),
            onPressed: _ocupado
                ? null
                : () => setState(() {
                      _confirmar = null;
                      _criar = false;
                      _erro = _recado = null;
                    }),
            child: Text(tr('Voltar'))),
      ];

  Widget _campo(String nome, TextEditingController c, {bool senha = false, TextInputType? tipo, String? dica, List<String>? auto, bool ultimo = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(nome, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          TextField(
            controller: c,
            obscureText: senha && !_ver,
            keyboardType: tipo,
            autocorrect: false,
            enableSuggestions: !senha,
            autofillHints: auto,
            textInputAction: ultimo ? TextInputAction.done : TextInputAction.next,
            onSubmitted: ultimo ? (_) => _enviar() : null,
            decoration: InputDecoration(
              hintText: dica,
              suffixIcon: senha
                  ? IconButton(tooltip: _ver ? tr('Esconder a senha') : tr('Mostrar a senha'), icon: Icone(_ver ? Ic.olhoFechado : Ic.olho, cor: Cores.texto2), onPressed: () => setState(() => _ver = !_ver))
                  : null,
            ),
          ),
        ]),
      );

  Widget _faixa(String t, Color cor, String icone) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [Icone(icone, cor: cor, tamanho: 22), const SizedBox(width: 12), Expanded(child: Text(t))]),
      );

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context);
    final form = AutofillGroup(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (largo) ...[Align(alignment: Alignment.centerLeft, child: Entra(child: Image.asset('assets/logo.png', width: 180))), const SizedBox(height: 18)],
        if (_confirmar != null) ..._pedido(largo) else ...[
        Text(_criar ? tr('Crie sua conta') : tr('Bom te ver de novo'), style: titulo(largo ? 34 : 28)),
        const SizedBox(height: 4),
        Text(tr('A mesma conta serve no PC e no celular.'), style: apagado),
        const SizedBox(height: 22),
        if (_recado != null) _faixa(_recado!, Cores.menta, Ic.certo),
        if (_criar) _campo(tr('Nome de usuário'), _nome, dica: tr('letras minúsculas, números e _'), auto: const [AutofillHints.newUsername]),
        _campo(tr('E-mail'), _email, tipo: TextInputType.emailAddress, auto: const [AutofillHints.email]),
        _campo(tr('Senha'), _senha, senha: true, dica: _criar ? tr('8 caracteres ou mais') : null, auto: [_criar ? AutofillHints.newPassword : AutofillHints.password], ultimo: true),
        if (_criar)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: CheckboxListTile(
              value: _idade,
              onChanged: (v) => setState(() => _idade = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              checkColor: Cores.sobreMenta,
              title: Text(tr('Tenho 13 anos ou mais')),
            ),
          ),
        if (_erro != null) _faixa(tr(_erro!), Cores.erro, Ic.aviso),
        Botao(_criar ? tr('Criar conta') : tr('Entrar'), aoTocar: _enviar, ocupado: _ocupado, altura: 54),
        if (_contas.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(children: [const Expanded(child: Divider()), Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text(tr('ou entre com'), style: apagado)), const Expanded(child: Divider())]),
          ),
          Row(children: [
            for (final (i, c) in _contas.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: Tooltip(
                  message: tr('Entrar com {0}', [Nuvem.contasDeFora[c]]),
                  child: Toque(
                    aoTocar: _ocupado ? null : () => _comConta(c),
                    nome: tr('Entrar com {0}', [Nuvem.contasDeFora[c]]),
                    child: Container(height: 54, alignment: Alignment.center, decoration: BoxDecoration(color: Cores.cartao2, borderRadius: BorderRadius.circular(14)), child: Marca(c, tamanho: c == 'google' ? 19 : 26)),
                  ),
                ),
              ),
            ],
          ]),
        ],
        const SizedBox(height: 14),
        Botao(
          _criar ? tr('Já tenho conta') : tr('Criar conta'),
          principal: false,
          altura: 52,
          aoTocar: _ocupado ? null : () => setState(() {
                _criar = !_criar;
                _erro = _recado = null;
              }),
        ),
        const SizedBox(height: 8),
        if (!Nuvem.i.logado && Nuvem.i.contas.isNotEmpty) TextButton(onPressed: _ocupado ? null : () => trocarDeConta(context), child: Text(tr('Voltar a uma conta deste aparelho'))),
        if (Navigator.of(context).canPop())
          TextButton(style: TextButton.styleFrom(foregroundColor: Cores.texto2), onPressed: _ocupado ? null : () => Navigator.of(context).pop(), child: Text(tr('Cancelar')))
        else
          TextButton(style: TextButton.styleFrom(foregroundColor: Cores.texto2), onPressed: _ocupado ? null : _seguir, child: Text(tr('Entrar sem conta'))),
        const LerTextos(),
        ],
      ]),
    );
    final centrado = ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400), child: form);
    if (largo) {
      return Scaffold(
        body: Row(children: [
          const Expanded(child: Stack(fit: StackFit.expand, children: [Paisagem(), Align(alignment: Alignment(0, -0.32), child: Voo(largura: 260))])),
          Expanded(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28), child: centrado))),
        ]),
      );
    }
    // No celular a paisagem fica no topo e a folha do formulario sobe por cima dela.
    final topo = (MediaQuery.sizeOf(context).height * 0.36).clamp(220.0, 360.0);
    return Scaffold(
      body: SingleChildScrollView(
        child: Stack(children: [
          SizedBox(height: topo, child: const Stack(fit: StackFit.expand, children: [Paisagem(), Align(alignment: Alignment(0, -0.25), child: Voo(largura: 132))])),
          Padding(
            padding: EdgeInsets.only(top: topo - 26),
            child: Material(
              color: Cores.fundo,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              child: Container(
            constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height - topo + 26),
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(24, 26, 24, 24 + MediaQuery.paddingOf(context).bottom),
            alignment: Alignment.topCenter,
            child: centrado,
          ),
          ),
          ),
        ]),
      ),
    );
  }
}

/// Quem entrou por outra conta pela primeira vez escolhe aqui o nome. Fechar sem escolher desiste.
class EscolherNome extends StatefulWidget {
  const EscolherNome({super.key});

  @override
  State<EscolherNome> createState() => _EscolherNomeState();
}

class _EscolherNomeState extends State<EscolherNome> {
  final _nome = TextEditingController();
  bool _idade = false, _ocupado = false;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _seguir() async {
    if (!_idade) return setState(() => _erro = tr('Confirme que você tem 13 anos ou mais.'));
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      await Nuvem.i.criarPerfil(_nome.text);
      if (mounted) Navigator.of(context).pop(true);
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_ocupado,
        onPopInvokedWithResult: (saiu, r) {
          if (saiu && r != true) Nuvem.i.sair();
        },
        child: Pagina(
          nome: tr('Como vão te chamar?'),
          largura: 480,
          child: ListView(padding: const EdgeInsets.fromLTRB(18, 16, 18, 32), children: [
            ValueListenableBuilder(valueListenable: _nome, builder: (_, v, __) => Center(child: Foto(v.text, null, tamanho: 120))),
            const SizedBox(height: 24),
            Text(tr('Nome de usuário'), style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            TextField(controller: _nome, autocorrect: false, decoration: InputDecoration(hintText: tr('letras minúsculas, números e _'))),
            const SizedBox(height: 10),
            CheckboxListTile(value: _idade, onChanged: (v) => setState(() => _idade = v ?? false), controlAffinity: ListTileControlAffinity.leading, contentPadding: EdgeInsets.zero, checkColor: Cores.sobreMenta, title: Text(tr('Tenho 13 anos ou mais'))),
            if (_erro != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(tr(_erro!), style: TextStyle(color: Cores.erro, fontWeight: FontWeight.w700))),
            const SizedBox(height: 8),
            Botao(tr('Continuar'), aoTocar: _seguir, ocupado: _ocupado, altura: 52),
          ]),
        ),
      );
}
