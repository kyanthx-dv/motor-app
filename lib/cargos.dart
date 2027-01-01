import 'package:flutter/material.dart';

import 'icones.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'pecas.dart';
import 'tema.dart';
import 'visual.dart';

/// Os cargos: so a Veyra os da, e o servidor e que os guarda. Aqui so se mostram.
class Cargo {
  const Cargo(this.nome, this.oque, this.icone, this._escuro, this._claro);
  final String nome, oque, icone;

  /// Fundo e letra, nos temas escuros e no claro.
  final (Color, Color) _escuro, _claro;
  Color get fundo => Cores.claro ? _claro.$1 : _escuro.$1;
  Color get cor => Cores.claro ? _claro.$2 : _escuro.$2;

  static const todos = {
    'fundador': Cargo('Fundador', 'Criou a Veyra', Ic.coroa, (Color(0xFF38290B), Color(0xFFFFD479)), (Color(0xFFFFF0D2), Color(0xFF7A4A00))),
    'adm': Cargo('ADM', 'Cuida de tudo: pessoas, conteúdo e avisos', Ic.escudo, (Color(0xFF43201D), Color(0xFFFFB4A6)), (Color(0xFFFDE4DF), Color(0xFF97281A))),
    'moderador': Cargo('Moderador', 'Vê denúncias e aplica as regras', Ic.escudo, (Color(0xFF17304E), Color(0xFFA3C9FF)), (Color(0xFFDDEBFF), Color(0xFF1B4B8C))),
    'criador': Cargo('Criador', 'Já publicou jogos que muita gente jogou', Ic.cubo, (Color(0xFF30244E), Color(0xFFCFB8FF)), (Color(0xFFEDE4FF), Color(0xFF55309C))),
    'testador': Cargo('Testador', 'Ajudou a testar a Veyra antes do lançamento', Ic.frasco, (Color(0xFF15382D), Color(0xFF7DEBC2)), (Color(0xFFD9F5E9), Color(0xFF0B5E45))),
    'verificado': Cargo('Verificado', 'A Veyra confirmou que é mesmo esta pessoa', Ic.selo, (Color(0xFF15382D), Color(0xFF6BE8BB)), (Color(0xFFD9F5E9), Color(0xFF0B5E45))),
  };
  static const daEquipe = {'fundador', 'adm', 'moderador'};
}

/// O nome do cargo com o seu simbolo. Um toque explica.
class EtiquetaCargo extends StatelessWidget {
  const EtiquetaCargo(this.id, {super.key, this.toca = true});
  final String id;
  final bool toca;

  @override
  Widget build(BuildContext context) {
    final c = Cargo.todos[id];
    if (c == null) return const SizedBox.shrink();
    final corpo = Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.fundo, borderRadius: BorderRadius.circular(9)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icone(c.icone, tamanho: 17, cor: c.cor),
        const SizedBox(width: 7),
        Flexible(child: Text(tr(c.nome), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c.cor))),
      ]),
    );
    return toca ? Toque(aoTocar: () => explicarCargos(context), raio: 9, nome: tr('Cargo {0}', [tr(c.nome)]), child: ExcludeSemantics(child: corpo)) : corpo;
  }
}

/// So o simbolo, cheio e a cor do cargo, a seguir ao nome. Cada cargo tem uma forma sua.
class SimboloCheio extends StatelessWidget {
  const SimboloCheio(this.id, {super.key, this.tamanho = 20});
  final String id;
  final double tamanho;

  static const _formas = {
    'fundador': 'M5 20.5L19 20.5L19 18L5 18ZM4.600 16.200L19.400 16.200L21.800 6.200L16.300 9.600L12 3L7.700 9.600L2.200 6.200Z',
    'adm': 'M12 2.200L20.500 5.400L20.500 11.500C20.500 16.700 17 20.200 12 22C7 20.200 3.500 16.700 3.500 11.500L3.500 5.400ZM12 7L10.600 10.300L7.200 10.600L9.800 12.900L9 16.200L12 14.400L15 16.200L14.200 12.900L16.800 10.600L13.400 10.300Z',
    'moderador': 'M12 2.200L20.500 5.400L20.500 11.500C20.500 16.700 17 20.200 12 22L12 2.200ZM10.300 2.900L3.500 5.400L3.500 11.500C3.500 16 6.200 19.300 10.300 21.200Z',
    'criador': 'M12 1.800L21 6.300L12 10.800L3 6.300ZM2.500 8.200L11.100 12.500L11.100 22L2.500 17.700ZM21.500 8.200L12.900 12.500L12.900 22L21.500 17.700Z',
    'testador': 'M8.300 2.500L15.700 2.500L15.700 4.700L14.800 4.700L14.800 9.300L20.300 18.600C21.200 20.200 20.200 21.800 18.400 21.800L5.600 21.800C3.800 21.800 2.800 20.200 3.700 18.600L9.200 9.300L9.200 4.700L8.300 4.700ZM10.800 10.200L8.300 14.400L15.700 14.400L13.200 10.200Z',
  };

  static Color cor(String id) => Cores.claro
      ? Cargo.todos[id]?.cor ?? Cores.texto2
      : switch (id) { 'fundador' => const Color(0xFFFFC94D), 'adm' => const Color(0xFFFF8674), 'moderador' => const Color(0xFF7DB3FF), 'criador' => const Color(0xFFB794FF), 'testador' => const Color(0xFF5FD0E6), _ => Cores.texto2 };

