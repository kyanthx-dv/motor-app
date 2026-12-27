import 'package:flutter/material.dart';

import 'casca.dart';
import 'nuvem.dart';
import 'paisagem.dart';
import 'pecas.dart';
import 'posts.dart';
import 'tema.dart';

class Entrar extends StatefulWidget {
  const Entrar({super.key, this.criar = false});
  final bool criar;

  @override
  State<Entrar> createState() => _EntrarState();
}

class _EntrarState extends State<Entrar> {
  final _email = TextEditingController(), _senha = TextEditingController(), _nome = TextEditingController();
  late bool _criar = widget.criar;
  bool _ver = false, _idade = false, _ocupado = false;
  String? _erro, _recado;

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    _nome.dispose();
    super.dispose();
  }

  void _seguir() {
    Posts.i.limpar();
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const Casca()), (_) => false);
  }

  Future<void> _enviar() async {
    if (_ocupado) return;
    final falta = _email.text.trim().isEmpty || _senha.text.isEmpty || (_criar && _nome.text.trim().isEmpty);
    if (falta || (_criar && !_idade)) {
      setState(() => _erro = falta ? 'Preencha todos os campos.' : 'Confirme que você tem 13 anos ou mais.');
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
          setState(() {
            _criar = false;
            _recado = 'Conta criada. Confirme pelo link que enviamos para o seu e-mail e depois entre aqui.';
          });
          return;
        }
      } else {
        await Nuvem.i.entrar(_email.text, _senha.text);
      }
      if (mounted) _seguir();
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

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
                  ? IconButton(tooltip: _ver ? 'Esconder a senha' : 'Mostrar a senha', icon: Icon(_ver ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: Cores.texto2), onPressed: () => setState(() => _ver = !_ver))
                  : null,
            ),
          ),
        ]),
      );

  Widget _faixa(String t, Color cor, IconData icone) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [Icon(icone, color: cor, size: 22), const SizedBox(width: 12), Expanded(child: Text(t))]),
      );

  @override
  Widget build(BuildContext context) {
    final largo = telaLarga(context);
    final form = AutofillGroup(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (largo) ...[Align(alignment: Alignment.centerLeft, child: Entra(child: Image.asset('assets/logo.png', width: 180))), const SizedBox(height: 18)],
        Text(_criar ? 'Crie sua conta' : 'Bom te ver de novo', style: titulo(largo ? 34 : 28)),
        const SizedBox(height: 4),
        const Text('A mesma conta serve no PC e no celular.', style: apagado),
        const SizedBox(height: 22),
        if (_recado != null) _faixa(_recado!, Cores.menta, Icons.mark_email_read_rounded),
        if (_criar) _campo('Nome de usuário', _nome, dica: 'letras minúsculas, números e _', auto: const [AutofillHints.newUsername]),
        _campo('E-mail', _email, tipo: TextInputType.emailAddress, auto: const [AutofillHints.email]),
        _campo('Senha', _senha, senha: true, dica: _criar ? '8 caracteres ou mais' : null, auto: [_criar ? AutofillHints.newPassword : AutofillHints.password], ultimo: true),
        if (_criar)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: CheckboxListTile(
              value: _idade,
              onChanged: (v) => setState(() => _idade = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              checkColor: Cores.sobreMenta,
              title: const Text('Tenho 13 anos ou mais'),
            ),
          ),
        if (_erro != null) _faixa(_erro!, Cores.erro, Icons.error_outline_rounded),
        Botao(_criar ? 'Criar conta' : 'Entrar', aoTocar: _enviar, ocupado: _ocupado, altura: 54),
        const SizedBox(height: 14),
        Botao(
          _criar ? 'Já tenho conta' : 'Criar conta',
          principal: false,
          altura: 52,
          aoTocar: _ocupado ? null : () => setState(() {
                _criar = !_criar;
                _erro = _recado = null;
              }),
        ),
        const SizedBox(height: 8),
        TextButton(style: TextButton.styleFrom(foregroundColor: Cores.texto2), onPressed: _ocupado ? null : _seguir, child: const Text('Entrar sem conta')),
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
