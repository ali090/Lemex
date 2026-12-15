package eu.kanade.tachiyomi.network.interceptor

import okhttp3.HttpUrl
import okhttp3.Interceptor
import okhttp3.OkHttpClient
import okhttp3.Response
import java.util.concurrent.TimeUnit
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds
import kotlin.time.toDuration

class RateLimitInterceptor(
    private val host: String?,
    private val permits: Int,
    periodMs: Long,
) : Interceptor {
    private val period = periodMs
    private val stamps = ArrayDeque<Long>()

    override fun intercept(chain: Interceptor.Chain): Response {
        val req = chain.request()
        if (host == null || req.url.host == host) {
            synchronized(this) {
                while (true) {
                    val now = System.currentTimeMillis()
                    while (stamps.isNotEmpty() && now - stamps.first() >= period) stamps.removeFirst()
                    if (stamps.size < permits) {
                        stamps.addLast(now)
                        break
                    }
                    Thread.sleep((period - (now - stamps.first())).coerceAtLeast(1))
                }
            }
        }
        return chain.proceed(req)
    }
}

fun OkHttpClient.Builder.rateLimit(permits: Int, period: Duration = 1.seconds) =
    addInterceptor(RateLimitInterceptor(null, permits, period.inWholeMilliseconds))

fun OkHttpClient.Builder.rateLimit(permits: Int, period: Long = 1, unit: TimeUnit = TimeUnit.SECONDS) =
    addInterceptor(RateLimitInterceptor(null, permits, unit.toMillis(period)))
