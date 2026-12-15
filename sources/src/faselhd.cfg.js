// FASELHD - https://www.faselhd.cc
// Sections come from the menu. The player is behind Cloudflare/ajax and may not resolve; send the error text.
const CFG = {
  base: 'https://www.faselhd.cc',
  type: 'video',
  sections: [
    { id: 'recent', label: 'أضيف حديثاً', path: '/most_recent' },
    { id: 'movies', label: 'أفلام أجنبية', path: '/movies' },
    { id: 'dubbed', label: 'أفلام مدبلجة', path: '/dubbed-movies' },
    { id: 'asianM', label: 'أفلام آسيوية', path: '/asian-movies' },
    { id: 'animeM', label: 'أفلام أنمي', path: '/anime-movies' },
    { id: 'series', label: 'مسلسلات', path: '/series' },
    { id: 'asianS', label: 'مسلسلات آسيوية', path: '/asian-series' },
    { id: 'tv', label: 'برامج', path: '/tvshows' },
    { id: 'anime', label: 'أنمي', path: '/anime' },
  ],
  movieFallback: true,
};
