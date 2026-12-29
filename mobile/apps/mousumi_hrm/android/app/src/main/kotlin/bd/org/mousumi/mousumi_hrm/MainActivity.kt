package bd.org.mousumi.mousumi_hrm

import android.content.Context
import android.os.Bundle
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.print.PageRange
import android.print.PrintAttributes
import android.print.PrintDocumentAdapter
import android.print.PrintDocumentInfo
import android.print.PrintManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        registerAppUpdate(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mousumi/print").setMethodCallHandler { call, result ->
            try {
                val name = call.argument<String>("name") ?: "Document"
                val adapter = when (call.method) {
                    "web" -> WebViewFlutterAndroidExternalApi
                        .getWebView(flutterEngine, call.argument<Number>("id")!!.toLong())!!
                        .createPrintDocumentAdapter(name)
                    "pdf" -> PdfFileAdapter(File(call.argument<String>("path")!!), name)
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                val paper = PrintAttributes.MediaSize.ISO_A4
                val attributes = PrintAttributes.Builder()
                    .setMediaSize(if (call.argument<Boolean>("landscape") == true) paper.asLandscape() else paper)
                    // 8 mm, the margin the website's papers are designed for.
                    .setMinMargins(PrintAttributes.Margins(315, 315, 315, 315))
                    .build()
                (getSystemService(Context.PRINT_SERVICE) as PrintManager).print(name, adapter, attributes)
                result.success(null)
            } catch (error: Exception) {
                result.error("print_failed", error.message, null)
            }
        }
    }
}

/** Sends a finished PDF to the print dialog unchanged. */
private class PdfFileAdapter(private val file: File, private val name: String) : PrintDocumentAdapter() {
    override fun onLayout(old: PrintAttributes?, new: PrintAttributes?, signal: CancellationSignal?, callback: LayoutResultCallback, extras: Bundle?) {
        if (signal?.isCanceled == true) return callback.onLayoutCancelled()
        callback.onLayoutFinished(PrintDocumentInfo.Builder(name).setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).build(), old != new)
    }

    override fun onWrite(pages: Array<out PageRange>?, target: ParcelFileDescriptor, signal: CancellationSignal?, callback: WriteResultCallback) {
        try {
            file.inputStream().use { input -> FileOutputStream(target.fileDescriptor).use { input.copyTo(it) } }
            callback.onWriteFinished(arrayOf(PageRange.ALL_PAGES))
        } catch (error: Exception) {
            callback.onWriteFailed(error.message)
        }
    }
}
