// Template for a real website source. It is NOT listed in any repository.
// Replace every "example.com" selector with the real ones, then test it by
// installing the file (see docs/WRITING_SOURCES.md for the whole API).

const BASE = 'https://example.com';
const H = { Referer: BASE + '/' };

// Turns one list page (HTML) into Lemex items.
function parseList(htmlText) {
  const cards = Lemex.html.select(htmlText, '.card'); // <-- site specific
  const items = [];
  for (const c of cards) {
    const a = Lemex.html.first(c.html, 'a');
    const img = Lemex.html.first(c.html, 'img');
    if (!a) continue;
    items.push({
      id: a.attrs.href,                                   // anything you need later
      title: (Lemex.html.first(c.html, '.title') || a).text,
      cover: img ? Lemex.url.resolve(BASE, img.attrs['data-src'] || img.attrs.src) : null,
      headers: H,                                         // sent when loading the cover
    });
  }
  const hasMore = Lemex.html.select(htmlText, 'a.next').length > 0;
  return { items: items, hasMore: hasMore };
}

Lemex.source({
  sections: [
    { id: 'latest', label: 'Latest' },
    { id: 'popular', label: 'Popular' },
  ],

  async section(id, page) {
    const html = await Lemex.http.text(BASE + '/' + id + '?page=' + page, { headers: H });
    return parseList(html);
  },

  async search(query, page) {
    const html = await Lemex.http.text(
      BASE + '/search?q=' + encodeURIComponent(query) + '&page=' + page, { headers: H });
    return parseList(html);
  },

  async detail(id) {
    const html = await Lemex.http.text(Lemex.url.resolve(BASE, id), { headers: H });
    const img = Lemex.html.first(html, '.poster img');
    return {
      id: id,
      title: (Lemex.html.first(html, 'h1') || {}).text || '',
      cover: img ? Lemex.url.resolve(BASE, img.attrs.src) : null,
      type: 'comic',                                  // 'video' | 'comic' | 'gallery'
      description: (Lemex.html.first(html, '.summary') || {}).text || '',
      tags: Lemex.html.select(html, '.tags a').map((t) => t.text),
      chapters: Lemex.html.select(html, '.chapters a').map((a) => ({
        id: a.attrs.href,
        title: a.text,
      })).reverse(),                                  // oldest first
    };
  },

  async media(id, chapterId) {
    const html = await Lemex.http.text(Lemex.url.resolve(BASE, chapterId), { headers: H });
    // Comics / galleries:
    const images = Lemex.html.select(html, '.reader img')
      .map((i) => ({ url: Lemex.url.resolve(BASE, i.attrs['data-src'] || i.attrs.src) }));
    return { kind: 'images', images: images, headers: H };

    // Video example (use instead of the lines above):
    // const m3u8 = /"file":"(https:[^"]+\.m3u8)"/.exec(html)[1].replace(/\\\//g, '/');
    // return { kind: 'video', streams: [{ url: m3u8, label: 'Auto' }], headers: H };
  },
});
