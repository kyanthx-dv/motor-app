package com.kyanthx.veyra

import android.content.Intent
import android.graphics.Bitmap
import android.media.AudioAttributes
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.media.SoundPool
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        /** A janela do sistema para enviar um texto a alguem. */
        fun convite(texto: String): Intent =
            Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, texto), null)
    }

    /** Os sons curtos do editor. Seguem o volume do sistema: com o celular em silencio, calam-se. */
    private var sons: SoundPool? = null
    private val prontos = HashMap<String, Int>()

    /** O som do jogo que se esta a ouvir no editor. */
    private var ouvindo: MediaPlayer? = null

    private fun calar() {
        ouvindo?.release()
        ouvindo = null
    }

    private fun ouvir(caminho: String) {
        calar()
        val p = MediaPlayer()
        ouvindo = p
        p.setDataSource(caminho)
        p.setOnCompletionListener { if (ouvindo === it) calar() }
        p.prepare()
        p.start()
    }

    private fun carregar(nomes: List<String>) {
        if (sons != null) return
        val a = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
        val p = SoundPool.Builder().setMaxStreams(4).setAudioAttributes(a).build()
        sons = p
        for (n in nomes) {
            assets.openFd(FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/sons/$n.wav")).use { prontos[n] = p.load(it, 1) }
        }
    }

    /** Tira uma imagem do comeco de um video e guarda-a em [para]. So baixa a parte de que precisa. */
    private fun quadro(url: String, para: String, resposta: MethodChannel.Result) {
        Thread {
            var erro: String? = null
            val v = MediaMetadataRetriever()
            try {
                v.setDataSource(url, HashMap())
                val q = v.getFrameAtTime(500_000, MediaMetadataRetriever.OPTION_CLOSEST_SYNC) ?: throw Exception("sem imagem")
                val k = minOf(1f, 640f / maxOf(q.width, q.height))
                val b = Bitmap.createScaledBitmap(q, maxOf(1, (q.width * k).toInt()), maxOf(1, (q.height * k).toInt()), true)
                val t = File("$para.tmp")
                t.outputStream().use { b.compress(Bitmap.CompressFormat.JPEG, 82, it) }
                if (!t.renameTo(File(para))) throw Exception("nao guardou")
            } catch (e: Throwable) {
                erro = e.message ?: "falhou"
            } finally {
                try { v.release() } catch (_: Exception) {}
            }
            runOnUiThread { if (erro == null) resposta.success(null) else resposta.error("quadro", erro, null) }
        }.start()
    }

    override fun onDestroy() {
        calar()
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
                "quadro" -> quadro(pedido.argument<String>("url")!!, pedido.argument<String>("para")!!, resposta)
                else -> resposta.notImplemented()
            }
        }
        MethodChannel(motor.dartExecutor.binaryMessenger, "veyra/som").setMethodCallHandler { pedido, resposta ->
            try {
                when (pedido.method) {
                    "carregar" -> carregar(pedido.arguments as List<String>)
                    "ouvir" -> ouvir(pedido.arguments as String)
                    "calar" -> calar()
                    "tocar" -> {
                        val v = (pedido.argument<Double>("volume") ?: 1.0).toFloat()
                        prontos[pedido.argument<String>("nome")]?.let { sons?.play(it, v, v, 1, 0, 1f) }
                    }
                }
                resposta.success(null)
            } catch (e: Exception) {
                resposta.error("som", e.message, null)
            }
        }
    }
}
