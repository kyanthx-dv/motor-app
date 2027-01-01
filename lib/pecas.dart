import 'package:flutter/material.dart';

import 'etiquetas.dart';
import 'icones.dart';
import 'imagem.dart';
import 'lingua.dart';
import 'nuvem.dart';
import 'registro.dart';
import 'tema.dart';
import 'visual.dart';

bool semMovimento(BuildContext c) => MediaQuery.disableAnimationsOf(c);

/// Entra a subir e a aparecer, com atraso. [ordem] escalona os itens de uma lista.
class Entra extends StatefulWidget {
  const Entra({super.key, required this.child, this.ordem = 0, this.deLado = false});
  final Widget child;
  final int ordem;
  final bool deLado;

  @override
  State<Entra> createState() => _EntraState();
}

class _EntraState extends State<Entra> with SingleTickerProviderStateMixin {
  late final int _atraso = 70 * widget.ordem.clamp(0, 8);
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: 480 + _atraso));
  late final _a = CurvedAnimation(parent: _c, curve: Interval(_atraso / (480 + _atraso), 1, curve: Curves.easeOutCubic));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (semMovimento(context)) {
      _c.value = 1;
    } else if (_c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _a.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        child: widget.child,
        builder: (_, child) => Opacity(
          opacity: _a.value,
          child: Transform.translate(offset: widget.deLado ? Offset(-14 * (1 - _a.value), 0) : Offset(0, 18 * (1 - _a.value)), child: child),
        ),
      );
}

/// O nome de um grupo de linhas.
class TituloCaixa extends StatelessWidget {
  const TituloCaixa(this.nome, {super.key, this.fim});
  final String nome;
  final Widget? fim;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(4, fim == null ? 20 : 10, 0, fim == null ? 9 : 0),
        child: Row(children: [Expanded(child: Semantics(header: true, child: Text(nome, style: titulo(16.5).copyWith(color: Cores.texto2)))), if (fim != null) fim!]),
      );
}

/// Linhas juntas num cartao, com um risco entre elas.
class CaixaLinhas extends StatelessWidget {
  const CaixaLinhas(this.linhas, {super.key, this.sobreCartao = false});
  final List<Widget> linhas;

  /// Numa folha, que ja tem a cor do cartao.
  final bool sobreCartao;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: sobreCartao ? Cores.cartao2 : Cores.cartao, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, l) in linhas.indexed) ...[if (i > 0) Container(height: 1, color: sobreCartao ? Cores.cartao : Cores.linha), l],
        ]),
      );
}

/// Area que reage ao mouse, ao toque e ao teclado: sobe um pouco com o mouse e encolhe ao apertar.
class Toque extends StatefulWidget {
  const Toque({super.key, required this.child, required this.aoTocar, this.raio = 12, this.sobe = false, this.nome});
  final Widget child;
  final VoidCallback? aoTocar;
  final double raio;
  final bool sobe;
  final String? nome;

  @override
  State<Toque> createState() => _ToqueState();
}

class _ToqueState extends State<Toque> {
  bool _sobre = false, _baixo = false, _foco = false;

