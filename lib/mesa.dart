import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Offset, Rect, Size;
import 'package:flutter/services.dart';

import 'nucleo/ui_modelo.dart' show ModeloUi, arrumarNome, imagemPronta;
import 'nucleo/blocos.dart' show lerBlocos, particulasProntas, usados;
import 'nucleo/camadas.dart';
import 'nucleo/ffi.dart';
import 'nucleo/hitbox.dart';
import 'nucleo/mapa.dart';
import 'nucleo/modelos_projeto.dart';
import 'nucleo/prontos.dart';
import 'nucleo/rankings.dart';
import 'nucleo/viewport.dart';
import 'nucleo/vista.dart';
import 'projetos.dart';
import 'registro.dart';

typedef Json = Map<String, dynamic>;

/// O que o gerenciador mostra de cada cena.
class InfoCena {
  InfoCena(this.nome, this.primeira, this.aberta, this.mapa, this.cor);
  final String nome;
  final bool primeira, aberta;
  final Size mapa;
  final List<int>? cor;
}

/// O projeto aberto no editor do celular: o que o nucleo diz da cena, o que esta escolhido e as acoes de tocar.
/// As regras (o que e valido, desfazer, gravar) sao do nucleo Rust, o mesmo do PC.
class Mesa extends ChangeNotifier {
  Mesa(this.projeto) : ed = Projetos.nucleo() {
    try {
      ed.projetoAbrir(projeto.raiz);
    } catch (_) {
      ed.liberar();
      rethrow;
    }
    ler();
    _prenderComandos();
  }

  final Projeto projeto;
  final EditorNativo ed;

  Quadro quadro = Quadro(Float32List(0), 8);
  List<String> nomes = [];
  double telaW = 800, telaH = 450;
  int? sel;
  Json estado = {};

  /// Para o dono da tela mostrar o que correu mal.
  void Function(String)? aoFalhar;

  /// O fundo e o escuro do jogo ficam escondidos: o mapa e cinza, mais facil de ver.
  bool verFundo = false;
  bool ima = true;

  final sprites = <int, InfoSprite>{}, decor = <int, InfoSprite>{};
  final mapas = <int, MapaTiles>{};
  final comps = <int, Json>{};
  final imagens = <String, ui.Image>{};
  final _lendo = <String>{};
  Map<int, String> _camadaDe = {};
  bool _fechada = false;

  int? indice(int? id) {
    for (var i = 0; i < quadro.n; i++) {
      if (quadro.id(i) == id) return i;
    }
    return null;
  }

  Rect? caixa(int? id) => switch (indice(id)) { final int i => Rect.fromLTWH(quadro.x(i), quadro.y(i), quadro.w(i), quadro.h(i)), _ => null };
  String nomeDe(int id) => switch (indice(id)) { final int i when i < nomes.length && nomes[i].isNotEmpty => nomes[i], _ => 'objeto $id' };
  Json? comp(int id, String c) => comps[id]?[c] is Map ? Json.from(comps[id]![c] as Map) : null;
  // ------------------------------------------------------------ o mapa e a camera
  /// O maior mapa que se faz no celular: dez telas para cada lado. Um maior, vindo do PC, abre na mesma.
  static const mapaMax = Size(8000, 4500);

  Json? get _camera => estado['camera'] is Map ? Json.from(estado['camera'] as Map) : null;

  /// O tamanho do mapa: o que a camera deixa ver, ou a propria tela.
  Size get mapa => _mapaDe(estado, telaW, telaH);
  static Size _mapaDe(Json e, double w, double h) {
    double n(Object? x, double d) => x is num ? x.toDouble() : d;
    final l = e['camera'] is Map ? (e['camera'] as Map)['limites'] : null;
    return l is Map ? Size(max(w, n(l['x1'], w)), max(h, n(l['y1'], h))) : Size(w, h);
  }

  bool get cameraSegue => _camera?['seguir'] != null;

  void _porMapa(Size s) {
    final w = s.width.clamp(telaW, max(mapaMax.width, mapa.width)).round(), h = s.height.clamp(telaH, max(mapaMax.height, mapa.height)).round();
    ed.definirEstado(
        'camera',
        jsonEncode({
          'x': telaW / 2, 'y': telaH / 2, 'zoom': 1, 'suavizar': 6, //
          'seguir': 'jogador',
          ...?_camera,
          'modo': 'restrito',
          'limites': {'x0': 0, 'y0': 0, 'x1': w, 'y1': h},
        }));
  }

  /// Um mapa maior que a tela liga a camera sozinho.
  void tamanhoDoMapa(Size s) => fazer(() => _porMapa(s));

  void seguirJogador(bool sim) => fazer(() {
        final c = {'x': telaW / 2, 'y': telaH / 2, 'zoom': 1, ...?_camera}..remove('seguir');
        if (sim) c.addAll({'seguir': 'jogador', 'suavizar': 6});
        ed.definirEstado('camera', jsonEncode(c));
      });

  /// Puxar a borda do mapa com o dedo.
  void puxarBorda(bool direita, Offset mundo) {
    try {
      double p(double v) => (v / 50).round() * 50.0;
      _porMapa(direita ? Size(p(mundo.dx), mapa.height) : Size(mapa.width, p(mundo.dy)));
      final e = _json(ed.estadoJson());
      estado = e is Map ? Json.from(e) : {};
      notifyListeners();
    } on ErroEditor catch (e) {
      aoFalhar?.call(e.mensagem);
    }
  }

  void comecarBorda() => ed.iniciarHistorico();
  void acabarBorda() {
    ed.concluirHistorico();
    ler();
    _guardarLogo();
  }

  // ------------------------------------------------------------ o fundo
  static bool _tapa(Object? i, double w, double h) {
    double n(Object? x) => x is num ? x.toDouble() : 0;
    return i is Map && i['forma'] == null && n(i['x']) <= 0 && n(i['y']) <= 0 && n(i['x']) + n(i['w']) >= w && n(i['y']) + n(i['h']) >= h;
  }