  @override
  Widget build(BuildContext context) {
    if (id == 'verificado') return SeloCheio(tamanho: tamanho, cor: Cores.menta, certo: Cores.sobreMenta);
    final f = _formas[id];
    return f == null ? const SizedBox.shrink() : Semantics(label: tr(Cargo.todos[id]!.nome), child: IconeCheio(f, tamanho: tamanho, cor: cor(id)));
  }
}

List<String> cargosDe(Map p) => [for (final x in p['cargos'] is List ? p['cargos'] as List : const []) if (Cargo.todos.containsKey(x)) '$x'];

/// Os simbolos de uma pessoa, juntos: o selo primeiro. Um toque diz o que sao; nos seus, escolhe quais se veem.
class SimbolosDaPessoa extends StatelessWidget {
  const SimbolosDaPessoa(this.usuario, this.ids, {super.key, this.tamanho = 22, this.meu = false, this.aoMudar});
  final String usuario;
  final List<String> ids;
  final double tamanho;
  final bool meu;
  final VoidCallback? aoMudar;

  @override
  Widget build(BuildContext context) => Toque(
        aoTocar: () async {
          await folha<void>(context, meu ? tr('Os seus símbolos') : usuario, (_) => _OsSimbolos(ids, meu));
          aoMudar?.call();
        },
        nome: tr('Símbolos de {0}', [usuario]),
        raio: 8,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: ExcludeSemantics(child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final (i, x) in [if (ids.contains('verificado')) 'verificado', ...ids.where((x) => x != 'verificado')].indexed) ...[if (i > 0) const SizedBox(width: 6), SimboloCheio(x, tamanho: tamanho)],
          ])),
        ),
      );
}

class _OsSimbolos extends StatefulWidget {
  const _OsSimbolos(this.ids, this.meu);
  final List<String> ids;
  final bool meu;

  @override
  State<_OsSimbolos> createState() => _OsSimbolosState();
}

class _OsSimbolosState extends State<_OsSimbolos> {
  List<Map<String, dynamic>>? _meus;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    if (widget.meu) Nuvem.i.meusCargos().then((l) => mounted ? setState(() => _meus = l) : null, onError: (Object _) => null);
  }

  /// O servidor so muda os cargos que a pessoa tem mesmo.
  Future<void> _mudar(Map<String, dynamic> c) async {
    setState(() => _ocupado = true);
    final deu = await tentar(context, () => Nuvem.i.mostrarCargo('${c['cargo']}', c['mostra'] != true));
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      if (deu) c['mostra'] = c['mostra'] != true;
    });
    if (deu) Visuais.i.limpar();
  }

  Widget _linha(String id, [Map<String, dynamic>? c]) {
    final x = Cargo.todos[id]!;
    final w = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(children: [
        SimboloCheio(id, tamanho: 28),
        const SizedBox(width: 15),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr(x.nome), style: forte), Text(tr(x.oque), style: TextStyle(fontSize: 14, color: Cores.texto2))])),
        if (c != null) ExcludeSemantics(child: IgnorePointer(child: Switch(value: c['mostra'] == true, onChanged: (_) {}))),
      ]),
    );
    return c == null ? w : Semantics(toggled: c['mostra'] == true, child: Toque(aoTocar: _ocupado ? null : () => _mudar(c), nome: tr(x.nome), child: w));
  }

  @override
  Widget build(BuildContext context) {
    final l = _meus;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CaixaLinhas([
        if (l != null) for (final c in l) if (Cargo.todos.containsKey(c['cargo'])) _linha('${c['cargo']}', c),
        if (l == null) for (final x in widget.ids) _linha(x),
      ], sobreCartao: true),
      const SizedBox(height: 14),
      Text(widget.meu ? tr('Desligue o que não quer mostrar. Quem é da equipe aparece sempre com o símbolo nas conversas.') : tr('Só a Veyra dá cargos. Quem é da equipe nunca pede a sua senha.'), style: apagado),
      const SizedBox(height: 6),
      Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => explicarCargos(context), child: Text(tr('Ver todos os cargos')))),
    ]);
  }
}

/// O quadrado com o simbolo do cargo, para as listas.
class SimboloCargo extends StatelessWidget {
  const SimboloCargo(this.c, {super.key});
  final Cargo c;

  @override
  Widget build(BuildContext context) => Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: c.fundo, borderRadius: BorderRadius.circular(12)), child: Icone(c.icone, tamanho: 21, cor: c.cor));
}

Future<void> explicarCargos(BuildContext context) => folha<void>(context, tr('Cargos da Veyra'), (_) {
      Widget linha(Cargo c) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              SimboloCheio(Cargo.todos.entries.firstWhere((e) => e.value == c).key, tamanho: 28),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr(c.nome), style: forte), Text(tr(c.oque), style: TextStyle(fontSize: 14, color: Cores.texto2))])),
            ]),
          );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TituloCaixa(tr('Equipe')),
        CaixaLinhas([for (final e in Cargo.todos.entries) if (Cargo.daEquipe.contains(e.key)) linha(e.value)], sobreCartao: true),
        TituloCaixa(tr('Comunidade')),
        CaixaLinhas([for (final e in Cargo.todos.entries) if (!Cargo.daEquipe.contains(e.key)) linha(e.value)], sobreCartao: true),
        const SizedBox(height: 16),
        Text(tr('Só a Veyra dá cargos. Quem é da equipe nunca pede a sua senha.'), style: apagado),
      ]);
    });