  @override
  Widget build(BuildContext context) {
    final parado = semMovimento(context);
    return Semantics(
      button: true,
      label: widget.nome,
      child: FocusableActionDetector(
        enabled: widget.aoTocar != null,
        mouseCursor: widget.aoTocar == null ? MouseCursor.defer : SystemMouseCursors.click,
        onShowHoverHighlight: (v) => setState(() => _sobre = v),
        onShowFocusHighlight: (v) => setState(() => _foco = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.aoTocar?.call())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.aoTocar,
          onTapDown: (_) => setState(() => _baixo = true),
          onTapUp: (_) => setState(() => _baixo = false),
          onTapCancel: () => setState(() => _baixo = false),
          child: AnimatedContainer(
            duration: Duration(milliseconds: parado ? 0 : 140),
            curve: Curves.easeOut,
            transformAlignment: Alignment.center,
            transform: parado
                ? null
                : (Matrix4.translationValues(0, widget.sobe && _sobre && !_baixo ? -4 : 0, 0)..scaleByDouble(_baixo ? 0.97 : 1, _baixo ? 0.97 : 1, 1, 1)),
            foregroundDecoration: _foco ? BoxDecoration(borderRadius: BorderRadius.circular(widget.raio), border: Border.all(color: Cores.menta, width: 2)) : null,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Botao da Veyra. O principal e verde com base mais escura, que afunda ao apertar.
class Botao extends StatefulWidget {
  const Botao(this.texto, {super.key, required this.aoTocar, this.icone, this.principal = true, this.ocupado = false, this.altura = 50, this.sobreImagem = false, this.compacto = false, this.enfeite, this.cor});
  final String texto;
  final String? icone;

  /// Um desenho a cores no lugar do icone.
  final Widget? enfeite;
  final VoidCallback? aoTocar;
  final bool principal;
  final bool ocupado;
  final double altura;

  /// Por cima de uma paisagem o verde e o claro, em todos os temas.
  final bool sobreImagem;

  /// Menos margem, para tres botoes numa linha.
  final bool compacto;

  /// O fundo de um botao secundario, quando o perfil tem tema.
  final Color? cor;

  @override
  State<Botao> createState() => _BotaoState();
}

class _BotaoState extends State<Botao> {
  bool _sobre = false, _baixo = false, _foco = false;

  @override
  Widget build(BuildContext context) {
    final vivo = widget.aoTocar != null && !widget.ocupado;
    final p = widget.principal;
    final cores = widget.sobreImagem ? Paleta.de[Tema.noite]! : Cores.atual;
    final cor = p ? Color.lerp(cores.menta, Colors.white, _sobre ? 0.15 : 0)! : (_sobre ? Cores.linha : widget.cor ?? Cores.cartao2);
    final letra = p ? cores.sobreMenta : Cores.texto;
    return Semantics(
      button: true,
      enabled: vivo,
      label: widget.texto,
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: vivo,
        mouseCursor: vivo ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowHoverHighlight: (v) => setState(() => _sobre = v),
        onShowFocusHighlight: (v) => setState(() => _foco = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.aoTocar?.call())},
        child: GestureDetector(
          onTap: vivo ? widget.aoTocar : null,
          onTapDown: vivo ? (_) => setState(() => _baixo = true) : null,
          onTapUp: (_) => setState(() => _baixo = false),
          onTapCancel: () => setState(() => _baixo = false),
          child: Opacity(
            opacity: vivo || widget.ocupado ? 1 : 0.5,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              height: widget.altura,
              transform: Matrix4.translationValues(0, _baixo ? 3 : 0, 0),
              padding: EdgeInsets.symmetric(horizontal: widget.compacto ? 6 : 20),
              decoration: BoxDecoration(
                color: cor,
                borderRadius: BorderRadius.circular(12),
                border: _foco ? Border.all(color: Cores.texto, width: 2) : null,
                boxShadow: p && !_baixo ? [BoxShadow(color: cores.mentaEscura, offset: const Offset(0, 3))] : null,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (widget.ocupado)
                  SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: letra))
                else ...[
                  if (widget.enfeite != null) ...[widget.enfeite!, const SizedBox(width: 9)],
                  if (widget.icone != null) ...[Icone(widget.icone!, tamanho: widget.compacto ? 19 : 21, cor: letra), SizedBox(width: widget.compacto ? 6 : 9)],
                  Flexible(child: Text(widget.texto, overflow: TextOverflow.ellipsis, style: TextStyle(color: letra, fontWeight: FontWeight.w800, fontSize: widget.compacto ? 15 : 16))),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Foto do perfil, sempre redonda. Sem foto, o passaro com um ? no lugar da cara, numa cor que depende do nome.
class Foto extends StatelessWidget {
  const Foto(this.usuario, this.url, {super.key, this.tamanho = 40, this.moldura, this.semMoldura = false});
  final String usuario;
  final String? url;
  final double tamanho;

  /// Uma moldura para experimentar; sem ela aparece a que a pessoa usa.
  final Object? moldura;
  final bool semMoldura;

  @override
  Widget build(BuildContext context) {
    if (moldura != null) return ComMoldura(moldura: moldura!, tamanho: tamanho, foto: _so);
    if (semMoldura) return _so(tamanho);
    return ListenableBuilder(
      listenable: Visuais.i,
      builder: (_, __) => switch (Visuais.i.de(usuario)?.moldura) { final m? => ComMoldura(moldura: m, tamanho: tamanho, foto: _so), _ => _so(tamanho) },
    );
  }

  Widget _so(double tamanho) {
    final guest = CustomPaint(size: Size.square(tamanho), painter: PintaPassaro(Passaro.fundoDe(usuario), semCara: true));
    return ClipOval(
      child: SizedBox.square(
        dimension: tamanho,
        child: url == null ? guest : Image(image: ResizeImage(ImagemNuvem(url!), width: (tamanho * 3).round()), fit: BoxFit.cover, errorBuilder: (_, __, ___) => guest),
      ),
    );
  }
}

/// Fica no lugar de uma lista sem nada: diz o que e e, se der, o que fazer.
class Vazio extends StatelessWidget {
  const Vazio({super.key, required this.titulo_, required this.texto, this.acao, this.aoTocar, this.triste = false});
  final String titulo_;
  final String texto;
  final String? acao;
  final VoidCallback? aoTocar;
  final bool triste;

  @override
  Widget build(BuildContext context) {
    // So a silhueta, pequena: quem fala e o texto. O Vey a cores fica para a abertura e o login.
    final passaro = Image.asset('assets/voo.png', width: 54, color: Color.lerp(Cores.linha, Cores.texto2, 0.4), excludeFromSemantics: true);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Entra(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              passaro,
              const SizedBox(height: 12),
              Text(titulo_, textAlign: TextAlign.center, style: titulo(18)),
              const SizedBox(height: 6),
              Text(texto, textAlign: TextAlign.center, style: apagado.copyWith(fontSize: 15, height: 1.4)),
              if (acao != null) ...[const SizedBox(height: 20), Botao(acao!, aoTocar: aoTocar, principal: !triste)],
            ]),
          ),
        ),
      ),
    );
  }
}

class Falhou extends StatelessWidget {
  const Falhou(this.texto, {super.key, required this.deNovo});
  final String texto;
  final VoidCallback deNovo;

  @override
  Widget build(BuildContext context) => Vazio(triste: true, titulo_: tr('Não deu para carregar'), texto: tr(texto), acao: tr('Tentar de novo'), aoTocar: deNovo);
}

/// Quantos ha por ver. Uma so para a app toda.
class Conta extends StatelessWidget {
  const Conta(this.n, {super.key, this.calma = false});
  final int n;

  /// Cinza: de uma conversa silenciada.
  final bool calma;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: MediaQuery.withNoTextScaling(
          child: Container(
            constraints: const BoxConstraints(minWidth: 20),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(color: calma ? Cores.cartao2 : Cores.ambar, borderRadius: BorderRadius.circular(10)),
            child: Text(n > 99 ? '99+' : '$n', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w800, color: calma ? Cores.texto2 : const Color(0xFF2B1D00))),
          ),
        ),
      );
}

/// Botao so com icone. [sobreImagem]: fundo escuro, para se ler por cima de fotos.
class BotaoIcone extends StatelessWidget {
  const BotaoIcone(this.icone, this.nome, {super.key, required this.aoTocar, this.sobreImagem = false, this.cor, this.conta = 0});
  final String icone, nome;
  final VoidCallback? aoTocar;
  final bool sobreImagem;
  final int conta;
  final Color? cor;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: nome,
        style: IconButton.styleFrom(backgroundColor: sobreImagem ? Cores.vidro : null),
        onPressed: aoTocar,
        icon: Stack(clipBehavior: Clip.none, children: [
          Icone(icone, cor: cor ?? (sobreImagem ? Colors.white : Cores.texto)),
          if (conta > 0) Positioned(left: 12, top: -8, child: Conta(conta)),
        ]),
      );
}

/// Abas de texto com um risco por baixo da escolhida.
class Abas extends StatelessWidget {
  const Abas(this.nomes, this.atual, this.mudar, {super.key, this.margem = 18, this.junto = false, this.cor});
  final Color? cor;