  static List<int>? _corDe(Json e, double w, double h) {
    if (e['camadas'] case final List l) {
      for (final c in l) {
        if (c is! Map || c['itens'] is! List) continue;
        for (final i in c['itens'] as List) {
          if (_tapa(i, w, h) && (i as Map)['cor'] is List) return [for (final x in i['cor'] as List) (x as num).round()];
        }
      }
    }
    return null;
  }

  List<int>? get corDoFundo => _corDe(estado, telaW, telaH);
  String? get imagemDoFundo => lerCamadas(estado['camadas']).map(imagemDaCamada).nonNulls.firstOrNull;

  /// A camada do fundo: a que ja tem uma cor que tapa tudo, ou uma nova por tras das outras.
  void _noFundo(void Function(Map<String, dynamic>) f) => fazer(() {
        final l = lerCamadas(estado['camadas']);
        var i = l.indexWhere((c) => corDaCamada(c) != null || imagemDaCamada(c) != null || ((c['itens'] as List?)?.any((x) => _tapa(x, telaW, telaH)) ?? false));
        if (i < 0) {
          l.insert(0, {'id': nomeLivre('fundo', [for (final c in l) '${c['id']}']), 'fator': 0});
          i = 0;
        }
        f(l[i]);
        ed.definirEstado('camadas', l.isEmpty ? '' : jsonEncode(l));
      });

  void porCorDoFundo(List<int> cor) => _noFundo((c) {
        (c['itens'] as List?)?.removeWhere((i) => _tapa(i, telaW, telaH));
        porCorNaCamada(c, cor);
      });

  Future<void> porImagemDoFundo(File? png) async {
    if (png == null) return _noFundo((c) => porImagemNaCamada(c, null));
    final img = (await (await ui.instantiateImageCodec(await png.readAsBytes())).getNextFrame()).image;
    final w = img.width.toDouble(), h = img.height.toDouble();
    img.dispose();
    _noFundo((c) {
      final a = ed.importarAsset(png.path);
      c['fator'] = 0; // parada atras de tudo: cobre a tela em qualquer aparelho
      porImagemNaCamada(c, a, largura: w, altura: h, telaW: telaW, telaH: telaH);
    });
  }

  // ------------------------------------------------------------ cenas
  String get cena => ed.cenaAtual;
  File _arquivoDaCena(String n) => File('${projeto.raiz}/cenas/$n.json');
  File miniatura(String n) => File('${projeto.pasta}/miniaturas/$n.png');

  List<InfoCena> get cenas => [
        for (final c in ed.cenas())
          () {
            Json e = {};
            if (c.nome == cena) {
              e = estado;
            } else {
              final j = _json(_arquivoDaCena(c.nome).readAsStringSync());
              if (j is Map && j['estado'] is Map) e = Json.from(j['estado'] as Map);
            }
            return InfoCena(c.nome, c.inicial, c.aberta, _mapaDe(e, telaW, telaH), _corDe(e, telaW, telaH));
          }(),
      ];

  /// Guarda a cena aberta e a fotografia dela antes de mexer nas outras.
  Future<bool> _naCena(void Function() f) async {
    guardar();
    await fotografar();
    if (_fechada) return false;
    var deu = true;
    try {
      f();
    } on ErroEditor catch (e) {
      deu = false;
      aoFalhar?.call(e.mensagem);
    } on FileSystemException catch (e) {
      deu = false;
      Registro.erro('Cena: $e');
      aoFalhar?.call('Não deu para mexer nesta cena.');
    }
    ler();
    Projetos.i.mudou(projeto);
    return deu;
  }

  Future<bool> abrirCena(String n) => n == cena ? Future.value(true) : _naCena(() {
        sel = null;
        ed.cenaAbrir(n);
      });

  /// Uma cena nova joga-se da mesma maneira que a de onde se veio.
  Future<bool> criarCena(String n) {
    final antes = estado;
    return _naCena(() {
      sel = null;
      ed.cenaCriar(n);
      for (final k in const ['tipo', 'gravidade', 'filtro_imagem', 'ordenar_por_y', 'camera', 'interface']) {
        if (antes[k] != null) ed.definirEstado(k, jsonEncode(antes[k]));
      }
      ed.salvar();
    });
  }

  Future<bool> duplicarCena(String n) => _naCena(() {
        final novo = nomeLivre(n, [for (final c in ed.cenas()) c.nome]);
        _arquivoDaCena(n).copySync(_arquivoDaCena(novo).path);
        if (miniatura(n).existsSync()) miniatura(n).copySync(miniatura(novo).path);
      });

  Future<bool> renomearCena(String n, String novo) => _naCena(() {
        ed.cenaRenomear(n, novo);
        if (miniatura(n).existsSync()) miniatura(n).renameSync(miniatura(novo).path);
      });

  Future<bool> apagarCena(String n) => _naCena(() {
        ed.cenaExcluir(n);
        if (miniatura(n).existsSync()) miniatura(n).deleteSync();
      });

  Future<bool> comecarPor(String n) => _naCena(() => ed.cenaDefinirInicial(n));

  /// Projetos de antes: um botao a direita ficava a meio da tela nos celulares compridos.
  void _prenderComandos() {
    final ui = estado['interface'];
    if (ui is! List) return;
    var mudou = false;
    final novo = [
      for (final e in ui)
        if (e is Map && e['so_em'] == 'celular' && e['ancora'] == null && e['x'] is num && e['y'] is num && e['w'] is num && e['h'] is num && (e['y'] as num) > telaH / 2)
          () {
            mudou = true;
            final dir = (e['x'] as num) + (e['w'] as num) / 2 > telaW / 2;
            return {...e, 'ancora': dir ? 'base_dir' : 'base_esq', if (dir) 'x': (e['x'] as num) + (e['w'] as num) - telaW, 'y': (e['y'] as num) + (e['h'] as num) - telaH};
          }()
        else
          e,
    ];
    if (mudou) mudarEstado('interface', novo);
  }

