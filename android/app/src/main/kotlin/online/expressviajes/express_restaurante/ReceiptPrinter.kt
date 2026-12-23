package online.expressviajes.express_restaurante

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.PendingIntent
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothClass
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors

/** Impresoras de boletas por Bluetooth y por cable USB. La red (Wi-Fi) la maneja Dart. */
class ReceiptPrinter(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    /** Fallo con un texto que se muestra tal cual al comercio. */
    private class PrintError(message: String) : Exception(message)

    private val channel = MethodChannel(messenger, "express/printer")
    private val main = Handler(Looper.getMainLooper())

    // Un solo hilo: dos boletas seguidas no se mezclan en la impresora.
    private val worker = Executors.newSingleThreadExecutor()
    private val waitingBluetooth = mutableListOf<(Boolean) -> Unit>()
    private var usbReceiver: BroadcastReceiver? = null
    private var usbTimeout: Runnable? = null
    private var waitingUsb: ((Boolean) -> Unit)? = null

    private val usb get() = activity.getSystemService(Context.USB_SERVICE) as UsbManager
    private val adapter: BluetoothAdapter?
        get() = (activity.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val address = call.argument<String>("address") ?: ""
        val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
        when (call.method) {
            "bluetooth" -> withBluetooth(result) { run(result) { bondedDevices() } }
            "printBluetooth" -> withBluetooth(result) {
                run(result) { printBluetooth(address, bytes); null }
            }
            "usb" -> run(result) { usbPrinters() }
            "printUsb" -> withUsb(address, result) { device ->
                run(result) { printUsb(device, bytes); null }
            }
            "bluetoothSettings" -> {
                try {
                    activity.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
                    result.success(null)
                } catch (_: Exception) {
                    result.error("printer", "Abre los ajustes de Bluetooth del teléfono.", null)
                }
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        finishUsb(false)
        worker.shutdown()
    }

    private fun run(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: PrintError) {
                main.post { result.error("printer", e.message, null) }
            } catch (_: SecurityException) {
                main.post { result.error("printer", NO_PERMISSION, null) }
            } catch (_: Exception) {
                main.post { result.error("printer", "La impresora no respondió.", null) }
            }
        }
    }

    // ---- Bluetooth ----

    private fun withBluetooth(result: MethodChannel.Result, work: () -> Unit) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            activity.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            work()
            return
        }
        waitingBluetooth.add { granted ->
            if (granted) work() else result.error("printer", NO_PERMISSION, null)
        }
        if (waitingBluetooth.size == 1) {
            activity.requestPermissions(arrayOf(Manifest.permission.BLUETOOTH_CONNECT), REQUEST)
        }
    }

    fun onPermissionResult(code: Int, results: IntArray): Boolean {
        if (code != REQUEST) return false
        val granted = results.firstOrNull() == PackageManager.PERMISSION_GRANTED
        val waiting = waitingBluetooth.toList()
        waitingBluetooth.clear()
        waiting.forEach { it(granted) }
        return true
    }

    private fun readyAdapter(): BluetoothAdapter {
        val a = adapter ?: throw PrintError("Este teléfono no tiene Bluetooth.")
        if (!a.isEnabled) throw PrintError("Enciende el Bluetooth del teléfono.")
        return a
    }

    @SuppressLint("MissingPermission")
    private fun bondedDevices(): List<Map<String, String>> =
        readyAdapter().bondedDevices
            // Las impresoras se anuncian como «imagen»: van primero. El resto queda a la vista
            // porque muchas térmicas baratas no declaran bien su tipo.
            .sortedByDescending {
                it.bluetoothClass?.majorDeviceClass == BluetoothClass.Device.Major.IMAGING
            }
            .map { mapOf("address" to it.address, "name" to (it.name ?: it.address)) }

    @SuppressLint("MissingPermission")
    private fun printBluetooth(address: String, bytes: ByteArray) {
        val a = readyAdapter()
        if (!BluetoothAdapter.checkBluetoothAddress(address)) throw PrintError(NOT_FOUND)
        val device = a.getRemoteDevice(address)
        if (device.bondState != BluetoothDevice.BOND_BONDED) {
            throw PrintError("La impresora ya no está vinculada. Vincúlala en los ajustes de Bluetooth.")
        }
        val socket = connect(device)
        try {
            val out = socket.outputStream
            for (i in bytes.indices step CHUNK) {
                out.write(bytes, i, minOf(CHUNK, bytes.size - i))
                out.flush()
            }
            // Cerrar al instante corta la boleta: la impresora recibe más lento de lo que se envía.
            Thread.sleep(600L + bytes.size / 8)
        } catch (_: IOException) {
            throw PrintError("Se cortó la conexión con la impresora. Revisa la boleta e inténtalo otra vez.")
        } finally {
            close(socket)
        }
    }

    @SuppressLint("MissingPermission")
    private fun connect(device: BluetoothDevice): BluetoothSocket {
        val attempts = listOf<() -> BluetoothSocket>(
            { device.createRfcommSocketToServiceRecord(SPP) },
            { device.createInsecureRfcommSocketToServiceRecord(SPP) },
        )
        for (open in attempts) {
            var socket: BluetoothSocket? = null
            try {
                socket = open()
                socket.connect()
                return socket
            } catch (_: IOException) {
                close(socket)
            }
        }
        throw PrintError(NOT_FOUND)
    }

    private fun close(socket: BluetoothSocket?) {
        try {
            socket?.close()
        } catch (_: IOException) {
        }
    }

    // ---- USB ----

    private class Outlet(val face: UsbInterface, val out: UsbEndpoint)

    private fun outlet(device: UsbDevice, type: Int): Outlet? {
        for (i in 0 until device.interfaceCount) {
            val face = device.getInterface(i)
            if (face.interfaceClass != type) continue
            for (j in 0 until face.endpointCount) {
                val e = face.getEndpoint(j)
                if (e.type == UsbConstants.USB_ENDPOINT_XFER_BULK && e.direction == UsbConstants.USB_DIR_OUT) {
                    return Outlet(face, e)
                }
            }
        }
        return null
    }

    private fun outlet(device: UsbDevice) =
        outlet(device, UsbConstants.USB_CLASS_PRINTER) ?: outlet(device, UsbConstants.USB_CLASS_VENDOR_SPEC)

    private fun usbId(d: UsbDevice) = "${d.vendorId}:${d.productId}"

    private fun usbPrinters(): List<Map<String, String>> =
        usb.deviceList.values.filter { outlet(it) != null }.map {
            val name = listOfNotNull(it.manufacturerName, it.productName).joinToString(" ").trim()
            mapOf("address" to usbId(it), "name" to name.ifEmpty { "Impresora USB" })
        }

    private fun withUsb(address: String, result: MethodChannel.Result, work: (UsbDevice) -> Unit) {
        val device = usb.deviceList.values.firstOrNull { usbId(it) == address }
        if (device == null) {
            result.error("printer", "Conecta la impresora con el cable USB.", null)
            return
        }
        if (usb.hasPermission(device)) {
            work(device)
            return
        }
        if (waitingUsb != null) {
            result.error("printer", "Acepta el permiso de la impresora USB e inténtalo otra vez.", null)
            return
        }
        waitingUsb = { granted ->
            if (granted) work(device)
            else result.error("printer", "Falta el permiso para usar la impresora USB.", null)
        }
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) = finishUsb(usb.hasPermission(device))
        }
        usbReceiver = receiver
        val filter = IntentFilter(USB_PERMISSION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activity.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @SuppressLint("UnspecifiedRegisterReceiverFlag")
            activity.registerReceiver(receiver, filter)
        }
        val mutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        val intent = Intent(USB_PERMISSION).setPackage(activity.packageName)
        usb.requestPermission(device, PendingIntent.getBroadcast(activity, 0, intent, mutable))
        usbTimeout = Runnable { finishUsb(false) }.also { main.postDelayed(it, 30_000) }
    }

    private fun finishUsb(granted: Boolean) {
        usbTimeout?.let(main::removeCallbacks)
        usbTimeout = null
        usbReceiver?.let(activity::unregisterReceiver)
        usbReceiver = null
        val waiting = waitingUsb
        waitingUsb = null
        waiting?.invoke(granted)
    }

    private fun printUsb(device: UsbDevice, bytes: ByteArray) {
        val port = outlet(device) ?: throw PrintError("Ese equipo USB no es una impresora de boletas.")
        val connection = usb.openDevice(device) ?: throw PrintError("No se pudo abrir la impresora USB.")
        try {
            if (!connection.claimInterface(port.face, true)) {
                throw PrintError("Otra aplicación está usando la impresora USB.")
            }
            var sent = 0
            while (sent < bytes.size) {
                val n = connection.bulkTransfer(port.out, bytes, sent, minOf(4096, bytes.size - sent), 8000)
                if (n <= 0) throw PrintError("La impresora no respondió. Revisa el papel y el cable.")
                sent += n
            }
            connection.releaseInterface(port.face)
        } finally {
            connection.close()
        }
    }

    private companion object {
        const val REQUEST = 9100
        const val CHUNK = 512
        const val USB_PERMISSION = "online.expressviajes.express_restaurante.USB_PERMISSION"
        const val NO_PERMISSION = "Permite «Dispositivos cercanos» a la app para usar la impresora Bluetooth."
        const val NOT_FOUND = "No se encontró la impresora. Revisa que esté encendida y cerca."
        val SPP: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    }
}
