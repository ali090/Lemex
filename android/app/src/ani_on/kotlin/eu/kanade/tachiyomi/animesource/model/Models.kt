package eu.kanade.tachiyomi.animesource.model

import kotlinx.serialization.json.JsonObject
import okhttp3.Headers

enum class FetchType { Seasons, Episodes }

enum class AnimeUpdateStrategy { ALWAYS_UPDATE, ONLY_FETCH_ONCE }

enum class ChapterType { Opening, Ending, Recap, MixedOp, Other, Preview }

interface SAnime {
    var url: String
    var title: String
    var artist: String?
    var author: String?
    var description: String?
    var genre: String?
    var status: Int
    var thumbnail_url: String?
    var background_url: String?
    var update_strategy: AnimeUpdateStrategy
    var initialized: Boolean
    var fetch_type: FetchType
    var season_number: Double
    var memo: JsonObject

    fun getGenres(): List<String>? {
        val g = genre
        if (g.isNullOrBlank()) return null
        return g.split(",").map { it.trim() }.filterNot { it.isBlank() }.distinct()
    }

    fun copyFrom(other: SAnime) {
        if (other.author != null) author = other.author
        if (other.artist != null) artist = other.artist
        if (other.description != null) description = other.description
        if (other.genre != null) genre = other.genre
        if (other.thumbnail_url != null) thumbnail_url = other.thumbnail_url
        if (other.background_url != null) background_url = other.background_url
        status = other.status
        update_strategy = other.update_strategy
        if (!initialized) initialized = other.initialized
    }

    companion object {
        const val UNKNOWN = 0
        const val ONGOING = 1
        const val COMPLETED = 2
        const val LICENSED = 3
        const val PUBLISHING_FINISHED = 4
        const val CANCELLED = 5
        const val ON_HIATUS = 6

        fun create(): SAnime = SAnimeImpl()
    }
}

class SAnimeImpl : SAnime {
    override var url: String = ""
    override var title: String = ""
    override var artist: String? = null
    override var author: String? = null
    override var description: String? = null
    override var genre: String? = null
    override var status: Int = 0
    override var thumbnail_url: String? = null
    override var background_url: String? = null
    override var update_strategy: AnimeUpdateStrategy = AnimeUpdateStrategy.ALWAYS_UPDATE
    override var initialized: Boolean = false
    override var fetch_type: FetchType = FetchType.Episodes
    override var season_number: Double = -1.0
    override var memo: JsonObject = JsonObject(emptyMap())
}

interface SEpisode {
    var url: String
    var name: String
    var date_upload: Long
    var episode_number: Float
    var scanlator: String?
    var summary: String?
    var preview_url: String?
    var fillermark: Boolean
    var memo: JsonObject

    fun copyFrom(other: SEpisode) {
        name = other.name
        url = other.url
        date_upload = other.date_upload
        episode_number = other.episode_number
        scanlator = other.scanlator
        summary = other.summary
        preview_url = other.preview_url
        fillermark = other.fillermark
    }

    companion object {
        fun create(): SEpisode = SEpisodeImpl()
    }
}

class SEpisodeImpl : SEpisode {
    override var url: String = ""
    override var name: String = ""
    override var date_upload: Long = 0
    override var episode_number: Float = -1f
    override var scanlator: String? = null
    override var summary: String? = null
    override var preview_url: String? = null
    override var fillermark: Boolean = false
    override var memo: JsonObject = JsonObject(emptyMap())
}

class AnimesPage(val animes: List<SAnime>, val hasNextPage: Boolean)

class AnimeRelation(val name: String, val animes: List<SAnime>)

class SAnimeEpisodeUpdate(val anime: SAnime, val episodes: List<SEpisode>)

class SAnimeSeasonUpdate(val anime: SAnime, val seasons: List<SAnime>)

data class Track(val url: String, val lang: String)

data class TimeStamp(
    val start: Double,
    val end: Double,
    val name: String,
    val type: ChapterType = ChapterType.Other,
)

data class TileInfo(
    val imageIndex: Int,
    val timeMs: Long,
    val x: Int,
    val y: Int,
    val width: Int,
    val height: Int,
)

open class ThumbnailInfo(val tileInfo: List<TileInfo>, val imageTileUrls: List<String>)

open class HttpServer

class Hoster(
    hosterUrl: String = "",
    hosterName: String = "",
    videoList: List<Video>? = null,
    internalData: String = "",
    lazy: Boolean = false,
    memo: JsonObject = JsonObject(emptyMap()),
) {
    var hosterUrl: String = hosterUrl
    var hosterName: String = hosterName
    var videoList: List<Video>? = videoList
    var internalData: String = internalData
    var lazy: Boolean = lazy
    var memo: JsonObject = memo

    companion object {
        const val NO_HOSTER_LIST = "no_hoster_list"

        fun List<Video>.toHosterList(): List<Hoster> =
            listOf(Hoster(hosterUrl = "", hosterName = NO_HOSTER_LIST, videoList = this))
    }
}

data class Video(
    val videoUrl: String = "",
    val videoTitle: String = "",
    val resolution: Int? = null,
    val bitrate: Int? = null,
    val headers: Headers? = null,
    val preferred: Boolean = false,
    val subtitleTracks: List<Track> = emptyList(),
    val audioTracks: List<Track> = emptyList(),
    val timestamps: List<TimeStamp> = emptyList(),
    val mpvArgs: List<Pair<String, String>> = emptyList(),
    val ffmpegStreamArgs: List<Pair<String, String>> = emptyList(),
    val ffmpegVideoArgs: List<Pair<String, String>> = emptyList(),
    val internalData: String = "",
    val initialized: Boolean = false,
    val memo: JsonObject = JsonObject(emptyMap()),
) {
    /** Legacy (v14) constructor kept for extensions built against the old API. */
    constructor(
        url: String,
        quality: String,
        videoUrl: String?,
        headers: Headers? = null,
        subtitleTracks: List<Track> = emptyList(),
        audioTracks: List<Track> = emptyList(),
    ) : this(
        videoUrl = videoUrl ?: "",
        videoTitle = quality,
        headers = headers,
        subtitleTracks = subtitleTracks,
        audioTracks = audioTracks,
        internalData = url,
    )

    val quality: String get() = videoTitle
    val url: String get() = if (videoUrl.isBlank()) internalData else videoUrl
}
