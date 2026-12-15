// Tuktuk Cinema - https://www.tuktukcinemas.com
// Sections come from the menu. Item and episode patterns are guesses; send the error text.
const CFG = {
  base: 'https://www.tuktukcinemas.com',
  type: 'video',
  sections: [
    { id: 'recent', label: 'أضيف حديثاً', path: '/recent/' },
    { id: 'movies', label: 'أفلام', path: '/category/movies-2/' },
    { id: 'foreign', label: 'مسلسلات أجنبية', path: '/sercat/%D9%85%D8%B3%D9%84%D8%B3%D9%84%D8%A7%D8%AA-%D8%A7%D8%AC%D9%86%D8%A8%D9%8A/' },
    { id: 'turkish', label: 'مسلسلات تركية', path: '/sercat/%D9%85%D8%B3%D9%84%D8%B3%D9%84%D8%A7%D8%AA-%D8%AA%D8%B1%D9%83%D9%8A/' },
    { id: 'asian', label: 'مسلسلات آسيوية', path: '/sercat/%D9%85%D8%B3%D9%84%D8%B3%D9%84%D8%A7%D8%AA-%D8%A3%D8%B3%D9%8A%D9%88%D9%8A/' },
    { id: 'anime', label: 'قائمة الأنمي', path: '/sercat/%D9%82%D8%A7%D8%A6%D9%85%D8%A9-%D8%A7%D9%84%D8%A7%D9%86%D9%85%D9%8A/' },
    { id: 'episodes', label: 'آخر الحلقات', path: '/category/series-1/' },
  ],
  movieFallback: true,
};

// ===================================================================
// Shared scraper core (WordPress-style / link-and-image sites).
// Each real source = a small CFG block + this file, joined by
// tools/build_sources.py. Do not edit the generated files by hand.
//
// IMPORTANT: written without being able to run against the real sites.
// When something returns nothing the error message prints diagnostics
// (status, page title, counts). Send that text back to fix the selectors.
// ===================================================================

if (!CFG.isEpisodeUrl) {
  CFG.isEpisodeUrl = function (u) { return /(الحلقة|episode|[-\/]ep[-\d])/i.test(decodeSafe(u)); };
}
if (!CFG.searchUrl) {
  CFG.searchUrl = function (q, p) {
    return CFG.base + (p > 1 ? '/page/' + p : '') + '/?s=' + encodeURIComponent(q);
  };
}
const H = { Referer: CFG.base + '/', 'Accept-Language': 'ar,en;q=0.8' };

