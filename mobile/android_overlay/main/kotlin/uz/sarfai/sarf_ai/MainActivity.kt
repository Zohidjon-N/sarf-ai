package uz.sarfai.sarf_ai

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pending: Intent? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        if (savedInstanceState == null) keep(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (keep(intent)) channel?.invokeMethod("shared", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uz.sarfai/share")
        channel?.setMethodCallHandler { call, result ->
            if (call.method != "take") return@setMethodCallHandler result.notImplemented()
            val shared = pending
            pending = null
            if (shared == null) return@setMethodCallHandler result.success(null)
            thread {
                val data = try { read(shared) } catch (e: Exception) { mapOf("error" to true) }
                runOnUiThread { result.success(data) }
            }
        }
    }

    /** Remembers a new share. Ignores re-launches from the recent apps list. */
    private fun keep(intent: Intent): Boolean {
        val fresh = intent.action == Intent.ACTION_SEND &&
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0
        if (fresh) pending = intent
        return fresh
    }

    private fun read(intent: Intent): Map<String, Any> {
        val uri: Uri? = if (Build.VERSION.SDK_INT >= 33) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION") intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
        if (uri == null) {
            val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
            return if (text.isNullOrBlank()) mapOf("error" to true) else mapOf("text" to text)
        }
        // Only content:// URIs, so no app can point us at our own private files.
        require(uri.scheme == "content")
        val ext = when (contentResolver.getType(uri)) {
            "image/jpeg" -> "jpg"
            "image/png" -> "png"
            "image/webp" -> "webp"
            "image/heic" -> "heic"
            else -> error("Unsupported type")
        }
        val file = File.createTempFile("shared_", ".$ext", cacheDir)
        contentResolver.openInputStream(uri)!!.use { input ->
            file.outputStream().use { output ->
                val buffer = ByteArray(64 * 1024)
                var total = 0
                while (true) {
                    val n = input.read(buffer)
                    if (n < 0) break
                    total += n
                    if (total > 10 * 1024 * 1024) { file.delete(); error("Too large") }
                    output.write(buffer, 0, n)
                }
            }
        }
        return mapOf("image" to file.absolutePath)
    }
}