  bool get plataforma => estado['tipo'] == 'plataforma';

  static Object? _json(String t) {
    try {
      return t.isEmpty ? null : jsonDecode(t);
    } on FormatException {
      return null;
    }
  }

  // ------------------------------------------------------------ ler
  void ler() {
    quadro = ed.itensDocumento();
    nomes = ed.nomesDocumento();
    if (sel != null && indice(sel) == null) sel = null;
    final tela = _json(ed.telaDoJogoJson());
    final emPe = tela is Map && tela['orientacao'] == 'vertical';
    telaW = emPe ? 450 : 800;
    telaH = emPe ? 800 : 450;
    final e = _json(ed.estadoJson());
    estado = e is Map ? Json.from(e) : {};
    for (final m in [sprites, decor, mapas, comps]) {
      m.clear();
    }
    final propria = <int, String>{};
    for (var i = 0; i < quadro.n; i++) {
      final id = quadro.id(i), sp = ed.sprite(id);
      if (sp != null) {
        sprites[id] = sp;
        _imagem(sp.arquivo);
      }
      final c = _json(ed.componentesJson(id));
      if (c is! Map) continue;
      final j = comps[id] = Json.from(c);
      final mapa = MapaTiles.de(j['Tiles']);
      if (mapa != null) {
        mapas[id] = mapa;
        if (mapa.arquivo != null) _imagem(mapa.arquivo!);
      }
      if (j['Camada'] case {'nome': final String n}) propria[id] = n;
      if (j['Aparencia'] case {'imagem': final String a}) _imagem(a);
      if (j['Prop'] case {'arquivo': final String a} when sp == null) {
        final p = j['Prop'] as Map, q = p['quadro'];
        double n(Object? x, double d) => x is num ? x.toDouble() : d;
        decor[id] = InfoSprite(a, 0.5, n(p['base'], 0.92), false, false, n(p['escala'], 1), q is Map && q['w'] is num && q['h'] is num ? ((q['w'] as num).toInt(), (q['h'] as num).toInt()) : null);
        _imagem(a);
      }
    }
    _camadaDe = {};
    if (estado['camadas'] case final List l) {
      _camadaDe = camadasDosObjetos([for (var i = 0; i < quadro.n; i++) quadro.id(i)], propria, ed.pai, lerCamadas(l));
      for (final c in l) {
        final a = c is Map ? imagemDaCamada(c.cast<String, dynamic>()) : null;
        if (a != null) _imagem(a);
      }
    }
    varios.removeWhere((id) => indice(id) == null);
    _imagensDaUi(estado['interface']);
    _imagensDaUi(estado['interfaces']);
    if (!_fechada) notifyListeners();
  }

  /// A arrastar so mudam as posicoes: nao vale reler o desenho de tudo a cada movimento.
  void _lerPosicoes() {
    quadro = ed.itensDocumento();
    notifyListeners();
  }

  Future<void> _imagem(String rel) async {
    if (imagens.containsKey(rel) || !_lendo.add(rel)) return;
    try {
      final f = File('${projeto.raiz}/assets/$rel');
      final b = imagemPronta(rel) && !f.existsSync() ? Uint8List.sublistView(await rootBundle.load('assets/editor/$rel')) : await f.readAsBytes();
      final q = await (await ui.instantiateImageCodec(b)).getNextFrame();
      if (_fechada) return q.image.dispose();
      imagens[rel] = q.image;
      notifyListeners();
    } catch (e) {
      Registro.erro('Imagem do projeto: $e'); // fica o retangulo
    } finally {
      _lendo.remove(rel);
    }
  }

  Map<int, Json> _os(String c) => {for (final id in comps.keys) if (comp(id, c) case final Json j) id: j};

  /// Sem o fundo, as camadas ficam so para os objetos que estao nelas.
  Object? get _camadas {
    final l = estado['camadas'];
    if (l is! List || estado['camadas_ativas'] == false) return null;
    if (verFundo) return l;
    return [
      for (final c in l)
        if (c is Map) {for (final k in const ['id', 'fator', 'frente', 'ativa']) if (c.containsKey(k)) k: c[k]},
    ];
  }

  PintorViewport pintor(VistaViewport vista, {bool jogo = false}) {
    final antes = verFundo;
    if (jogo) verFundo = true;
    final camadas = _camadas;
    verFundo = antes;
    return PintorViewport(
      quadro: quadro,
      sel: null,
      vp: vista,
      telaW: mapa.width,
      telaH: mapa.height,
      previa: jogo,
      rotulo: false,
      sprites: sprites,
      decor: decor,
      imagens: imagens,
      mapas: mapas,
      aparencias: _os('Aparencia'),
      contornos: _os('Contorno'),
      neons: _os('Brilho'),
      luzes: _os('Luz'),
      textos: _os('Texto'),
      luzDaCena: estado['luz'] is Map ? Json.from(estado['luz'] as Map) : null,
      verEscuro: jogo || verFundo,
      porY: (estado['ordenar_por_y'] ?? estado['tipo'] == 'rpg') == true,
      camadas: camadas,
      camadaDe: _camadaDe,
      vars: estado['vars'] is Map ? Json.from(estado['vars'] as Map) : const {},
    );
  }

  // ------------------------------------------------------------ mudar
  /// Tudo o que [f] fizer desfaz-se de uma vez.
  bool fazer(void Function() f) {
    var deu = true;
    try {
      ed.iniciarHistorico();
      try {
        f();
      } finally {
        ed.concluirHistorico();
      }
    } on ErroEditor catch (e) {
      deu = false;
      aoFalhar?.call(e.mensagem);
    }
    ler();
    _guardarLogo();
    return deu;
  }

