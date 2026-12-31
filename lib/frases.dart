import 'package:flutter/material.dart';

import 'nucleo/blocos.dart';

/// Um pedaco de um valor, por ordem: texto solto, um encaixe, uma escolha, um objeto, um nome ou uma lista.
sealed class Parte {
  const Parte();
}

class PTexto extends Parte {
  const PTexto(this.t);
  final String t;
}

class PValor extends Parte {
  const PValor(this.k, this.cabe);
  final String k;
  final Cabe cabe;
}

class POpcao extends Parte {
  const POpcao(this.k, this.opcoes, {this.curtas = const {}});
  final String k;
  final Map<String, String> opcoes, curtas;
}

class PObjeto extends Parte {
  const PObjeto();
}

class PNome extends Parte {
  const PNome(this.k, this.fonte, this.vazio);
  final String k, fonte, vazio;
}

class PLista extends Parte {
  const PLista(this.k);
  final String k;
}

const _iguais = {'==': 'igual a', '~=': 'diferente de'};

/// Os pedacos de uma conta, uma pergunta ou outro valor que nao e so um numero ou um texto.
List<Parte> partesDoValor(Map<dynamic, dynamic> v) => switch (v['v']) {
      'var' => [PTexto('${v['n']}'.isEmpty ? 'variável?' : '${v['n']}')],
      'attr' => [
          POpcao('a', {for (final a in atributos.entries) if (a.value.$3) a.key: a.value.$1}),
          const PTexto('de'),
          const PObjeto()
        ],
      'param' => const [PTexto('valor recebido')],
      'conta' => [const PValor('a', Cabe.numero), const POpcao('op', operacoes, curtas: {'+': '+', '-': '−', '*': '×', '/': '÷'}), const PValor('b', Cabe.numero)],
      'cmp' => [const PValor('a', Cabe.tudo), POpcao('op', comparaLogico(v) ? _iguais : comparacoes, curtas: const {'>': '>', '<': '<', '>=': '≥', '<=': '≤', '==': '=', '~=': '≠'}), const PValor('b', Cabe.tudo)],
      'e_ou' => const [
          PValor('a', Cabe.logico),
          POpcao('op', {'and': 'e', 'or': 'ou'}),
          PValor('b', Cabe.logico)
        ],
      'nao' => const [PTexto('não'), PValor('a', Cabe.logico)],
      'fun' => const [POpcao('f', funcoes), PValor('a', Cabe.numero)],
      'sorteio' => const [PTexto('sorteio de'), PValor('a', Cabe.numero), PTexto('a'), PValor('b', Cabe.numero)],
      'juntar' => const [PTexto('juntar'), PValor('a', Cabe.tudo), PTexto('e'), PValor('b', Cabe.tudo)],
      'ui' => [POpcao('a', {for (final a in atributosUi.entries) a.key: a.value.$1}), const PTexto('do elemento'), const PNome('n', 'botao', 'elemento?')],
      'abreviar' => const [PTexto('abreviar'), PValor('a', Cabe.numero)],
      'distancia' => const [PTexto('distância até'), PObjeto()],
      'angulo_ate' => const [PTexto('ângulo até'), PObjeto()],
      'traduzir' => const [PTexto('traduzir'), PValor('a', Cabe.tudo)],
      'lingua' => const [PTexto('língua do jogo')],
      'nome_jogador' => const [PTexto('nome do jogador')],
      'na_app' => const [PTexto('está na app da Veyra')],
      'internet' => const [PTexto('tem internet')],
      'mira' => const [PTexto('ângulo da mira')],
      'celular' => const [PTexto('está no celular')],
      'ligado' => const [POpcao('p', partesLigadas), PTexto('de'), PObjeto(), PTexto('ligada')],
      'existe' => const [PObjeto(), PTexto('existe')],
      'ruido' => const [PTexto('ruído em'), PValor('x', Cabe.numero), PValor('y', Cabe.numero), PTexto('manchas de'), PValor('s', Cabe.numero)],
      'do_tile' => const [POpcao('q', doTile)],
      'tile_em' => const [PTexto('tile do mapa'), PNome('m', 'mapa', 'mapa?'), PTexto('em x'), PValor('x', Cabe.numero), PTexto('y'), PValor('y', Cabe.numero)],
      'tela' => const [PTexto('tela apertada')],
      'tem_save' => const [PTexto('tem jogo salvo')],
      'toque' => [PTexto(v['q'] == 'y' ? 'y do toque' : 'x do toque')],
      'tecla' => const [PTexto('tecla'), PNome('k', 'tecla', 'tecla?'), PTexto('apertada')],
      'contar' => const [PTexto('quantos'), PNome('f', 'quem', 'objetos'), PTexto('existem')],
      'item' => const [PTexto('item atual')],
      'lista_item' => const [PTexto('item'), PValor('i', Cabe.numero), PTexto('de'), PLista('n')],
      'lista_tam' => const [PTexto('quantos itens em'), PLista('n')],
      'lista_tem' => const [PLista('n'), PTexto('tem'), PValor('a', Cabe.tudo)],
      'controle' => [PTexto(const {'x': 'controle ↔', 'y': 'controle ↕', 'acao': 'botão de ação'}['${v['q']}'] ?? '?')],
      _ => const [PTexto('?')],
    };

/// As cores dos blocos e das pilulas. Os outros temas vem a seguir: quem desenha so conhece esta classe.
class CoresDosBlocos {
  const CoresDosBlocos();
  static const _cat = {
    'quando': 0xFF3B9A5B, 'mover': 0xFF3D7DD8, 'objeto': 0xFF7C57D6, 'controle': 0xFFCC7A22, 'tempo': 0xFF9A7A14, 'variaveis': 0xFFD6504C, 'listas': 0xFFB2603A, //
    'conversa': 0xFF35917A, 'mapa': 0xFF6B8A24, 'camera': 0xFF5865D0, 'interface': 0xFF2B8AA0, 'jogo': 0xFFC64A92, 'app': 0xFF2E9A70, 'meus': 0xFF1F8E8E, 'ajuda': 0xFF69707E,
  };
  static const _pil = {Cabe.numero: 0xFFFFFFFF, Cabe.texto: 0xFFE2F4D0, Cabe.logico: 0xFFFFD9A0, Cabe.objeto: 0xFFDDD3FF, Cabe.variavel: 0xFFFFC2C2, Cabe.lista: 0xFFF7CDB9, Cabe.tudo: 0xFFFFFFFF};
  Color categoria(String c) => Color(_cat[c] ?? 0xFF69707E);

  /// Uma pilula dentro de outra igual fica um pouco mais escura, para se ver onde acaba.
  Color pilula(Cabe t, int nivel) {
    final c = Color(_pil[t]!);
    return nivel.isEven ? c : Color.lerp(c, Colors.black, 0.07)!;
  }
}
