package online.expressviajes.express_restaurante

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var printer: ReceiptPrinter? = null
    private var alarm: OrderAlarm? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        printer = ReceiptPrinter(this, flutterEngine.dartExecutor.binaryMessenger)
        alarm = OrderAlarm(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        printer?.dispose()
        printer = null
        alarm?.stop()
        alarm = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        if (printer?.onPermissionResult(code, results) == true) return
        super.onRequestPermissionsResult(code, permissions, results)
    }
}