  void escolher(int? id) {
    sel = id;
    notifyListeners();
  }

  void tocar(Offset mundo) {
    try {
      escolher(ed.escolher(mundo.dx, mundo.dy));
    } on ErroEditor {
      escolher(null);
    }
  }

  // ------------------------------------------------------------ varios ao mesmo tempo
  /// Com alguem aqui, tocar junta ou tira, e mover leva todos.
  final varios = <int>{};

  void trocarVarios(Set<int> ids) {
    varios
      ..clear()
      ..addAll(ids);
    sel = null;
    notifyListeners();
  }

  void juntarAosVarios(int id) => trocarVarios(varios.contains(id) ? ({...varios}..remove(id)) : {...varios, id});
  void sairDosVarios() => trocarVarios(const {});

  /// Sem os que tem o pai escolhido: esses ja vao com ele.
  List<int> get _osVarios {
    bool comPai(int id) {
      for (var p = ed.pai(id); p != 0; p = ed.pai(p)) {
        if (varios.contains(p)) return true;
      }
      return false;
    }

    return [for (final id in varios) if (indice(id) != null && !comPai(id)) id];
  }

  Set<int> dentroDe(Rect r) => {for (var i = 0; i < quadro.n; i++) if (caixa(quadro.id(i))!.overlaps(r)) quadro.id(i)};
  Set<int> get comOMesmoNome {
    final n = {for (final id in varios) nomeDe(id)};
    return {for (var i = 0; i < quadro.n; i++) if (n.contains(nomeDe(quadro.id(i)))) quadro.id(i)};
  }

  void apagarVarios() {
    final l = _osVarios;
    varios.clear();
    fazer(() => l.forEach(ed.apagar));
  }

  void duplicarVarios() {
    final l = _osVarios, novos = <int>{};
    final r = l.map((id) => caixa(id)!).reduce((a, b) => a.expandToInclude(b)), dx = (r.width / 8).ceil() * 8.0 + 8;
    fazer(() {
      for (final id in l) {
        novos.add(ed.pai(id) == 0 ? ed.duplicar(id, dx: dx, dy: 0) : ed.duplicarComoIrmao(id, dx: dx, dy: 0));
      }
    });
    if (novos.length == l.length) trocarVarios(novos);
  }

  Map<int, Offset>? _partida;
  late Offset _cantoDeles;
  void comecarVarios() {
    final l = _osVarios;
    if (l.isEmpty || _gesto || _partida != null) return;
    _partida = {for (final id in l) id: Offset(ed.propriedades(id).x, ed.propriedades(id).y)};
    _cantoDeles = l.map((id) => caixa(id)!).reduce((a, b) => a.expandToInclude(b)).topLeft;
    ed.iniciarHistorico();
  }

  void arrastarVarios(Offset d) {
    final p = _partida;
    if (p == null) return;
    final x = _prender(_cantoDeles.dx + d.dx) - _cantoDeles.dx, y = _prender(_cantoDeles.dy + d.dy) - _cantoDeles.dy;
    try {
      p.forEach((id, o) => ed.mover(id, o.dx + x, o.dy + y));
      _lerPosicoes();
    } on ErroEditor catch (e) {
      aoFalhar?.call(e.mensagem);
    }
  }

  void acabarVarios() {
    if (_partida == null) return;
    _partida = null;
    ed.concluirHistorico();
    ler();
    _guardarLogo();
  }

  // ------------------------------------------------------------ botoes e textos da tela, e sons
  /// Passa para o projeto o que se mudou numa copia da interface.
  bool porUi(ModeloUi u) {
    final mud = u.mudancas(estado);
    return mud.isEmpty || fazer(() => mud.forEach((k, v) => ed.definirEstado(k, v == null ? '' : jsonEncode(v))));
  }

  void _imagensDaUi(Object? v) {
    if (v is List) v.forEach(_imagensDaUi);
    if (v is Map) v.values.forEach(_imagensDaUi);
    if (v is String && v.endsWith('.png')) _imagem(v);
  }

  Map<String, String> get sons => estado['sons'] is Map ? {for (final e in (estado['sons'] as Map).entries) if (e.value is String) '${e.key}': '${e.value}'} : const {};

  /// Copia o som para o projeto; devolve o nome com que ficou.
  String? porSom(File f) {
    final ext = f.path.split('.').last, b = arrumarNome(f.uri.pathSegments.last.split('.').first), base = b.isEmpty ? 'som' : b, bytes = f.readAsBytesSync();
    // O projeto nao aceita dois ficheiros com o mesmo nome, e um som tirado deixa la o seu: o igual usa-se outra vez.
    for (var i = 1;; i++) {
      final n = i == 1 ? base : '${base}_$i', ja = File('${projeto.raiz}/assets/sons/$n.$ext');
      if (sons.containsKey(n)) continue;
      if (ja.existsSync() && !listEquals(ja.readAsBytesSync(), bytes)) continue;
      final deu = fazer(() {
        var rel = 'sons/$n.$ext';
        if (!ja.existsSync()) {
          final c = '$n.$ext' == f.uri.pathSegments.last ? f : (File('${f.parent.path}/$n.$ext')..writeAsBytesSync(bytes));
          rel = ed.importarArquivo('sons', c.path);
        }
        ed.definirEstado('sons', jsonEncode({...sons, n: rel}));
      });
      return deu ? n : null;
    }
  }

  void tirarSom(String n) => fazer(() {
        final l = {...sons}..remove(n);
        ed.definirEstado('sons', l.isEmpty ? '' : jsonEncode(l));
      });

  /// Uma imagem para a interface: fica no projeto e devolve o nome dela.
  String? porImagemNaUi(File png) {
    String? a;
    fazer(() => a = ed.importarAsset(png.path));
    return a;
  }

