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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lemex/engine")
            .setMethodCallHandler { call, result ->
                scope.launch {
                    try {
                        val out: Any? = when (call.method) {
                            "info" -> host.info()
                            "load" -> {
                                host.load(
                                    call.argument<String>("id")!!,
                                    call.argument<String>("kind")!!,
                                    call.argument<String>("path")!!,
                                )
                                true
                            }
                            "unload" -> {
                                host.unload(call.argument<String>("id")!!)
                                true
                            }
                            "call" -> host.call(
                                call.argument<String>("id")!!,
                                call.argument<String>("method")!!,
                                call.argument<String>("args") ?: "{}",
                            )
                            else -> null
                        }
                        withContext(Dispatchers.Main) {
                            if (call.method == "info" || call.method == "load" ||
                                call.method == "unload" || call.method == "call"
                            ) {
                                result.success(out)
                            } else {
                                result.notImplemented()
                            }
                        }
                    } catch (e: Throwable) {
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
}
