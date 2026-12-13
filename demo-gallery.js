// Demo source (gallery / comic reader) - runs without any website.
// Use it to check that browsing, details, the reader, favorites and downloads work.
// Copy this file as the starting point for a real source (see docs/WRITING_SOURCES.md).

const TOTAL = 36;

function makeItem(n) {
  return {
    id: String(n),
    title: 'Demo gallery ' + n,
    subtitle: (6 + (n % 5)) + ' pages',
    cover: 'https://picsum.photos/seed/lemexg' + n + '/400/600',
  };
}

function pageOf(list, page, size) {
  const start = (page - 1) * size;
  return { items: list.slice(start, start + size), hasMore: start + size < list.length };
}

const ALL = Array.from({ length: TOTAL }, (_, i) => makeItem(i + 1));

Lemex.source({
  sections: [
    { id: 'latest', label: 'Latest' },
    { id: 'popular', label: 'Popular' },
  ],

  async section(id, page) {
    const list = id === 'popular' ? ALL.slice().reverse() : ALL;
    return pageOf(list, page, 12);
  },

  async search(query, page) {
    const q = String(query).toLowerCase();
    return pageOf(ALL.filter((x) => x.title.toLowerCase().includes(q)), page, 12);
  },

  async detail(id) {
    const item = makeItem(Number(id));
    return {
      id: id,
      title: item.title,
      cover: item.cover,
      type: 'gallery',
      description: 'A fake gallery used to test Lemex. Replace this with data from a real site.',
      tags: ['demo', 'sample', 'test'],
      // Chapters must be ordered from first to last.
      chapters: [
        { id: id + ':1', title: 'Part 1' },
        { id: id + ':2', title: 'Part 2' },
      ],
    };
  },

  async media(id, chapterId) {
    const count = 6 + (Number(id) % 5);
    const images = [];
    for (let i = 1; i <= count; i++) {
      images.push({ url: 'https://picsum.photos/seed/' + chapterId + '-' + i + '/800/1200' });
    }
    return { kind: 'images', images: images, headers: {} };
  },
});