  /// Menos espaco, para caberem mais no celular.
  final bool junto;
  final List<String> nomes;
  final int atual;
  final void Function(int) mudar;
  final double margem;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Cores.linha))),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: margem),
          child: Row(children: [
            for (final (i, n) in nomes.indexed)
              Semantics(
                selected: i == atual,
                child: Padding(
                  padding: EdgeInsets.only(right: junto && !telaLarga(context) ? 15 : 24),
                  child: Toque(
                    aoTocar: () => mudar(i),
                    raio: 6,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      constraints: const BoxConstraints(minHeight: 46),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 3, color: i == atual ? cor ?? Cores.menta : Colors.transparent))),
                      child: Text(tr(n), style: TextStyle(fontSize: junto && !telaLarga(context) ? 13.5 : null, fontWeight: FontWeight.w800, color: i == atual ? Cores.texto : Cores.texto2)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// Banner do perfil: uma imagem enviada ou uma das paisagens prontas.
class Banner_ extends StatelessWidget {
  const Banner_(this.banner, {super.key, this.largura = 1400});
  final String? banner;
  final int largura;

  static const prontos = {'dia': 'Dia', 'amanhecer': 'Amanhecer', 'entardecer': 'Entardecer', 'noite': 'Noite'};

  @override
  Widget build(BuildContext context) {
    final b = banner;
    Widget pronto(String n) => Image.asset('assets/banners/$n.jpg', fit: BoxFit.cover, alignment: const Alignment(0, 0.75), excludeFromSemantics: true);
    if (b != null && b.startsWith(Nuvem.pastaPublica)) return Image(image: ResizeImage(ImagemNuvem(b), width: largura), fit: BoxFit.cover, excludeFromSemantics: true, errorBuilder: (_, __, ___) => pronto('noite'));
    return pronto(prontos.containsKey(b) ? b! : 'noite');
  }
}

class Carregando extends StatelessWidget {
  const Carregando({super.key});

  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.all(48), child: Center(child: SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3))));
}

