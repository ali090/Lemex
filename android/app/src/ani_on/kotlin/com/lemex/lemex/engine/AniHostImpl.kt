package com.lemex.lemex.engine

import android.app.Application
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import eu.kanade.tachiyomi.animesource.AnimeCatalogueSource
import eu.kanade.tachiyomi.animesource.AnimeSource
import eu.kanade.tachiyomi.animesource.AnimeSourceFactory
import eu.kanade.tachiyomi.animesource.model.AnimeFilterList
import eu.kanade.tachiyomi.animesource.model.SAnime
import eu.kanade.tachiyomi.animesource.model.SEpisode
import eu.kanade.tachiyomi.animesource.model.Video
import eu.kanade.tachiyomi.animesource.online.AnimeHttpSource
import eu.kanade.tachiyomi.network.NetworkHelper
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import org.json.JSONArray
import org.json.JSONObject
import uy.kohesive.injekt.Injekt
import uy.kohesive.injekt.api.fullType
import java.io.File
import java.lang.reflect.InvocationTargetException
import java.util.concurrent.ConcurrentHashMap

/**
 * Loads Aniyomi anime extensions (APKs) the same way Aniyomi does:
 *  - reads the manifest meta-data `tachiyomi.animeextension.class`,
 *  - opens the APK with a child-first class loader,
 *  - instantiates the AnimeSource / AnimeSourceFactory,
 * and maps the source to Lemex's JSON contract. The `eu.kanade.tachiyomi.*` API the
 * extensions are linked against is re-implemented in this app (see src/ani_on).
 */
object AniHostImpl : AniHost {
    override val available = true

    private val sources = ConcurrentHashMap<String, AnimeCatalogueSource>()
    @Volatile private var ready = false

    private fun setup(ctx: Context) {
        if (ready) return
        synchronized(this) {
            if (ready) return
            val app = ctx.applicationContext as Application
            Injekt.addSingleton(fullType<Application>(), app)
            Injekt.addSingleton(fullType<NetworkHelper>(), NetworkHelper(app))
            Injekt.addSingleton(
                fullType<Json>(),
                Json { ignoreUnknownKeys = true; isLenient = true },
            )
            val prev = Thread.getDefaultUncaughtExceptionHandler()
            Thread.setDefaultUncaughtExceptionHandler { t, e ->
                // Extension code running on worker threads must not take the whole app down.
                if (t.name == "main" || t.name.startsWith("io.flutter")) prev?.uncaughtException(t, e)
                else android.util.Log.e("Lemex", "Uncaught in ${t.name}", e)
            }
            ready = true
        }
    }

    override suspend fun load(ctx: Context, id: String, path: String) {
        withContext(Dispatchers.IO) {
            setup(ctx)
            val pm = ctx.packageManager
            val archive = pm.getPackageArchiveInfo(path, PackageManager.GET_META_DATA)
                ?: error("Not a valid APK: $path")
            val pkg = archive.packageName
            fun vc(p: android.content.pm.PackageInfo): Long =
                if (Build.VERSION.SDK_INT >= 28) p.longVersionCode else p.versionCode.toLong()

            var inst: android.content.pm.PackageInfo? = try {
                pm.getPackageInfo(pkg, PackageManager.GET_META_DATA)
            } catch (_: PackageManager.NameNotFoundException) {
                null
            }
            if (inst == null || vc(inst) != vc(archive)) {
                // Same as Aniyomi: install the extension as a real package (Android asks to confirm).
                ApkInstaller.install(ctx, path, pkg)
                inst = pm.getPackageInfo(pkg, PackageManager.GET_META_DATA)
            }
            val ai = inst.applicationInfo ?: error("Installed package has no application info")
            val classes = ai.metaData?.getString("tachiyomi.animeextension.class")
                ?: error("Not an Aniyomi anime extension (no tachiyomi.animeextension.class). pkg=$pkg")
            val loader = ChildFirstClassLoader(ai.sourceDir, ai.nativeLibraryDir, ctx.classLoader)
            val found = ArrayList<AnimeSource>()
            for (raw in classes.split(";").map { it.trim() }.filter { it.isNotEmpty() }) {
                val name = if (raw.startsWith(".")) pkg + raw else raw
                val inst = try {
                    Class.forName(name, false, loader).getDeclaredConstructor().newInstance()
                } catch (e: InvocationTargetException) {
                    throw RuntimeException("Extension init failed: ${e.targetException}", e.targetException)
                } catch (e: LinkageError) {
                    throw RuntimeException("Extension is not compatible with Lemex's Aniyomi layer: $e", e)
                }
                when (inst) {
                    is AnimeSourceFactory -> found.addAll(inst.createSources())
                    is AnimeSource -> found.add(inst)
                    else -> error("$name is not an AnimeSource")
                }
            }
            val cat = found.filterIsInstance<AnimeCatalogueSource>()
            if (cat.isEmpty()) error("The extension exposes no catalogue source")
            // Multi-language extensions: prefer Arabic, then English, then the first.
            sources[id] = cat.firstOrNull { it.lang == "ar" }
                ?: cat.firstOrNull { it.lang == "en" || it.lang == "all" }
                ?: cat.first()
        }
    }

