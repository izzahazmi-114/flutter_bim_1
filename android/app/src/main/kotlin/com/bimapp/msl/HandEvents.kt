package com.bimapp.msl

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/** Forwards hand-landmark results from the camera thread to Dart. */
object HandEvents : EventChannel.StreamHandler {
    private val main = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    fun send(event: Map<String, Any>) {
        main.post { sink?.success(event) }
    }

    fun error(message: String) {
        main.post { sink?.error("hand_tracking", message, null) }
    }
}
