package eu.kanade.tachiyomi.animesource

import android.app.Application
import android.content.SharedPreferences
import androidx.preference.PreferenceScreen
import eu.kanade.tachiyomi.animesource.model.AnimeFilterList
import eu.kanade.tachiyomi.animesource.model.AnimesPage
import eu.kanade.tachiyomi.animesource.model.SAnime
import eu.kanade.tachiyomi.animesource.model.SEpisode
import eu.kanade.tachiyomi.animesource.model.Video
import rx.Observable
import uy.kohesive.injekt.Injekt
import uy.kohesive.injekt.api.get

interface AnimeSource {
    val id: Long
    val name: String
    val lang: String

    suspend fun getAnimeDetails(anime: SAnime): SAnime
    suspend fun getEpisodeList(anime: SAnime): List<SEpisode>
    suspend fun getVideoList(episode: SEpisode): List<Video>

    fun fetchAnimeDetails(anime: SAnime): Observable<SAnime>
    fun fetchEpisodeList(anime: SAnime): Observable<List<SEpisode>>
    fun fetchVideoList(episode: SEpisode): Observable<List<Video>>
}

interface AnimeCatalogueSource : AnimeSource {
    val supportsLatest: Boolean

    suspend fun getPopularAnime(page: Int): AnimesPage
    suspend fun getSearchAnime(page: Int, query: String, filters: AnimeFilterList): AnimesPage
    suspend fun getLatestUpdates(page: Int): AnimesPage
    fun getFilterList(): AnimeFilterList

    fun fetchPopularAnime(page: Int): Observable<AnimesPage>
    fun fetchSearchAnime(page: Int, query: String, filters: AnimeFilterList): Observable<AnimesPage>
    fun fetchLatestUpdates(page: Int): Observable<AnimesPage>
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
