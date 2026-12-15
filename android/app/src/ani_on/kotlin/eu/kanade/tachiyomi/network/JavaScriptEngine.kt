package eu.kanade.tachiyomi.network

import android.content.Context
import com.dokar.quickjs.QuickJs
import kotlinx.coroutines.Dispatchers

class JavaScriptEngine(context: Context) {
    @Suppress("UNCHECKED_CAST")
    suspend fun <T> evaluate(script: String): T {
        val qjs = QuickJs.create(Dispatchers.Default)
        try {
            return qjs.evaluate<Any?>(script) as T
        } finally {
            qjs.close()
        }
    }
}
