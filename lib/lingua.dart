import 'linguas/en.dart';
import 'linguas/es.dart';

/// As linguas da app. O portugues e o original: esta no proprio codigo, dentro de [tr].
const linguas = {'pt': 'Português', 'en': 'English', 'es': 'Español'};

/// A lingua em uso.
String linguaAtual = 'pt';

/// [escolha] vazia = a do [aparelho], ou o ingles se a app nao a tiver.
void porLingua(String escolha, String aparelho) {
  linguaAtual = linguas.containsKey(escolha) ? escolha : (linguas.containsKey(aparelho) ? aparelho : 'en');
}

/// O que se pediu e nao tem traducao: os testes olham para aqui.
final semTraducao = <String>{};

/// Traduz [pt]; `{0}`, `{1}`... sao trocados por [valores]. Uma chave com `#` leva o contexto depois dele, que nao se mostra.
/// Um texto que nao esta na lista (o nome de um jogo, por exemplo) sai como entrou.
String tr(String pt, [List<Object?> valores = const []]) {
  final t = switch (linguaAtual) { 'en' => en[pt], 'es' => es[pt], _ => null };
  if (t == null && linguaAtual != 'pt') semTraducao.add(pt);
  var r = t ?? (pt.contains('#') ? pt.split('#').first : pt);
  // De tras para a frente nao chega: um valor pode ter `{1}` la dentro. Troca-se tudo numa so passagem.
  if (valores.isNotEmpty) r = r.replaceAllMapped(RegExp(r'\{(\d+)\}'), (m) => '${valores[int.parse(m[1]!)]}');
  return r;
}

extension Decimal on String {
  /// 4.2 como se escreve na lingua em uso.
  String get decimal => linguaAtual == 'en' ? this : replaceAll('.', ',');
}
