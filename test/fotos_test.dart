import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veyra/abertura.dart';
import 'package:veyra/busca.dart';
import 'package:veyra/carregar_jogo.dart';
import 'package:veyra/cartoes.dart';
import 'package:veyra/casca.dart';
import 'package:veyra/config.dart';
import 'package:veyra/contas.dart';
import 'package:veyra/conversas.dart';
import 'package:veyra/moderar.dart';
import 'package:veyra/bemvindo.dart';
import 'package:veyra/cargos.dart';
import 'package:veyra/equipe.dart';
import 'package:veyra/oficial.dart';
import 'package:veyra/video.dart';
import 'package:veyra/ninho.dart';
import 'package:veyra/cuidar_ninho.dart';
import 'package:veyra/visual.dart';
import 'package:veyra/editar_perfil.dart';
import 'package:veyra/editor.dart';
import 'package:veyra/editor_cenas.dart';
import 'package:veyra/editor_tela.dart';
import 'package:veyra/editor_blocos.dart';
import 'package:veyra/mesa.dart';
import 'package:veyra/momentos.dart';
import 'package:veyra/nucleo/blocos.dart';
import 'package:veyra/novo_projeto.dart';
import 'package:veyra/opcoes_editor.dart';
import 'package:veyra/nucleo/modelos_projeto.dart';
import 'package:veyra/projetos.dart';
import 'package:veyra/criar.dart';
import 'package:veyra/desenho.dart';
import 'package:veyra/desenho_nucleo.dart';
import 'package:veyra/desenhos.dart';
import 'package:veyra/entrar.dart';
import 'package:veyra/jogo.dart';
import 'package:veyra/jogos.dart';
import 'package:veyra/rankings.dart';
import 'package:veyra/lingua.dart';
import 'package:veyra/main.dart';
import 'package:veyra/menu_app.dart';
import 'package:veyra/motor.dart';
import 'package:veyra/novo_post.dart';
import 'package:veyra/nuvem.dart';
import 'package:veyra/pacote.dart';
import 'package:veyra/plumas.dart';
import 'package:veyra/paisagem.dart';
import 'package:veyra/perfil.dart';
import 'package:veyra/post.dart';
import 'package:veyra/posts.dart';
import 'package:veyra/prefs.dart';
import 'package:veyra/privacidade.dart';
import 'package:veyra/publicar.dart';
import 'package:veyra/regras.dart';
import 'package:veyra/tema.dart';

import 'servidor.dart';

