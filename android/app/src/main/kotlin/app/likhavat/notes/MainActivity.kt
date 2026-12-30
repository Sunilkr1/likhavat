package app.likhavat.notes

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

// local_auth's biometric prompt needs a FragmentActivity host.
class MainActivity : FlutterFragmentActivity() {
    private var pdfPages: PdfPagesChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pdfPages = PdfPagesChannel(flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pdfPages?.dispose()
        pdfPages = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
