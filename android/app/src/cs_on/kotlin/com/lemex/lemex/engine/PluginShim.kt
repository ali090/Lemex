// Stand-ins for the plugin base classes that the CloudStream *app* (not its library)
// defines. A .cs3 plugin's dex references them by name, so they must exist at runtime.
// If the build ever reports "Duplicate class com.lagradost.cloudstream3.plugins.*",
// the library already ships them: delete this file.

package com.lagradost.cloudstream3.plugins

import android.content.Context
import android.content.res.Resources
import android.util.Log
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.MainAPI
import com.lagradost.cloudstream3.utils.ExtractorApi

@Retention(AnnotationRetention.RUNTIME)
@Target(AnnotationTarget.CLASS)
annotation class CloudstreamPlugin

abstract class BasePlugin {
    /** Set by the loader; mirrors the app's behaviour. */
    var filename: String? = null

    fun registerMainAPI(element: MainAPI) {
        Log.i("LemexCS", "Adding ${element.name} (${element.mainUrl}) MainAPI")
        try {
            element.javaClass.methods.firstOrNull { it.name == "setSourcePlugin" }
                ?.invoke(element, filename)
        } catch (_: Throwable) {
        }
        synchronized(APIHolder.allProviders) { APIHolder.allProviders.add(element) }
    }

    fun registerExtractorAPI(element: ExtractorApi) {
        try {
            val kt = Class.forName("com.lagradost.cloudstream3.utils.ExtractorApiKt")
            @Suppress("UNCHECKED_CAST")
            val list = kt.getMethod("getExtractorApis").invoke(null) as MutableList<Any>
            list.add(element)
        } catch (t: Throwable) {
            Log.w("LemexCS", "registerExtractorAPI failed: $t")
        }
    }

    open fun beforeUnload() {}

    open fun load() {}
}

abstract class Plugin : BasePlugin() {
    open fun load(context: Context) {}

    var resources: Resources? = null
    var openSettings: ((context: Context) -> Unit)? = null
}
