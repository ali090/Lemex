-keep class com.dokar.quickjs.** { *; }
-keep class com.lemex.lemex.engine.** { *; }
-keep class com.lagradost.cloudstream3.** { *; }
-dontwarn com.lagradost.cloudstream3.**
-dontwarn org.jsoup.**
-dontwarn okhttp3.**
-dontwarn okio.**

# CloudStream library pulls in Rhino, which references desktop-only classes.
-dontwarn java.beans.**
-dontwarn javax.script.**
-dontwarn javax.lang.model.**
-dontwarn org.mozilla.javascript.**
-dontwarn com.lagradost.**
-dontwarn org.jetbrains.annotations.**
-keep class com.lagradost.** { *; }
-keep class org.mozilla.javascript.** { *; }
