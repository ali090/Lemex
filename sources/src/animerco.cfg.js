// Animerco - https://jet.animerco.org
// /animes/<slug>/ lists seasons (/seasons/..), each season lists /episodes/.. ; movies are /movies/<slug>/.
const CFG = {
  base: 'https://jet.animerco.org',
  type: 'video',
  sections: [
    { id: 'animes', label: 'الأنمي', path: '/animes/' },
    { id: 'movies', label: 'أفلام', path: '/movies/' },
    { id: 'episodes', label: 'آخر الحلقات', path: '/episodes/' },
    { id: 'seasons', label: 'المواسم', path: '/seasons/' },
  ],
  isSeriesUrl: function (u) { return /\/animes\/[^\/]+\/?$/.test(u); },
  isSeasonUrl: function (u) { return /\/seasons\/[^\/]+\/?$/.test(u); },
  isEpisodeUrl: function (u) { return /\/episodes\/[^\/]+\/?$/.test(u); },
  isItemUrl: function (u) { return /\/(animes|movies|seasons|episodes)\/[^\/]+\/?$/.test(u); },
  movieFallback: true,
};
