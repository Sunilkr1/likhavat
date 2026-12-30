package app.likhavat.notes

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.min
import kotlin.math.roundToInt

/** Turns PDF pages into JPEGs with Android's own renderer, off the UI thread. */
class PdfPagesChannel(messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "likhavat/pdf_pages")
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        channel.setMethodCallHandler(this)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path")!!
        when (call.method) {
            "pageCount" -> run(result) { open(path) { it.pageCount } }
            "renderPage" -> {
                val index = call.argument<Int>("index")!!
                val maxWidth = call.argument<Int>("maxWidth")!!
                val maxHeight = call.argument<Int>("maxHeight")!!
                run(result) { open(path) { render(it, index, maxWidth, maxHeight) } }
            }
            else -> result.notImplemented()
        }
    }

    private fun run(result: MethodChannel.Result, work: () -> Any) {
        worker.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: SecurityException) {
                main.post { result.error("password", "The PDF is password protected", null) }
            } catch (e: Exception) {
                main.post { result.error("unreadable", e.message, null) }
            } catch (e: OutOfMemoryError) {
                main.post { result.error("memory", "Not enough memory", null) }
            }
        }
    }

    private fun <T> open(path: String, use: (PdfRenderer) -> T): T =
        ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY).use { file ->
            PdfRenderer(file).use(use)
        }

    private fun render(pdf: PdfRenderer, index: Int, maxWidth: Int, maxHeight: Int): ByteArray =
        pdf.openPage(index).use { page ->
            val scale = min(maxWidth.toFloat() / page.width, maxHeight.toFloat() / page.height)
            val bitmap = Bitmap.createBitmap(
                (page.width * scale).roundToInt().coerceAtLeast(1),
                (page.height * scale).roundToInt().coerceAtLeast(1),
                Bitmap.Config.ARGB_8888,
            )
            try {
                bitmap.eraseColor(Color.WHITE)
                page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                ByteArrayOutputStream().use { out ->
                    bitmap.compress(Bitmap.CompressFormat.JPEG, 88, out)
                    out.toByteArray()
                }
            } finally {
                bitmap.recycle()
            }
        }
}
