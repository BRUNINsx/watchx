package com.millaminas.jogo;

import android.app.Activity;
import android.content.pm.ActivityInfo;
import android.graphics.Color;
import android.os.Build;
import android.os.Bundle;
import android.os.VibrationEffect;
import android.os.SystemClock;
import android.os.Vibrator;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.TextView;
import java.io.IOException;
import java.util.Map;

/** Abre o jogo em tela cheia. Tudo vem de dentro do app: ele não tem permissão de internet. */
public class MainActivity extends Activity {
    private static final String ORIGEM = "https://jogo.millaminas.local/";
    private static final Map<String, String> TIPOS = Map.of("html", "text/html", "css", "text/css", "js", "text/javascript", "woff2", "font/woff2");
    private WebView web;
    private int quedas;
    private long ultimaQueda;

    @Override
    protected void onCreate(Bundle estado) {
        super.onCreate(estado);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        if (Build.VERSION.SDK_INT >= 28) {
            WindowManager.LayoutParams p = getWindow().getAttributes();
            p.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
            getWindow().setAttributes(p);
        }
        abrir();
        if (Build.VERSION.SDK_INT >= 33) getOnBackInvokedDispatcher().registerOnBackInvokedCallback(0, this::voltar);
    }

    private void abrir() {
        web = new WebView(this);
        web.setBackgroundColor(Color.rgb(0x71, 0x15, 0x20));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.setHapticFeedbackEnabled(false);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setTextZoom(100);
        web.addJavascriptInterface(new Ponte(), "App");
        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                String url = r.getUrl().toString();
                if (!url.startsWith(ORIGEM)) return new WebResourceResponse("text/plain", "utf-8", 404, "Fora do app", Map.of(), null);
                String nome = r.getUrl().getPath().substring(1);
                try {
                    String tipo = TIPOS.getOrDefault(nome.substring(nome.lastIndexOf('.') + 1), "application/octet-stream");
                    return new WebResourceResponse(tipo, tipo.startsWith("text") ? "utf-8" : null, getAssets().open("www/" + nome));
                } catch (IOException e) {
                    return new WebResourceResponse("text/plain", "utf-8", 404, "Nao encontrado", Map.of(), null);
                }
            }

            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                return !r.getUrl().toString().startsWith(ORIGEM);
            }

            @Override
            public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) {
                // o Android encerrou o motor do jogo (pouca memória): reabre em vez de fechar o app
                long agora = SystemClock.elapsedRealtime();
                quedas = agora - ultimaQueda < 60000 ? quedas + 1 : 1;
                ultimaQueda = agora;
                ((ViewGroup) v.getParent()).removeView(v);
                v.destroy();
                web = null;
                if (quedas < 3) abrir(); else avisar();
                return true;
            }
        });
        setContentView(web);
        web.loadUrl(ORIGEM + "index.html");
        telaCheia();
    }

    /** Depois de três quedas seguidas, explica em vez de ficar reabrindo sem parar. */
    private void avisar() {
        TextView t = new TextView(this);
        t.setText("O jogo não conseguiu abrir.\n\nAtualize o \"Android System WebView\" e o Chrome na Play Store, reinicie o celular e toque aqui para tentar de novo.");
        t.setTextColor(Color.WHITE);
        t.setTextSize(18);
        t.setGravity(Gravity.CENTER);
        t.setPadding(60, 60, 60, 60);
        t.setOnClickListener(x -> { quedas = 0; abrir(); });
        setContentView(t);
    }

    private void js(String codigo) { if (web != null) web.evaluateJavascript(codigo, null); }

    private void telaCheia() {
        if (Build.VERSION.SDK_INT >= 30) {
            getWindow().setDecorFitsSystemWindows(false);
            WindowInsetsController c = getWindow().getDecorView().getWindowInsetsController();
            if (c != null) {
                c.hide(WindowInsets.Type.systemBars());
                c.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
            }
        } else {
            getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN
                | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        }
    }

    private void voltar() { if (web == null) finish(); else js("typeof goBack==='function'&&goBack()"); }

    @Override public void onBackPressed() { voltar(); }
    @Override public void onWindowFocusChanged(boolean foco) { super.onWindowFocusChanged(foco); if (foco) telaCheia(); }
    @Override protected void onPause() { js("typeof flush==='function'&&flush()"); if (web != null) web.onPause(); super.onPause(); }
    @Override protected void onResume() { super.onResume(); if (web != null) web.onResume(); telaCheia(); }
    @Override protected void onDestroy() { if (web != null) web.destroy(); super.onDestroy(); }

    /** O que o jogo pode pedir ao aparelho: vibrar, girar a tela e sair. */
    private class Ponte {
        @JavascriptInterface
        public void vibrate(int ms) {
            Vibrator v = getSystemService(Vibrator.class);
            if (v != null && ms > 0) v.vibrate(VibrationEffect.createOneShot(Math.min(ms, 300), VibrationEffect.DEFAULT_AMPLITUDE));
        }

        @JavascriptInterface
        public void orient(String modo) {
            runOnUiThread(() -> setRequestedOrientation("land".equals(modo) ? ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
                : "port".equals(modo) ? ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT : ActivityInfo.SCREEN_ORIENTATION_FULL_USER));
        }

        @JavascriptInterface
        public void exit() { runOnUiThread(MainActivity.this::finish); }
    }
}