  // ------------------------------------------------------------ modelos do Dev
  /// O modelo de onde este objeto veio, se ainda existe.
  String? modeloDe(int id) {
    final n = comp(id, 'CopiaDe')?['nome'];
    return n is String && ed.modelos().contains(n) ? n : null;
  }

  /// O primeiro objeto de um modelo, como esta guardado: para o desenhar e para saber o que mudou.
  Json? raizDoModelo(String n) {
    try {
      final j = jsonDecode(File('${projeto.raiz}/modelos/$n.json').readAsStringSync()), r = j is List ? j.first : j;
      return r is Map ? Json.from(r) : null;
    } catch (e) {
      Registro.erro('Modelo $n: $e');
      return null;
    }
  }

  bool novoModelo(int id, String n) => fazer(() {
        ed.modeloGravar(id, n);
        definir(id, 'CopiaDe', {'nome': n});
      });

  /// Guarda o objeto por cima do modelo dele. Com [todos], as outras copias desta cena tambem mudam, menos no que
  /// foi ajustado a mao em cada uma (o nome e o lugar nunca mudam).
  bool atualizarModelo(int id, String n, {bool todos = false}) {
    final modelo = raizDoModelo(n), antes = modelo == null ? null : ({...modelo}..remove('CopiaDe'));
    return fazer(() {
      Json raiz(int x) => Json.from((jsonDecode(ed.arvore(x)) as List).first as Map);
      // As que ficam para tras lembram-se de como era: assim se sabe, mais tarde, o que foi mudado a mao nelas.
      if (!todos && antes != null) {
        for (final e in comps.entries) {
          final c = e.value['CopiaDe'];
          if (e.key != id && c is Map && c['nome'] == n && c['base'] == null) definir(e.key, 'CopiaDe', {'nome': n, 'base': antes});
        }
      }
      definir(id, 'CopiaDe', {'nome': n});
      final copias = {for (final e in comps.entries) if (todos && e.key != id && (e.value['CopiaDe'] as Map?)?['nome'] == n) e.key: raiz(e.key)};
      final bases = {for (final x in copias.keys) x: (comps[x]!['CopiaDe'] as Map)['base']};
      ed.modeloGravar(id, n, trocar: true);
      if (copias.isEmpty) return;
      ed.modeloAtualizar(n);
      copias.forEach((x, minha) {
        final b0 = bases[x], antes = b0 is Map ? b0 : modelo;
        if (antes == null) return;
        final nova = raiz(x);
        for (final k in minha.keys) {
          if (const {'id', 'nome', 'Pai', 'CopiaDe', 'Velocity', 'Sprite'}.contains(k)) continue;
          final a = antes[k], b = minha[k];
          if (jsonEncode(a) == jsonEncode(b)) continue;
          // So os campos que esta copia tinha diferentes do modelo antigo.
          final so = b is Map && a is Map ? {for (final c in b.entries) if (jsonEncode(a[c.key]) != jsonEncode(c.value)) c.key: c.value} : null;
          if (k == 'Transform') {
            if (so?['escala'] case final num e when nova['Sprite'] != null) ed.spriteEscala(x, e.toDouble());
          } else if (k == 'Retangulo') {
            final r = nova[k];
            if (so == null || r is! Map) continue;
            if (so.containsKey('w') || so.containsKey('h')) ed.tamanho(x, ((so['w'] ?? r['w']) as num).round(), ((so['h'] ?? r['h']) as num).round());
            if (so['cor'] case final List c) ed.cor(x, (c[0] as num).round(), (c[1] as num).round(), (c[2] as num).round());
          } else {
            ed.definirComponente(x, k, jsonEncode(so == null || nova[k] is! Map ? b : {...nova[k] as Map, ...so}));
          }
        }
      });
    });
  }

  /// Esta copia volta a ser igual ao modelo, no mesmo lugar e com o mesmo nome.
  bool comoOModelo(int id, String n) => fazer(() {
        final outras = {for (final e in comps.entries) if (e.key != id && (e.value['CopiaDe'] as Map?)?['nome'] == n) e.key: Json.from(e.value['CopiaDe'] as Map)};
        for (final x in outras.keys) {
          definir(x, 'CopiaDe', null);
        }
        ed.modeloAtualizar(n);
        outras.forEach((x, c) => definir(x, 'CopiaDe', c));
      });

  int copiasDoModelo(String n, int menos) => comps.entries.where((e) => e.key != menos && (e.value['CopiaDe'] as Map?)?['nome'] == n).length;

  void porModelo(String n, Offset onde) => fazer(() {
        final id = sel = ed.modeloPor(n, onde.dx.roundToDouble(), onde.dy.roundToDouble());
        if ((jsonDecode(ed.componentesJson(id)) as Map).containsKey('Controller')) _comandos(id);
      });

  void apagarModelo(String n) => fazer(() => ed.modeloExcluir(n));

  bool get podeDesfazer => ed.podeDesfazer;
  bool get podeRefazer => ed.podeRefazer;
  void _historia(void Function() f) {
    try {
      f();
    } on ErroEditor catch (e) {
      aoFalhar?.call(e.mensagem);
    }
    ler();
    _guardarLogo();
  }

  void desfazer() => _historia(ed.desfazer);
  void refazer() => _historia(ed.refazer);

  void apagar(int id) => fazer(() => ed.apagar(id));
  void duplicar(int id) => fazer(() => sel = ed.pai(id) == 0 ? ed.duplicar(id, dx: 32, dy: 0) : ed.duplicarComoIrmao(id, dx: 32, dy: 0));

  void definir(int id, String nome, Json? valor) => valor == null ? ed.removerComponente(id, nome) : ed.definirComponente(id, nome, jsonEncode(valor));

