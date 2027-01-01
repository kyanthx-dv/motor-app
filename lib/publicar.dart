import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'carregar_jogo.dart';
import 'cartoes.dart';
import 'etiquetas.dart';
import 'icones.dart';
import 'jogo.dart';
import 'jogos.dart';
import 'lingua.dart';
import 'motor.dart';
import 'nuvem.dart';
import 'pacote.dart';
import 'partida.dart';
import 'pecas.dart';
import 'projetos.dart';
import 'registro.dart';
import 'regras.dart';
import 'tema.dart';

Future<void> meusJogos(BuildContext c) async {
  if (comConta(c, tr('publicar jogos'))) await abrir<void>(c, const MeusJogos());
}

/// Os jogos que o editor exportou com "Para a Veyra", nesta conta do Windows. O editor grava na mesma pasta.
class Prontos {
  @visibleForTesting
  static Directory? pastaNoTeste;

  static List<(File, DateTime, int)> ler() {
    final base = Platform.environment['LOCALAPPDATA'];
    final d = pastaNoTeste ?? (Platform.isWindows && base != null ? Directory('$base\\Veyra\\prontos') : null);
    try {
      if (d == null || !d.existsSync()) return const [];
      return [
        for (final f in d.listSync(followLinks: false))
          if (f is File && f.path.endsWith('.motor')) (f, f.lastModifiedSync(), f.lengthSync()),
      ]..sort((a, b) => b.$2.compareTo(a.$2));
    } on FileSystemException catch (e) {
      Registro.erro('Jogos do editor: $e');
      return const [];
    }
  }
}

/// Um jogo por publicar, guardado no aparelho para continuar depois. So ha um de cada vez.
class Rascunho {
  static Future<Directory> _pasta() async => Directory('${(await getApplicationSupportDirectory()).path}/rascunho');

  static Future<Map<String, dynamic>?> ler() async {
    try {
      final f = File('${(await _pasta()).path}/dados.json');
      if (!f.existsSync()) return null;
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      return j['de'] == Nuvem.i.usuarioId ? j : null;
    } catch (e) {
      Registro.erro('Rascunho: $e');
      return null;
    }
  }

  static Future<(ArquivoJogo?, File?)> arquivos(Map<String, dynamic> j) async {
    final d = (await _pasta()).path, jogo = File('$d/jogo.motor'), capa = File('$d/${j['capa']}');
    ArquivoJogo? a;
    if (jogo.existsSync()) {
      final b = await jogo.readAsBytes();
      a = ArquivoJogo('${j['arquivo']}', b, abrirPacote(b));
    }
    return (a, j['capa'] is String && capa.existsSync() ? capa : null);
  }

  static Future<void> guardar({required String nome, required String descricao, required bool publico, required bool modelo, String? categoria, ArquivoJogo? arquivo, File? capa}) async {
    try {
      final d = (await _pasta()).path;
      Directory(d).createSync(recursive: true);
      if (arquivo != null) await File('$d/jogo.motor').writeAsBytes(arquivo.bytes);
      String? c;
      if (capa != null) {
        // Um nome por imagem: com o nome de sempre, a app mostrava a capa anterior.
        c = capa.parent.path == d ? capa.uri.pathSegments.last : 'capa_${DateTime.now().millisecondsSinceEpoch}.${capa.path.split('.').last}';
        if (capa.parent.path != d) await capa.copy('$d/$c');
      }
      await File('$d/dados.json').writeAsString(jsonEncode({'de': Nuvem.i.usuarioId, 'nome': nome, 'descricao': descricao, 'publico': publico, 'modelo': modelo, 'categoria': categoria, 'arquivo': arquivo?.nome, 'capa': c}));
    } catch (e) {
      Registro.erro('Rascunho não guardado: $e');
    }
  }

  static Future<void> apagar() async {
    try {
      final d = await _pasta();
      if (d.existsSync()) await d.delete(recursive: true);
    } catch (e) {
      Registro.erro('Rascunho não apagado: $e');
    }
  }
}

