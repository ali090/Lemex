// Anime4Up - https://animee4up.com
// Structure read from the home page: /anime/<slug>/ and /episode/<slug>/.
const CFG = {
  base: 'https://animee4up.com',
  type: 'video',
  sections: [
    { id: 'list', label: 'قائمة الأنمي', path: '/%D9%82%D8%A7%D8%A6%D9%85%D8%A9-%D8%A7%D9%84%D8%A7%D9%86%D9%85%D9%8A/' },
    { id: 'tv', label: 'مسلسلات', path: '/anime-type/tv2/' },
    { id: 'movie', label: 'أفلام', path: '/anime-type/movie-3/' },
    { id: 'ona', label: 'ONA', path: '/anime-type/ona1/' },
    { id: 'episodes', label: 'آخر الحلقات', path: '/episode/' },
  ],
  searchUrl: function (q, p) { return CFG.base + (p > 1 ? '/page/' + p : '') + '/?search_param=animes&s=' + encodeURIComponent(q); },
  isSeriesUrl: function (u) { return /\/anime\/[^\/]+\/?$/.test(u); },
  isEpisodeUrl: function (u) { return /\/episode\/[^\/]+\/?$/.test(u); },
  isItemUrl: function (u) { return /\/(anime|episode)\/[^\/]+\/?$/.test(u); },
};