    override fun unload(id: String) {
        sources.remove(id)
    }

    override suspend fun call(id: String, method: String, args: JSONObject): String =
        withContext(Dispatchers.IO) {
            val s = sources[id] ?: error("Aniyomi source is not loaded: $id")
            try {
                when (method) {
                    "sections" -> sections(s)
                    "section" -> page(
                        if (args.getString("id") == "latest") s.getLatestUpdates(args.optInt("page", 1))
                        else s.getPopularAnime(args.optInt("page", 1)),
                    )
                    "search" -> page(
                        s.getSearchAnime(args.optInt("page", 1), args.getString("query"), AnimeFilterList()),
                    )
                    "detail" -> detail(s, args.getString("id"))
                    "media" -> media(s, args.getString("chapterId"))
                    else -> error("Unknown method: $method")
                }
            } catch (e: LinkageError) {
                throw RuntimeException("Extension/API mismatch: $e", e)
            }
        }

    private fun enc(u: String): String {
        if (u.all { it.code in 0x21..0x7e }) return u
        val sb = StringBuilder()
        for (ch in u) {
            if (ch.code in 0x21..0x7e) sb.append(ch)
            else for (b in ch.toString().toByteArray(Charsets.UTF_8)) sb.append('%').append("%02X".format(b.toInt() and 0xff))
        }
        return sb.toString()
    }

    private fun sections(s: AnimeCatalogueSource): String {
        val a = JSONArray()
        a.put(JSONObject().put("id", "popular").put("label", "Popular"))
        if (s.supportsLatest) a.put(JSONObject().put("id", "latest").put("label", "Latest"))
        return a.toString()
    }

    private fun page(p: eu.kanade.tachiyomi.animesource.model.AnimesPage): String {
        val items = JSONArray()
        for (a in p.animes) {
            items.put(
                JSONObject()
                    .put("id", enc(a.url))
                    .put("title", a.title)
                    .put("cover", a.thumbnail_url)
                    .put("type", "video"),
            )
        }
        return JSONObject().put("items", items).put("hasMore", p.hasNextPage).toString()
    }

    private suspend fun detail(s: AnimeCatalogueSource, url: String): String {
        val a = SAnime.create().apply { this.url = url }
        val upd = s.getAnimeEpisodeUpdate(a, emptyList(), true, true)
        val d = upd.anime
        val ch = JSONArray()
        for (e in upd.episodes) ch.put(JSONObject().put("id", enc(e.url)).put("title", e.name))
        val tags = JSONArray()
        d.getGenres()?.forEach { tags.put(it) }
        return JSONObject()
            .put("id", url)
            .put("title", d.title)
            .put("cover", d.thumbnail_url)
            .put("description", d.description)
            .put("tags", tags)
            .put("type", "video")
            .put("chapters", ch)
            .toString()
    }

    private suspend fun media(s: AnimeCatalogueSource, url: String): String {
        val ep = SEpisode.create().apply { this.url = url }
        var vids: List<Video> = emptyList()
        val errs = ArrayList<String>()
        var hosterCount = 0
        try {
            val out = ArrayList<Video>()
            for (h in s.getHosterList(ep)) {
                hosterCount++
                try {
                    out.addAll(s.getVideoList(h))
                } catch (e: UnsupportedOperationException) {
                    throw e
                } catch (e: Exception) {
                    errs.add("${h.hosterName}: ${e.javaClass.simpleName} ${e.message}".take(160))
                }
            }
            vids = out
        } catch (e: UnsupportedOperationException) {
            if (s is AnimeHttpSource) vids = s.getVideoList(ep) else throw e
        }
        if (vids.isEmpty() && s is AnimeHttpSource) {
            vids = try { s.getVideoList(ep) } catch (e: Exception) {
                errs.add("legacy: ${e.javaClass.simpleName} ${e.message}".take(160)); emptyList()
            }
        }
        val streams = JSONArray()
        val subs = JSONArray()
        val seen = HashSet<String>()
        for (v0 in vids) {
            var v: Video = v0
            if (v.videoUrl.isEmpty() && s is AnimeHttpSource) {
                v = try { s.resolveVideo(v) ?: v } catch (_: Exception) { v }
            }
            val u = v.videoUrl
            if (u.isBlank() || !seen.add(u)) continue
            val h = JSONObject()
            v.headers?.let { hh -> for (i in 0 until hh.size) h.put(hh.name(i), hh.value(i)) }
            val label = v.videoTitle.ifBlank { v.resolution?.let { "${it}p" } ?: "Auto" }
            streams.put(JSONObject().put("url", u).put("label", label).put("headers", h))
            for (t in v.subtitleTracks) subs.put(JSONObject().put("url", t.url).put("lang", t.lang))
        }
        if (streams.length() == 0) error("No playable video (hosters=$hosterCount, videos=${vids.size}) ${errs.joinToString(" | ")}")
        return JSONObject().put("kind", "video").put("streams", streams).put("subtitles", subs).toString()
    }
}
