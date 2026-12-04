package com.flow.flow_file_downloader

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class FlowFileDownloaderPlugin : FlutterPlugin,
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler {

    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private lateinit var downloadManager: FlowDownloadManager

    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null

    override fun onAttachedToEngine(
        flutterPluginBinding: FlutterPlugin.FlutterPluginBinding
    ) {
        methodChannel = MethodChannel(
            flutterPluginBinding.binaryMessenger,
            "flow_file_downloader/methods"
        )

        eventChannel = EventChannel(
            flutterPluginBinding.binaryMessenger,
            "flow_file_downloader/events"
        )

        downloadManager = FlowDownloadManager(
            flutterPluginBinding.applicationContext
        ) { event ->
            mainHandler.post {
                eventSink?.success(event)
            }
        }

        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    override fun onMethodCall(
        call: MethodCall,
        result: MethodChannel.Result
    ) {
        try {
            when (call.method) {
                "initialize" -> result.success(null)

                "download" -> {
                    val args = call.arguments as? Map<*, *>
                        ?: throw IllegalArgumentException("Invalid arguments")

                    val headers = (args["headers"] as? Map<*, *>)
                        ?.mapNotNull { (key, value) ->
                            if (key is String && value is String) {
                                key to value
                            } else null
                        }?.toMap() ?: emptyMap()

                    downloadManager.download(
                        id = args["id"] as String,
                        fileName = args["fileName"] as String,
                        url = args["url"] as String,
                        directory = args["directory"] as? String,
                        headers = headers,
                        overwrite = args["overwrite"] as? Boolean ?: false
                    )

                    result.success(null)
                }

                "pause" -> {
                    downloadManager.pause(
                        call.argument<String>("taskId")
                            ?: throw IllegalArgumentException("Missing taskId")
                    )
                    result.success(null)
                }

                "resume" -> {
                    downloadManager.resume(
                        call.argument<String>("taskId")
                            ?: throw IllegalArgumentException("Missing taskId")
                    )
                    result.success(null)
                }

                "cancel" -> {
                    downloadManager.cancel(
                        call.argument<String>("taskId")
                            ?: throw IllegalArgumentException("Missing taskId")
                    )
                    result.success(null)
                }

                "cancelAll" -> {
                    downloadManager.cancelAll()
                    result.success(null)
                }

                "retry" -> {
                    downloadManager.retry(
                        call.argument<String>("taskId")
                            ?: throw IllegalArgumentException("Missing taskId")
                    )
                    result.success(null)
                }

                "getDownloads" -> {
                    result.success(downloadManager.getDownloads())
                }

                else -> result.notImplemented()
            }
        } catch (error: Exception) {
            result.error(
                "DOWNLOAD_ERROR",
                error.message,
                null
            )
        }
    }

    override fun onListen(
        arguments: Any?,
        events: EventChannel.EventSink
    ) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onDetachedFromEngine(
        binding: FlutterPlugin.FlutterPluginBinding
    ) {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        downloadManager.dispose()
        eventSink = null
    }
}