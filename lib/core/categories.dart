import 'i18n.dart';
import 'models.dart';

/// Display order of the content categories.
const categoryOrder = <String>[
  'movies',
  'series',
  'anime',
  'cartoon',
  'live',
  'docs',
  'comics',
  'gallery',
  'other',
];

String categoryLabel(String id) => tr('cat_$id');

/// Maps CloudStream `tvTypes` (Movie, TvSeries, Anime, AnimeMovie, OVA, Cartoon, Live ...)
/// or a free-form category word to Lemex category ids.
Set<String> categoriesFromTypes(Iterable types) {
  final out = <String>{};
  for (final raw in types) {
    final t = '$raw'.toLowerCase();
    if (t.contains('anime') || t == 'ova') out.add('anime');
    if (t.contains('movie') || t == 'film' || t == 'films') out.add('movies');
    if (t.contains('series') || t.contains('drama') || t.contains('show')) {
      out.add('series');
    }
    if (t.contains('cartoon')) out.add('cartoon');
    if (t.contains('live') || t.contains('tv') && !t.contains('series')) {
      out.add('live');
    }
    if (t.contains('documentary') || t == 'docs') out.add('docs');
    if (t.contains('manga') || t.contains('comic')) out.add('comics');
    if (t.contains('gallery') || t.contains('image')) out.add('gallery');
  }
  return out;
}

/// Category ids a source belongs to (never empty).
List<String> categoriesOf(SourceInfo s) {
  final set = <String>{...s.cats.where(categoryOrder.contains)};
  if (set.isEmpty) {
    if (s.type == MediaType.comic) set.add('comics');
    if (s.type == MediaType.gallery) set.add('gallery');
  }
  if (set.isEmpty) set.add('other');
  return categoryOrder.where(set.contains).toList();
}
