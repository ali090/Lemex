package com.lemex.lemex.engine

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.os.Build
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.withTimeout
import java.io.File

/**
 * Installs an extension APK as a real Android package through PackageInstaller,
 * the way Aniyomi's PackageInstallerInstaller does. Android asks the user to confirm.
 */
object ApkInstaller {
    private const val ACTION = "com.lemex.lemex.EXT_INSTALL_RESULT"

    suspend fun install(ctx: Context, apkPath: String, pkg: String) {
        val app = ctx.applicationContext
        val result = CompletableDeferred<String?>() // null = success, otherwise error message
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(c: Context, intent: Intent) {
                val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
                when (status) {
                    PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                        @Suppress("DEPRECATION")
                        val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                        if (confirm != null) {
                            confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            try {
                                app.startActivity(confirm)
                            } catch (e: Exception) {
                                result.complete("Cannot open the install prompt: $e")
                            }
                        }
                    }
                    PackageInstaller.STATUS_SUCCESS -> result.complete(null)
                    else -> result.complete(
                        "Install failed (status $status): " +
                            (intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""),
                    )
                }
            }
        }
        val filter = IntentFilter(ACTION)
        if (Build.VERSION.SDK_INT >= 33) {
            app.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            app.registerReceiver(receiver, filter)
        }
        try {
            val installer = app.packageManager.packageInstaller
            val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
            params.setAppPackageName(pkg)
            if (Build.VERSION.SDK_INT >= 31) {
                params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
            }
            val sid = installer.createSession(params)
            val f = File(apkPath)
            installer.openSession(sid).use { session ->
                f.inputStream().use { input ->
                    session.openWrite("extension.apk", 0, f.length()).use { out ->
                        input.copyTo(out)
                        session.fsync(out)
                    }
                }
                val intent = Intent(ACTION).setPackage(app.packageName)
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
                val pending = PendingIntent.getBroadcast(app, sid, intent, flags)
                session.commit(pending.intentSender)
            }
            val err = withTimeout(5 * 60_000L) { result.await() }
            if (err != null) error(err)
        } finally {
            try {
                app.unregisterReceiver(receiver)
            } catch (_: Exception) {
            }
        }
    }
}