/// Um jogo meu na lista: capa, nome, uma linha e o estado.
Widget cartaoDeJogo({required Widget capa, required String nome, required String texto, required String estado, required (Color, Color) cores, required VoidCallback f, Widget? fim}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Toque(
          aoTocar: f,
          raio: 16,
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(11), child: SizedBox(width: 104, height: 70, child: capa)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
                  Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: Cores.texto2)),
                  const SizedBox(height: 5),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2), decoration: BoxDecoration(color: cores.$1, borderRadius: BorderRadius.circular(7)), child: Text(estado, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: cores.$2))),
                ]),
              ),
              if (fim != null) fim,
            ]),
          ),
        ),
      );

Widget cartaoDoMeuJogo(BuildContext context, Jogo j, {required void Function() aoVoltar}) => cartaoDeJogo(
              capa: CapaPost(j, largura: 320),
              nome: j.titulo,
              texto: '${j.jogadas == 1 ? tr('1 pessoa jogou') : tr('{0} jogaram', [curto(j.jogadas)])}, ${j.curtidas == 1 ? tr('1 curtida') : tr('{0} curtidas', [curto(j.curtidas)])}',
              estado: j.retirado ? tr('Retirado') : !j.noAr ? tr('Fora do ar') : (j.publico ? tr('Publicado') : tr('Só com o código')),
              cores: j.retirado ? (Cores.cartao2, Cores.erro) : !j.noAr ? (Cores.cartao2, Cores.texto2) : (j.publico ? (Cores.mentaFundo, Cores.menta) : (Cores.cartao2, Cores.texto2)),
              f: () => abrir<void>(context, JogoTela(j)).then((_) => aoVoltar()),
            );

class MeusJogos extends StatefulWidget {
  const MeusJogos({super.key});

  @override
  State<MeusJogos> createState() => _MeusJogosState();
}

class _MeusJogosState extends State<MeusJogos> {
  List<Jogo>? _l;
  Map<String, dynamic>? _rascunho;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    final r = await Rascunho.ler();
    if (mounted) setState(() {
        _rascunho = r;
        _erro = null;
      });
    try {
      final l = await Jogos.i.buscar('autor=eq.${Nuvem.i.usuarioId}');
      if (mounted) setState(() => _l = l);
    } on ErroNuvem catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    }
  }

  Future<void> _publicar({bool continuar = false}) async {
    await abrir<void>(context, Publicar(rascunho: continuar ? _rascunho : null));
    if (mounted) unawaited(_ler());
  }

  @override
  Widget build(BuildContext context) {
    final l = _l, r = _rascunho;
    return Pagina(
      nome: tr('Os seus jogos'),
      largura: 680,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 32), children: [
        Botao(tr('Publicar um jogo'), icone: Ic.mais, altura: 56, aoTocar: _publicar),
        const SizedBox(height: 20),
        if (r != null)
          cartaoDeJogo(
            capa: ColoredBox(color: Cores.cartao2, child: Center(child: Icone(Ic.controle, cor: Cores.texto2))),
            nome: '${r['nome']}'.trim().isEmpty ? tr('Jogo sem nome') : '${r['nome']}',
            texto: r['arquivo'] == null ? tr('Falta o arquivo') : (r['capa'] == null ? tr('Falta a capa') : tr('Falta publicar')),
            estado: tr('Por terminar'),
            cores: (Cores.ambar, const Color(0xFF2B1D00)),
            f: () => _publicar(continuar: true),
            fim: BotaoIcone(Ic.lixo, tr('Apagar o que ficou por terminar'), aoTocar: () async {
              if (!await confirmar(context, tr('Apagar este rascunho?'), tr('O jogo no seu PC não é tocado.'), tr('Apagar'))) return;
              await Rascunho.apagar();
              if (mounted) unawaited(_ler());
            }),
          ),
        if (_erro != null)
          Falhou(_erro!, deNovo: _ler)
        else if (l == null)
          const Carregando()
        else
          for (final j in l)
            cartaoDoMeuJogo(context, j, aoVoltar: () => mounted ? _ler() : null),
        Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text(tr('O jogo é feito no editor, no PC ou no celular. Aqui você publica, troca a versão ou tira do ar.'), style: apagado.copyWith(height: 1.4))),
      ]),
    );
  }
}

