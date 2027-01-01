package com.kyanthx.veyra;

import android.app.Service;
import android.content.Intent;
import android.os.Binder;
import android.os.IBinder;

/** Nao faz nada: enquanto um jogo aberto esta ligado a ela, o Android mantem a app acordada por tras. */
public class Companhia extends Service {
    @Override
    public IBinder onBind(Intent i) {
        return new Binder();
    }
}
