// Cimaleek - https://m.cimaleek.pw
// Sections come from the menu. Item and episode patterns are guesses; send the error text.
const CFG = {
  base: 'https://m.cimaleek.pw',
  type: 'video',
  sections: [
    { id: 'recent', label: 'أضيف حديثاً', path: '/recent-89541/' },
    { id: 'movies', label: 'أفلام', path: '/movies-list/' },
    { id: 'series', label: 'مسلسلات', path: '/series-list/' },
    { id: 'animeS', label: 'مسلسلات أنمي', path: '/category/anime-series/' },
    { id: 'animeM', label: 'أفلام أنمي', path: '/category/anime-movies/' },
    { id: 'asianS', label: 'مسلسلات آسيوية', path: '/category/asian-series/' },
  ],
  movieFallback: true,
};
