package com.lemex.lemex

import com.lemex.lemex.engine.EngineHost
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : FlutterActivity() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private lateinit var host: EngineHost

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        host = EngineHost(applicationContext)

        // Save the stack trace of any crash so the app can show it on the next launch.
        val crashFile = java.io.File(applicationContext.filesDir, "last_crash.txt")
        val prevHandler = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { t, e ->
            try {
                crashFile.writeText("thread=${t.name}\n" + android.util.Log.getStackTraceString(e).take(6000))
            } catch (_: Throwable) {
            }
            prevHandler?.uncaughtException(t, e)
        }

        // In-flight marker: if the process dies mid-operation, the next launch reports what was running.
        val inflight = java.io.File(applicationContext.filesDir, "inflight.txt")
        fun mark(t: String?) {
            try {
                if (t == null) inflight.delete() else inflight.writeText("$t\n@${System.currentTimeMillis()}")
            } catch (_: Throwable) {
            }
        }

        // Diagnostic: CloudStream plugins (e.g. Anime4up) call android.webkit.CookieManager when a site
        // answers 403. Touch it once on the main thread; if that kills the process the marker tells us.
        val prevMark = if (inflight.exists()) inflight.readText() else ""
        if (!prevMark.contains("webview init")) {
            mark("webview init (CookieManager.getInstance)")
            android.os.Handler(android.os.Looper.getMainLooper()).post {
                try {
                    android.webkit.CookieManager.getInstance()
                } catch (e: Throwable) {
                    android.util.Log.e("Lemex", "WebView unavailable", e)
                }
                mark(null)
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lemex/engine")
            .setMethodCallHandler { call, result ->
                scope.launch {
                    try {
                        val out: Any? = when (call.method) {
                            "info" -> host.info()
                            "lastCrash" -> {
                                if (crashFile.exists()) {
                                    val t = crashFile.readText()
                                    crashFile.delete()
                                    t
                                } else {
                                    val info = exitInfo()
                                    val f = if (inflight.exists()) inflight.readText() else null
                                    inflight.delete()
                                    if (info == null && f == null) null
                                    else (info ?: "Previous run ended abnormally") +
                                        (if (f != null) "\nWas running: $f" else "")
                                }
                            }
                            "crumb" -> {
                                mark(call.argument<String>("text"))
                                true
                            }
                            "load" -> {
                                mark("load ${call.argument<String>("id")} (${call.argument<String>("kind")})")
                                host.load(
                                    call.argument<String>("id")!!,
                                    call.argument<String>("kind")!!,
                                    call.argument<String>("path")!!,
                                )
                                mark(null)
                                true
                            }
                            "unload" -> {
                                host.unload(call.argument<String>("id")!!)
                                true
                            }
                            "call" -> {
                                mark("call ${call.argument<String>("id")} ${call.argument<String>("method")} ${(call.argument<String>("args") ?: "").take(200)}")
                                val r = host.call(
                                    call.argument<String>("id")!!,
                                    call.argument<String>("method")!!,
                                    call.argument<String>("args") ?: "{}",
                                )
                                mark(null)
                                r
                            }
                            else -> null
                        }
                        withContext(Dispatchers.Main) {
                            if (call.method == "info" || call.method == "lastCrash" || call.method == "load" ||
                                call.method == "unload" || call.method == "call" || call.method == "crumb"
                            ) {
                                result.success(out)
                            } else {
                                result.notImplemented()
                            }
                        }
                    } catch (e: Throwable) {
                        mark(null)
                        val msg = (e.message ?: e.javaClass.simpleName)
                        withContext(Dispatchers.Main) {
                            result.error("engine", msg, null)
                        }
                    }
                }
            }
    }

    override fun onDestroy() {
        scope.coroutineContext[kotlinx.coroutines.Job]?.cancel()
        super.onDestroy()
    }

    /** Why did the previous process die? (native crash, out-of-memory kill, ANR ...) Android 11+. */
    private fun exitInfo(): String? {
        if (android.os.Build.VERSION.SDK_INT < 30) return null
        return try {
            val am = getSystemService(ACTIVITY_SERVICE) as android.app.ActivityManager
            val list = am.getHistoricalProcessExitReasons(packageName, 0, 5)
            val prefs = getSharedPreferences("lemex_exit", MODE_PRIVATE)
            val seen = prefs.getLong("seen", 0)
            val newest = list.maxOfOrNull { it.timestamp } ?: return null
            prefs.edit().putLong("seen", newest).apply()
            val i = list.filter { it.timestamp > seen }.maxByOrNull { it.timestamp } ?: return null
            val name = when (i.reason) {
                android.app.ApplicationExitInfo.REASON_CRASH -> "CRASH (java)"
                android.app.ApplicationExitInfo.REASON_CRASH_NATIVE -> "CRASH_NATIVE"
                android.app.ApplicationExitInfo.REASON_ANR -> "ANR (app froze)"
                android.app.ApplicationExitInfo.REASON_LOW_MEMORY -> "LOW_MEMORY (killed: out of RAM)"
                android.app.ApplicationExitInfo.REASON_SIGNALED -> "SIGNALED (killed by signal ${i.status}; 9 = out of RAM or force stop)"
                android.app.ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE -> "EXCESSIVE_RESOURCE_USAGE"
                android.app.ApplicationExitInfo.REASON_INITIALIZATION_FAILURE -> "INITIALIZATION_FAILURE"
                android.app.ApplicationExitInfo.REASON_UNKNOWN -> "UNKNOWN"
                else -> return null
            }
            var trace = ""
            if (i.reason == android.app.ApplicationExitInfo.REASON_CRASH_NATIVE ||
                i.reason == android.app.ApplicationExitInfo.REASON_ANR
            ) {
                try {
                    i.traceInputStream?.use { st ->
                        val b = st.readBytes()
                        trace = String(CharArray(b.size) { k ->
                            val c = b[k].toInt() and 0xff
                            if (c in 32..126 || c == 10) c.toChar() else '.'
                        }).replace(Regex("\\.{3,}"), " ").take(4500)
                    }
                } catch (_: Throwable) {
                }
            }
            "Previous run ended: $name\nstatus=${i.status} importance=${i.importance} " +
                "pss=${i.pss / 1024}MB rss=${i.rss / 1024}MB\n${i.description ?: ""}\n$trace"
        } catch (e: Throwable) {
            null
        }
    }
}