typedef Opcao = (String icone, String nome, VoidCallback fazer, bool perigo);

/// Os tres pontinhos, com as opcoes de um post ou de uma pessoa.
class BotaoOpcoes extends StatelessWidget {
  const BotaoOpcoes(this.opcoes, {super.key, this.sobreImagem = false});
  final List<Opcao> opcoes;
  final bool sobreImagem;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
        tooltip: tr('Mais opções'),
        icon: Icone(Ic.pontos, cor: sobreImagem ? Colors.white : Cores.texto),
        style: IconButton.styleFrom(backgroundColor: sobreImagem ? Cores.vidro : null),
        color: Cores.cartao,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onSelected: (f) => f(),
        itemBuilder: (_) => [
          for (final (ic, n, f, mal) in opcoes)
            PopupMenuItem(
              value: f,
              height: 48,
              child: Row(children: [Icone(ic, tamanho: 21, cor: mal ? Cores.erro : Cores.texto), const SizedBox(width: 13), Expanded(child: Text(n, style: TextStyle(fontWeight: FontWeight.w700, color: mal ? Cores.erro : Cores.texto)))]),
            ),
        ],
      );
}

/// Pergunta antes de algo serio. true = sim.
Future<bool> confirmar(BuildContext c, String pergunta, String texto, String sim, {bool perigo = true}) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(pergunta, style: titulo(20)),
        content: Text(texto),
        actions: [
          TextButton(style: TextButton.styleFrom(foregroundColor: Cores.texto2), onPressed: () => Navigator.pop(d, false), child: Text(tr('Cancelar'))),
          TextButton(style: TextButton.styleFrom(foregroundColor: perigo ? Cores.erro : Cores.menta), onPressed: () => Navigator.pop(d, true), child: Text(sim)),
        ],
      ),
    ) ??
    false;

