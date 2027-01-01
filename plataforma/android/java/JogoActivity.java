package com.kyanthx.veyra;

import android.content.ComponentName;
import android.content.Intent;
import android.content.ServiceConnection;
import android.content.pm.ActivityInfo;
import android.os.Build;
import android.os.Bundle;
import android.os.IBinder;
import android.view.View;
import android.view.WindowManager;
import org.libsdl.app.SDLActivity;

/**
 * Um jogo aberto pela Veyra. Corre num processo a parte (`:jogo`, no manifesto): se o jogo falhar, a app continua.
 * Nao e exportada: so a propria Veyra a abre, com arquivos que ela mesma baixou e conferiu.
 */
public class JogoActivity extends SDLActivity {
    /** O mesmo numero de `na_app.rs`, no motor. */
    private static final int COMPARTILHAR = 0x8001;

    private String extra(String nome) {
        String v = getIntent().getStringExtra(nome);
        return v == null ? "" : v;
    }

    @Override
    protected String[] getLibraries() {
        return new String[] { "SDL2", "player_nativo" };
    }

    @Override
    protected String[] getArguments() {
        return new String[] { "--jogo", extra("arquivo"), "--app", extra("nome"), "--id-jogo", extra("id"), "--pasta-save", extra("saves"), "--lingua", extra("lingua"), "--canal", extra("canal") };
    }

    private int orientacao() {
        return getIntent().getBooleanExtra("vertical", false) ? ActivityInfo.SCREEN_ORIENTATION_PORTRAIT : ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE;
    }

    @Override
    protected void onCreate(Bundle guardado) {
        setRequestedOrientation(orientacao());
        super.onCreate(guardado);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            WindowManager.LayoutParams p = getWindow().getAttributes();
            p.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
            getWindow().setAttributes(p);
        }
        esconderBarras();
        bindService(new Intent(this, Companhia.class), companhia, BIND_AUTO_CREATE | BIND_IMPORTANT);
    }

    /** Segura o processo da app: sem isto o Android congela-o, e os pontos e a nuvem so iam ao sair do jogo. */
    private final ServiceConnection companhia = new ServiceConnection() {
        @Override
        public void onServiceConnected(ComponentName n, IBinder b) {}

        @Override
        public void onServiceDisconnected(ComponentName n) {}
    };

    @Override
    protected void onDestroy() {
        try {
            unbindService(companhia);
        } catch (IllegalArgumentException e) {
            // nunca chegou a ligar
        }
        super.onDestroy();
    }

    /** O SDL escolheria pela forma da janela; quem manda e o jogo. */
    @Override
    public void setOrientationBis(int l, int a, boolean muda, String dica) {
        setRequestedOrientation(orientacao());
    }

    /** O jogador tocou em compartilhar. O texto e o da app: o jogo nao o ve nem o muda. */
    @Override
    protected boolean onUnhandledMessage(int comando, Object valor) {
        if (comando != COMPARTILHAR) {
            return false;
        }
        startActivity(MainActivity.Companion.convite(extra("convite")));
        return true;
    }

    @Override
    public void onWindowFocusChanged(boolean tem) {
        super.onWindowFocusChanged(tem);
        if (tem) {
            esconderBarras();
        }
    }

    @SuppressWarnings("deprecation")
    private void esconderBarras() {
        getWindow().getDecorView().setSystemUiVisibility(
            View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_FULLSCREEN
                | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY);
    }
}
