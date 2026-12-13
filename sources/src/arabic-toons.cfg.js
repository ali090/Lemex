// Arabic Toons - https://www.arabic-toons.com/  (PHP site)
// Series pages: ...-anime-streaming.html   Episode pages: ...-<id>.html
const CFG = {
  base: 'https://www.arabic-toons.com',
  type: 'video',
  sections: [
    { id: 'home', label: 'الرئيسية', path: '/index.php' },
    { id: 'series', label: 'مسلسلات', path: '/cartoon.php' },
    { id: 'movies', label: 'أفلام', path: '/movies.php' },
  ],
  pageUrl: function (path, p) { return CFG.base + path + '?next=' + p; },
  hasMore: function (html, page) { return html.indexOf('next=' + (page + 1)) >= 0; },
  searchLocal: true, // site search is script-driven
  isEpisodeUrl: function (u) { return /-\d+\.html$/.test(u) && !/anime-streaming\.html$/.test(u); },
  isItemUrl: function (u) { return /-anime-streaming\.html$/.test(u); },
};
