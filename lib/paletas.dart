import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'registro.dart';

/// As paletas do editor de imagens. Cada uma tem 8 cores em 5 tons, do escuro ao claro:
/// a sombra puxa para o azul e a luz para o amarelo, como na pintura.
const paletas = <String, List<int>>{
  'Veyra': [
    0xFF101215, 0xFF530E2E, 0xFF51161D, 0xFF4E1D02, 0xFF003C2B, 0xFF003837, 0xFF102C59, 0xFF322059, //
    0xFF404247, 0xFF962644, 0xFF8F3625, 0xFF814600, 0xFF006B3C, 0xFF006859, 0xFF24559A, 0xFF604199, //
    0xFF777A82, 0xFFDE444C, 0xFFCD5E11, 0xFFAC7900, 0xFF2B9C3A, 0xFF009B74, 0xFF3683E0, 0xFF9563DD, //
    0xFFB4B7BD, 0xFFFF8C79, 0xFFF09C64, 0xFFD3AD54, 0xFF85C774, 0xFF77C79C, 0xFF5ABEF7, 0xFFD795EC, //
    0xFFF6F8FD, 0xFFFFCDB1, 0xFFFFD7AA, 0xFFFCE2A5, 0xFFCCF3B3, 0xFFC3F3CD, 0xFF9FF3FF, 0xFFFFCCFE, //
  ],
  'Natureza': [
    0xFF1B150E, 0xFF3C201F, 0xFF491E25, 0xFF492204, 0xFF003920, 0xFF002E25, 0xFF06343E, 0xFF0E304A, //
    0xFF4E4438, 0xFF6C4235, 0xFF83403B, 0xFF774C00, 0xFF2E652A, 0xFF005B3E, 0xFF19616B, 0xFF205C81, //
    0xFF857A68, 0xFF9C6A48, 0xFFBF6849, 0xFF9C8100, 0xFF709120, 0xFF398B50, 0xFF2F9398, 0xFF318DBB, //
    0xFFBEB5A6, 0xFFC19A7C, 0xFFE4A080, 0xFFC7B265, 0xFFA8BE6D, 0xFF82B680, 0xFF7DC1BB, 0xFF70C0D7, //
    0xFFFBF4E9, 0xFFE6CCB4, 0xFFFFD9BC, 0xFFF3E5AF, 0xFFDFECB2, 0xFFC3E2B8, 0xFFC3F0E3, 0xFFB5F1F6, //
  ],
  'Pele e cabelo': [
    0xFF2B1A1A, 0xFF513434, 0xFF795A58, 0xFF9F8582, 0xFF0F0205, 0xFF491E23, 0xFF724A3A, 0xFF401023, //
    0xFF492F29, 0xFF734B40, 0xFF9C7264, 0xFFBE9B8D, 0xFF2B0F12, 0xFF733329, 0xFF9B6A40, 0xFF6A1D2D, //
    0xFF664837, 0xFF956548, 0xFFBD8C6B, 0xFFDAB496, 0xFF4A241E, 0xFF9C4C23, 0xFFBD9242, 0xFF972E2D, //
    0xFF7C6555, 0xFFA9856B, 0xFFD1AC90, 0xFFECCFB6, 0xFF5F4037, 0xFFB17450, 0xFFDABA7E, 0xFFAA5A4A, //
    0xFF938376, 0xFFBEA691, 0xFFE5CCB6, 0xFFFEEBD8, 0xFF745E54, 0xFFC59A7C, 0xFFF8E2B7, 0xFFBB836D, //
  ],
  'Neon': [
    0xFF05040F, 0xFF6C063B, 0xFF5B0A60, 0xFF3D186E, 0xFF0F3375, 0xFF005964, 0xFF00603D, 0xFF4B620B, //
    0xFF323248, 0xFFAC0358, 0xFF930D95, 0xFF672CAF, 0xFF1953B8, 0xFF008490, 0xFF008E4D, 0xFF778700, //
    0xFF6A698A, 0xFFF10070, 0xFFD00ACA, 0xFF9540F4, 0xFF2076FF, 0xFF00B2BD, 0xFF00BD56, 0xFFADAB00, //
    0xFFA8A9C4, 0xFFFF6F93, 0xFFF46BDA, 0xFFC17BFE, 0xFF4EABFF, 0xFF50D8D8, 0xFF58E089, 0xFFD3D34B, //
    0xFFECECFF, 0xFFFFB0BE, 0xFFFFA9EE, 0xFFEBAFFF, 0xFF8BD9FF, 0xFFA9FEF8, 0xFFB0FFC0, 0xFFFBFCA3, //
  ],
};

/// As cores da pessoa: as ultimas que usou e as que guardou. Servem em todos os desenhos.
class MinhasCores {
  MinhasCores._();
  static final i = MinhasCores._();
  static const aba = 'Minhas', maximo = 40;

  List<int> recentes = [], guardadas = [];
  String paleta = paletas.keys.first;
  bool _leu = false;

  List<int> get cores => paleta == aba ? guardadas : paletas[paleta]!;

  Future<File> _arq() async => File('${(await getApplicationSupportDirectory()).path}/cores.json');

  Future<void> ler() async {
    if (_leu) return;
    _leu = true;
    try {
      final f = await _arq();
      if (!f.existsSync()) return;
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      List<int> l(Object? x) => [if (x is List) for (final v in x) if (v is int) v | 0xFF000000];
      recentes = l(j['recentes']).take(8).toList();
      guardadas = l(j['guardadas']).take(maximo).toList();
      if (j['paleta'] == aba || paletas.containsKey(j['paleta'])) paleta = j['paleta'] as String;
    } catch (e) {
      Registro.erro('Cores guardadas não abriram: $e');
    }
  }

  Future<void> guardar() async {
    try {
      await (await _arq()).writeAsString(jsonEncode({'recentes': recentes, 'guardadas': guardadas, 'paleta': paleta}));
    } catch (e) {
      Registro.erro('Cores não guardadas: $e');
    }
  }

  void usou(int c) {
    if (recentes.isNotEmpty && recentes.first == c) return;
    recentes
      ..remove(c)
      ..insert(0, c);
    if (recentes.length > 8) recentes.removeLast();
    guardar();
  }

  /// Guarda a cor, ou tira-a se ja la estava. false = ja ha [maximo].
  bool alternar(int c) {
    if (!guardadas.remove(c)) {
      if (guardadas.length >= maximo) return false;
      guardadas.add(c);
    }
    guardar();
    return true;
  }
}