// ------------------------------------------------------------ helpers
function hostOf(u) {
  const m = /^https?:\/\/([^\/?#]+)/i.exec(u || '');
  return m ? m[1].replace(/^www\./i, '').toLowerCase() : '';
}
const BASE_HOST = hostOf(CFG.base);
function sameSite(u) { return hostOf(u) === BASE_HOST; }
function abs(u, base) {
  if (!u) return null;
  u = String(u).trim();
  if (!u || u.startsWith('data:') || u.startsWith('javascript:') || u.startsWith('#')) return null;
  if (u.startsWith('//')) u = 'https:' + u;
  else u = Lemex.url.resolve(base || (CFG.base + '/'), u);
  return u ? String(u).replace(/#.*$/, '') : null;
}
function clean(s) { return String(s || '').replace(/\s+/g, ' ').trim(); }
function pick(el, names) {
  for (const n of names) { const v = el.attrs[n]; if (v && !String(v).startsWith('data:')) return v; }
  return null;
}
function meta(html, prop) {
  const el = Lemex.html.first(html, 'meta[property="' + prop + '"]') ||
             Lemex.html.first(html, 'meta[name="' + prop + '"]');
  return el ? el.attrs.content : null;
}
function diag(html, r) {
  const title = (/<title[^>]*>([\s\S]*?)<\/title>/i.exec(html) || [])[1];
  return 'status=' + (r ? r.status : '?') + ' len=' + html.length +
    ' title="' + clean(title).slice(0, 60) + '"' +
    ' a=' + Lemex.html.select(html, 'a[href]').length +
    ' img=' + Lemex.html.select(html, 'img').length + sampleLinks(html);
}
function shortPath(u) {
  return decodeSafe(u.replace(/^https?:\/\/[^\/]+/, '') || '/').slice(0, 45);
}
function sampleLinks(html) {
  // Prefer links that wrap an image or heading (real content), then the rest.
  const cards = [], rest = [];
  for (const a of Lemex.html.select(html, 'a[href]')) {
    const u = abs(a.attrs.href);
    if (!u || !sameSite(u)) continue;
    const p = shortPath(u);
    const isCard = a.html.indexOf('<img') >= 0 || /<h[1-6]/.test(a.html);
    const list = isCard ? cards : rest;
    if (cards.indexOf(p) < 0 && rest.indexOf(p) < 0 && list.length < 6) list.push(p);
  }
  return ' cards=[' + cards.join(' , ') + '] other=[' + rest.slice(0, 4).join(' , ') + ']';
}
function scriptHints(html) {
  const out = [];
  const re = /[^\n;{}]{0,90}(?:ajax|\.load\(|iframe|embed|player|\.php\?)[^\n;{}]{0,110}/gi;
  const scripts = Lemex.html.select(html, 'script');
  for (const sc of scripts) {
    const src = sc.attrs.src;
    if (src && out.length < 5 && !/jquery|bootstrap|analytics|gtag|adsbygoogle/i.test(src)) out.push('src:' + src.slice(0, 60));
    const body = sc.text || '';
    let m, n = 0;
    while ((m = re.exec(body)) !== null && n < 2 && out.length < 5) { out.push(clean(m[0]).slice(0, 110)); n++; }
  }
  return out.join(' || ');
}
async function getHtml(url, referer) {
  const r = await Lemex.http.get(url, { headers: Object.assign({}, H, referer ? { Referer: referer } : {}) });
  const t = r.text || '';
  if (r.status === 403 || r.status === 503 || /Just a moment|cf-chl|challenge-platform|Attention Required/i.test(t.slice(0, 6000))) {
    throw new Error('Blocked by Cloudflare or the site (HTTP ' + r.status + '): ' + url);
  }
  if (r.status >= 400) throw new Error('HTTP ' + r.status + ': ' + url);
  return t;
}
function b64decode(s) {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  s = String(s).replace(/[^A-Za-z0-9+\/]/g, '');
  let out = '', bits = 0, val = 0;
  for (let i = 0; i < s.length; i++) {
    val = (val << 6) | chars.indexOf(s[i]); bits += 6;
    if (bits >= 8) { bits -= 8; out += String.fromCharCode((val >> bits) & 255); }
  }
  return out;
}
function epNum(s) {
  const m = /(?:الحلقة|ep(?:isode)?[-\s_]*|\bE)\s*(\d+)/i.exec(decodeSafe(s));
  return m ? parseInt(m[1], 10) : null;
}
function decodeSafe(s) { try { return decodeURIComponent(s); } catch (e) { return String(s); } }

// ------------------------------------------------------------ listing
function listUrl(path, page) {
  if (page <= 1) return CFG.base + path;
  if (CFG.pageUrl) return CFG.pageUrl(path, page);
  return CFG.base + path.replace(/\/?$/, '/') + 'page/' + page + '/';
}

function parseList(html, page) {
  const out = [];
  const seen = new Set();
  for (const a of Lemex.html.select(html, 'a[href]')) {
    const url = abs(a.attrs.href);
    if (!url || !sameSite(url) || seen.has(url)) continue;
    if (CFG.isItemUrl && !CFG.isItemUrl(url)) continue;
    const img = Lemex.html.first(a.html, 'img');
    if (!img) continue;
    const cover = abs(pick(img, ['data-src', 'data-lazy-src', 'data-original', 'data-lazyload', 'src']));
    const heading = Lemex.html.first(a.html, 'h1,h2,h3,h4,h5,.title,.name');
    const title = clean(a.attrs.title || img.attrs.alt || (heading && heading.text) || a.text);
    if (!title || title.length > 160) continue;
    seen.add(url);
    out.push({ id: url, title: title, cover: cover, headers: H });
  }
  if (!out.length) {
    for (const a of Lemex.html.select(html, 'a[href]')) {
      const url = abs(a.attrs.href);
      if (!url || !sameSite(url) || seen.has(url)) continue;
      if (/\/(page|category|tag|author|wp-[a-z]+|feed)\//.test(url) || url.indexOf('?') >= 0) continue;
      if (CFG.isItemUrl && !CFG.isItemUrl(url)) continue;
      const heading = Lemex.html.first(a.html, 'h1,h2,h3,h4,h5,.title,.name');
      const bg = /url\(["']?([^"')]+)["']?\)/.exec(a.outer || '') || /data-(?:bg|background|image)=["']([^"']+)["']/.exec(a.outer || '');
      const title = clean(a.attrs.title || (heading && heading.text) || '');
      if (!title || title.length > 160 || (!heading && !bg && !a.attrs.title)) continue;
      seen.add(url);
      out.push({ id: url, title: title, cover: bg ? abs(bg[1]) : null, headers: H });
    }
  }
  const more = html.indexOf('/page/' + (page + 1)) >= 0 ||
    /rel=["']next["']/i.test(html) || /class=["'][^"']*\bnext\b[^"']*["']/i.test(html) ||
    (CFG.hasMore ? CFG.hasMore(html, page) : false);
  return { items: out, hasMore: more && out.length > 0 };
}

async function loadList(url, page) {
  const r = await Lemex.http.get(url, { headers: H });
  const html = r.text || '';
  if (r.status === 403 || r.status === 503 || /Just a moment|cf-chl|challenge-platform/i.test(html.slice(0, 6000))) {
    throw new Error('Blocked by Cloudflare or the site (HTTP ' + r.status + '): ' + url);
  }
  if (r.status >= 400) throw new Error('HTTP ' + r.status + ': ' + url);
  const res = parseList(html, page);
  if (!res.items.length && page <= 1) {
    throw new Error('No items. ' + diag(html, r));
  }
  return res;
}

// ------------------------------------------------------------ media extraction
function unpackAll(text) {
  let out = text;
  for (let n = 0; n < 3; n++) {
    const i = out.indexOf('eval(function(p,a,c,k,e,');
    if (i < 0) break;
    let depth = 0, end = -1;
    for (let j = i + 4; j < out.length; j++) {
      const ch = out[j];
      if (ch === '(') depth++;
      else if (ch === ')') { depth--; if (depth === 0) { end = j; break; } }
    }
    if (end < 0) break;
    let res = '';
    try { res = (0, eval)(out.slice(i + 5, end)); } catch (e) { break; }
    out = out.slice(0, i) + '\n' + String(res) + '\n' + out.slice(end + 1);
  }
  return out;
}

function expandText(text) {
  // Reveal base64-encoded urls (atob("...")) and unpack p.a.c.k.e.r scripts.
  let t = unpackAll(String(text));
  const re = /atob\(\s*["']([A-Za-z0-9+\/=]{16,})["']\s*\)/g;
  let m;
  while ((m = re.exec(t)) !== null) {
    try { t += '\n' + b64decode(m[1]); } catch (e) {}
  }
  return t;
}
function findMedia(text) {
  const t = String(text).replace(/\\\//g, '/').replace(/\\u0026/g, '&').replace(/&amp;/g, '&');
  const found = [];
  const re = /https?:\/\/[^\s"'<>\\()]+?\.(?:m3u8|mp4)(?:\?[^\s"'<>\\()]*)?/gi;
  let m;
  while ((m = re.exec(t)) !== null) {
    if (found.indexOf(m[0]) < 0) found.push(m[0]);
  }
  // jwplayer / video.js style: file:"https://..." or "file":"..."  (no extension)
  const re2 = /["']?(?:file|src|source)["']?\s*[:=]\s*["'](https?:\/\/[^"']+)["']/gi;
  while ((m = re2.exec(t)) !== null) {
    const u = m[1];
    if (!/\.(js|css|png|jpe?g|gif|svg|webp|ico|vtt|srt)(\?|$)/i.test(u) && /(stream|video|play|hls|cdn|media|vod|m3u8|mp4|file)/i.test(u) && found.indexOf(u) < 0) found.push(u);
  }
  return found;
}
function isMediaUrl(u) { return /\.(m3u8|mp4)(\?|$)/i.test(u); }
function qualityOf(u) {
  const m = /(2160|1440|1080|720|480|360|240)p?/.exec(u);
  return m ? m[1] + 'p' : '';
}

function base64Candidates(v) {
  // Some themes store the embed url as base64 in data attributes.
  if (!v || /^https?:|^\//.test(v)) return v;
  if (/^[A-Za-z0-9+\/=]{16,}$/.test(v)) {
    try { const d = b64decode(v); if (/^https?:|^\/\//.test(d)) return d; } catch (e) {}
  }
  return v;
}

function collectEmbeds(html, pageUrl) {
  const c = [];
  function add(u) {
    u = base64Candidates(u);
    u = abs(u, pageUrl);
    if (u && c.indexOf(u) < 0) c.push(u);
  }
  for (const f of Lemex.html.select(html, 'iframe')) add(pick(f, ['src', 'data-src', 'data-lazy-src']));
  for (const s of Lemex.html.select(html, 'video, video source, source')) add(pick(s, ['src', 'data-src']));
  for (const e of Lemex.html.select(html, '[data-url],[data-embed],[data-link],[data-iframe],[data-video]')) {
    add(pick(e, ['data-url', 'data-embed', 'data-link', 'data-iframe', 'data-video']));
  }
  return c;
}

async function resolveMedia(pageUrl) {
  const html = await getHtml(pageUrl);
  const streams = [];
  const seen = new Set();
  function push(url, label, ref) {
    if (seen.has(url)) return;
    seen.add(url);
    streams.push({ url: url, label: label, headers: { Referer: ref } });
  }
  for (const u of findMedia(expandText(html))) push(u, qualityOf(u) || hostOf(u), pageUrl);

  const embeds = collectEmbeds(html, pageUrl);
  const notes = [];
  async function scanEmbed(e, ref, depth) {
    if (isMediaUrl(e)) { push(e, qualityOf(e) || hostOf(e), ref); return; }
    if (hostOf(e) === BASE_HOST && !/embed|player|play/i.test(e)) return;
    try {
      const r = await Lemex.http.get(e, { headers: { Referer: ref, 'Accept-Language': H['Accept-Language'] } });
      const body = r.text || '';
      const origin = (/^https?:\/\/[^\/]+/i.exec(e) || [e])[0] + '/';
      const before = streams.length;
      for (const u of findMedia(expandText(body))) push(u, (hostOf(e) + ' ' + qualityOf(u)).trim(), origin);
      if (streams.length === before) {
        const hint = (/(?:sources|file|player|setup|m3u8|mp4)[^\n]{0,100}/i.exec(body) || [''])[0];
        notes.push(hostOf(e) + ':' + r.status + ':' + body.length + ':' + clean(hint).slice(0, 90));
        if (depth < 1) {
          for (const inner of collectEmbeds(body, e).slice(0, 4)) await scanEmbed(inner, e, depth + 1);
        }
      }
    } catch (err) { notes.push(hostOf(e) + ':ERR ' + String(err).slice(0, 60)); }
  }
  for (const e of embeds.slice(0, 8)) await scanEmbed(e, pageUrl, 0);
  if (!streams.length) {
    throw new Error('No stream. embeds=[' + (embeds.map(hostOf).filter(Boolean).join(',') || 'none') + '] notes=[' + notes.join(' | ') + '] scripts=[' + scriptHints(html) + '] ' + diag(html, { status: 200 }));
  }
  return { kind: 'video', streams: streams, subtitles: [], headers: {} };
}

// ------------------------------------------------------------ source
Lemex.source({
  sections: CFG.sections.map(function (s) { return { id: s.id, label: s.label }; }),

  async section(id, page) {
    const s = CFG.sections.find(function (x) { return x.id === id; }) || CFG.sections[0];
    return loadList(listUrl(s.path, page), page);
  },

  async search(query, page) {
    if (CFG.searchLocal) {
      // The site's own search is script-driven: filter its listing pages instead.
      if (page > 1) return { items: [], hasMore: false };
      const q = String(query).toLowerCase();
      const items = [];
      const seen = new Set();
      for (const s of CFG.sections) {
        try {
          const res = await loadList(listUrl(s.path, 1), 1);
          for (const it of res.items) {
            if (it.title.toLowerCase().indexOf(q) >= 0 && !seen.has(it.id)) { seen.add(it.id); items.push(it); }
          }
        } catch (e) { /* skip a failing section */ }
      }
      return { items: items, hasMore: false };
    }
    return loadList(CFG.searchUrl(query, page), page);
  },

  async detail(id) {
    let html = await getHtml(id);
    if (CFG.isSeriesUrl && !CFG.isSeriesUrl(id) && CFG.isEpisodeUrl(id)) {
      // An episode card was opened: go to the series page that owns it.
      for (const a of Lemex.html.select(html, 'a[href]')) {
        const u = abs(a.attrs.href);
        if (u && sameSite(u) && CFG.isSeriesUrl(u)) {
          id = u;
          html = await getHtml(u);
          break;
        }
      }
    }
    const title = clean(meta(html, 'og:title') || (Lemex.html.first(html, 'h1') || {}).text || '')
      .replace(/\s*[|\-–—]\s*[^|\-–—]*$/, '');
    const cover = abs(meta(html, 'og:image'));
    const desc = clean(meta(html, 'og:description') || meta(html, 'description') || '');
    const chapters = [];
    const seen = new Set();
    for (const a of Lemex.html.select(html, 'a[href]')) {
      const u = abs(a.attrs.href);
      if (!u || !sameSite(u) || u === id || seen.has(u) || !CFG.isEpisodeUrl(u)) continue;
      seen.add(u);
      const t = clean(a.attrs.title || a.text) || decodeSafe(u.split('/').filter(Boolean).pop());
      chapters.push({ id: u, title: t, n: epNum(t + ' ' + u) });
    }
    if (chapters.length > 1 && chapters.every(function (c) { return c.n !== null; })) {
      chapters.sort(function (a, b) { return a.n - b.n; });
    } else if (chapters.length > 1) {
      chapters.reverse(); // sites usually list the newest first
    }
    if (!chapters.length && CFG.isSeasonUrl) {
      // Series page that lists seasons: collect the episodes of each season page.
      const seasons = [];
      for (const a of Lemex.html.select(html, 'a[href]')) {
        const u = abs(a.attrs.href);
        if (u && sameSite(u) && u !== id && CFG.isSeasonUrl(u) && seasons.indexOf(u) < 0) seasons.push(u);
      }
      for (const su of seasons.slice(0, 8)) {
        try {
          const sh = await getHtml(su);
          const stitle = clean((Lemex.html.first(sh, 'h1') || {}).text || '');
          for (const a of Lemex.html.select(sh, 'a[href]')) {
            const u = abs(a.attrs.href);
            if (!u || !sameSite(u) || seen.has(u) || !CFG.isEpisodeUrl(u)) continue;
            seen.add(u);
            const t = clean(a.attrs.title || a.text) || decodeSafe(u.split('/').filter(Boolean).pop());
            chapters.push({ id: u, title: seasons.length > 1 && stitle ? stitle + ' - ' + t : t, n: null });
          }
        } catch (e) { /* skip a failing season */ }
      }
      chapters.reverse();
    }
    if (!chapters.length && !CFG.movieFallback) {
      // Series page that lists seasons / sub-pages as cards instead of episode links.
      for (const it of parseList(html, 1).items) {
        if (it.id !== id && !seen.has(it.id)) { seen.add(it.id); chapters.push({ id: it.id, title: it.title, n: epNum(it.title + ' ' + it.id) }); }
      }
    }
    if (!chapters.length && CFG.movieFallback) {
      chapters.push({ id: id, title: title || 'Play', n: null });
    }
    if (!chapters.length) {
      throw new Error('No episodes. ' + diag(html, { status: 200 }));
    }
    return {
      id: id, title: title, cover: cover, description: desc,
      tags: Lemex.html.select(html, 'a[rel="tag"], .genres a, .genre a, .tags a').map(function (t) { return clean(t.text); }).filter(Boolean).slice(0, 20),
      type: CFG.type || 'video',
      chapters: chapters.map(function (c) { return { id: c.id, title: c.title }; }),
    };
  },

  async media(id, chapterId) {
    return resolveMedia(chapterId || id);
  },
});