/// O que o teclado ou a barra do Android tapam em baixo. Toda a folha que sobe de baixo tem de deixar este espaco livre.
double baseTapada(BuildContext c) => MediaQuery.viewInsetsOf(c).bottom + MediaQuery.paddingOf(c).bottom;

/// Folha que sobe de baixo no celular e, no PC, uma janela ao centro.
Future<T?> folha<T>(BuildContext c, String nome, Widget Function(BuildContext) corpo) {
  Widget dentro(BuildContext d) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(18, 14, 18, 20 + baseTapada(d)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [Expanded(child: Text(nome, style: titulo(21))), BotaoIcone(Ic.fechar, tr('Fechar'), aoTocar: () => Navigator.pop(d))]),
          const SizedBox(height: 8),
          corpo(d),
        ]),
      );
  if (telaLarga(c)) return showDialog<T>(context: c, builder: (d) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: dentro(d))));
  return showModalBottomSheet<T>(
    context: c,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Cores.cartao,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: dentro,
  );
}

void aviso(BuildContext c, String texto) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(tr(texto)), width: telaLarga(c) ? 420 : null));

/// Faz uma acao na nuvem; se falhar, mostra o motivo. Devolve true se deu certo.
Future<bool> tentar(BuildContext context, Future<void> Function() acao) async {
  try {
    await acao();
    return true;
  } on ErroNuvem catch (e) {
    Registro.erro(e.msg);
    if (context.mounted) aviso(context, e.msg);
    return false;
  }
}

String haQuanto(DateTime d) {
  final t = DateTime.now().difference(d);
  if (t.inMinutes < 1) return tr('agora');
  if (t.inMinutes < 60) return tr('há {0} min', [t.inMinutes]);
  if (t.inHours < 24) return tr('há {0} h', [t.inHours]);
  if (t.inDays == 1) return tr('ontem');
  if (t.inDays < 30) return tr('há {0} dias', [t.inDays]);
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
}

/// 999, 1K, 1,9K, 12K, 1M. Corta em vez de arredondar: 1999 ainda nao e 2K.
String curto(int n) {
  if (n < 1000) return '$n';
  final (d, letra) = n < 1000000 ? (1000, 'K') : n < 1000000000 ? (1000000, 'M') : (1000000000, 'B');
  final x = n * 10 ~/ d; // decimos
  return '${x >= 100 || x % 10 == 0 ? '${x ~/ 10}' : (x / 10).toStringAsFixed(1).decimal}$letra';
}

/// Abre uma tela com um desvanecer curto. No PC abre ao lado do menu, que fica sempre a vista;
/// no celular, e no PC com [inteira] (editor de imagens, entrar), ocupa a janela toda.
Future<T?> abrir<T>(BuildContext c, Widget tela, {bool inteira = false}) => Navigator.of(c, rootNavigator: inteira || !telaLarga(c)).push<T>(PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (_, __, ___) => tela,
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child),
      ),
    ));

/// Tela aberta por cima: voltar, titulo e conteudo centrado no PC.
/// O "?" ao lado de um nome: a explicacao so aparece a quem a pede.
/// Avisos que mudam uma decisao (publicar, apagar, dinheiro) ficam sempre a vista, sem isto.
class Duvida extends StatelessWidget {
  const Duvida(this.nome, this.texto, {super.key, this.abre, this.altura = 40});
  final String nome, texto;
  final double altura;

  /// Por onde se abre: o editor usa a folha dele.
  final Future<void> Function(BuildContext, String, Widget Function(BuildContext))? abre;

  @override
  Widget build(BuildContext context) => Toque(
        nome: tr('O que é: {0}', [nome]),
        raio: 20,
        aoTocar: () => (abre ?? folha<void>)(context, nome, (_) => Padding(padding: const EdgeInsets.fromLTRB(2, 2, 2, 10), child: Text(texto, style: const TextStyle(fontSize: 16, height: 1.5)))),
        child: SizedBox(width: 40, height: altura, child: Center(child: Icone(Ic.ajuda, tamanho: 19, cor: Cores.texto2))),
      );
}

