package com.modbuspoll.android

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.hoho.android.usbserial.driver.UsbSerialDriver
import com.hoho.android.usbserial.driver.UsbSerialPort
import com.hoho.android.usbserial.driver.UsbSerialProber
import com.hoho.android.usbserial.util.SerialInputOutputManager
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

/**
 * Native Android Kotlin bridge wrapping usb-serial-for-android (3.12.0).
 * Supports Prolific PL2303 (incl. ATEN UC232A/UC232A1), FTDI, CP210x, CH340/CH341, CDC/ACM.
 */
class UsbSerialBridge(private val context: Context) :
    MethodChannel.MethodCallHandler,
    SerialInputOutputManager.Listener {

    companion object {
        const val METHOD_CHANNEL = "com.modbuspoll.android/usb_serial"
        const val DATA_EVENT_CHANNEL = "com.modbuspoll.android/usb_serial_data"
        const val DEVICE_EVENT_CHANNEL = "com.modbuspoll.android/usb_serial_events"
        private const val ACTION_USB_PERMISSION = "com.modbuspoll.android.USB_PERMISSION"
        private const val WRITE_TIMEOUT_MS = 1000
    }

    private val usbManager: UsbManager =
        context.getSystemService(Context.USB_SERVICE) as UsbManager
    private val mainHandler = Handler(Looper.getMainLooper())

    private var activePort: UsbSerialPort? = null
    private var activeConnection: UsbDeviceConnection? = null
    private var activeDeviceId: Int? = null
    private var ioManager: SerialInputOutputManager? = null

    private var dataSink: EventChannel.EventSink? = null
    private var deviceEventSink: EventChannel.EventSink? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var receiverRegistered = false

    val dataStreamHandler = object : EventChannel.StreamHandler {
        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
            dataSink = events
        }

        override fun onCancel(arguments: Any?) {
            dataSink = null
        }
    }

    val deviceStreamHandler = object : EventChannel.StreamHandler {
        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
            deviceEventSink = events
        }

        override fun onCancel(arguments: Any?) {
            deviceEventSink = null
        }
    }

    private val usbReceiver = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context?, intent: Intent?) {
            if (intent == null) return
            when (intent.action) {
                ACTION_USB_PERMISSION -> {
                    val granted = intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)
                    val device = getUsbDeviceExtra(intent)
                    val callback = pendingPermissionResult
                    pendingPermissionResult = null
                    mainHandler.post {
                        callback?.success(granted)
                        deviceEventSink?.success(
                            mapOf(
                                "event" to "permission",
                                "deviceId" to device?.deviceId,
                                "granted" to granted,
                            )
                        )
                    }
                }

                UsbManager.ACTION_USB_DEVICE_ATTACHED -> {
                    val device = getUsbDeviceExtra(intent)
                    mainHandler.post {
                        deviceEventSink?.success(
                            mapOf(
                                "event" to "attached",
                                "deviceId" to device?.deviceId,
                                "deviceName" to device?.deviceName,
                            )
                        )
                    }
                }

                UsbManager.ACTION_USB_DEVICE_DETACHED -> {
                    val device = getUsbDeviceExtra(intent)
                    if (device != null && device.deviceId == activeDeviceId) {
                        closePortInternal()
                    }
                    mainHandler.post {
                        deviceEventSink?.success(
                            mapOf(
                                "event" to "detached",
                                "deviceId" to device?.deviceId,
                                "deviceName" to device?.deviceName,
                            )
                        )
                    }
                }
            }
        }
    }

    init {
        registerUsbReceiver()
    }

    @Suppress("DEPRECATION")
    private fun getUsbDeviceExtra(intent: Intent): UsbDevice? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(UsbManager.EXTRA_DEVICE, UsbDevice::class.java)
        } else {
            intent.getParcelableExtra(UsbManager.EXTRA_DEVICE)
        }
    }

    private fun registerUsbReceiver() {
        if (receiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(ACTION_USB_PERMISSION)
            addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED)
            addAction(UsbManager.ACTION_USB_DEVICE_DETACHED)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(usbReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            context.registerReceiver(usbReceiver, filter)
        }
        receiverRegistered = true
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "listDevices" -> {
                try {
                    val drivers = findAllDrivers()
                    val payload = drivers.map { driver ->
                        val dev = driver.device
                        mapOf(
                            "deviceId" to dev.deviceId,
                            "deviceName" to dev.deviceName,
                            "productName" to (dev.productName ?: dev.deviceName),
                            "manufacturerName" to (dev.manufacturerName ?: "Unknown"),
                            "vendorId" to dev.vendorId,
                            "productId" to dev.productId,
                            "driver" to driver.javaClass.simpleName,
                            "portCount" to driver.ports.size,
                            "hasPermission" to usbManager.hasPermission(dev),
                        )
                    }
                    result.success(payload)
                } catch (e: Exception) {
                    result.error("LIST_ERROR", e.message, null)
                }
            }

            "requestPermission" -> {
                val deviceId = call.argument<Int>("deviceId")
                val driver = findDriverById(deviceId)
                if (driver == null) {
                    result.error("DEVICE_NOT_FOUND", "USB device $deviceId not found", null)
                    return
                }
                if (usbManager.hasPermission(driver.device)) {
                    result.success(true)
                    return
                }
                pendingPermissionResult?.error("CANCELLED", "Superseded by a new permission request", null)
                pendingPermissionResult = result

                // Android 14+ requires explicit package when using FLAG_MUTABLE PendingIntent
                val intent = Intent(ACTION_USB_PERMISSION).apply {
                    setPackage(context.packageName)
                }
                val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                } else {
                    PendingIntent.FLAG_UPDATE_CURRENT
                }
                val pendingIntent = PendingIntent.getBroadcast(context, 0, intent, flags)
                usbManager.requestPermission(driver.device, pendingIntent)
            }

            "open" -> {
                val deviceId = call.argument<Int>("deviceId")
                val portIndex = call.argument<Int>("portIndex") ?: 0
                val baudRate = call.argument<Int>("baudRate") ?: 9600
                val dataBits = call.argument<Int>("dataBits") ?: 8
                val stopBits = call.argument<Int>("stopBits") ?: UsbSerialPort.STOPBITS_1
                val parity = call.argument<Int>("parity") ?: UsbSerialPort.PARITY_NONE
                val dtr = call.argument<Boolean>("dtr") ?: false
                val rts = call.argument<Boolean>("rts") ?: false

                val driver = findDriverById(deviceId)
                if (driver == null) {
                    result.error("DEVICE_NOT_FOUND", "USB device $deviceId not found", null)
                    return
                }
                if (!usbManager.hasPermission(driver.device)) {
                    result.error("PERMISSION_DENIED", "USB permission not granted for device", null)
                    return
                }
                try {
                    closePortInternal()
                    val connection = usbManager.openDevice(driver.device)
                        ?: throw IOException("Failed to open USB device connection")
                    val port = driver.ports.getOrNull(portIndex)
                        ?: throw IOException("Serial port index $portIndex not available")
                    port.open(connection)
                    port.setParameters(baudRate, dataBits, stopBits, parity)
                    port.dtr = dtr
                    port.rts = rts

                    activePort = port
                    activeConnection = connection
                    activeDeviceId = driver.device.deviceId

                    val manager = SerialInputOutputManager(port, this)
                    ioManager = manager
                    manager.start()

                    result.success(true)
                } catch (e: Exception) {
                    closePortInternal()
                    result.error("OPEN_ERROR", e.message ?: "Failed to open serial port", null)
                }
            }

            "setParameters" -> {
                val port = activePort
                if (port == null) {
                    result.error("NOT_OPEN", "Serial port is not open", null)
                    return
                }
                val baudRate = call.argument<Int>("baudRate") ?: 9600
                val dataBits = call.argument<Int>("dataBits") ?: 8
                val stopBits = call.argument<Int>("stopBits") ?: UsbSerialPort.STOPBITS_1
                val parity = call.argument<Int>("parity") ?: UsbSerialPort.PARITY_NONE
                try {
                    port.setParameters(baudRate, dataBits, stopBits, parity)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("PARAM_ERROR", e.message, null)
                }
            }

            "setControlLines" -> {
                val port = activePort
                if (port == null) {
                    result.error("NOT_OPEN", "Serial port is not open", null)
                    return
                }
                try {
                    call.argument<Boolean>("dtr")?.let { port.dtr = it }
                    call.argument<Boolean>("rts")?.let { port.rts = it }
                    result.success(true)
                } catch (e: Exception) {
                    result.error("CONTROL_ERROR", e.message, null)
                }
            }

            "write" -> {
                val port = activePort
                val data = call.argument<ByteArray>("data")
                if (port == null) {
                    result.error("NOT_OPEN", "Serial port is not open", null)
                    return
                }
                if (data == null) {
                    result.error("INVALID_ARGS", "Missing byte array 'data'", null)
                    return
                }
                try {
                    port.write(data, WRITE_TIMEOUT_MS)
                    result.success(data.size)
                } catch (e: Exception) {
                    result.error("WRITE_ERROR", e.message ?: "Serial write failed", null)
                }
            }

            "purge" -> {
                try {
                    activePort?.purgeHwBuffers(true, true)
                    result.success(true)
                } catch (_: UnsupportedOperationException) {
                    result.success(false)
                } catch (e: Exception) {
                    result.error("PURGE_ERROR", e.message, null)
                }
            }

            "close" -> {
                closePortInternal()
                result.success(true)
            }

            else -> result.notImplemented()
        }
    }

    override fun onNewData(data: ByteArray) {
        mainHandler.post {
            dataSink?.success(data)
        }
    }

    override fun onRunError(e: Exception) {
        mainHandler.post {
            deviceEventSink?.success(
                mapOf(
                    "event" to "error",
                    "message" to (e.message ?: "Serial IO error"),
                )
            )
            closePortInternal()
        }
    }

    private fun findAllDrivers(): List<UsbSerialDriver> {
        return UsbSerialProber.getDefaultProber().findAllDrivers(usbManager)
    }

    private fun findDriverById(deviceId: Int?): UsbSerialDriver? {
        if (deviceId == null) return null
        return findAllDrivers().firstOrNull { it.device.deviceId == deviceId }
    }

    private fun closePortInternal() {
        try {
            ioManager?.listener = null
            ioManager?.stop()
        } catch (_: Exception) {
        }
        ioManager = null

        try {
            activePort?.close()
        } catch (_: Exception) {
        }
        activePort = null

        try {
            activeConnection?.close()
        } catch (_: Exception) {
        }
        activeConnection = null
        activeDeviceId = null
    }

    fun dispose() {
        closePortInternal()
        pendingPermissionResult?.error("DISPOSED", "Bridge disposed", null)
        pendingPermissionResult = null
        if (receiverRegistered) {
            try {
                context.unregisterReceiver(usbReceiver)
            } catch (_: Exception) {
            }
            receiverRegistered = false
        }
    }
}
