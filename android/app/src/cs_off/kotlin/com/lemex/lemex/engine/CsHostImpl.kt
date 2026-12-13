package com.lemex.lemex.engine

import android.content.Context
import org.json.JSONObject

/**
 * Used when CloudStream support is disabled (default).
 * To enable it set `lemex.cloudstream=true` in android/gradle.properties.
 */
object CsHostImpl : CsHost {
    override val available = false

    override suspend fun load(ctx: Context, id: String, path: String) {
        throw UnsupportedOperationException(
            "CloudStream support is disabled in this build " +
                "(set lemex.cloudstream=true in android/gradle.properties and rebuild)"
        )
    }

    override fun unload(id: String) {}

    override suspend fun call(id: String, method: String, args: JSONObject): String {
        throw UnsupportedOperationException("CloudStream support is disabled in this build")
    }
}
