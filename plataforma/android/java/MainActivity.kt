package com.kyanthx.veyra

import android.content.Intent
import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        /** A janela do sistema para enviar um texto a alguem. */
        fun convite(texto: String): Intent =
            Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, texto), null)
    }

    /** Os sons curtos do editor. Seguem o volume do sistema: com o celular em silencio, calam-se. */
    private var sons: SoundPool? = null
    private val prontos = HashMap<String, Int>()

    private fun carregar(nomes: List<String>) {
        if (sons != null) return
        val a = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
        val p = SoundPool.Builder().setMaxStreams(4).setAudioAttributes(a).build()
        sons = p
        for (n in nomes) {
            assets.openFd(FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/sons/$n.wav")).use { prontos[n] = p.load(it, 1) }
        }
    }

    override fun onDestroy() {
        sons?.release()
        sons = null
        super.onDestroy()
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
        MethodChannel(motor.dartExecutor.binaryMessenger, "veyra/som").setMethodCallHandler { pedido, resposta ->
            try {
                when (pedido.method) {
                    "carregar" -> carregar(pedido.arguments as List<String>)
                    "tocar" -> prontos[pedido.arguments as String]?.let { sons?.play(it, 1f, 1f, 1, 0, 1f) }
                }
                resposta.success(null)
            } catch (e: Exception) {
                resposta.error("som", e.message, null)
            }
        }
    }
}
