package com.modbuspoll.android

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var usbSerialBridge: UsbSerialBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val bridge = UsbSerialBridge(this)
        usbSerialBridge = bridge

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            UsbSerialBridge.METHOD_CHANNEL
        ).setMethodCallHandler(bridge)

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            UsbSerialBridge.DATA_EVENT_CHANNEL
        ).setStreamHandler(bridge.dataStreamHandler)

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            UsbSerialBridge.DEVICE_EVENT_CHANNEL
        ).setStreamHandler(bridge.deviceStreamHandler)
    }

    override fun onDestroy() {
        usbSerialBridge?.dispose()
        usbSerialBridge = null
        super.onDestroy()
    }
}
