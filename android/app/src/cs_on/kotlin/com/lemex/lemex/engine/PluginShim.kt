// The CloudStream library ships BasePlugin (and the CloudstreamPlugin annotation) but not
// `Plugin`, which the CloudStream *app* defines and every .cs3 plugin extends.
// If the build ever reports "Duplicate class ...plugins.Plugin", delete this file.

package com.lagradost.cloudstream3.plugins

import android.content.Context
import android.content.res.Resources

abstract class Plugin : BasePlugin() {
    /** Plugins override this to register their providers. */
    open fun load(context: Context) {}

    override fun load() {}

    var resources: Resources? = null
    var openSettings: ((context: Context) -> Unit)? = null
}
