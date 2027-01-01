import 'dart:io';

import '../lib/pacote.dart';

/// Faz um `.motor` de uma pasta ou de um .zip: `dart run ferramentas/empacotar.dart PASTA SAIDA.motor`.
void main(List<String> a) => File(a[1]).writeAsBytesSync(lerJogo(a[0]).bytes);
