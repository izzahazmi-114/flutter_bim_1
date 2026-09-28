package com.bimapp.msl

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import android.os.Build
import java.io.File
import java.io.PrintWriter
import java.io.StringWriter
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Captures crashes so they can be shown on the next launch — useful when the
 * phone cannot be connected to `adb logcat`.
 *  - Java/Kotlin crashes: stack trace written by an uncaught-exception handler.
 *  - Native crashes (Android 11+): read back from ApplicationExitInfo.
 */
object CrashReporter {
    private const val FILE = "last_crash.txt"
    private const val PREFS = "crash_reporter"

    fun install(context: Context) {
        val appContext = context.applicationContext
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, error ->
            try {
                val sw = StringWriter()
                error.printStackTrace(PrintWriter(sw))
                File(appContext.filesDir, FILE).writeText(
                    "${header()}\nJava crash on thread \"${thread.name}\"\n\n$sw"
                )
            } catch (_: Throwable) {
            }
            previous?.uncaughtException(thread, error)
        }
    }

    /** Returns the report of the previous crash (if any) and forgets it. */
    fun takeLastCrash(context: Context): String? {
        val parts = mutableListOf<String>()
        val file = File(context.filesDir, FILE)
        if (file.exists()) {
            parts += file.readText()
            file.delete()
        }
        nativeCrash(context)?.let { parts += it }
        return parts.takeIf { it.isNotEmpty() }?.joinToString("\n\n----\n\n")
    }

    private fun nativeCrash(context: Context): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        return try {
            val am = context.getSystemService(ActivityManager::class.java)
            val info = am.getHistoricalProcessExitReasons(context.packageName, 0, 1).firstOrNull() ?: return null
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            if (info.timestamp <= prefs.getLong("seen", 0)) return null
            prefs.edit().putLong("seen", info.timestamp).apply()
            if (info.reason != ApplicationExitInfo.REASON_CRASH_NATIVE &&
                info.reason != ApplicationExitInfo.REASON_CRASH &&
                info.reason != ApplicationExitInfo.REASON_ANR
            ) return null

            val kind = when (info.reason) {
                ApplicationExitInfo.REASON_CRASH_NATIVE -> "Native crash"
                ApplicationExitInfo.REASON_ANR -> "App not responding (ANR)"
                else -> "Crash"
            }
            // The native tombstone is binary; its readable strings (signal,
            // abort message, library and function names) are what we need.
            val trace = info.traceInputStream?.use { it.readBytes() }?.let(::readableStrings)
            "${header(info.timestamp)}\n$kind: ${info.description ?: ""}\n\n${trace ?: "(no trace)"}"
        } catch (_: Throwable) {
            null
        }
    }

    private fun readableStrings(bytes: ByteArray): String {
        val out = StringBuilder()
        val run = StringBuilder()
        var lines = 0
        for (b in bytes) {
            val c = b.toInt() and 0xff
            if (c in 32..126) {
                run.append(c.toChar())
            } else {
                if (run.length >= 6) {
                    out.append(run).append('\n')
                    if (++lines >= 80) break
                }
                run.setLength(0)
            }
        }
        return out.toString()
    }

    private fun header(time: Long = System.currentTimeMillis()): String {
        val date = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(Date(time))
        return "BIM Sign crash report · $date\n" +
            "Device: ${Build.MANUFACTURER} ${Build.MODEL} · Android ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})"
    }
}
