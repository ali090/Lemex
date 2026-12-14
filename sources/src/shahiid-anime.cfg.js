// Shahiid Anime - https://shahiid-anime.net/  (WordPress-like: /series/, /episodes/ ...)
const CFG = {
  base: 'https://shahiid-anime.net',
  type: 'video',
  sections: [
    { id: 'series', label: 'قائمة الأنمي', path: '/series/' },
    { id: 'dubbed', label: 'المدبلج', path: '/seriesDubbed/' },
    { id: 'movies', label: 'أفلام الأنمي', path: '/anime/' },
    { id: 'episodes', label: 'آخر الحلقات', path: '/episodes/' },
  ],
  searchUrl: function (q, p) {
    return CFG.base + (p > 1 ? '/page/' + p : '') + '/?s=' + encodeURIComponent(q);
  },
  isEpisodeUrl: function (u) { return /\/episodes\/[^\/]+\/?$/.test(u); },
  isSeasonUrl: function (u) { return /\/seasons\/[^\/]+\/?$/.test(u) && !/\/seasons\/series\/?$/.test(u); },
  isItemUrl: function (u) { return /\/(series|seriesDubbed|serieses|anime|episodes)\/[^\/]+\/?$/.test(u); },
};
