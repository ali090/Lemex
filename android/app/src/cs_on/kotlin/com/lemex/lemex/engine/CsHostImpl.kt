package com.lemex.lemex.engine

import android.content.Context
import com.lagradost.cloudstream3.APIHolder
import com.lagradost.cloudstream3.MainAPI
import dalvik.system.PathClassLoader
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.lang.reflect.InvocationTargetException
import java.util.concurrent.ConcurrentHashMap
import java.util.zip.ZipFile

/**
 * Loads CloudStream `.cs3` plugins (a zip with `manifest.json` + `classes.dex`)
 * and maps their MainAPI to Lemex's simple JSON contract.
 *
 * Only a few stable MainAPI entry points are called directly
 * (mainPage, getMainPage, search, load, loadLinks); every data field is read
 * through reflection so small library version differences do not break the build.
 */
object CsHostImpl : CsHost {
    override val available = true

    private val apis = ConcurrentHashMap<String, MainAPI>()

    override suspend fun load(ctx: Context, id: String, path: String) {
        withContext(Dispatchers.IO) {
            val dexes = ArrayList<ByteArray>()
            var manifest: JSONObject? = null
            val names = ArrayList<String>()
            ZipFile(path).use { z ->
                val en = z.entries()
                while (en.hasMoreElements()) {
                    val e = en.nextElement()
                    names.add(e.name)
                    when {
                        e.name == "manifest.json" ->
                            manifest = JSONObject(z.getInputStream(e).bufferedReader().readText())
                        Regex("classes\\d*\\.dex").matches(e.name) ->
                            dexes.add(z.getInputStream(e).readBytes())
                    }
                }
            }
            val mf = manifest ?: error("manifest.json missing. Entries: $names")
            if (dexes.isEmpty()) error("No classes.dex in the plugin. Entries: $names")
            val className = mf.getString("pluginClassName")

            // Load the dex bytes from memory: no file on disk is ever opened for
            // execution, so Android 14's "writable dex" rule cannot interfere.
            val loader: ClassLoader = if (android.os.Build.VERSION.SDK_INT >= 26) {
                val bufs = Array(dexes.size) { i ->
                    java.nio.ByteBuffer.allocateDirect(dexes[i].size).apply { put(dexes[i]); flip() }
                }
                dalvik.system.InMemoryDexClassLoader(bufs, ctx.classLoader)
            } else {
                File(path).setReadOnly()
                PathClassLoader(path, ctx.classLoader)
            }
            val before = APIHolder.allProviders.toSet()
            val cls = try {
                loader.loadClass(className)
            } catch (e: ClassNotFoundException) {
                val extra = e.suppressed.joinToString("; ") { it.toString() }
                error("Class $className not found. dex=${dexes.size} entries=$names $extra")
            }
            val inst = cls.getDeclaredConstructor().newInstance()
            try {
                inst.javaClass.methods.firstOrNull { it.name == "setFilename" }?.invoke(inst, id)
            } catch (_: Throwable) {
            }
            try {
                try {
                    cls.getMethod("load", Context::class.java).invoke(inst, ctx)
                } catch (_: NoSuchMethodException) {
                    cls.getMethod("load").invoke(inst)
                }
            } catch (e: InvocationTargetException) {
                throw (e.targetException ?: e)
            }
            val added = APIHolder.allProviders.filter { it !in before }
            if (added.isEmpty()) error("The plugin registered no providers")
            apis[id] = added.first()
        }
    }

    override fun unload(id: String) {
        apis.remove(id)
    }

    // ------------------------------------------------------------------ calls

    override suspend fun call(id: String, method: String, args: JSONObject): String {
        val api = apis[id] ?: error("CloudStream source is not loaded: $id")
        return when (method) {
            "sections" -> sections(api)
            "section" -> section(api, args.getString("id"), args.optInt("page", 1))
            "search" -> search(api, args.getString("query"))
            "detail" -> detail(api, args.getString("id"))
            "media" -> media(api, args.getString("chapterId"))
            else -> error("Unknown method: $method")
        }
    }

    private fun sections(api: MainAPI): String {
        val arr = JSONArray()
        for (p in api.mainPage) {
            arr.put(JSONObject().put("id", p.data).put("label", p.name))
        }
        return arr.toString()
    }

    private suspend fun section(api: MainAPI, data: String, page: Int): String {
        val def = api.mainPage.firstOrNull { it.data == data } ?: error("Unknown section")
        val req = buildRequest(api, def)
        val resp = api.getMainPage(page, req) ?: return page(JSONArray(), false)
        val items = JSONArray()
        val lists = resp.prop("items") as? List<*> ?: emptyList<Any?>()
        for (l in lists) {
            val inner = l?.prop("list") as? List<*> ?: continue
            for (r in inner) if (r != null) items.put(searchItem(r))
        }
        return page(items, resp.prop("hasNext") == true)
    }

    private suspend fun search(api: MainAPI, query: String): String {
        val items = JSONArray()
        val res = api.search(query) ?: emptyList()
        for (r in res) items.put(searchItem(r as Any))
        return page(items, false)
    }

