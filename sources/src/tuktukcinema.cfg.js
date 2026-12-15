// Tuktuk Cinema - https://www.tuktukcinemas.com
// Sections come from the menu. Item and episode patterns are guesses; send the error text.
const CFG = {
  base: 'https://www.tuktukcinemas.com',
  type: 'video',
  sections: [
    { id: 'recent', label: 'أضيف حديثاً', path: '/recent/' },
    { id: 'movies', label: 'أفلام', path: '/category/movies-2/' },
    { id: 'foreign', label: 'مسلسلات أجنبية', path: '/sercat/%D9%85%D8%B3%D9%84%D8%B3%D9%84%D8%A7%D8%AA-%D8%A7%D8%AC%D9%86%D8%A8%D9%8A/' },
    { id: 'turkish', label: 'مسلسلات تركية', path: '/sercat/%D9%85%D8%B3%D9%84%D8%B3%D9%84%D8%A7%D8%AA-%D8%AA%D8%B1%D9%83%D9%8A/' },
    { id: 'asian', label: 'مسلسلات آسيوية', path: '/sercat/%D9%85%D8%B3%D9%84%D8%B3%D9%84%D8%A7%D8%AA-%D8%A3%D8%B3%D9%8A%D9%88%D9%8A/' },
    { id: 'anime', label: 'قائمة الأنمي', path: '/sercat/%D9%82%D8%A7%D8%A6%D9%85%D8%A9-%D8%A7%D9%84%D8%A7%D9%86%D9%85%D9%8A/' },
    { id: 'episodes', label: 'آخر الحلقات', path: '/category/series-1/' },
  ],
  movieFallback: true,
};
