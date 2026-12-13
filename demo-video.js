// Demo source (video) - uses public sample streams, no website scraping.
// Shows how a video source returns several qualities and subtitles.

const TOTAL = 18;

function makeItem(n) {
  return {
    id: String(n),
    title: 'Demo video ' + n,
    subtitle: 'Sample',
    cover: 'https://picsum.photos/seed/lemexv' + n + '/400/600',
  };
}

function pageOf(list, page, size) {
  const start = (page - 1) * size;
  return { items: list.slice(start, start + size), hasMore: start + size < list.length };
}

const ALL = Array.from({ length: TOTAL }, (_, i) => makeItem(i + 1));

Lemex.source({
  sections: [{ id: 'all', label: 'All' }],

  async section(id, page) {
    return pageOf(ALL, page, 12);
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
      type: 'video',
      description: 'A fake video entry used to test the Lemex player.',
      tags: ['demo', 'video'],
      chapters: [
        { id: id + ':1', title: 'Episode 1' },
        { id: id + ':2', title: 'Episode 2' },
      ],
    };
  },

  async media(id, chapterId) {
    return {
      kind: 'video',
      streams: [
        { url: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8', label: 'HLS auto' },
        {
          url: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
          label: 'MP4 720p',
        },
      ],
      subtitles: [],
      headers: {},
    };
  },
});
