import 'package:flutter/material.dart';

import 'lingua.dart';
import 'nucleo/blocos.dart';
import 'prefs.dart';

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

/// Como se veem os blocos: o formato e as cores que a pessoa escolheu. Quem desenha so conhece esta classe.
class CoresDosBlocos {
  const CoresDosBlocos(this.formato, this.tema, [this.minhas = const {}]);
  final String formato, tema;
  final Map<String, int> minhas;
  static CoresDosBlocos get atual => CoresDosBlocos(Prefs.i.formatoBlocos, Prefs.i.coresBlocos, Prefs.i.corDeCada);

  static const formatos = {'padrao': 'Padrão', 'moderno': 'Moderno', 'fino': 'Bordas finas'};

  /// Nome e para que serve cada um. "minhas" so aparece depois de a pessoa mudar uma cor.
  static const temas = {
    'veyra': ('Veyra', 'Suaves, para muitas horas'),
    'vivo': ('Vivo', 'Fortes, fáceis de distinguir'),
    'calmo': ('Calmo', 'Quase cinza'),
    'doce': ('Doce', 'Tons claros'),
    'sol': ('Sol', 'Fundo branco, para ver na rua'),
    'contraste': ('Contraste', 'Para quem confunde cores'),
  };

  static const _suave = {
    'quando': 0xFF4A8A62, 'mover': 0xFF4A78B0, 'objeto': 0xFF7B68B0, 'controle': 0xFFA56F36, 'tempo': 0xFF877034, 'variaveis': 0xFFB4605C, 'listas': 0xFF9A6448, //
    'conversa': 0xFF44857A, 'mapa': 0xFF6B7F3C, 'camera': 0xFF666FB0, 'interface': 0xFF3F7F90, 'jogo': 0xFFA3608A, 'app': 0xFF3F8A74, 'meus': 0xFF3C8080, 'ajuda': 0xFF69707E,
  };
  static const _vivo = {
    'quando': 0xFF3B9A5B, 'mover': 0xFF3D7DD8, 'objeto': 0xFF7C57D6, 'controle': 0xFFCC7A22, 'tempo': 0xFF9A7A14, 'variaveis': 0xFFD6504C, 'listas': 0xFFB2603A, //
    'conversa': 0xFF35917A, 'mapa': 0xFF6B8A24, 'camera': 0xFF5865D0, 'interface': 0xFF2B8AA0, 'jogo': 0xFFC64A92, 'app': 0xFF2E9A70, 'meus': 0xFF1F8E8E, 'ajuda': 0xFF69707E,
  };

  /// As oito cores que quase toda a gente distingue (Okabe e Ito), repetidas em grupos que raramente se juntam.
  static const _contraste = {
    'quando': 0xFF009E73, 'mover': 0xFF56B4E9, 'objeto': 0xFFF0E442, 'controle': 0xFFE69F00, 'tempo': 0xFFFFFFFF, 'variaveis': 0xFFD55E00, 'listas': 0xFFD55E00, //
    'conversa': 0xFF0072B2, 'mapa': 0xFF56B4E9, 'camera': 0xFF0072B2, 'interface': 0xFF009E73, 'jogo': 0xFFCC79A7, 'app': 0xFFCC79A7, 'meus': 0xFFF0E442, 'ajuda': 0xFF9A9A9A,
  };
  static const _pil = {Cabe.numero: 0xFFFFFFFF, Cabe.texto: 0xFFE2F4D0, Cabe.logico: 0xFFFFD9A0, Cabe.objeto: 0xFFDDD3FF, Cabe.variavel: 0xFFFFC2C2, Cabe.lista: 0xFFF7CDB9, Cabe.tudo: 0xFFFFFFFF};
  static const tinta = Color(0xFF1B1D22);

  bool get claro => tema == 'sol';
  bool get fino => formato == 'fino';

  /// Os blocos encaixam por um dente.
  bool get dente => formato == 'padrao';
  double get canto => formato == 'moderno' ? 13 : 6;

  /// Entre dois blocos.
  double get folga => dente ? 2 : 5;

  Color get mesa => Color(claro ? 0xFFEFF1F4 : (tema == 'contraste' ? 0xFF101113 : 0xFF2B2D31));
  Color get naMesa => claro ? const Color(0xFF4A4E57) : const Color(0xFFB4B7BE);
  Color get pontos => claro ? const Color(0x22000000) : const Color(0x1CFFFFFF);
  Color get marca => claro ? tinta : Colors.white;

  /// A cor do assunto.
  Color categoria(String c) {
    Color de(Map<String, int> l) => Color(l[c] ?? 0xFF69707E);
    return switch (tema) {
      'vivo' => de(_vivo),
      'calmo' => Color.lerp(de(_suave), const Color(0xFF4C4F57), 0.62)!,
      'doce' => Color.lerp(de(_vivo), Colors.white, 0.56)!,
      'sol' => Color.lerp(de(_vivo), Colors.black, 0.2)!,
      'contraste' => de(_contraste),
      'minhas' => Color(minhas[c] ?? _suave[c] ?? 0xFF69707E),
      _ => de(_suave),
    };
  }

  /// O corpo de um bloco dessa cor, e a letra que se le em cima dele.
  Color corpo(Color cor) => fino ? Color.lerp(cor, claro ? Colors.white : const Color(0xFF1D1F23), 0.84)! : cor;
  Color letra(Color cor) => corpo(cor).computeLuminance() > (tema == 'contraste' ? 0.18 : 0.36) ? tinta : Colors.white;

