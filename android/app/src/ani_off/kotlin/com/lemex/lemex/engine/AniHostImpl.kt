package com.lemex.lemex.engine

import android.content.Context
import org.json.JSONObject

object AniHostImpl : AniHost {
    override val available = false
    override suspend fun load(ctx: Context, id: String, path: String) {
        throw UnsupportedOperationException("Aniyomi support is disabled (lemex.aniyomi=true to enable)")
    }
    override fun unload(id: String) {}
    override suspend fun call(id: String, method: String, args: JSONObject): String =
        throw UnsupportedOperationException("Aniyomi support is disabled")
}
