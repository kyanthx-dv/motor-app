import 'package:flutter/material.dart';

import 'imagem.dart';
import 'nuvem.dart';
import 'registro.dart';
import 'tema.dart';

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
  const Botao(this.texto, {super.key, required this.aoTocar, this.icone, this.principal = true, this.ocupado = false, this.altura = 50});
  final String texto;
  final IconData? icone;
  final VoidCallback? aoTocar;
  final bool principal;
  final bool ocupado;
  final double altura;

  @override
  State<Botao> createState() => _BotaoState();
}

class _BotaoState extends State<Botao> {
  bool _sobre = false, _baixo = false, _foco = false;

  @override
  Widget build(BuildContext context) {
    final vivo = widget.aoTocar != null && !widget.ocupado;
    final p = widget.principal;
    final cor = p ? (_sobre ? const Color(0xFF86F0CB) : Cores.menta) : (_sobre ? Cores.borda : Cores.cartao2);
    final letra = p ? Cores.sobreMenta : Cores.texto;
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
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: cor,
                borderRadius: BorderRadius.circular(12),
                border: _foco ? Border.all(color: Colors.white, width: 2) : null,
                boxShadow: p && !_baixo ? const [BoxShadow(color: Cores.mentaEscura, offset: Offset(0, 3))] : null,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (widget.ocupado)
                  SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: letra))
                else ...[
                  if (widget.icone != null) ...[Icon(widget.icone, size: 21, color: letra), const SizedBox(width: 9)],
                  Flexible(child: Text(widget.texto, overflow: TextOverflow.ellipsis, style: TextStyle(color: letra, fontWeight: FontWeight.w800, fontSize: 16))),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Foto do perfil. Sem foto, a primeira letra do @ numa cor que depende do nome.
class Foto extends StatelessWidget {
  const Foto(this.usuario, this.url, {super.key, this.tamanho = 40});
  final String usuario;
  final String? url;
  final double tamanho;

  static const _cores = [Color(0xFF2F6DB5), Color(0xFF7A5BC7), Color(0xFFB4573F), Color(0xFF2E8468), Color(0xFF9A6B1F), Color(0xFFA6487A)];

  @override
  Widget build(BuildContext context) {
    final cor = _cores[usuario.codeUnits.fold<int>(0, (a, b) => a + b) % _cores.length];
    final letra = Container(
      color: cor,
      alignment: Alignment.center,
      child: Text(usuario.isEmpty ? '?' : usuario[0].toUpperCase(), style: TextStyle(fontFamily: 'Fredoka', fontWeight: FontWeight.w600, fontSize: tamanho * 0.48, color: Colors.white)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(tamanho * 0.28),
      child: SizedBox.square(
        dimension: tamanho,
        child: url == null ? letra : Image(image: ResizeImage(ImagemNuvem(url!), width: (tamanho * 3).round()), fit: BoxFit.cover, errorBuilder: (_, __, ___) => letra),
      ),
    );
  }
}

/// Fica no lugar de uma lista sem nada: diz o que e e, se der, o que fazer.
class Vazio extends StatelessWidget {
  const Vazio({super.key, required this.icone, required this.titulo_, required this.texto, this.acao, this.aoTocar});
  final IconData icone;
  final String titulo_;
  final String texto;
  final String? acao;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icone, size: 44, color: Cores.texto2),
              const SizedBox(height: 14),
              Text(titulo_, textAlign: TextAlign.center, style: titulo(19)),
              const SizedBox(height: 6),
              Text(texto, textAlign: TextAlign.center, style: apagado.copyWith(fontSize: 15, height: 1.4)),
              if (acao != null) ...[const SizedBox(height: 18), Botao(acao!, aoTocar: aoTocar, principal: false)],
            ]),
          ),
        ),
      );
}

class Falhou extends StatelessWidget {
  const Falhou(this.texto, {super.key, required this.deNovo});
  final String texto;
  final VoidCallback deNovo;

  @override
  Widget build(BuildContext context) => Vazio(icone: Icons.cloud_off_rounded, titulo_: 'Não deu para carregar', texto: texto, acao: 'Tentar de novo', aoTocar: deNovo);
}

class Carregando extends StatelessWidget {
  const Carregando({super.key});

  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.all(48), child: Center(child: SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3))));
}

void aviso(BuildContext c, String texto) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(texto), width: telaLarga(c) ? 420 : null));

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
  if (t.inMinutes < 1) return 'agora';
  if (t.inMinutes < 60) return 'há ${t.inMinutes} min';
  if (t.inHours < 24) return 'há ${t.inHours} h';
  if (t.inDays == 1) return 'ontem';
  if (t.inDays < 30) return 'há ${t.inDays} dias';
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year}';
}

/// 1234 -> 1,2 mil
String curto(int n) => n < 1000 ? '$n' : (n < 1000000 ? '${(n / 1000).toStringAsFixed(n < 10000 ? 1 : 0).replaceAll('.', ',').replaceAll(',0', '')} mil' : '${(n / 1000000).toStringAsFixed(1).replaceAll('.', ',')} mi');

/// Abre uma tela com um desvanecer curto, igual no PC e no celular.
Future<T?> abrir<T>(BuildContext c, Widget tela) => Navigator.of(c).push<T>(PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (_, __, ___) => tela,
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child),
      ),
    ));

/// Tela aberta por cima: voltar, titulo e conteudo centrado no PC.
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
                    IconButton(tooltip: 'Voltar', icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 6),
                    Expanded(child: Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: titulo(21))),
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
