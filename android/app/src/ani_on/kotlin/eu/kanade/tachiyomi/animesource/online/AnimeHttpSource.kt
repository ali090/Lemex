package eu.kanade.tachiyomi.animesource.online

import eu.kanade.tachiyomi.animesource.AnimeCatalogueSource
import eu.kanade.tachiyomi.animesource.model.AnimeFilterList
import android.graphics.Bitmap
import eu.kanade.tachiyomi.animesource.model.AnimeRelation
import eu.kanade.tachiyomi.animesource.model.AnimesPage
import eu.kanade.tachiyomi.animesource.model.Hoster
import eu.kanade.tachiyomi.animesource.model.HttpServer
import eu.kanade.tachiyomi.animesource.model.SAnimeEpisodeUpdate
import eu.kanade.tachiyomi.animesource.model.SAnimeSeasonUpdate
import eu.kanade.tachiyomi.animesource.model.ThumbnailInfo
import eu.kanade.tachiyomi.animesource.model.SAnime
import eu.kanade.tachiyomi.animesource.model.SEpisode
import eu.kanade.tachiyomi.animesource.model.Video
import eu.kanade.tachiyomi.network.GET
import eu.kanade.tachiyomi.network.NetworkHelper
import eu.kanade.tachiyomi.network.asObservableSuccess
import eu.kanade.tachiyomi.network.awaitSuccess
import kotlinx.coroutines.suspendCancellableCoroutine
import okhttp3.Headers
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import rx.Observable
import uy.kohesive.injekt.Injekt
import uy.kohesive.injekt.api.get
import java.net.URI
import java.security.MessageDigest
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

suspend fun <T> Observable<T>.awaitSingleCompat(): T = suspendCancellableCoroutine { cont ->
    val sub = this.single().subscribe(
        { v -> if (cont.isActive) cont.resume(v) },
        { e -> if (cont.isActive) cont.resumeWithException(e) },
    )
    cont.invokeOnCancellation { sub.unsubscribe() }
}

abstract class AnimeHttpSource : AnimeCatalogueSource {

    protected val network: NetworkHelper by lazy { Injekt.get<NetworkHelper>() }

    abstract val baseUrl: String

    open val versionId = 1

    abstract override val lang: String

    override val supportsRelatedAnime: Boolean get() = false

    override val id: Long by lazy { generateId(name, lang, versionId) }

    val headers: Headers by lazy { headersBuilder().build() }

    open val client: OkHttpClient
        get() = network.client

    protected fun generateId(name: String, lang: String, versionId: Int): Long {
        val key = "${name.lowercase()}/$lang/$versionId"
        val bytes = MessageDigest.getInstance("MD5").digest(key.toByteArray())
        return (0..7).map { bytes[it].toLong() and 0xff shl 8 * (7 - it) }.reduce(Long::or) and Long.MAX_VALUE
    }

    protected open fun headersBuilder() = Headers.Builder().apply {
        add("User-Agent", network.defaultUserAgentProvider())
    }

    override fun toString() = "$name (${lang.uppercase()})"

    // ---- popular
    override suspend fun getPopularAnime(page: Int): AnimesPage = fetchPopularAnime(page).awaitSingleCompat()

    open fun fetchPopularAnime(page: Int): Observable<AnimesPage> =
        client.newCall(popularAnimeRequest(page)).asObservableSuccess().map { popularAnimeParse(it) }

    protected abstract fun popularAnimeRequest(page: Int): Request
    protected abstract fun popularAnimeParse(response: Response): AnimesPage

    // ---- search
    override suspend fun getSearchAnime(page: Int, query: String, filters: AnimeFilterList): AnimesPage =
        fetchSearchAnime(page, query, filters).awaitSingleCompat()

    open fun fetchSearchAnime(page: Int, query: String, filters: AnimeFilterList): Observable<AnimesPage> =
        client.newCall(searchAnimeRequest(page, query, filters)).asObservableSuccess().map { searchAnimeParse(it) }

    protected abstract fun searchAnimeRequest(page: Int, query: String, filters: AnimeFilterList): Request
    protected abstract fun searchAnimeParse(response: Response): AnimesPage

    // ---- latest
    override suspend fun getLatestUpdates(page: Int): AnimesPage = fetchLatestUpdates(page).awaitSingleCompat()

    open fun fetchLatestUpdates(page: Int): Observable<AnimesPage> =
        client.newCall(latestUpdatesRequest(page)).asObservableSuccess().map { latestUpdatesParse(it) }

    protected abstract fun latestUpdatesRequest(page: Int): Request
    protected abstract fun latestUpdatesParse(response: Response): AnimesPage

    // ---- details
    open suspend fun getAnimeDetails(anime: SAnime): SAnime = fetchAnimeDetails(anime).awaitSingleCompat()

    open fun fetchAnimeDetails(anime: SAnime): Observable<SAnime> =
        client.newCall(animeDetailsRequest(anime)).asObservableSuccess().map { animeDetailsParse(it).apply { initialized = true } }

    open fun animeDetailsRequest(anime: SAnime): Request = GET(baseUrl + anime.url, headers)
    protected abstract fun animeDetailsParse(response: Response): SAnime

    // ---- episodes
    open suspend fun getEpisodeList(anime: SAnime): List<SEpisode> = fetchEpisodeList(anime).awaitSingleCompat()

    open fun fetchEpisodeList(anime: SAnime): Observable<List<SEpisode>> {
        return if (anime.status != SAnime.LICENSED) {
            client.newCall(episodeListRequest(anime)).asObservableSuccess().map { episodeListParse(it) }
        } else {
            Observable.error(Exception("Licensed - No episodes to show"))
        }
    }

