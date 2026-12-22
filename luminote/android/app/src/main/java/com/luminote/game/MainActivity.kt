package com.luminote.game

import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.graphics.Color
import android.graphics.Rect
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.View
import android.view.WindowManager
import android.webkit.ConsoleMessage
import android.webkit.RenderProcessGoneDetail
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.MimeTypeMap
import android.webkit.WebViewClient
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.webkit.WebViewAssetLoader
import java.util.Locale

/**
 * Luminote Android shell: a single full-screen, landscape, immersive Activity
 * hosting the web game (luminote/game/dist → assets/game/) in a WebView served
 * by WebViewAssetLoader at https://appassets.androidplatform.net/assets/game/.
 */
class MainActivity : ComponentActivity() {

    private lateinit var webView: WebView
    private lateinit var assetLoader: WebViewAssetLoader
    private var fileCallback: ValueCallback<Array<Uri>>? = null
    private var audioManager: AudioManager? = null
    private var focusRequest: AudioFocusRequest? = null

    private val fileChooser = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        fileCallback?.onReceiveValue(pickedUris(result.resultCode, result.data))
        fileCallback = null
    }

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS, AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> notifyLifecycle("focus-loss")
            AudioManager.AUDIOFOCUS_GAIN -> notifyLifecycle("focus-gain")
            // LOSS_TRANSIENT_CAN_DUCK: the system ducks for us; keep playing.
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Edge-to-edge + cutout: draw behind bars and into the short-edge notch.
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
        window.setBackgroundDrawableResource(R.color.ln_night)
        window.addFlags(WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED)
        hideSystemBars()

        val debuggable = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        WebView.setWebContentsDebuggingEnabled(debuggable)

        assetLoader = WebViewAssetLoader.Builder()
            .setDomain(ASSET_DOMAIN)
            .addPathHandler("/assets/game/", GameAssetsHandler(assets))
            .build()

        webView = WebView(this).apply {
            setBackgroundColor(Color.rgb(0x0B, 0x08, 0x20))
            overScrollMode = View.OVER_SCROLL_NEVER
            isVerticalScrollBarEnabled = false
            isHorizontalScrollBarEnabled = false
            isHapticFeedbackEnabled = false
            isLongClickable = false
            setOnLongClickListener { true }
            isFocusable = true
            isFocusableInTouchMode = true
            setLayerType(View.LAYER_TYPE_HARDWARE, null)
            setRendererPriorityPolicy(WebView.RENDERER_PRIORITY_IMPORTANT, false)
        }

        webView.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            mediaPlaybackRequiresUserGesture = false
            allowFileAccess = false
            allowContentAccess = false
            setSupportZoom(false)
            builtInZoomControls = false
            displayZoomControls = false
            textZoom = 100
            loadWithOverviewMode = false
            useWideViewPort = false
            setSupportMultipleWindows(false)
            javaScriptCanOpenWindowsAutomatically = false
            mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
            offscreenPreRaster = true
            safeBrowsingEnabled = false // local assets only
            cacheMode = WebSettings.LOAD_NO_CACHE
        }

        webView.webViewClient = object : WebViewClient() {
            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? =
                assetLoader.shouldInterceptRequest(request.url)

            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                val url = request.url
                if (url.host == ASSET_DOMAIN) return false
                // External links (credits, licenses) open in the browser.
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, url))
                } catch (_: ActivityNotFoundException) {
                }
                return true
            }

            override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
                Log.e(TAG, "renderer do WebView encerrado (crash=${detail.didCrash()}); recriando")
                recreateWebViewHost()
                return true
            }
        }

        webView.webChromeClient = object : WebChromeClient() {
            override fun onShowFileChooser(
                view: WebView,
                filePathCallback: ValueCallback<Array<Uri>>,
                params: FileChooserParams,
            ): Boolean {
                fileCallback?.onReceiveValue(null)
                fileCallback = filePathCallback
                return try {
                    fileChooser.launch(chooserIntent(params))
                    true
                } catch (_: ActivityNotFoundException) {
                    fileCallback = null
                    Toast.makeText(this@MainActivity, R.string.no_file_picker, Toast.LENGTH_SHORT).show()
                    false
                }
            }

            override fun onConsoleMessage(msg: ConsoleMessage): Boolean {
                if (debuggable || msg.messageLevel() == ConsoleMessage.MessageLevel.ERROR) {
                    Log.println(
                        if (msg.messageLevel() == ConsoleMessage.MessageLevel.ERROR) Log.ERROR else Log.DEBUG,
                        "LuminoteJS",
                        "${msg.message()} (${msg.sourceId()}:${msg.lineNumber()})",
                    )
                }
                return true
            }
        }

        webView.addJavascriptInterface(LuminoteBridge(this), "LuminoteNative")
        setContentView(webView)
        excludeBackGestureEdges()

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                webView.evaluateJavascript(BACK_JS) { result ->
                    if (result != "true") finish()
                }
            }
        })

        audioManager = getSystemService(AUDIO_SERVICE) as? AudioManager
        // Always start from the entry page: the game keeps its own state in localStorage.
        webView.loadUrl(START_URL)
    }

    override fun onStart() {
        super.onStart()
        webView.resumeTimers()
    }

    override fun onResume() {
        super.onResume()
        hideSystemBars()
        webView.onResume()
        requestAudioFocus()
        notifyLifecycle("resume")
    }

    override fun onPause() {
        // Tell the game first (pauses the song, suspends the AudioContext), then pause the WebView.
        notifyLifecycle("pause")
        webView.onPause()
        super.onPause()
    }

    override fun onStop() {
        abandonAudioFocus()
        webView.pauseTimers()
        super.onStop()
    }

    /**
     * <input type=file> picker ("Importar minha música", editor .lnchart import).
     * Uses the system picker (ACTION_GET_CONTENT + CATEGORY_OPENABLE, which is the
     * Storage Access Framework UI on Android 8–15), so no storage permission is
     * needed: the picker grants temporary read access to the returned content://
     * URIs and the WebView reads them as File objects for JS. Unlike
     * FileChooserParams.createIntent(), this honours every accept type (any audio
     * plus extensions such as .flac/.opus) and the `multiple` attribute.
     */
    private fun chooserIntent(params: WebChromeClient.FileChooserParams): Intent {
        val mimes = LinkedHashSet<String>()
        var unknown = false
        for (raw in params.acceptTypes.flatMap { it.split(',') }) {
            val t = raw.trim().lowercase(Locale.ROOT)
            when {
                t.isEmpty() -> Unit
                t.startsWith(".") -> {
                    val m = EXTENSION_MIME[t] ?: MimeTypeMap.getSingleton().getMimeTypeFromExtension(t.substring(1))
                    if (m == null) unknown = true else mimes += m
                }
                t.contains('/') -> mimes += t
                else -> unknown = true
            }
        }
        // audio files are often labelled with non-audio/* types by file providers
        if (mimes.any { it.startsWith("audio/") }) mimes += AUDIO_EXTRA_MIMES
        val intent = Intent(Intent.ACTION_GET_CONTENT).addCategory(Intent.CATEGORY_OPENABLE)
        when {
            // an extension with no known MIME (e.g. .lnchart): show everything
            unknown || mimes.isEmpty() || mimes.contains("*/*") -> intent.type = "*/*"
            mimes.size == 1 -> intent.type = mimes.first()
            else -> {
                intent.type = "*/*"
                intent.putExtra(Intent.EXTRA_MIME_TYPES, mimes.toTypedArray())
            }
        }
        if (params.mode == WebChromeClient.FileChooserParams.MODE_OPEN_MULTIPLE) {
            intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
        }
        return intent
    }

    /** Picked URIs: single (data) or multiple (clipData); null on cancel. */
    private fun pickedUris(resultCode: Int, data: Intent?): Array<Uri>? {
        if (resultCode != RESULT_OK || data == null) return null
        val out = LinkedHashSet<Uri>()
        data.clipData?.let { clip ->
            for (i in 0 until clip.itemCount) clip.getItemAt(i).uri?.let { out += it }
        }
        if (out.isEmpty()) data.data?.let { out += it }
        return if (out.isEmpty()) null else out.toTypedArray()
    }

    override fun onDestroy() {
        fileCallback?.onReceiveValue(null)
        fileCallback = null
        (webView.parent as? android.view.ViewGroup)?.removeView(webView)
        webView.destroy()
        super.onDestroy()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideSystemBars()
    }

    // ------------------------------------------------------------------ helpers

    /** Immersive sticky: bars hidden, a swipe shows them transiently over the game. */
    private fun hideSystemBars() {
        val controller = WindowInsetsControllerCompat(window, window.decorView)
        controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        controller.hide(WindowInsetsCompat.Type.systemBars())
    }

    /**
     * Keeps the lower part of both side edges (where the lanes meet the hit line)
     * free from the back gesture. Android caps exclusions at 200 dp per edge.
     */
    private fun excludeBackGestureEdges() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        webView.addOnLayoutChangeListener { v, left, top, right, bottom, _, _, _, _ ->
            val w = right - left
            val h = bottom - top
            val d = resources.displayMetrics.density
            val edge = (48 * d).toInt()
            val tall = minOf((200 * d).toInt(), h)
            v.systemGestureExclusionRects = listOf(
                Rect(0, h - tall, edge, h),
                Rect(w - edge, h - tall, w, h),
            )
        }
    }

    private fun notifyLifecycle(state: String) {
        if (!::webView.isInitialized) return
        webView.evaluateJavascript(
            "(function(){try{window.__luminoteLifecycle&&window.__luminoteLifecycle('$state')}catch(e){}})()",
            null,
        )
    }

    private fun requestAudioFocus() {
        val am = audioManager ?: return
        val req = focusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build(),
            )
            .setOnAudioFocusChangeListener(focusListener)
            .setWillPauseWhenDucked(false)
            .build()
            .also { focusRequest = it }
        am.requestAudioFocus(req)
    }

    private fun abandonAudioFocus() {
        val am = audioManager ?: return
        focusRequest?.let { am.abandonAudioFocusRequest(it) }
    }

    private fun recreateWebViewHost() {
        // The renderer died (OOM or crash). The WebView instance is unusable: rebuild the Activity.
        runOnUiThread { recreate() }
    }

    companion object {
        private const val TAG = "Luminote"
        const val ASSET_DOMAIN = "appassets.androidplatform.net"
        const val START_URL = "https://$ASSET_DOMAIN/assets/game/index.html"
        private const val BACK_JS =
            "(function(){try{return window.__luminoteBack?window.__luminoteBack():false}catch(e){return false}})()"

        /** File chooser: extension → MIME for the system picker filter. */
        private val EXTENSION_MIME = mapOf(
            ".mp3" to "audio/mpeg",
            ".m4a" to "audio/mp4",
            ".aac" to "audio/aac",
            ".ogg" to "audio/ogg",
            ".oga" to "audio/ogg",
            ".opus" to "audio/opus",
            ".wav" to "audio/wav",
            ".flac" to "audio/flac",
            ".weba" to "audio/webm",
            ".json" to "application/json",
        )
        private val AUDIO_EXTRA_MIMES = listOf("application/ogg", "application/x-flac", "audio/x-flac", "audio/x-wav", "audio/x-m4a")
    }
}