  /// O fundo de uma escolha dentro do bloco.
  Color buraco(Color cor) => letra(cor) == tinta ? const Color(0x1F000000) : const Color(0x3D000000);

  /// Uma pilula dentro de outra igual fica um pouco mais escura, para se ver onde acaba.
  Color pilula(Cabe t, int nivel) {
    final c = Color(_pil[t]!);
    return nivel.isEven ? c : Color.lerp(c, Colors.black, 0.07)!;
  }
}

/// O corpo de um bloco: o dente do de cima entra em cima, o dele sai em baixo.
class PintaBloco extends CustomPainter {
  const PintaBloco(this.jeito, this.cor, {this.deCima, this.chapeu = false, this.abraco = false, this.pe = false, this.marca});
  final CoresDosBlocos jeito;
  final Color cor;
  final Color? deCima, marca;
  final bool chapeu, abraco, pe;

  static const _x = 18.0, _w = 26.0, _h = 6.0;
  static RRect _dente(double y, double x) => RRect.fromRectAndCorners(Rect.fromLTWH(x, y - 1, _w, _h + 1), bottomLeft: const Radius.circular(6), bottomRight: const Radius.circular(6));

  @override
  void paint(Canvas c, Size s) {
    final canto = Radius.circular(jeito.canto), alto = Radius.circular(chapeu && jeito.formato != 'moderno' ? 22 : jeito.canto);
    final r = RRect.fromRectAndCorners(Offset.zero & s, topLeft: pe ? Radius.zero : alto, topRight: chapeu ? alto : canto, bottomRight: canto, bottomLeft: abraco ? Radius.zero : canto);
    void risco(Color cor, double grossura) => c.drawRRect(
        r.deflate(grossura / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = grossura
          ..color = cor);
    c.drawRRect(r, Paint()..color = jeito.corpo(cor));
    if (jeito.fino) {
      risco(cor, 2);
    } else {
      c.save();
      c.clipRRect(r);
      if (!pe) c.drawRect(Rect.fromLTWH(0, 0, s.width, 2), Paint()..color = const Color(0x24FFFFFF));
      c.drawRect(Rect.fromLTWH(abraco ? 15 : 0, s.height - 2, s.width, 2), Paint()..color = const Color(0x26000000));
      c.restore();
    }
    if (jeito.dente) {
      // Dentro de um abraco o dente sai mais a direita. O bloco seguinte pinta o de cima por cima dele.
      c.drawRRect(_dente(s.height, abraco ? _x + 15 : _x), Paint()..color = cor);
      if (deCima != null) c.drawRRect(_dente(-1, _x), Paint()..color = deCima!);
    }
    if (marca != null) risco(marca!, 2.5);
  }

  @override
  bool shouldRepaint(PintaBloco o) => o.jeito.formato != jeito.formato || o.jeito.tema != jeito.tema || o.cor != cor || o.deCima != deCima || o.marca != marca || o.abraco != abraco || o.chapeu != chapeu;
}

/// A mesa com pontinhos.
class Pontos extends CustomPainter {
  const Pontos(this.jeito, {this.pan = Offset.zero, this.zoom = 1});
  final CoresDosBlocos jeito;
  final Offset pan;
  final double zoom;

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = jeito.mesa);
    final p = Paint()..color = jeito.pontos;
    // De longe, metade dos pontos: juntos demais viravam uma mancha.
    final passo = 22 * zoom * (zoom < 0.6 ? 2 : 1);
    for (var y = (pan.dy + 11) % passo; y < s.height; y += passo) {
      for (var x = (pan.dx + 11) % passo; x < s.width; x += passo) {
        c.drawCircle(Offset(x, y), 1.3, p);
      }
    }
  }

  @override
  bool shouldRepaint(Pontos o) => o.jeito.mesa != jeito.mesa || o.pan != pan || o.zoom != zoom;
}

/// Tres blocos de exemplo, para ver um formato e umas cores antes de escolher.
class AmostraDeBlocos extends StatelessWidget {
  const AmostraDeBlocos(this.jeito, {super.key});
  final CoresDosBlocos jeito;

  @override
  Widget build(BuildContext context) {
    Widget bloco(String c, List<(Cabe?, String)> partes, {String? deCima}) {
      final cor = jeito.categoria(c), letra = TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: jeito.letra(cor));
      return Padding(
        padding: EdgeInsets.only(bottom: jeito.folga),
        child: CustomPaint(
          painter: PintaBloco(jeito, cor, chapeu: c == 'quando', deCima: deCima == null ? null : jeito.categoria(deCima)),
          child: Container(
            height: c == 'quando' ? 50 : 46,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final (i, (t, x)) in partes.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                if (t == null) Text(x, style: letra) else Container(height: 32, constraints: const BoxConstraints(minWidth: 38), padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: jeito.pilula(t, 0), borderRadius: BorderRadius.circular(16)), child: Center(widthFactor: 1, child: Text(x, style: letra.copyWith(color: CoresDosBlocos.tinta)))),
              ],
            ]),
          ),
        ),
      );
    }

    return ExcludeSemantics(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        bloco('quando', [(null, tr('Quando começar'))]),
        bloco('variaveis', [(null, tr('pôr')), (Cabe.variavel, tr('vida')), (null, tr('em')), (Cabe.numero, '3')], deCima: 'quando'),
        bloco('mover', [(null, tr('andar')), (Cabe.numero, '180')], deCima: 'variaveis'),
      ]),
    );
  }
}