    private suspend fun detail(api: MainAPI, url: String): String {
        val r = api.load(url) as Any? ?: error("Nothing was returned for $url")
        val chapters = JSONArray()

        fun addEpisode(e: Any, fallbackIndex: Int) {
            val data = e.prop("data")?.toString() ?: return
            val name = e.prop("name")?.toString()
            val ep = e.prop("episode")?.toString()
            val season = e.prop("season")?.toString()
            val title = when {
                !name.isNullOrBlank() -> name
                ep != null -> (if (season != null) "S$season " else "") + "E$ep"
                else -> "#${fallbackIndex + 1}"
            }
            chapters.put(JSONObject().put("id", data).put("title", title))
        }

        when (val eps = r.prop("episodes")) {
            is List<*> -> eps.filterNotNull().forEachIndexed { i, e -> addEpisode(e, i) }
            is Map<*, *> -> {
                var i = 0
                for (v in eps.values) {
                    (v as? List<*>)?.filterNotNull()?.forEach { addEpisode(it, i++) }
                }
            }
            else -> {
                val dataUrl = r.prop("dataUrl")?.toString()
                if (dataUrl != null) {
                    chapters.put(JSONObject().put("id", dataUrl).put("title", r.prop("name")?.toString() ?: ""))
                }
            }
        }
        val tags = JSONArray()
        (r.prop("tags") as? List<*>)?.forEach { if (it != null) tags.put(it.toString()) }
        return JSONObject()
            .put("id", url)
            .put("title", r.prop("name")?.toString() ?: "")
            .put("cover", r.prop("posterUrl")?.toString())
            .put("description", r.prop("plot")?.toString())
            .put("tags", tags)
            .put("type", "video")
            .put("chapters", chapters)
            .toString()
    }

    private suspend fun media(api: MainAPI, data: String): String {
        val streams = JSONArray()
        val subs = JSONArray()
        api.loadLinks(
            data,
            false,
            { s: com.lagradost.cloudstream3.SubtitleFile ->
                subs.put(
                    JSONObject()
                        .put("url", s.prop("url")?.toString() ?: "")
                        .put("lang", (s.prop("lang") ?: s.prop("langTag"))?.toString() ?: "")
                )
                Unit
            },
            { l: com.lagradost.cloudstream3.utils.ExtractorLink ->
                val headers = JSONObject()
                (l.prop("headers") as? Map<*, *>)?.forEach { (k, v) ->
                    if (k != null && v != null) headers.put(k.toString(), v.toString())
                }
                val referer = l.prop("referer")?.toString()
                if (!referer.isNullOrBlank() && !headers.has("Referer")) headers.put("Referer", referer)
                val q = (l.prop("quality") as? Number)?.toInt() ?: 0
                val name = l.prop("name")?.toString() ?: l.prop("source")?.toString() ?: "Auto"
                streams.put(
                    JSONObject()
                        .put("url", l.prop("url")?.toString() ?: "")
                        .put("label", if (q > 0) "$name ${q}p" else name)
                        .put("headers", headers)
                )
                Unit
            },
        )
        return JSONObject()
            .put("kind", "video")
            .put("streams", streams)
            .put("subtitles", subs)
            .toString()
    }

    // ---------------------------------------------------------------- helpers

    private fun page(items: JSONArray, hasMore: Boolean) =
        JSONObject().put("items", items).put("hasMore", hasMore).toString()

    private fun searchItem(r: Any): JSONObject = JSONObject()
        .put("id", r.prop("url")?.toString() ?: "")
        .put("title", r.prop("name")?.toString() ?: "")
        .put("cover", r.prop("posterUrl")?.toString())
        .put("subtitle", r.prop("type")?.toString())
        .put("type", "video")

    /** Builds a MainPageRequest without depending on its exact constructor. */
    private fun buildRequest(api: MainAPI, def: Any): com.lagradost.cloudstream3.MainPageRequest {
        val cls = com.lagradost.cloudstream3.MainPageRequest::class.java
        val name = def.prop("name")?.toString() ?: ""
        val data = def.prop("data")?.toString() ?: ""
        val horizontal = def.prop("horizontalImages") == true
        for (c in cls.constructors) {
            val p = c.parameterTypes
            try {
                if (p.size == 3 && p[0] == String::class.java && p[1] == String::class.java &&
                    (p[2] == Boolean::class.javaPrimitiveType || p[2] == java.lang.Boolean::class.java)
                ) {
                    return c.newInstance(name, data, horizontal) as com.lagradost.cloudstream3.MainPageRequest
                }
            } catch (_: Exception) {
            }
        }
        error("Unsupported MainPageRequest constructor in this CloudStream library version")
    }

    /** Reads a Kotlin/Java property through its getter. */
    private fun Any.prop(name: String): Any? {
        val getter = "get" + name.replaceFirstChar { it.uppercase() }
        val isGetter = "is" + name.replaceFirstChar { it.uppercase() }
        val m = javaClass.methods.firstOrNull {
            it.parameterCount == 0 && (it.name == getter || it.name == isGetter || it.name == name)
        } ?: return null
        return try {
            m.invoke(this)
        } catch (_: Exception) {
            null
        }
    }
}