/// Um titulo com o "?" logo a seguir.
class TituloComDuvida extends StatelessWidget {
  const TituloComDuvida(this.nome, this.texto, {super.key, this.estilo});
  final String nome, texto;
  final TextStyle? estilo;

  @override
  Widget build(BuildContext context) => Row(children: [Flexible(child: Semantics(header: true, child: Text(nome, style: estilo ?? titulo(20)))), Duvida(nome, texto)]);
}

class Pagina extends StatelessWidget {
  const Pagina({super.key, required this.nome, required this.child, this.largura = 720, this.acao, this.rodape});
  final String nome;
  final Widget child;
  final double largura;
  final Widget? acao;
  final Widget? rodape;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: largura),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 12, 6),
                  child: Row(children: [
                    BotaoIcone(Ic.voltar, tr('Voltar'), aoTocar: () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 6),
                    Expanded(child: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(23))),
                    if (acao != null) acao!,
                  ]),
                ),
                Expanded(child: child),
                if (rodape != null) rodape!,
              ]),
            ),
          ),
        ),
      );
}

/// Uma barra com o nome da tela, que so aparece depois de a capa subir: sem ela o texto passava por tras das horas.
class BarraAoRolar extends StatefulWidget {
  const BarraAoRolar({super.key, required this.nome, required this.desde, required this.child, this.voltar = false, this.cor});
  final String nome;

  /// Quanto se rola ate ela aparecer.
  final double desde;
  final bool voltar;
  final Color? cor;
  final Widget child;

  @override
  State<BarraAoRolar> createState() => _BarraAoRolarState();
}

class _BarraAoRolarState extends State<BarraAoRolar> {
  bool _mostra = false;

  bool _rolou(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      final v = n.metrics.pixels > widget.desde;
      if (v != _mostra) setState(() => _mostra = v);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.paddingOf(context).top;
    return Stack(children: [
      Positioned.fill(child: NotificationListener<ScrollNotification>(onNotification: _rolou, child: widget.child)),
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          child: !_mostra
              ? const SizedBox.shrink()
              : Container(
                  height: alto + 62,
                  padding: EdgeInsets.fromLTRB(12, alto, 12, 0),
                  decoration: BoxDecoration(color: widget.cor ?? Cores.fundo, border: Border(bottom: BorderSide(color: Cores.linha))),
                  child: Row(children: [
                    SizedBox(width: 48, child: widget.voltar ? BotaoIcone(Ic.voltar, tr('Voltar'), aoTocar: () => Navigator.of(context).maybePop()) : null),
                    Expanded(child: Text(widget.nome, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: titulo(18))),
                    const SizedBox(width: 48),
                  ]),
                ),
        ),
      ),
    ]);
  }
}

/// Um texto comprido comeca cortado, para o resto da pagina nao fugir para baixo.
class TextoQueAbre extends StatefulWidget {
  const TextoQueAbre(this.texto, {super.key, this.estilo = const TextStyle(fontSize: 16, height: 1.5)});
  final String texto;
  final TextStyle estilo;

  @override
  State<TextoQueAbre> createState() => _TextoQueAbreState();
}

class _TextoQueAbreState extends State<TextoQueAbre> {
  bool _aberto = false;

  @override
  Widget build(BuildContext context) {
    final grande = widget.texto.length > 220 || '\n'.allMatches(widget.texto).length > 4;
    if (!grande) return TextoComEtiquetas(widget.texto, estilo: widget.estilo);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextoComEtiquetas(widget.texto, key: ValueKey(_aberto), estilo: widget.estilo, linhas: _aberto ? null : 4),
      Toque(
        aoTocar: () => setState(() => _aberto = !_aberto),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_aberto ? tr('Mostrar menos') : tr('Mostrar mais'), style: TextStyle(fontWeight: FontWeight.w800, color: Cores.menta))),
      ),
    ]);
  }
}
