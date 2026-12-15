// ArabAnime - https://www.arabanime.net
// Episode pages are /watch-<id>/<slug>/<n>; list page is /all. Search is script-driven, so it filters the list.
const CFG = {
  base: 'https://www.arabanime.net',
  type: 'video',
  sections: [
    { id: 'all', label: 'قائمة الأنمي', path: '/all' },
    { id: 'home', label: 'الرئيسية', path: '/' },
  ],
  searchLocal: true,
  pageUrl: function (path, p) { return CFG.base + path + '?page=' + p; },
  hasMore: function (html, page) { return html.indexOf('page=' + (page + 1)) >= 0; },
  isEpisodeUrl: function (u) { return /\/watch-\d+\/[^\/]+\/\d+/.test(u); },
  isItemUrl: function (u) { return /\/(show|watch)-\d+\//.test(u); },
};
