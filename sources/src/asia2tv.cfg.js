// Asia2TV - https://ww1.asia2tv.pw
// Series pages are /<title-slug>/ ; sections from the menu. Episode pattern is a guess.
const CFG = {
  base: 'https://ww1.asia2tv.pw',
  type: 'video',
  sections: [
    { id: 'new', label: 'حلقات جديدة', path: '/category/new-episodes/' },
    { id: 'drama', label: 'دراما آسيوية', path: '/category/asian-drama/' },
    { id: 'ongoing', label: 'مستمرة', path: '/status/ongoing-drama/' },
    { id: 'done', label: 'مكتملة', path: '/completed-dramas/' },
    { id: 'movies', label: 'أفلام آسيوية', path: '/category/asian-movies/' },
  ],
  movieFallback: true,
};
