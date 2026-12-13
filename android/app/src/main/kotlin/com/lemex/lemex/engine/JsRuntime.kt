package com.lemex.lemex.engine

import android.util.Log
import com.dokar.quickjs.QuickJs
import com.dokar.quickjs.binding.asyncFunction
import com.dokar.quickjs.binding.function
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaTypeOrNull
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import org.jsoup.Jsoup
import java.net.URI

/**
 * Runs one Lemex JS source in a fresh QuickJS context per call.
 * The JS side only sees the `Lemex` object defined by [PRELUDE].
 */
class JsRuntime(private val client: OkHttpClient) {

    suspend fun call(code: String, method: String, argsJson: String): String {
        val qjs = QuickJs.create(Dispatchers.Default)
        try {
            qjs.asyncFunction("__http") { args -> httpRequest(args[0].toString()) }
            qjs.function("__html") { args -> htmlSelect(args[0].toString(), args[1].toString()) }
            qjs.function("__resolve") { args -> resolve(args[0].toString(), args[1].toString()) }
            qjs.function("__log") { args ->
                Log.d("LemexJS", args.joinToString(" "))
                null
            }
            qjs.evaluate<Any?>(PRELUDE)
            qjs.evaluate<Any?>(code)
            // Module code can use top-level await, so the promise is really awaited
            // (a plain async IIFE would be returned as an unresolved Promise object).
            val expr = "globalThis.__out = JSON.stringify(await Lemex.__invoke(" +
                JSONObject.quote(method) + ", " + JSONObject.quote(argsJson) + "));"
            qjs.evaluate<Any?>(expr, "invoke.js", true)
            return qjs.evaluate<String>("globalThis.__out")
        } finally {
            qjs.close()
        }
    }

    // ---------------------------------------------------------------- host fns

    private suspend fun httpRequest(spec: String): String = withContext(Dispatchers.IO) {
        val o = JSONObject(spec)
        val url = o.getString("url")
        val method = o.optString("method", "GET")
        val b = Request.Builder().url(url)
        b.header("User-Agent", DEFAULT_UA)
        o.optJSONObject("headers")?.let { h ->
            h.keys().forEach { k -> b.header(k, h.getString(k)) }
        }
        if (method == "POST") {
            val ct = o.optString("contentType", "application/x-www-form-urlencoded")
            b.post(o.optString("body", "").toRequestBody(ct.toMediaTypeOrNull()))
        } else {
            b.get()
        }
        client.newCall(b.build()).execute().use { r ->
            val text = r.body?.string() ?: ""
            val headers = JSONObject()
            r.headers.names().forEach { n -> headers.put(n, r.header(n)) }
            JSONObject()
                .put("status", r.code)
                .put("url", r.request.url.toString())
                .put("text", text)
                .put("headers", headers)
                .toString()
        }
    }

    private fun htmlSelect(html: String, css: String): String {
        val doc = Jsoup.parse(html)
        val out = JSONArray()
        for (el in doc.select(css)) {
            val attrs = JSONObject()
            el.attributes().forEach { a -> attrs.put(a.key, a.value) }
            out.put(
                JSONObject()
                    .put("tag", el.tagName())
                    .put("text", el.text())
                    .put("html", el.html())
                    .put("outer", el.outerHtml())
                    .put("attrs", attrs)
            )
        }
        return out.toString()
    }

    private fun resolve(base: String, rel: String): String = try {
        URI(base).resolve(rel).toString()
    } catch (_: Exception) {
        rel
    }

    companion object {
        const val DEFAULT_UA =
            "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 " +
                "(KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36"

        /** The only API a Lemex source can use. Documented in docs/WRITING_SOURCES.md */
        val PRELUDE = """
globalThis.Lemex = (function () {
  var src = null;
  function hdr(opt) { return (opt && opt.headers) || {}; }
  async function request(spec) {
    var r = JSON.parse(await __http(JSON.stringify(spec)));
    return r;
  }
  var http = {
    get: function (url, opt) { return request({ method: 'GET', url: url, headers: hdr(opt) }); },
    post: function (url, body, opt) {
      var isStr = typeof body === 'string';
      return request({
        method: 'POST', url: url, headers: hdr(opt),
        body: isStr ? body : JSON.stringify(body),
        contentType: (opt && opt.contentType) || (isStr ? 'application/x-www-form-urlencoded' : 'application/json')
      });
    },
    text: async function (url, opt) { return (await http.get(url, opt)).text; },
    json: async function (url, opt) { return JSON.parse((await http.get(url, opt)).text); }
  };
  var html = {
    select: function (h, css) { return JSON.parse(__html(String(h), String(css))); },
    first: function (h, css) { return html.select(h, css)[0] || null; }
  };
  var url = { resolve: function (base, rel) { return __resolve(String(base), String(rel)); } };
  return {
    http: http, html: html, url: url,
    log: function () { __log(Array.prototype.slice.call(arguments).map(String).join(' ')); },
    source: function (def) { src = def; },
    __invoke: async function (method, argsJson) {
      var a = JSON.parse(argsJson);
      if (!src) throw new Error('No source registered. Call Lemex.source({...}).');
      switch (method) {
        case 'sections': return src.sections || [];
        case 'section': return await src.section(a.id, a.page || 1);
        case 'search': return await src.search(a.query, a.page || 1);
        case 'detail': return await src.detail(a.id);
        case 'media': return await src.media(a.id, a.chapterId);
        default: throw new Error('Unknown method: ' + method);
      }
    }
  };
})();
"""
    }
}
