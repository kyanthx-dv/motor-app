package com.kyanthx.veyra

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        /** A janela do sistema para enviar um texto a alguem. */
        fun convite(texto: String): Intent =
            Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, texto), null)
    }

    override fun configureFlutterEngine(motor: FlutterEngine) {
        super.configureFlutterEngine(motor)
        MethodChannel(motor.dartExecutor.binaryMessenger, "veyra/jogo").setMethodCallHandler { pedido, resposta ->
            when (pedido.method) {
                "abrir" -> {
                    val i = Intent(this, JogoActivity::class.java)
                    for (n in listOf("arquivo", "nome", "id", "saves", "convite", "lingua", "canal")) i.putExtra(n, pedido.argument<String>(n))
                    i.putExtra("vertical", pedido.argument<Boolean>("vertical") ?: false)
                    startActivity(i)
                    resposta.success(null)
                }
                "compartilhar" -> {
                    startActivity(convite(pedido.arguments as String))
                    resposta.success(null)
                }
                else -> resposta.notImplemented()
            }
        }
    }
}