/// Publicar um jogo novo, continuar um rascunho ou mudar um [jogo] que ja esta no ar.
class Publicar extends StatefulWidget {
  const Publicar({super.key, this.jogo, this.rascunho, this.projeto, this.arquivo, this.capa});
  final Jogo? jogo;

  /// Vindo do editor deste aparelho: o arquivo ja esta feito e o que se escreve fica no projeto.
  final Projeto? projeto;
  final ArquivoJogo? arquivo;
  final File? capa;
  final Map<String, dynamic>? rascunho;

  @override
  State<Publicar> createState() => _PublicarState();
}

class _PublicarState extends State<Publicar> {
  late final Jogo? _j = widget.jogo;
  late final Map<String, dynamic> _de = widget.rascunho ?? widget.projeto?.ficha ?? const {};
  late final _nome = TextEditingController(text: _j?.titulo ?? _de['nome'] as String? ?? widget.projeto?.nome);
  late final _novas = TextEditingController(text: _j?.novidades);
  late final _texto = TextEditingController(text: _j?.texto ?? _de['descricao'] as String?);
  late bool _publico = _j?.publico ?? _de['publico'] as bool? ?? true;
  late bool _modelo = _j?.modelo ?? _de['modelo'] as bool? ?? false;
  ArquivoJogo? _arquivo;
  File? _capa;
  Conferido? _conferido;
  bool _minhaCapa = false, _lendo = false, _enviando = false, _meu = false, _segundo = false, _publicado = false, _mexeu = false;

