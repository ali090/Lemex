package com.lemex.lemex.engine

import dalvik.system.PathClassLoader

/** Extension classes first; the shared API (kotlin, okhttp, host compat classes ...) from the app. */
class ChildFirstClassLoader(dex: String, libs: String?, parent: ClassLoader) : PathClassLoader(dex, libs, parent) {
    private val locks = java.util.concurrent.ConcurrentHashMap<String, Any>()
    private val parentFirst = listOf(
        "java.", "javax.", "android.", "androidx.", "dalvik.", "kotlin.", "kotlinx.", "okhttp3.",
        "okio.", "org.jsoup.", "uy.kohesive.", "rx.", "org.json.", "org.w3c.", "org.xml.",
        "eu.kanade.tachiyomi.animesource.", "eu.kanade.tachiyomi.network.",
        "eu.kanade.tachiyomi.util.", "eu.kanade.tachiyomi.AppInfo",
    )

    override fun loadClass(name: String, resolve: Boolean): Class<*> {
        synchronized(locks.computeIfAbsent(name) { Any() }) {
            var c = findLoadedClass(name)
            if (c == null) {
                if (parentFirst.any { name.startsWith(it) }) {
                    c = try {
                        parent.loadClass(name)
                    } catch (_: ClassNotFoundException) {
                        findClass(name)
                    }
                } else {
                    c = try {
                        findClass(name)
                    } catch (_: ClassNotFoundException) {
                        parent.loadClass(name)
                    }
                }
            }
            if (resolve) resolveClass(c)
            return c!!
        }
    }
}