/// Tira fotos das telas para eu as ver. So corre com FOTOS=pasta.
void main() {
  final saida = Platform.environment['FOTOS'];
  if (saida == null) return;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final m = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final f in m.cast<Map<String, dynamic>>()) {
      final l = FontLoader(f['family'] as String);
      for (final a in (f['fonts'] as List).cast<Map<String, dynamic>>()) {
        l.addFont(rootBundle.load(a['asset'] as String));
      }
      await l.load();
    }
  });

  final s = Servidor();
  setUp(() {
    // As imagens dos posts ja guardadas no aparelho, para aparecerem sem internet.
    final d = Directory.systemTemp.createTempSync('veyra');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => d.path);
    Directory('${d.path}/imagens').createSync();
    for (final n in const ['dia', 'amanhecer', 'entardecer', 'noite']) {
      File('assets/banners/$n.jpg').copySync('${d.path}/imagens/z_$n.jpg');
    }
    s
      ..ligar()
      ..posts = [
        Servidor.post('p1', Servidor.nia, 'nia', 'Os gatos agora miam quando você chega perto', texto: 'Usei o bloco de som com a distância até o jogador.', curtidas: 204, comentarios: 2),
        Servidor.post('p2', Servidor.zed, 'zed', 'Como fiz plataformas que se mexem usando só blocos', video: true, m: '${Nuvem.pastaPublica}z/v.mp4', curtidas: 1312, horas: 30),
        Servidor.post('p3', Servidor.eu, 'kyan', 'Guarda-Noturno: a primeira noite', curtidas: 3, horas: 60),
        Servidor.post('p4', Servidor.nia, 'nia', 'O amanhecer novo do meu jogo', texto: 'Mudei a cor do céu com a hora do aparelho. #ceu #amanhecer', m: '${Nuvem.pastaPublica}z/amanhecer.jpg', curtidas: 41, horas: 5),
        Servidor.post('p5', Servidor.zed, 'zed', 'Testando a neve no topo', m: '${Nuvem.pastaPublica}z/dia.jpg', curtidas: 56, horas: 9),
        Servidor.post('p6', Servidor.eu, 'kyan', 'O vale fica vermelho às 18 h', m: '${Nuvem.pastaPublica}z/entardecer.jpg', curtidas: 77, horas: 20),
        Servidor.post('p7', Servidor.zed, 'zed', 'Alguém sabe fazer o inimigo desistir quando perde o jogador de vista?', curtidas: 18, horas: 26),
        Servidor.post('p8', Servidor.nia, 'nia', 'Noite com estrelas', m: '${Nuvem.pastaPublica}z/noite.jpg', curtidas: 9, horas: 40),
      ]
      ..jogos = [
        for (final (i, (autor, u, nome, texto, capa, modelo, curtidas)) in const [
          (Servidor.eu, 'kyan', 'Guarda-Noturno', 'Só a sua lanterna separa o parque do escuro.\nJunte as moedas e volte antes que os lobos te achem.', 'noite', false, 86),
          (Servidor.zed, 'zed', 'O vale', 'Um passeio até ao pôr do sol.', 'entardecer', false, 12),
          (Servidor.nia, 'nia', 'Trilha da montanha', 'Pular, inimigos e moedas.', 'dia', true, 9),
          (Servidor.zed, 'zed', 'Labirinto', 'Mapa por peças e chaves.', 'amanhecer', true, 4),
          (Servidor.nia, 'nia', 'Primeira neve', 'Corra sem parar.', 'dia', true, 2),
        ].indexed)
          Servidor.jogo('bbbbbbbb-0000-0000-0000-00000000000$i', autor, u, nome, texto: texto, m: '${Nuvem.pastaPublica}z/$capa.jpg', codigo: 'GRD2345${'ABCDE'[i]}', modelo: modelo, curtidas: curtidas, jogadas: curtidas * 3 ~/ 2, usos: 74 - i * 9, horas: 6 + i * 20, base: i == 0 ? 'bbbbbbbb-0000-0000-0000-000000000003' : null, baseTitulo: i == 0 ? 'Labirinto' : null, baseAutor: i == 0 ? 'zed' : null, categoria: const ['terror', 'aventura', 'plataforma', 'puzzle', 'aventura'][i]),
        Servidor.jogo('bbbbbbbb-0000-0000-0000-000000000009', Servidor.eu, 'kyan', 'Gruta', m: '${Nuvem.pastaPublica}z/amanhecer.jpg', codigo: 'GRUT2345', publico: false),
      ]
      ..comentarios = [
        {'id': 'c1', 'pai': null, 'texto': 'Ficou ótimo!', 'criado_em': DateTime.now().toIso8601String(), 'perfis': {'usuario': 'zed'}},
        {'id': 'c2', 'pai': 'c1', 'texto': 'Obrigado! Já estou a fazer a fase 2.', 'criado_em': DateTime.now().toIso8601String(), 'perfis': {'usuario': 'nia'}},
      ];
    s.rpc.addAll({'curtidas_dos_comentarios': {'c1': {'n': 12, 'eu': true, 'dono': true}, 'c2': {'n': 3, 'eu': false, 'dono': false}}, 'etiquetas_usadas': ['terror', 'plataforma', 'lanterna', 'pixelart']});
    Nuvem.i.entrarNoTeste(Servidor.eu, 'kyan');
    Posts.i.limpar();
  });

  Future<void> foto(WidgetTester t, String nome, Widget w, {int ms = 2400, Hora? hora, String? tocar}) async {
    for (final (sufixo, tam) in [('pc', const Size(1440, 900)), ('cel', const Size(390, 844))]) {
      t.view.physicalSize = tam;
      t.view.devicePixelRatio = 1;
      final chave = GlobalKey();
      // Antes de montar: pedido por uma tela, o fundo so avanca com `pump` e esperar por ele aqui nunca acabava.
      if (hora != null) await t.runAsync(() => Paisagem.preparar(w is Entrar && sufixo == 'cel' ? 844 * 0.36 : (w is Casca ? (sufixo == 'cel' ? 330 : 360) : tam.height), 1, hora));
      await t.pumpWidget(RepaintBoundary(key: chave, child: VeyraApp(key: UniqueKey(), inicio: w)));
      await t.runAsync(() async {
        await precacheImage(const AssetImage('assets/logo.png'), chave.currentContext!);
        await precacheImage(const AssetImage('assets/voo.png'), chave.currentContext!);
        for (final b in const ['dia', 'noite', 'amanhecer', 'entardecer']) {
          await precacheImage(AssetImage('assets/banners/$b.jpg'), chave.currentContext!);
        }
      });
      for (var i = 0; i < ms ~/ 100; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await t.pump(const Duration(milliseconds: 100));
      }
      if (tocar != null && sufixo == 'cel') {
        await t.tap([find.byTooltip(tocar), find.bySemanticsLabel(tocar), find.text(tocar)].firstWhere((f) => f.evaluate().isNotEmpty).first);
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      }
      await t.runAsync(() async {
        final img = await (chave.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$saida/${nome}_$sufixo.png').writeAsBytesSync(b!.buffer.asUint8List());
      });
      await t.pumpWidget(const SizedBox());
    }
    t.view.reset();
  }

  testWidgets('fotos', (t) async {
    for (final h in Hora.values) {
      await foto(t, 'abertura_${h.name}', Abertura(preparar: () async {}, hora: h), ms: 2400, hora: h);
    }
    await foto(t, 'entrar', const Entrar(), hora: Hora.agora());
    s.contas = {'google': true, 'discord': true, 'github': true};
    await foto(t, 'contas', const Entrar(), hora: Hora.agora());
    await foto(t, 'criar', const Entrar(criar: true), hora: Hora.agora());
    await foto(t, 'codigo', const Entrar(confirmar: 'kyan@exemplo.cv'), hora: Hora.agora());
    s.notificacoes = [
      for (final (i, (q, tipo, alvo)) in const [('nia', 'curtida', 'p6'), ('zed', 'curtida', 'p6'), ('zed', 'comentario', 'p3'), ('nia', 'seguir', null)].indexed)
        {'id': 'n$i', 'tipo': tipo, 'alvo_tipo': alvo == null ? null : 'post', 'alvo_id': alvo, 'lida': i > 2, 'criado_em': DateTime.now().subtract(Duration(hours: i * 7 + 1)).toIso8601String(), 'perfis': {'usuario': q, 'nome': null}},
    ];
    for (final (tema, nome) in [(Tema.claro, '_claro'), (Tema.escuro, '_escuro'), (Tema.noite, '')]) {
      Cores.tema = Prefs.i.tema = tema;
      await foto(t, 'inicio$nome', const Casca(), hora: Prefs.i.paisagem);
      await foto(t, 'comunidade$nome', const Casca(aba: 1));
      await foto(t, 'perfil$nome', const Casca(aba: Casca.perfil));
      await foto(t, 'config$nome', const Casca(aba: Casca.config));
      await foto(t, 'post$nome', PostTela(Post(s.posts.first)));
    }
    Jogos.i.continuar = [Jogo({...s.jogos[2], 'jogado_em': DateTime.now().subtract(const Duration(days: 1)).toIso8601String()}), Jogo(s.jogos[1])];
    await foto(t, 'jogos', const Casca(), hora: Prefs.i.paisagem);
    s.aoVivo = {
      '${s.jogos.first['id']}': {
        'jogando': 12,
        'rankings': [
          Servidor.ranking('Recorde', [(Servidor.nia, 'nia', 1840), (Servidor.zed, 'zed', 1615), ('l', 'luma', 1590), ('d', 'davi', 1204), ('b', 'bia_dev', 1180), ('g', 'gil', 900)], eu: (27, 612), limite: 5000),
          Servidor.ranking('Fase mais rápida', [(Servidor.zed, 'zed', 41.25)], maior: false),
        ],
        'doadores': Servidor.quemDoou([(Servidor.nia, 'nia', 150), (Servidor.zed, 'zed', 90), ('l', 'luma', 50)]),
      }
    };
    await foto(t, 'jogo', JogoTela(Jogo(s.jogos.first)));
    await foto(t, 'em_alta', const Casca(), tocar: 'Em alta');
    await foto(t, 'novo_post', const NovoPost());
    s.aoVivo['${s.jogos[2]['id']}'] = {'jogando': 3, 'rankings': const <Object>[], 'doadores': Servidor.quemDoou([(Servidor.zed, 'zed', 340), ('l', 'luma', 50)])};
    s.doadores = Servidor.quemDoou([(Servidor.nia, 'nia', 150), (Servidor.zed, 'zed', 90), ('l', 'luma', 50), ('d', 'davi', 20), (Servidor.eu, 'kyan', 10)]);
    s.carteira = {
      ...s.carteira,
      'movimentos': [
        for (final (i, (m, q, n, j, x)) in const [('recebeu', 45, 'nia', 'Guarda-Noturno', ''), ('doou', -20, 'nia', 'Trilha da montanha', ''), ('presente', 200, 'veyra', null, 'Evento da semana'), ('recebeu', 81, 'zed', null, '')].indexed)
          {'motivo': m, 'quanto': q, 'nome': n, 'avatar': null, 'jogo_titulo': j, 'texto': x, 'em': DateTime.now().subtract(Duration(hours: 2 + i * 21)).toIso8601String()},
      ],
    };
    if (Platform.environment['EDITOR_NUCLEO'] case final String nucleo) {
      Projetos.biblioteca = nucleo;
      await foto(t, 'novo_projeto', const NovoProjeto());
      final p = (await t.runAsync(() => Projetos.i.criar('Trilha', modelosDeProjeto.firstWhere((m) => m.id == 'plataforma'), vertical: false)))!;
      Prefs.i.forcarTema(Tema.escuro);
      final m = Mesa(p);
      Future<void> doEditor(String nome, {String? tocar, void Function(Mesa)? antes}) async {
        antes?.call(m);
        await foto(t, nome, EditorJogo(m), tocar: tocar);
      }

      await doEditor('ed_mapa', antes: (m) => m.tocar(const Offset(190, 380)));
      await doEditor('ed_ajustes', tocar: 'Ajustes do objeto');
      await doEditor('ed_juntar', tocar: 'Juntar');
      await doEditor('ed_cena', tocar: 'Cena', antes: (m) => m.verFundo = true);
      await doEditor('ed_objetos', tocar: 'Objetos', antes: (m) => m.verFundo = false);
      await doEditor('ed_borda', antes: (m) => m.escolher(null));
      await foto(t, 'ed_tela', EditorTela(m));
      await foto(t, 'ed_tela_botao', EditorTela(m, juntar: 'botao'));
      await foto(t, 'ed_varios', EditorJogo(m..trocarVarios({for (var i = 0; i < m.quadro.n && i < 3; i++) m.quadro.id(i)})));
      m.sairDosVarios();
      await foto(t, 'ed_sons_jogo', EditorJogo(m), tocar: 'Cena');
      final jogador = m.quadro.id(m.nomes.indexOf('jogador'));
      final r = Roteiro(m, jogador);
      r
        ..outro('tocar')
        ..mudar(() {
          Bloco b(String t, [Map<String, dynamic> c = const {}, List<Bloco>? k]) => {...novoBloco(t), ...c, if (k != null) 'corpo': <dynamic>[...k]};
          const pontos = {'v': 'var', 'onde': 'jogo', 'n': 'pontos'};
          r.atual!['quem'] = 'moeda';
          (r.atual!['corpo'] as List).addAll([
            b('var_somar', {'n': {...pontos}, 'v': 1}),
            b('particulas', {'n': 'brilho'}),
            b('se', {'c': {'v': 'cmp', 'op': '==', 'a': {...pontos}, 'b': 10}}, [b('tremer'), b('cena', {'n': 'principal'})])..['senao'] = <dynamic>[b('mudar', {'a': 'tamanho', 'v': {'v': 'sorteio', 'a': 1, 'b': 2}})],
            b('destruir', {'o': {'o': 'outro'}}),
            b('musica'),
          ]);
        });
      await foto(t, 'ed_blocos', EditorBlocos(r));
      r.mudar(() => r.raizes.add(novoSolto([novoBloco('esperar'), novoBloco('tremer')], const Offset(0, 700))));
      await foto(t, 'ed_mesa', EditorBlocos(r), tocar: 'Ver tudo');
      await foto(t, 'ed_sons', OpcoesDoEditor(m, r: r));
      await foto(t, 'ed_blocos_valor', EditorBlocos(r), tocar: 'Procurar um bloco');
      await foto(t, 'ed_momentos', EditorBlocos(r), tocar: 'Momentos');
      await foto(t, 'ed_opcoes', OpcoesDoEditor(m, r: r));
      await foto(t, 'ed_aparencia', const AparenciaDosBlocos());
      for (final (f, c) in const [('moderno', 'vivo'), ('fino', 'veyra'), ('padrao', 'sol'), ('moderno', 'doce')]) {
        Prefs.i
          ..formatoBlocos = f
          ..coresBlocos = c;
        await foto(t, 'ed_tema_${f}_$c', EditorBlocos(r));
      }
      Prefs.i
        ..formatoBlocos = 'padrao'
        ..coresBlocos = 'veyra';
      r.dispose();
      await t.runAsync(() async {
        await m.criarCena('caverna');
        m.porCorDoFundo([22, 33, 63]);
        m.juntar('chao', const Offset(300, 420));
        m.juntar('inimigo', const Offset(300, 380));
        await m.criarCena('fim');
        await m.abrirCena('principal');
      });
      await foto(t, 'ed_cenas', GerenteCenas(m));
      await t.runAsync(m.fotografar);
      m.dispose();
      Prefs.i.forcarTema(null);
      await foto(t, 'criar_projetos', const Casca(aba: Casca.criar));
      Projetos.biblioteca = null;
      Projetos.i.lista = [];
    }
    s.porLer = 2;
    s.oficial = false;
    s.nivel = 3;
    s.conversas = [
      for (final (id, u, x, h, n, minha, on) in const [(Servidor.nia, 'nia', 'Consegui passar da fase 3!', 0, 2, false, true), (Servidor.zed, 'zed', 'já corrigi, atualiza aí', 1, 0, true, true), ('l', 'luma', '', 26, 0, false, false), ('d', 'davi', null, 0, 0, false, false)])
        {'id': id, 'usuario': u, 'avatar': null, 'texto': x, 'jogo': x == '', 'em': x == null ? null : DateTime.now().subtract(Duration(hours: h, minutes: 2)).toIso8601String(), 'minha': minha, 'na_app': on, 'novas': n, if (u == 'zed') 'jogando': {'id': 'bbbbbbbb-0000-0000-0000-000000000002', 'titulo': 'Trilha da montanha'}},
    ];
    s.abertas = {
      'd': {'mensagens': const <Object>[], 'amigos': true, 'sao_amigos': true, 'na_app': true, 'vista': null},
      Servidor.nia: {
        'cargo': 'adm', 'sao_amigos': true,
        'mensagens': [
          Servidor.msg('a', 'Oi! Já saiu a versão nova?', min: 60),
          Servidor.msg('b', '', minha: true, min: 58, jogo: {'codigo': 'GRD2345A', 'titulo': 'Guarda-Noturno', 'capa': '${Nuvem.pastaPublica}z/noite.jpg', 'autor': 'kyan'}),
          Servidor.msg('c', 'Saiu agora, tem um lobo novo na fase 3', minha: true, min: 57),
          Servidor.msg('d', 'Que medo kkk', min: 50),
          Servidor.msg('e', 'Consegui passar da fase 3!', min: 2),
        ],
        'amigos': true, 'na_app': true, 'silenciada': false, 'vista': DateTime.now().toUtc().toIso8601String(),
      }
    };
    s.denuncias = [
      {'id': 'd1', 'alvo_tipo': 'comentario', 'motivo': 'odio', 'texto': '', 'copia': {'texto': 'Esse jogo é lixo e você também.'}, 'estado': 'aberta', 'criado_em': DateTime.now().subtract(const Duration(minutes: 20)).toIso8601String(), 'dono_nome': 'bruno_x', 'antes': 1},
      {'id': 'd2', 'alvo_tipo': 'conversa', 'motivo': 'golpe', 'texto': 'Pediu a minha senha', 'copia': {'mensagens': [{'dono': true, 'texto': 'Me passa a tua senha que eu te dou 5000 plumas'}, {'dono': false, 'texto': 'Não'}]}, 'estado': 'aberta', 'criado_em': DateTime.now().subtract(const Duration(hours: 1)).toIso8601String(), 'dono_nome': 'zed', 'antes': 0},
    ];
    final agora = DateTime.now();
    s
      ..avisos = [{'id': 'v', 'titulo': 'Quer testar a 0.11 antes de todos?', 'texto': 'São uns 10 minutos: criar um jogo, publicar e contar o que achou.', 'botoes': [{'t': 'Quero testar', 'a': 'criar'}, {'t': 'Agora não', 'a': 'fechar'}], 'em': agora.toIso8601String()}]
      ..recados = [{'id': 'r', 'tipo': 'removido', 'sobre': 'conversa', 'motivo': 'golpe', 'texto': '', 'trecho': 'Clica aqui e ganha 5 000 plumas grátis', 'em': agora.subtract(const Duration(hours: 3)).toIso8601String()}]
      ..registro = [
        {'id': 3, 'por': 'nia', 'acao': 'remover', 'sobre': 'bruno_x', 'detalhe': 'comentario odio', 'em': agora.subtract(const Duration(minutes: 20)).toIso8601String()},
        {'id': 2, 'por': 'kyan', 'acao': 'deu_cargo', 'sobre': 'luma', 'detalhe': 'testador', 'em': agora.subtract(const Duration(hours: 2)).toIso8601String()},
        {'id': 1, 'por': 'nia', 'acao': 'suspender', 'sobre': 'zed', 'detalhe': '7 golpe', 'em': agora.subtract(const Duration(days: 1)).toIso8601String()},
      ]
      ..gente = [{'id': Servidor.zed, 'usuario': 'zed', 'numero': 30918264, 'criado_em': '2026-11-02T10:00:00Z', 'cargos': ['testador'], 'nivel': 0, 'exato': true, 'avisos': 1, 'suspensoes': 0}]
      ..mandados = [{'id': 'v', 'titulo': 'Quer testar a 0.11 antes de todos?', 'grupo': 'testador', 'em': agora.toIso8601String(), 'por': 'kyan', 'vistos': 9, 'respostas': {'Quero testar': 6, 'Agora não': 3}}];
    Nuvem.i
      ..nivel = 3
      ..plumas.value = 2074
      ..naoLidas.value = 3
      ..mensagens.value = 2
      ..avisosNovos.value = 1
      ..moderador.value = 2;
    final itens = [for (final x in s.loja) Item(x)];
    await foto(t, 'ninho_packs', const Ninho());
    await foto(t, 'ninho_molduras', const Ninho(), tocar: 'Molduras');
    await foto(t, 'ninho_temas', const Ninho(), tocar: 'Temas');
    await foto(t, 'ninho_efeitos', const Ninho(), tocar: 'Efeitos');
    await foto(t, 'ninho_nomes', const Ninho(), tocar: 'Nomes');
    await foto(t, 'ninho_letras', const Ninho(), tocar: 'Letras');
    await foto(t, 'ninho_item', ItemTela(itens[7], outros: itens, uso: Visual.nenhum));
    await foto(t, 'ninho_pagar', ItemTela(itens[7], outros: itens, uso: Visual.nenhum), tocar: 'Comprar por ${pontosBonitos(itens[7].preco)}');
    await foto(t, 'ninho_efeito', ItemTela(itens.firstWhere((x) => x.id == 'e_aurora'), outros: itens, uso: const Visual(moldura: 'm_plumas')));
    await foto(t, 'privacidade_cargos', const Config(parte: 2));
    await foto(t, 'simbolos', const PerfilTela('nia'), tocar: 'Símbolos de nia');
    await foto(t, 'cuidar_ninho', const CuidarNinho());
    await foto(t, 'criar_efeito', CriarItem('efeito', itens: itens));
    await foto(t, 'criar_moldura', CriarItem('moldura', itens: itens));
    for (final (n, v) in const [('plumas', {'moldura': 'm_plumas', 'tema': 't_floresta', 'efeito': 'e_plumas'}), ('noite', {'moldura': 'm_lua', 'tema': 't_galaxia', 'efeito': 'e_estrelas'}), ('asas', {'moldura': 'm_cristais', 'tema': 't_oceano', 'efeito': 'e_asas'}), ('chamas', {'moldura': 'm_outono', 'efeito': 'e_chamas', 'nome': 'n_fogo', 'fonte': 'f_terror'}), ('aurora', {'moldura': 'm_vagalumes', 'efeito': 'e_aurora', 'nome': 'n_gelo', 'fonte': 'f_pincel'}), ('mar', {'moldura': 'm_cometa', 'efeito': 'e_bolhas'}), ('fogos', {'moldura': 'm_blocos', 'tema': 't_poente', 'efeito': 'e_fogos'})]) {
      s.visuais = {'nia': v};
      await foto(t, 'visual_$n', PerfilTela('nia', key: UniqueKey()), ms: 2900);
    }
    Cores.tema = Prefs.i.tema = Tema.claro;
    await foto(t, 'visual_claro', PerfilTela('nia', key: UniqueKey()));
    Cores.tema = Prefs.i.tema = Tema.noite;
    Visuais.i.limpar();
    s.verificados = {'nia'};
    s.visuais = {'nia': {'moldura': 'm_plumas'}, 'zed': {'moldura': 'm_lua', 'nome': 'n_arcoiris', 'fonte': 'f_quadrinhos'}, 'luma': {'moldura': 'm_cristais', 'nome': 'n_ouro', 'fonte': 'f_pixel'}, 'davi': {'moldura': 'm_asas'}, 'kyan': {'moldura': 'm_cometa'}};
    await foto(t, 'menu_equipe', const _Folha());
    await foto(t, 'painel', const PainelEquipe());
    await foto(t, 'pessoa', const PessoasTela(texto: 'zed'));
    await foto(t, 'pessoa_suspender', const PessoasTela(texto: 'zed'), tocar: 'Suspender');
    await foto(t, 'cargos', const CargosTela());
    await foto(t, 'cargos_folha', _Abre(explicarCargos, const PerfilTela('nia')));
    await foto(t, 'avisos_mandados', const AvisosMandados());
    await foto(t, 'novo_aviso', const NovoAviso());
    await foto(t, 'recados', const RecadosTela());
    await foto(t, 'amigos', const ConversaTela('d', 'davi'));
    await foto(t, 'inicio_amigos', const Casca(), hora: Prefs.i.paisagem);
    s.avisos.first['visto'] = true;
    Nuvem.i.avisosNovos.value = 0;
    await foto(t, 'inicio_fila', const Casca(), hora: Prefs.i.paisagem);
    for (var i = 0; i < 3; i++) {
      await foto(t, 'bemvindo$i', BemVindo(passo: i), hora: Hora.noite);
    }
    await foto(t, 'conversas', const Casca(aba: Casca.conversas));
    await foto(t, 'conversa', const ConversaTela(Servidor.nia, 'nia'));
    await foto(t, 'conversa_opcoes', const ConversaTela(Servidor.nia, 'nia'), tocar: 'Mais opções');
    await foto(t, 'moderar', const Moderacao());
    await foto(t, 'sobre', const PerfilTela('nia'), tocar: 'Sobre');
    await foto(t, 'destaques', EscolherDestaques('${s.jogos.first['id']}', [Jogo(s.jogos[1]), Jogo(s.jogos[2])]));
    Nuvem.i.contas = [for (final (id, u) in const [(Servidor.eu, 'kyan'), ('v', 'veyra'), ('k', 'kyan2')]) ContaGuardada({'id': id, 'u': u, 't': 'x', 'r': 'y', 'e': DateTime.now().add(const Duration(hours: 1)).toIso8601String()})];
    await foto(t, 'contas_trocar', _Abre(trocarDeConta, const Casca(aba: Casca.perfil)));
    Nuvem.i.contas = [];
    await foto(t, 'jogo_doar', JogoTela(Jogo(s.jogos[2])), tocar: 'Doar a este jogo');
    await foto(t, 'carteira', const CarteiraTela());
    await foto(t, 'agradecimento', const AgradecimentoTela(Agradecimento('Valeu! Já compro ração para os lobos.', 'roxo', 'estrelas')));
    for (final (n, f) in <(String, void Function(BuildContext))>[
      ('obrigado', (c) => agradecer(c, const Agradecimento('Valeu! Já compro ração para os lobos.', 'roxo', 'estrelas'), usuario: 'nia', pessoaId: 'x', quanto: 50)),
      ('obrigado_ouro', (c) => agradecer(c, const Agradecimento('', 'ouro', 'plumas'), usuario: 'nia', pessoaId: 'x', quanto: 100)),
      ('quem_doou', (c) => quemDoou(c, jogo: 'x', doar_: () {})),
      ('doar', (c) => doar(c, jogo: Jogo(s.jogos[2]), pessoaId: Servidor.nia, usuario: 'nia')),
    ]) {
      await foto(t, n, _Abre(f, JogoTela(Jogo(s.jogos[2]))), ms: 1500);
    }
    Nuvem.i.chegou.value = {'tipo': 'doacao', 'alvo_tipo': 'jogo', 'quanto': 50, 'perfis': {'usuario': 'nia'}};
    await foto(t, 'faixa', _Abre((_) {
      final v = Nuvem.i.chegou.value!;
      Nuvem.i.chegou.value = Map.of(v);
    }, const Casca()));
    Nuvem.i.chegou.value = {'tipo': 'mensagem', 'de': Servidor.nia, 'texto': 'Consegui passar da fase 3!', 'perfis': {'usuario': 'nia'}};
    await foto(t, 'faixa_msg', _Abre((_) => Nuvem.i.chegou.value = Map.of(Nuvem.i.chegou.value!), const Casca()));
    Nuvem.i.chegou.value = null;
    s.oficial = false;
    await foto(t, 'cuidar_rankings', CuidarRankings(Jogo(s.jogos.first)));
    final todos = s.jogos;
    s.jogos = [todos.first];
    Jogos.i.limpar();
    await foto(t, 'um_jogo', const Casca(), hora: Prefs.i.paisagem);
    s.jogos = todos;
    Jogos.i.limpar();
    await foto(t, 'carregar', CarregarJogo(nome: 'Guarda-Noturno', capa: CapaPost(Jogo(todos.first), largura: 900), megas: '4,2 MB', obter: (a) async {
      a(0.62);
      return Completer<File>().future;
    }, abrir: (_, __) async {}));
    await foto(t, 'jogo_opcoes', JogoTela(Jogo(s.jogos[2])), tocar: 'Mais opções');
    await foto(t, 'modelos', const ListaJogos(modelos: true));
    Motor.conferirNoTeste = (_) async => Conferido({'ok': true, 'orientacao': 'horizontal', 'imagem_pesada': {'arquivo': 'assets/fundo.png', 'largura': 4096, 'altura': 2048}});
    final pac = {'cena.json': utf8.encode('{}'), 'assets/a.png': Uint8List(4400000)};
    await t.runAsync(() => Rascunho.guardar(nome: 'Guarda-Noturno', descricao: 'Você cuida do parque à noite. Junte as moedas com a lanterna.', publico: true, modelo: false, arquivo: ArquivoJogo('guarda-noturno.zip', fazerPacote(pac), pac), capa: File('assets/banners/noite.jpg')));
    final rasc = await t.runAsync(Rascunho.ler);
    await foto(t, 'meus_jogos', const MeusJogos());
    await foto(t, 'publicar', Publicar(rascunho: rasc));
    await foto(t, 'conferir', Publicar(rascunho: rasc), tocar: 'Continuar');
    await foto(t, 'ajuda', const Config(parte: 4));
    await foto(t, 'imagem', PostTela(Post(s.posts[3])));
    await foto(t, 'videos', const Videos());
    await foto(t, 'avisos', const Casca(aba: Casca.avisos));
    await foto(t, 'novo', const NovoPost());
    await foto(t, 'editar', EditarPerfil(const {'usuario': 'kyan', 'nome': 'Kyan', 'bio': 'Faço jogos de aventura.', 'banner': 'noite', 'avatar': null, 'numero': 48172093, 'redes': {'youtube': 'kyan', 'tiktok': 'kyan.dev'}}, destaque: Jogo(s.jogos.first), favoritos: [Jogo(s.jogos[1])]));
    await foto(t, 'editar_capa', EditarPerfil(const {'usuario': 'kyan', 'banner': 'noite'}), tocar: 'Capa');
    s.agora = {'${s.jogos.first['id']}': 12};
    Prefs.i.buscas = ['lobo', '@nia', 'plataforma'];
    await foto(t, 'busca_antes', const Busca());
    Prefs.i.buscas = [];
    await foto(t, 'busca', const Busca());
    await foto(t, 'regras', const Regras(aceitar: true));
    await foto(t, 'dados', const SeusDados());
    await foto(t, 'outro', const PerfilTela('nia'));
    await foto(t, 'ajustes', const _Folha());
    await foto(t, 'config_tela', const Config());
    await foto(t, 'nome', const EscolherNome());
    Documento monstro() {
      final d = Documento('Monstrinho', 24, 24, tipo: 'Personagens');
      void f(int a, int b, int c, int e, int cor, {bool elipse = false}) {
        d.comecar();
        d.forma(a, b, c, e, cor, elipse: elipse, cheia: true);
        d.acabar();
      }

      f(2, 5, 21, 22, 0xFF5B2C83, elipse: true);
      f(3, 6, 20, 21, 0xFF8E4EC6, elipse: true);
      d.novaCamada();
      d.mudarCamada(1, nome: 'Brilho');
      f(5, 8, 11, 14, 0xFFB57BEA, elipse: true);
      d.novaCamada();
      d.mudarCamada(2, nome: 'Rosto');
      f(8, 11, 8, 14, 0xFF1B1230);
      f(15, 11, 15, 14, 0xFF1B1230);
      f(10, 17, 13, 17, 0xFF1B1230);
      return d;
    }

    await t.runAsync(() async {
      for (final (i, tipo) in const ['Personagens', 'Objetos', 'Fundos'].indexed) {
        await Desenhos.i.guardar('m$i', monstro()
          ..nome = const ['Monstrinho', 'Monstrinho 2', 'Fundo roxo'][i]
          ..tipo = tipo);
      }
    });
    await foto(t, 'criar_casa', const Casca(aba: Casca.criar));
    await foto(t, 'novo_desenho', const NovoDesenho());
    await foto(t, 'desenho', EditorDesenho(monstro(), 'm0'));
    await foto(t, 'cores', EditorDesenho(monstro(), 'm0'), tocar: 'Escolher outra cor');
    final liso = Documento('Paisagem', 1280, 720, tipo: 'Fundos', suave: true, imagem: await t.runAsync(() async => pixelsDe(await File('assets/banners/entardecer.jpg').readAsBytes(), 1280, 720)));
    await foto(t, 'desenho_normal', EditorDesenho(liso, 'n0'));
    Cores.tema = Prefs.i.tema = Tema.claro;
    await foto(t, 'desenho_claro', EditorDesenho(monstro(), 'm0'));
    Cores.tema = Prefs.i.tema = Tema.noite;
    for (final lg in ['en', 'es']) {
      Prefs.i.lingua = lg;
      porLingua(lg, lg);
      await foto(t, 'inicio_$lg', const Casca(), hora: Prefs.i.paisagem);
      await foto(t, 'jogo_$lg', JogoTela(Jogo(s.jogos.first)));
      await foto(t, 'publicar_$lg', Publicar(rascunho: rasc));
      await foto(t, 'menu_$lg', const _Folha());
      await foto(t, 'config_$lg', const Config());
      await foto(t, 'perfil_$lg', const Casca(aba: Casca.perfil));
    }
    Prefs.i.lingua = 'pt';
    porLingua('pt', 'pt');
    s.posts = [];
    s.jogos = [];
    Jogos.i.limpar();
    await foto(t, 'vazio', const Casca());
    Nuvem.i.entrarNoTeste('', 'x');
  });
}

/// Uma tela que abre outra coisa por cima de si.
class _Abre extends StatefulWidget {
  const _Abre(this.f, this.fundo);
  final void Function(BuildContext) f;
  final Widget fundo;

  @override
  State<_Abre> createState() => _AbreState();
}

class _AbreState extends State<_Abre> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.f(context));
  }

  @override
  Widget build(BuildContext context) => widget.fundo;
}

/// A folha de configuracoes ja aberta por cima do perfil.
class _Folha extends StatefulWidget {
  const _Folha();

  @override
  State<_Folha> createState() => _FolhaState();
}

class _FolhaState extends State<_Folha> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => abrirMenu(context));
  }

  @override
  Widget build(BuildContext context) => const Casca(aba: Casca.perfil);
}