  /// Muda campos de um componente (nulo tira o campo), criando-o se faltar.
  void mudar(int id, String nome, Json campos) => fazer(() {
        final j = {...?comp(id, nome), ...campos}..removeWhere((_, v) => v == null);
        definir(id, nome, j);
      });

  void mudarEstado(String chave, Object? v) => fazer(() => ed.definirEstado(chave, v == null ? '' : jsonEncode(v)));

  /// Uma variavel ou lista nova, se ainda nao existe.
  void garantir(String chave, String nome, Object valor) {
    final m = estado[chave] is Map ? Json.from(estado[chave] as Map) : <String, dynamic>{};
    if (!m.containsKey(nome)) mudarEstado(chave, {...m, nome: valor});
  }

  String? criarRanking(String n) {
    try {
      final r = nomeDeRanking(n);
      if (garantirRanking(projeto.raiz, r)) return r;
      aoFalhar?.call('São no máximo 10 rankings por jogo.');
    } on FileSystemException catch (e) {
      Registro.erro('Ranking: $e');
    }
    return null;
  }

  /// Os nomes que um bloco pode usar: `objeto`, `som`, `botao`, `variavel`...
  List<String> nomesPara(String fonte) {
    List<String> chaves(Object? m) => m is Map ? [for (final k in m.keys) '$k'] : const [];
    try {
      switch (fonte) {
        case 'objeto':
          return [for (final n in nomes) if (n.isNotEmpty) n];
        case 'copiavel':
          return {...ed.modelos(), for (final n in nomes) if (n.isNotEmpty) n}.toList();
        case 'mapa':
          return [for (var i = 0; i < quadro.n && i < nomes.length; i++) if (mapas.containsKey(quadro.id(i))) nomes[i]];
        case 'arma':
          return chaves(estado['armas']);
        case 'imagem':
          return ed.assets();
        case 'ranking':
          return lerRankings(projeto.raiz).keys.toList();
        case 'camada':
          return [for (final c in lerCamadas(estado['camadas'])) '${c['id']}'];
        case 'script':
          return [for (final n in ed.scripts()) 'scripts/$n'];
        case 'botao':
          return ModeloUi(estado).ids.toList();
        case 'etiqueta':
          return {for (final c in comps.values) if (c['Etiquetas'] case final List l) for (final x in l) '$x'}.toList();
        case 'cena':
          return [for (final c in ed.cenas()) c.nome];
        case 'dialogo':
          final d = estado['dialogos'];
          return chaves(d is Map ? d['falas'] : null);
        case 'missao':
          return [for (final k in chaves(estado['quests'])) if (!k.startsWith('_')) k];
        case 'recado':
          final d = estado['dialogos'], achados = <String>{'fim'};
          for (final falas in d is Map && d['falas'] is Map ? (d['falas'] as Map).values : const []) {
            for (final f in falas is List ? falas : const []) {
              if (f is! Map) continue;
              for (final x in [f, ...(f['escolhas'] as List? ?? const [])]) {
                if (x is Map && x['emitir'] is String) achados.add(x['emitir'] as String);
              }
            }
          }
          return achados.toList();
        case 'lista':
          final d = estado['dados'];
          return d is Map ? [for (final e in d.entries) if (e.value is List) '${e.key}'] : const [];
        case 'particulas':
          return {...particulasProntas, ...chaves(estado['particulas'])}.toList();
        case 'animacao':
          final a = sel == null ? null : comp(sel!, 'Animacao')?['animacoes'];
          return ['auto', ...chaves(a)];
      }
      return chaves(estado[const {'variavel': 'vars', 'interface': 'interfaces', 'som': 'sons'}[fonte]]);
    } on ErroEditor {
      return const [];
    } on FileSystemException {
      return const [];
    }
  }

  /// O que os blocos de todos os scripts usam de um tipo (avisos, por exemplo).
  Set<String> usadosNoJogo(String tipo) {
    final r = <String>{};
    try {
      for (final s in ed.scripts()) {
        if (lerBlocos(ed.lerScript(s)) case final l?) r.addAll(usados(l, tipo));
      }
    } on ErroEditor {
      // um script que nao se le nao tira os outros
    }
    return r;
  }

  // -- arrastar e puxar
  bool _gesto = false;
  late Propriedades _p0;
  late Rect _r0;
  double _e0 = 1;

  void comecarGesto() {
    final id = sel;
    if (id == null || _gesto) return;
    _p0 = ed.propriedades(id);
    _r0 = caixa(id)!;
    _e0 = sprites[id]?.escala ?? 1;
    ed.iniciarHistorico();
    _gesto = true;
  }

  double _prender(double v) => ima ? (v / 8).round() * 8.0 : v.roundToDouble();

  void arrastar(Offset d) {
    if (!_gesto) return;
    try {
      // E o canto que se prende a grade: assim os objetos ficam encostados uns aos outros.
      final x = _p0.x + _prender(_r0.left + d.dx) - _r0.left, y = _p0.y + _prender(_r0.top + d.dy) - _r0.top;
      ed.mover(sel!, x, y);
      _lerPosicoes();
    } on ErroEditor catch (e) {
      aoFalhar?.call(e.mensagem);
    }
  }