    protected open fun episodeListRequest(anime: SAnime): Request = GET(baseUrl + anime.url, headers)
    protected abstract fun episodeListParse(response: Response): List<SEpisode>

    // ---- hosters / videos (new API) with fallbacks to the legacy (v14) API
    override suspend fun getHosterList(episode: SEpisode): List<Hoster> =
        client.newCall(hosterListRequest(episode)).awaitSuccess().use { hosterListParse(it) }

    protected open fun hosterListRequest(episode: SEpisode): Request = videoListRequest(episode)

    protected open fun hosterListParse(response: Response): List<Hoster> =
        listOf(Hoster(hosterName = "", videoList = videoListParse(response)))

    override suspend fun getVideoList(hoster: Hoster): List<Video> {
        hoster.videoList?.let { return it }
        return client.newCall(videoListRequest(hoster)).awaitSuccess().use { videoListParse(it, hoster) }
    }

    protected open fun videoListRequest(hoster: Hoster): Request = GET(hoster.hosterUrl, headers)

    protected open fun videoListParse(response: Response, hoster: Hoster): List<Video> =
        throw UnsupportedOperationException("videoListParse(response, hoster) is not implemented")

    // legacy
    open suspend fun getVideoList(episode: SEpisode): List<Video> =
        fetchVideoList(episode).awaitSingleCompat()

    open fun fetchVideoList(episode: SEpisode): Observable<List<Video>> =
        client.newCall(videoListRequest(episode)).asObservableSuccess().map { videoListParse(it) }

    protected open fun videoListRequest(episode: SEpisode): Request = GET(baseUrl + episode.url, headers)

    protected open fun videoListParse(response: Response): List<Video> =
        throw UnsupportedOperationException("videoListParse is not implemented")

    open suspend fun getVideoUrl(video: Video): String = fetchVideoUrl(video).awaitSingleCompat()

    open fun fetchVideoUrl(video: Video): Observable<String> =
        client.newCall(videoUrlRequest(video)).asObservableSuccess().map { videoUrlParse(it) }

    protected open fun videoUrlRequest(video: Video): Request = GET(video.url, headers)
    protected open fun videoUrlParse(response: Response): String =
        throw UnsupportedOperationException("videoUrlParse is not implemented")

    open suspend fun resolveVideo(video: Video): Video? {
        if (video.videoUrl.isNotEmpty()) return video
        val u = getVideoUrl(video)
        return video.copy(videoUrl = u)
    }

    open suspend fun getVideoThumbnails(video: Video): ThumbnailInfo? = null
    open suspend fun getImageTile(url: String): Bitmap? = null
    open fun createHttpServer(): HttpServer? = null
    open fun getHomeUrl(): String = baseUrl
    open fun List<Hoster>.sortHosters(): List<Hoster> = this
    protected open fun List<Video>.sortVideos(): List<Video> = this

    // ---- seasons / updates
    open suspend fun getSeasonList(anime: SAnime): List<SAnime> = emptyList()

    override suspend fun getAnimeEpisodeUpdate(
        anime: SAnime,
        episodes: List<SEpisode>,
        fetchDetails: Boolean,
        fetchEpisodes: Boolean,
    ): SAnimeEpisodeUpdate {
        val a = if (fetchDetails) getAnimeDetails(anime) else anime
        val e = if (fetchEpisodes) getEpisodeList(anime) else episodes
        return SAnimeEpisodeUpdate(a, e)
    }

    override suspend fun getAnimeSeasonUpdate(
        anime: SAnime,
        seasons: List<SAnime>,
        fetchDetails: Boolean,
        fetchSeasons: Boolean,
    ): SAnimeSeasonUpdate {
        val a = if (fetchDetails) getAnimeDetails(anime) else anime
        val s = if (fetchSeasons) getSeasonList(anime) else seasons
        return SAnimeSeasonUpdate(a, s)
    }

    override suspend fun getRelatedAnimeList(anime: SAnime): List<AnimeRelation> = emptyList()

    // ---- misc
    fun SAnime.setUrlWithoutDomain(url: String) {
        this.url = getUrlWithoutDomain(url)
    }

    fun SEpisode.setUrlWithoutDomain(url: String) {
        this.url = getUrlWithoutDomain(url)
    }

    private fun getUrlWithoutDomain(orig: String): String {
        return try {
            val uri = URI(orig.replace(" ", "%20"))
            var out = uri.path
            if (uri.query != null) out += "?" + uri.query
            if (uri.fragment != null) out += "#" + uri.fragment
            encodeNonAscii(out)
        } catch (e: Exception) {
            orig
        }
    }

    private fun encodeNonAscii(v: String): String {
        if (v.all { it.code in 0x21..0x7e }) return v
        val sb = StringBuilder()
        for (ch in v) {
            if (ch.code in 0x21..0x7e) sb.append(ch)
            else for (b in ch.toString().toByteArray(Charsets.UTF_8)) sb.append('%').append("%02X".format(b.toInt() and 0xff))
        }
        return sb.toString()
    }

    open fun getAnimeUrl(anime: SAnime): String = animeDetailsRequest(anime).url.toString()
    open fun getEpisodeUrl(episode: SEpisode): String = baseUrl + episode.url
    open fun prepareNewEpisode(episode: SEpisode, anime: SAnime) {}
    override fun getFilterList() = AnimeFilterList()
}
