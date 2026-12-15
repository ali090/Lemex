// Anime Blkom - https://animeblkom.net
// UNVERIFIED: could not open this site. Mirrors: animeblkom.tv, blkom.com. Guessed paths: /anime-list, /anime/<slug>, /watch/<slug>/<n>.
const CFG = {
  base: 'https://animeblkom.net',
  type: 'video',
  sections: [
    { id: 'home', label: 'الرئيسية', path: '/' },
    { id: 'list', label: 'قائمة الأنمي', path: '/anime-list' },
  ],
  pageUrl: function (path, p) { return CFG.base + path + '?page=' + p; },
  searchUrl: function (q, p) { return CFG.base + '/search?query=' + encodeURIComponent(q) + (p > 1 ? '&page=' + p : ''); },
  isSeriesUrl: function (u) { return /\/anime\/[^\/]+\/?$/.test(u); },
  isEpisodeUrl: function (u) { return /\/watch\/[^\/]+\/\d+/.test(u); },
  hasMore: function (html, page) { return html.indexOf('page=' + (page + 1)) >= 0; },
};