  /// Puxa o canto ([direita], [baixo]); o canto oposto fica parado. Uma imagem cresce por igual.
  void puxar(bool direita, bool baixo, Offset mundo) {
    if (!_gesto) return;
    final id = sel!, fixo = Offset(direita ? _r0.left : _r0.right, baixo ? _r0.top : _r0.bottom);
    var w = max(4.0, _prender((mundo.dx - fixo.dx) * (direita ? 1 : -1))), h = max(4.0, _prender((mundo.dy - fixo.dy) * (baixo ? 1 : -1)));
    final sp = sprites[id];
    try {
      if (sp != null) {
        final f = max(w / _r0.width, h / _r0.height).clamp(0.05, 60.0);
        w = _r0.width * f;
        h = _r0.height * f;
        ed.spriteEscala(id, double.parse((_e0 * f).toStringAsFixed(3)));
      } else {
        ed.tamanho(id, w.round(), h.round());
      }
      final ox = sp?.origemX ?? 0.5, oy = sp?.origemY ?? 0.5;
      final l = direita ? fixo.dx : fixo.dx - w, t = baixo ? fixo.dy : fixo.dy - h;
      ed.mover(id, _p0.x + (l + ox * w) - (_r0.left + ox * _r0.width), _p0.y + (t + oy * h) - (_r0.top + oy * _r0.height));
      _lerPosicoes();
    } on ErroEditor catch (e) {
      aoFalhar?.call(e.mensagem);
    }
  }

  void acabarGesto({bool noChao = false}) {
    if (!_gesto) return;
    _gesto = false;
    try {
      _seguirCorpo(sel!, noChao: noChao);
    } on ErroEditor catch (e) {
      aoFalhar?.call(e.mensagem);
    } finally {
      ed.concluirHistorico();
    }
    ler();
    _guardarLogo();
  }

  /// A hitbox cresce com o desenho. Quem se move e mudou de tamanho por um numero fica com a base no mesmo sitio
  /// ([noChao]); a puxar um canto, o canto oposto ja esta preso.
  void _seguirCorpo(int id, {bool noChao = false}) {
    final corpo = comp(id, 'Body'), r = caixa(id);
    if (corpo == null || r == null || r.size == _r0.size) return;
    final novo = corpoAcompanha(corpo, _r0.size, r.size, aparencia: comp(id, 'Aparencia'), temSprite: sprites.containsKey(id));
    definir(id, 'Body', novo);
    final massa = corpo['massa'];
    if (noChao && massa is num && massa > 0) ed.mover(id, _p0.x, _p0.y + baseDoCorpo(corpo) - baseDoCorpo(novo));
  }

  void _medir(void Function() f) {
    comecarGesto();
    try {
      f();
      quadro = ed.itensDocumento();
    } on ErroEditor catch (e) {
      aoFalhar?.call(e.mensagem);
    }
    acabarGesto(noChao: true);
  }

  void tamanho(int id, int w, int h) => _medir(() => ed.tamanho(id, w, h));
  void escala(int id, double e) => _medir(() => ed.spriteEscala(id, e));

  // ------------------------------------------------------------ juntar
  static const _nomes = {'chao': 'chão', 'coletavel': 'moeda', 'circulo': 'círculo'};

  String _nomeLivre(String base) {
    if (!nomes.contains(base)) return base;
    for (var n = 2;; n++) {
      if (!nomes.contains('$base $n')) return '$base $n';
    }
  }

  void juntar(String tipo, Offset onde) => fazer(() {
        final p = objetosProntos[tipo];
        final id = sel = ed.criar(onde.dx.roundToDouble(), onde.dy.roundToDouble());
        if (p == null) {
          ed.nome(id, _nomeLivre('objeto'));
          ed.tamanho(id, 48, 48);
          return;
        }
        // Dois inimigos podem ter o mesmo nome: os blocos falam de todos. O jogador e so um.
        ed.nome(id, _nomes[tipo] ?? p.nome);
        ed.tamanho(id, p.w, p.h);
        ed.cor(id, p.cor[0], p.cor[1], p.cor[2]);
        for (final e in p.comps.entries) {
          ed.definirComponente(id, e.key, e.value);
        }
        if (p.comps.containsKey('Controller')) {
          ed.velocidade(id, 0, 0);
          _comandos(id);
        }
      });

  static const _scriptDoJogador = 'scripts/jogador.luau';

  /// Plataforma (com queda) ou visto de cima, so nesta cena. O jogador muda com ela: a travagem e os comandos de um modo
  /// nao servem no outro. Devolve false se ha um jogador com blocos proprios, que fica com os dele.
  bool comoSeJoga(bool deLado) {
    var todos = true;
    fazer(() {
      ed
        ..definirEstado('tipo', deLado ? '"plataforma"' : '"rpg"')
        ..definirEstado('gravidade', deLado ? '{"x": 0, "y": 1000}' : '');
      estado = Json.from(jsonDecode(ed.estadoJson()) as Map);
      for (final e in comps.entries) {
        final id = e.key, c = e.value, s = (c['Script'] as Map?)?['arquivo'];
        final etiquetas = c['Etiquetas'];
        if (!c.containsKey('Controller') && !(etiquetas is List && etiquetas.contains('jogador')) && nomeDe(id) != 'jogador') continue;
        final corpo = {...?comp(id, 'Body')};
        if (deLado) {
          // Sem isto a queda era travada como o andar e parecia que nao havia gravidade.
          if (corpo.isNotEmpty) definir(id, 'Body', corpo..remove('amortecimento'));
          if (s == null) {
            _comandos(id);
          } else if (s != _scriptDoJogador) {
            todos = false;
          }
        } else if (s == _scriptDoJogador) {
          definir(id, 'Script', null);
          if (corpo.isNotEmpty) definir(id, 'Body', corpo..['amortecimento'] = 12);
          definir(id, 'Controller', {'aceleracao': 3600, 'velMax': 280});
          ed
            ..velocidade(id, 0, 0)
            ..definirEstado('interface', jsonEncode([for (final x in estado['interface'] as List? ?? const []) if (x is! Map || x['id'] != 'pular') x]));
        }
      }
    });
    return todos;
  }

