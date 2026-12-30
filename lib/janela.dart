import 'dart:ffi' hide Size;
import 'dart:io';

import 'package:ffi/ffi.dart';

/// A janela da app no Windows, para o jogo ser desenhado dentro dela. Fora do Windows nao ha nada disto.
class JanelaApp {
  static final _user32 = DynamicLibrary.open('user32.dll');
  static final _achar = _user32.lookupFunction<IntPtr Function(IntPtr, IntPtr, Pointer<Utf16>, Pointer<Utf16>), int Function(int, int, Pointer<Utf16>, Pointer<Utf16>)>('FindWindowExW');
  static final _dono = _user32.lookupFunction<Uint32 Function(IntPtr, Pointer<Uint32>), int Function(int, Pointer<Uint32>)>('GetWindowThreadProcessId');
  static final _mandar = _user32.lookupFunction<Int32 Function(IntPtr, Uint32, IntPtr, IntPtr), int Function(int, int, int, int)>('PostMessageW');

  /// O numero (HWND) da janela desta app, ou null se nao se achar: o jogo abre entao numa janela sua.
  static int? achar() {
    if (!Platform.isWindows) return null;
    final classe = 'FLUTTER_RUNNER_WIN32_WINDOW'.toNativeUtf16(), quem = malloc<Uint32>();
    try {
      var j = 0;
      // Pode haver outra app em Flutter aberta: so serve a que e deste processo.
      while ((j = _achar(0, j, classe, nullptr)) != 0) {
        _dono(j, quem);
        if (quem.value == pid) return j;
      }
      return null;
    } finally {
      malloc.free(classe);
      malloc.free(quem);
    }
  }

  static final _vizinha = _user32.lookupFunction<IntPtr Function(IntPtr, Uint32), int Function(int, int)>('GetWindow');
  static final _mostrar = _user32.lookupFunction<Int32 Function(IntPtr, Int32), int Function(int, int)>('ShowWindow');

  /// Devolve o teclado a app depois de o jogo fechar: WM_ACTIVATE, como se a pessoa tivesse voltado a janela.
  /// O jogo esconde a tela da app enquanto esta a frente; se ele falhar, e aqui que ela volta.
  static void retomar(int janela) {
    for (var f = _vizinha(janela, 5); f != 0; f = _vizinha(f, 2)) {
      _mostrar(f, 5);
    }
    _mandar(janela, 0x0006, 1, 0);
  }
}
