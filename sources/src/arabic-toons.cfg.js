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
  // UNVERIFIED pagination scheme; the first page of each section works without it.
  pageUrl: function (path, p) { return CFG.base + path + '?page=' + p; },
  hasMore: function (html, page) { return html.indexOf('page=' + (page + 1)) >= 0; },
  searchLocal: true, // site search is script-driven
  isEpisodeUrl: function (u) { return /-\d+\.html$/.test(u) && !/anime-streaming\.html$/.test(u); },
  isItemUrl: function (u) { return /\.html$/.test(u); },
};