  /// No celular um jogador precisa de comandos na tela; numa cena de plataforma, tambem de pular.
  void _comandos(int id) {
    final ui = [...?(estado['interface'] as List?)];
    bool tem(String k, String v) => ui.any((x) => x is Map && x[k] == v);
    if (!tem('tipo', 'joystick')) ui.add({'id': 'joystick', 'tipo': 'joystick', 'ancora': 'base_esq', 'x': 30, 'y': -30, 'w': 120, 'h': 120, 'mover': true, 'so_em': 'celular'});
    if (plataforma) {
      if (!tem('id', 'pular')) ui.add({'id': 'pular', 'tipo': 'botao', 'texto': 'Pular', 'ancora': 'base_dir', 'x': -30, 'y': -30, 'w': 84, 'h': 60, 'fonte': 'motor/padrao.ttf', 'so_em': 'celular'});
      const script = _scriptDoJogador;
      if (!File('${projeto.raiz}/assets/$script').existsSync()) {
        final m = modelosDeProjeto.firstWhere((m) => m.id == 'plataforma');
        File('${projeto.raiz}/assets/$script')
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(m.textos(false)['assets/$script']!);
      }
      final ja = jsonDecode(ed.componentesJson(id)) as Map, corpo = ja['Body'];
      if (ja.containsKey('Controller')) ed.removerComponente(id, 'Controller');
      definir(id, 'Script', {'arquivo': script});
      // O tamanho do corpo fica o que o Dev escolheu.
      definir(id, 'Body', {...(corpo is Map ? Json.from(corpo) : const {'w': 32, 'h': 48, 'massa': 1}), 'elasticidade': 0}..remove('amortecimento'));
    }
    ed.definirEstado('interface', jsonEncode(ui));
  }

  /// Poe uma imagem PNG no projeto. Sem [id], nasce um objeto novo com ela.
  void porImagem(File png, {int? id, Offset? onde, String? nome, required int lado}) => fazer(() {
        final a = ed.importarAsset(png.path);
        final novo = id == null;
        final x = sel = id ?? ed.criar(onde!.dx.roundToDouble(), onde.dy.roundToDouble());
        final antes = novo ? null : sprites[x]?.escala;
        ed.spriteDefinir(x, a);
        // Um desenho de 16 x 16 quase nao se via no mapa.
        ed.spriteEscala(x, antes ?? (lado >= 40 ? (lado > 256 ? 256 / lado : 1) : (48 / max(1, lado)).roundToDouble()));
        if (novo) ed.nome(x, _nomeLivre(nome ?? 'imagem'));
      });

  // ------------------------------------------------------------ guardar e jogar
  Timer? _espera;
  void _guardarLogo() {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 700), guardar);
  }

  void guardar() {
    _espera?.cancel();
    if (_fechada || _gesto || !ed.alterado) return;
    try {
      ed.salvar();
      Projetos.i.mudou(projeto);
    } catch (e) {
      Registro.erro('Projeto não guardado: $e');
      aoFalhar?.call(e is ErroEditor ? e.mensagem : 'Não deu para guardar o projeto.');
    }
  }

  /// O jogo pronto a abrir, a comecar na cena aberta.
  void exportar(Directory d) {
    if (d.existsSync()) d.deleteSync(recursive: true);
    d.createSync(recursive: true);
    ed.exportar(d.path);
  }

  /// O jogo que se entrega: comeca na primeira cena, seja qual for a aberta.
  void exportarJogo(Directory d) {
    if (d.existsSync()) d.deleteSync(recursive: true);
    d.createSync(recursive: true);
    ed.exportarJogo(d.path);
  }

  /// Uma capa grande da cena aberta, para quem ainda nao escolheu outra.
  Future<File> capaDoJogo(Directory onde) async {
    const w = 1280, h = 720;
    final z = max(w / telaW, h / telaH), g = ui.PictureRecorder();
    final j = nomes.indexOf('jogador'), c = j < 0 || j >= quadro.n ? Offset(telaW / 2, telaH / 2) : Offset(quadro.x(j), quadro.y(j));
    double eixo(double p, double vista, double tudo) => (p - vista / 2).clamp(0, max(0, tudo - vista)).toDouble();
    final pan = Offset(eixo(c.dx, w / z, mapa.width), eixo(c.dy, h / z, mapa.height)) * -z;
    pintor(VistaViewport(zoom: z, pan: pan), jogo: true).paint(ui.Canvas(g), Size(w.toDouble(), h.toDouble()));
    final img = await g.endRecording().toImage(w, h), b = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return File('${onde.path}/capa_do_jogo_${DateTime.now().millisecondsSinceEpoch}.png').writeAsBytes(b!.buffer.asUint8List());
  }

  /// Uma fotografia do jogo a volta do jogador, com o fundo: a da cena e, se for a primeira, a do projeto.
  Future<void> fotografar() async {
    try {
      const w = 480;
      final z = w / telaW, h = (telaH * z).round();
      final g = ui.PictureRecorder();
      final j = nomes.indexOf('jogador'), c = j < 0 || j >= quadro.n ? Offset.zero : Offset(quadro.x(j), quadro.y(j));
      final pan = Offset((c.dx - telaW / 2).clamp(0, mapa.width - telaW), (c.dy - telaH / 2).clamp(0, mapa.height - telaH)) * -z;
      final n = cena, primeira = n == ed.projetoTexto(2);
      pintor(VistaViewport(zoom: z, pan: pan), jogo: true).paint(ui.Canvas(g), Size(w.toDouble(), h.toDouble()));
      final img = await g.endRecording().toImage(w, h);
      final b = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (b == null) return;
      final f = miniatura(n);
      await f.parent.create(recursive: true);
      // Aparece inteira de uma vez: quem a mostra pode estar a ler neste momento.
      for (final x in [f, if (primeira || !projeto.capa.existsSync()) projeto.capa]) {
        await (await File('${x.path}.tmp').writeAsBytes(b.buffer.asUint8List())).rename(x.path);
      }
    } catch (e) {
      Registro.erro('Capa do projeto: $e');
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    _fechada = true;
    ed.liberar();
    for (final i in imagens.values) {
      i.dispose();
    }
    super.dispose();
  }
}