  @override
  void initState() {
    super.initState();
    if (widget.rascunho != null) _abrirRascunho();
    _capa = widget.capa;
    if (widget.arquivo case final a?) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _usar(a) : null);
  }

  @override
  void dispose() {
    _nome.dispose();
    _texto.dispose();
    _novas.dispose();
    super.dispose();
  }

  Future<void> _abrirRascunho() async {
    try {
      final (a, c) = await Rascunho.arquivos(widget.rascunho!);
      if (!mounted) return;
      setState(() => _capa = c);
      if (a != null) await _usar(a);
    } on ErroPacote catch (e) {
      if (mounted) aviso(context, e.msg);
    }
  }

  Future<void> _escolher() async {
    try {
      // O Android nao conhece .motor: la mostra-se tudo, e a app diz se nao servir.
      final x = await openFile(acceptedTypeGroups: Platform.isAndroid ? const [] : [XTypeGroup(label: tr('Jogo da Veyra'), extensions: ['motor', 'zip'])]);
      if (x == null || !mounted) return;
      setState(() => _lendo = true);
      await _usar(lerJogo(x.path));
    } on ErroPacote catch (e) {
      if (mounted) aviso(context, e.msg);
    } on Exception catch (e) {
      Registro.erro('Escolher jogo: $e');
      if (mounted) aviso(context, tr('Não deu para abrir esse arquivo.'));
    }
    if (mounted) setState(() => _lendo = false);
  }

  Future<void> _usar(ArquivoJogo a) async {
    setState(() => _lendo = true);
    await tentar(context, () async {
      final c = await Motor.conferir(a.bytes);
      if (!mounted) return;
      if (!c.ok) throw ErroNuvem(tr('O jogo não abre: {0}', [c.erro]));
      setState(() {
        _arquivo = a;
        _conferido = c;
        _mexeu = true;
        // Outra versao, outras novidades: as de antes ja foram lidas.
        if (_j != null && _novas.text == _j.novidades) _novas.clear();
        if (_nome.text.isEmpty) _nome.text = a.nome.replaceAll(RegExp(r'\.(zip|motor)$', caseSensitive: false), '').replaceAll('_', ' ');
      });
    });
    if (mounted) setState(() => _lendo = false);
  }

  late String? _categoria = widget.jogo?.categoria ?? (categorias.containsKey(_de['categoria']) ? _de['categoria'] as String : null);
  bool _capaPequena = false;

  Future<void> _medirCapa(File f) async {
    try {
      final i = await decodeImageFromList(await f.readAsBytes());
      final p = i.width < 800;
      i.dispose();
      if (mounted && f.path == _capa?.path && p != _capaPequena) setState(() => _capaPequena = p);
    } catch (_) {
      // uma imagem estragada ja se ve na capa
    }
  }

  Future<void> _escolherCapa() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 88);
      if (x != null && mounted) {
        setState(() {
          _capa = File(x.path);
          _minhaCapa = _mexeu = true;
        });
        unawaited(_medirCapa(File(x.path)));
      }
    } on Exception {
      if (mounted) aviso(context, tr('Não deu para abrir essa imagem.'));
    }
  }

  /// O que ainda falta, ou null.
  String? get _falta {
    if (_arquivo == null && _j == null) return tr('Escolha o arquivo do jogo.');
    if (_capa == null && _j == null) return tr('Escolha uma capa.');
    if (_nome.text.trim().isEmpty) return tr('Dê um nome ao jogo.');
    return null;
  }

  void _continuar() {
    final f = _falta;
    if (f != null) return aviso(context, f);
    FocusScope.of(context).unfocus();
    setState(() => _segundo = true);
  }

  /// Escolhe entre o que o editor deixou pronto e um arquivo qualquer.
  Future<void> _procurar() async {
    final l = Prontos.ler();
    if (l.isEmpty) return _escolher();
    final f = await folha<String>(
      context,
      tr('Escolher o jogo'),
      (d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('Exportados pelo editor neste PC'), style: apagado),
        const SizedBox(height: 6),
        for (final (f, quando, tam) in l.take(8)) LinhaMenu(Ic.controle, f.uri.pathSegments.last.replaceAll('.motor', ''), texto: '${haQuanto(quando)}, ${_mb(tam)}', margem: 2, aoTocar: () => Navigator.pop(d, f.path)),
        const SizedBox(height: 12),
        Botao(tr('Procurar outro arquivo'), principal: false, icone: Ic.documento, aoTocar: () => Navigator.pop(d, '')),
      ]),
    );
    if (f == null || !mounted) return;
    if (f.isEmpty) return _escolher();
    try {
      setState(() => _lendo = true);
      await _usar(lerJogo(f));
    } on ErroPacote catch (e) {
      if (mounted) aviso(context, e.msg);
    }
    if (mounted) setState(() => _lendo = false);
  }

  static const _teste = '00000000-0000-0000-0000-000000000000';

  Future<void> _testar() async {
    final a = _arquivo;
    if (a == null) return;
    final nome = _nome.text.trim().isEmpty ? tr('Teste') : _nome.text.trim();
    await testarJogo(
      context,
      nome: nome,
      capa: _capa != null ? Image.file(_capa!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => ColoredBox(color: Cores.cartao)) : (_j != null ? CapaPost(_j, largura: 900) : ColoredBox(color: Cores.cartao, child: Center(child: Icone(Ic.controle, tamanho: 40, cor: Cores.texto2)))),
      obter: () async {
        final f = File('${(await getTemporaryDirectory()).path}/teste.motor');
        await f.writeAsBytes(a.bytes, flush: true);
        await Motor.apagarProgresso(_teste);
        return f;
      },
      abrir: (f, aoVer) async => Motor.abrir(arquivo: f, nome: nome, id: _teste, vertical: _conferido?.vertical ?? false, convite: tr('Teste de um jogo por publicar'), canal: (await Partida.teste(_teste)).pasta.path, aoVer: aoVer),
    );
  }

  Future<void> _publicar() async {
    final f = _falta;
    if (f != null) return aviso(context, f);
    setState(() => _enviando = true);
    String? id;
    final deu = await tentar(context, () async => id = await Nuvem.i.publicarJogo(
          id: _j?.id,
          arquivo: _arquivo,
          arquivoAtual: _j?.arquivo,
          nome: _nome.text,
          descricao: _texto.text,
          capa: _capa,
          capaAtual: _j?.midia,
          orientacao: (_conferido?.vertical ?? _j?.vertical ?? false) ? 'vertical' : 'horizontal',
          publico: _publico,
          modelo: _modelo,
          base: _arquivo?.base ?? _j?.base,
          novidades: _j == null ? null : _novas.text.trim(),
          categoria: _categoria == _j?.categoria ? null : _categoria,
          rankings: _arquivo == null ? null : _conferido?.rankings,
        ));
    if (!mounted) return;
    setState(() => _enviando = false);
    if (!deu) return;
    _publicado = true;
    if (widget.projeto case final p?) {
      Projetos.i.porFicha(p, _ficha, capa: _capaPropria, jogo: id);
    } else if (_j == null) {
      await Rascunho.apagar();
    }
    unawaited(Jogos.i.carregar());
    if (!mounted) return;
    aviso(context, _j == null ? tr('Publicado.') : tr('Mudanças publicadas.'));
    Navigator.of(context).pop(id);
  }

  Map<String, dynamic> get _ficha => {'nome': _nome.text, 'descricao': _texto.text, 'publico': _publico, 'modelo': _modelo, 'categoria': _categoria};

  /// A capa que a pessoa escolheu; a que se tira da cena refaz-se de cada vez.
  File? get _capaPropria => _minhaCapa || _capa?.parent.path == widget.projeto?.pasta ? _capa : null;

  /// Sair a meio guarda o que ja estava feito.
  void _guardarRascunho() {
    if (widget.projeto case final p?) {
      if (!_publicado && _j == null) Projetos.i.porFicha(p, _ficha, capa: _capaPropria);
      return;
    }
    if (_publicado || _j != null) return;
    if (!_mexeu && _nome.text == (widget.rascunho?['nome'] ?? '') && _texto.text == (widget.rascunho?['descricao'] ?? '')) return;
    unawaited(Rascunho.guardar(nome: _nome.text, descricao: _texto.text, publico: _publico, modelo: _modelo, categoria: _categoria, arquivo: _arquivo, capa: _capa));
  }

  static String _mb(int n) => '${(n / 1048576).toStringAsFixed(1).decimal} MB';

  // ------------------------------------------------------------ partes
  Widget _rotulo(String t) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 7), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)));

  Widget _doArquivo() {
    final a = _arquivo, tem = a != null || _j != null;
    return Toque(
      aoTocar: _lendo || _enviando || widget.projeto != null ? null : _procurar,
      raio: 14,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icone(Ic.documento, cor: Cores.menta),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_lendo ? tr('Conferindo o jogo…') : (widget.projeto?.nome ?? a?.nome ?? (_j != null ? tr('Versão {0}, no ar', [_j.versao]) : tr('Escolher o jogo'))), maxLines: 1, overflow: TextOverflow.ellipsis, style: forte),
              Text(a != null ? (widget.projeto != null ? tr('Do editor, {0}', [_mb(a.bytes.length)]) : _mb(a.bytes.length)) : (_j?.megas ?? tr('O arquivo .motor ou .zip exportado pelo editor')), style: TextStyle(fontSize: 14, color: Cores.texto2)),
            ]),
          ),
          const SizedBox(width: 10),
          if (widget.projeto != null && !_lendo)
            Icone(Ic.certo, cor: Cores.menta)
          else if (_lendo)
            const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
          else
            Flexible(flex: 0, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 110), child: Text(tem ? (a == null ? tr('Nova versão') : tr('Trocar')) : tr('Procurar'), textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w800, color: Cores.menta)))),
        ]),
      ),
    );
  }

  Widget _daCapa() {
    final tem = _capa != null || _j?.midia != null;
    return Toque(
      aoTocar: _enviando ? null : _escolherCapa,
      raio: 16,
      nome: tem ? tr('Trocar a capa') : tr('Escolher a capa'),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: 16 / 7.6,
          child: Stack(fit: StackFit.expand, children: [
            if (_capa != null) Image.file(_capa!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => ColoredBox(color: Cores.cartao)) else if (_j != null) CapaPost(_j, largura: 900) else ColoredBox(color: Cores.cartao),
            Align(
              alignment: tem ? Alignment.bottomRight : Alignment.center,
              child: Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(color: Cores.vidro, borderRadius: BorderRadius.circular(10)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [const Icone(Ic.imagem, cor: Colors.white, tamanho: 21), const SizedBox(width: 9), Flexible(child: Text(tem ? tr('Trocar a capa') : tr('Escolher a capa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)))]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _quem(bool publico, String icone, String nome, String texto) {
    final on = _publico == publico;
    return Expanded(
      child: Semantics(
        selected: on,
        child: Toque(
          aoTocar: _enviando ? null : () => setState(() => _publico = publico),
          raio: 14,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? Cores.menta : Cores.linha, width: 2)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icone(icone, cor: on ? Cores.menta : Cores.texto2), const SizedBox(height: 8), Text(nome, style: forte), Text(texto, style: TextStyle(fontSize: 14, color: Cores.texto2))]),
          ),
        ),
      ),
    );
  }

  Widget _campos() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _rotulo(tr('Nome')),
        TextField(controller: _nome, maxLength: 60, enabled: !_enviando, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(counterText: '')),
        _rotulo(tr('Categoria')),
        Pilulas(categorias, _categoria, (c) => _enviando ? null : setState(() => (_categoria = c, _mexeu = true))),
        _rotulo(tr('Descrição')),
        TextField(controller: _texto, maxLength: 1000, enabled: !_enviando, minLines: 3, maxLines: 8, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: tr('O que se faz no jogo'), counterText: '')),
        SugereEtiquetas(_texto),
        if (_j != null) ...[
          _rotulo(tr('O que há de novo (opcional)')),
          TextField(controller: _novas, maxLength: 500, enabled: !_enviando, minLines: 2, maxLines: 6, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: tr('O que mudou nesta versão'), counterText: '')),
        ],
        _rotulo(tr('Quem pode jogar')),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _quem(true, Ic.globo, tr('Todos#quem'), tr('Aparece no Início')),
            const SizedBox(width: 12),
            _quem(false, Ic.elo, tr('Só com o código'), tr('Bom para testar')),
          ]),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
          child: MergeSemantics(
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr('Deixar usar como modelo'), style: forte), Text(tr('Outras pessoas podem copiar e mudar. O seu nome aparece nos jogos delas.'), style: TextStyle(fontSize: 14, color: Cores.texto2))])),
              const SizedBox(width: 10),
              Switch(value: _modelo, onChanged: _enviando ? null : (v) => setState(() => _modelo = v)),
            ]),
          ),
        ),
      ]);

  Widget _item(bool bom, String nome, String texto) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icone(bom ? Ic.certo : Ic.aviso, cor: bom ? Cores.menta : Cores.ambar),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(nome, style: forte), Text(texto, style: TextStyle(fontSize: 14.5, color: Cores.texto2))])),
        ]),
      );

  List<Widget> _lista() {
    final a = _arquivo, c = _conferido;
    if (a == null || c == null) return [if (_j != null) _item(true, tr('Fica a mesma versão'), tr('Só mudam o nome, o texto, a capa e quem pode jogar'))];
    final p = c.pesada;
    return [
      _item(true, tr('O jogo abre'), tr('Conferido agora neste aparelho')),
      _item(true, tr('Cabe no limite'), tr('{0} de 20 MB', [_mb(a.bytes.length)])),
      _item(true, tr('Abre no PC e no celular'), tr('{0}. Veja se dá para jogar só com o toque', [c.vertical ? tr('Em pé') : tr('Deitado')])),
      _item(!c.tapa, c.tapa ? tr('Os botões podem tapar algo') : tr('Canto livre para os botões'), c.tapa ? tr('Deixe livre um canto de cima para sair e compartilhar') : tr('Sair e compartilhar não tapam nada')),
      if (p != null) _item(false, tr('Uma imagem é grande demais'), tr('{0} tem {1} × {2}. Em celulares fracos pode ficar lento', ['${p['arquivo']}'.split('/').last, p['largura'], p['altura']])),
      if (c.rankings.isNotEmpty) _item(true, c.rankings.length == 1 ? tr('Tem um ranking') : tr('Tem {0} rankings', [c.rankings.length]), c.rankings.map((r) => r['nome']).join(', ')),
      if (_categoria == null) _item(false, tr('Falta a categoria'), tr('Sem ela, menos gente encontra o jogo')),
      if (_capaPequena) _item(false, tr('A capa é pequena'), tr('Fica desfocada na página do jogo. Use uma imagem com 1280 de largura ou mais')),
      for (final x in c.avisos.take(3)) _item(false, tr('Falta corrigir'), x),
      if (a.base != null) _item(true, tr('Feito a partir de um modelo'), tr('O nome de quem o fez aparece na página do jogo')),
    ];
  }

  Widget _licenca() => Toque(
        aoTocar: _enviando ? null : () => setState(() => _meu = !_meu),
        raio: 14,
        child: Semantics(
          checked: _meu,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Cores.cartao, borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 24,
                height: 24,
                decoration: BoxDecoration(color: _meu ? Cores.menta : null, borderRadius: BorderRadius.circular(7), border: Border.all(color: Cores.menta, width: 2)),
                child: _meu ? Icone(Ic.certo, tamanho: 18, cor: Cores.sobreMenta) : null,
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(tr('Fui eu que fiz este jogo, ou tenho licença para usar tudo o que está nele.'), style: TextStyle(height: 1.35))),
            ]),
          ),
        ),
      );

  Widget _botaoPublicar() => Botao(_j == null ? tr('Publicar') : tr('Publicar mudanças'), altura: 54, ocupado: _enviando, aoTocar: _meu && !_lendo ? _publicar : null);

  Widget _rodape(Widget b) => DecoratedBox(decoration: BoxDecoration(border: Border(top: BorderSide(color: Cores.linha))), child: Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 14), child: SizedBox(width: double.infinity, child: b)));

  @override
  Widget build(BuildContext context) {
    final nome = _j == null ? tr('Publicar um jogo') : tr('Mudar o jogo'), largo = telaLarga(context);
    final Widget tela;
    if (largo) {
      tela = Pagina(
        nome: nome,
        largura: 1180,
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 32), children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 9, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_doArquivo(), _campos()])),
            const SizedBox(width: 48),
            Expanded(
              flex: 7,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _daCapa(),
                const SizedBox(height: 20),
                if (_lista().isNotEmpty) ...[Text(tr('Conferido'), style: titulo(20)), const SizedBox(height: 12), ..._lista()],
                _licenca(),
                const SizedBox(height: 16),
                Row(children: [
                  if (_arquivo != null) ...[Botao(tr('Testar'), icone: Ic.tocar, principal: false, altura: 54, aoTocar: _enviando ? null : _testar), const SizedBox(width: 12)],
                  Expanded(child: _botaoPublicar()),
                ]),
              ]),
            ),
          ]),
        ]),
      );
    } else if (_segundo) {
      tela = Pagina(
        nome: tr('Tudo pronto?'),
        rodape: _rodape(_botaoPublicar()),
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 24), children: [
          Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 120, height: 76, child: _capa != null ? Image.file(_capa!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => ColoredBox(color: Cores.cartao)) : CapaPost(_j!, largura: 360))),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_nome.text.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: titulo(19)), Text(_publico ? tr('Todos podem jogar') : tr('Só quem tem o código'), style: apagado)])),
          ]),
          const SizedBox(height: 26),
          ..._lista(),
          const SizedBox(height: 6),
          _licenca(),
          if (_arquivo != null) ...[const SizedBox(height: 16), Botao(tr('Testar o jogo'), icone: Ic.tocar, principal: false, aoTocar: _enviando ? null : _testar)],
        ]),
      );
    } else {
      tela = Pagina(
        nome: nome,
        rodape: _rodape(Botao(tr('Continuar'), altura: 54, aoTocar: _lendo ? null : _continuar)),
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 24), children: [_doArquivo(), const SizedBox(height: 16), _daCapa(), _campos()]),
      );
    }
    return PopScope(
      canPop: !_enviando && (largo || !_segundo),
      onPopInvokedWithResult: (saiu, _) {
        if (saiu) return _guardarRascunho();
        if (!_enviando && _segundo) setState(() => _segundo = false);
      },
      child: tela,
    );
  }
}
