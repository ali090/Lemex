package com.lemex.lemex.engine

import android.content.Context
import okhttp3.OkHttpClient
import org.json.JSONObject
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit

/** Implemented twice (see src/cs_on and src/cs_off) to keep CloudStream optional. */
interface CsHost {
    val available: Boolean
    suspend fun load(ctx: Context, id: String, path: String)
    fun unload(id: String)
    suspend fun call(id: String, method: String, args: JSONObject): String
}

interface AniHost {
    val available: Boolean
    suspend fun load(ctx: Context, id: String, path: String)
    fun unload(id: String)
    suspend fun call(id: String, method: String, args: JSONObject): String
}

/**
 * Keeps track of loaded sources and routes calls to the right runtime:
 *  - kind "js"  -> QuickJS (JsRuntime)
 *  - kind "cs3" -> CloudStream plugin host (CsHostImpl)
 */
class EngineHost(private val ctx: Context) {
    private val http: OkHttpClient = OkHttpClient.Builder()
        .followRedirects(true)
        .followSslRedirects(true)
        .connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(40, TimeUnit.SECONDS)
        .build()

    private val js = JsRuntime(http)
    private val jsCode = ConcurrentHashMap<String, String>()
    private val kinds = ConcurrentHashMap<String, String>()

    fun info(): Map<String, Any> = mapOf(
        "js" to true,
        "cloudstream" to CsHostImpl.available,
        "aniyomi" to AniHostImpl.available,
    )

    suspend fun load(id: String, kind: String, path: String) {
        when (kind) {
            "js" -> {
                jsCode[id] = File(path).readText()
                kinds[id] = kind
            }
            "cs3" -> {
                CsHostImpl.load(ctx, id, path)
                kinds[id] = kind
            }
            "apk" -> {
                AniHostImpl.load(ctx, id, path)
                kinds[id] = kind
            }
            else -> error("Unknown source kind: $kind")
        }
    }

    fun unload(id: String) {
        jsCode.remove(id)
        kinds.remove(id)
        CsHostImpl.unload(id)
        AniHostImpl.unload(id)
    }

    suspend fun call(id: String, method: String, argsJson: String): String {
        return when (kinds[id]) {
            "js" -> js.call(jsCode[id]!!, method, argsJson)
            "cs3" -> CsHostImpl.call(id, method, JSONObject(argsJson))
            "apk" -> AniHostImpl.call(id, method, JSONObject(argsJson))
            else -> error("Source is not loaded: $id")
        }
    }
}
