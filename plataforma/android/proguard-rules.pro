# O SDL chama estas classes pelo nome, a partir do codigo nativo: sem isto o APK de entrega fecha ao abrir um jogo.
-keep class org.libsdl.app.** { *; }
-keep class com.kyanthx.veyra.JogoActivity { *; }
