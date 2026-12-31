import 'package:flutter/material.dart';

import 'icones.dart';
import 'lingua.dart';
import 'pecas.dart';
import 'tema.dart';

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

class EtiquetasCargos extends StatelessWidget {
  const EtiquetasCargos(this.ids, {super.key});
  final List<String> ids;

  static List<String> de(Map p) => [for (final x in p['cargos'] is List ? p['cargos'] as List : const []) if (Cargo.todos.containsKey(x)) '$x'];

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [for (final x in ids) if (x != 'verificado') EtiquetaCargo(x)]);
}

/// O selo ao lado do nome de quem a Veyra confirmou. Um toque explica.
class Selo extends StatelessWidget {
  const Selo({super.key, this.tamanho = 22});
  final double tamanho;

  @override
  Widget build(BuildContext context) => Toque(aoTocar: () => explicarCargos(context), raio: tamanho / 2, nome: tr('Verificado'), child: SeloCheio(tamanho: tamanho, cor: Cores.menta, certo: Cores.sobreMenta));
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
              SimboloCargo(c),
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
