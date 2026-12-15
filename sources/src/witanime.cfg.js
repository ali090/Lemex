// WIT ANIME - https://witanime.site
// UNVERIFIED: witanime.net is a landing page that links to witanime.site. Selectors are guesses; send the error text.
const CFG = {
  base: 'https://witanime.site',
  type: 'video',
  sections: [
    { id: 'home', label: 'الرئيسية', path: '/' },
    { id: 'browse', label: 'قائمة الأنمي', path: '/browse' },
  ],
  isSeriesUrl: function (u) { return /\/anime\/[^\/]+\/?$/.test(u); },
  isEpisodeUrl: function (u) { return /\/episode\/[^\/]+\/?$/.test(u); },
  isItemUrl: function (u) { return /\/(anime|episode)\/[^\/]+\/?$/.test(u); },
};
