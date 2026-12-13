// RistoAnime - https://ristoanime.cc/  (ristoanime.me redirects here)
// UNVERIFIED: I could not open this site, so this uses the generic WordPress layout.
// If the first run prints "No items found ..." send that message back.
const CFG = {
  base: 'https://ristoanime.cc',
  type: 'video',
  sections: [
    { id: 'home', label: 'الرئيسية', path: '/' },
  ],
  searchUrl: function (q, p) {
    return CFG.base + (p > 1 ? '/page/' + p : '') + '/?s=' + encodeURIComponent(q);
  },
  isEpisodeUrl: function (u) {
    const d = decodeURIComponent(u);
    return /(episode|الحلقة|[-\/]ep[-\d])/i.test(d);
  },
};
