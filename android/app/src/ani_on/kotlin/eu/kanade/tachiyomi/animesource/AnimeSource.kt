package eu.kanade.tachiyomi.animesource

import android.app.Application
import android.content.SharedPreferences
import androidx.preference.PreferenceScreen
import eu.kanade.tachiyomi.animesource.model.AnimeFilterList
import eu.kanade.tachiyomi.animesource.model.AnimeRelation
import eu.kanade.tachiyomi.animesource.model.AnimesPage
import eu.kanade.tachiyomi.animesource.model.Hoster
import eu.kanade.tachiyomi.animesource.model.SAnime
import eu.kanade.tachiyomi.animesource.model.SAnimeEpisodeUpdate
import eu.kanade.tachiyomi.animesource.model.SAnimeSeasonUpdate
import eu.kanade.tachiyomi.animesource.model.SEpisode
import eu.kanade.tachiyomi.animesource.model.Video
import uy.kohesive.injekt.Injekt
import uy.kohesive.injekt.api.get

interface AnimeSource {
    val id: Long
    val name: String
    val lang: String
    val supportsLatest: Boolean
    val supportsRelatedAnime: Boolean

    suspend fun getAnimeEpisodeUpdate(
        anime: SAnime,
        episodes: List<SEpisode>,
        fetchDetails: Boolean,
        fetchEpisodes: Boolean,
    ): SAnimeEpisodeUpdate

    suspend fun getAnimeSeasonUpdate(
        anime: SAnime,
        seasons: List<SAnime>,
        fetchDetails: Boolean,
        fetchSeasons: Boolean,
    ): SAnimeSeasonUpdate

    suspend fun getRelatedAnimeList(anime: SAnime): List<AnimeRelation>
    suspend fun getHosterList(episode: SEpisode): List<Hoster>
    suspend fun getVideoList(hoster: Hoster): List<Video>
}

interface AnimeCatalogueSource : AnimeSource {
    suspend fun getPopularAnime(page: Int): AnimesPage
    suspend fun getSearchAnime(page: Int, query: String, filters: AnimeFilterList): AnimesPage
    suspend fun getLatestUpdates(page: Int): AnimesPage
    fun getFilterList(): AnimeFilterList
}

interface AnimeSourceFactory {
    fun createSources(): List<AnimeSource>
}

interface UnmeteredSource

interface ConfigurableAnimeSource : AnimeSource {
    fun setupPreferenceScreen(screen: PreferenceScreen)
}

fun AnimeSource.getPreferenceKey(): String = "source_$id"

fun ConfigurableAnimeSource.preferenceKey(): String = "source_$id"

fun ConfigurableAnimeSource.sourcePreferences(): SharedPreferences =
    Injekt.get<Application>().getSharedPreferences(preferenceKey(), 0)

fun ConfigurableAnimeSource.getSourcePreferences(): SharedPreferences = sourcePreferences()
