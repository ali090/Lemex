enum MediaType { video, comic, gallery, other }

MediaType typeFrom(Object? s) {
  switch ('$s'.toLowerCase()) {
    case 'video':
      return MediaType.video;
    case 'comic':
      return MediaType.comic;
    case 'gallery':
      return MediaType.gallery;
    default:
      return MediaType.other;
  }
}

String? _s(Object? o) => (o == null || '$o'.isEmpty || '$o' == 'null') ? null : '$o';

Map<String, String> _hdr(Object? o) =>
    o is Map ? o.map((k, v) => MapEntry('$k', '$v')) : <String, String>{};

class Item {
  final String sourceId;
  final String id;
  final String title;
  final String? cover;
  final String? subtitle;
  final MediaType type;
  final Map<String, String> headers;

  const Item({
    required this.sourceId,
    required this.id,
    required this.title,
    this.cover,
    this.subtitle,
    this.type = MediaType.other,
    this.headers = const {},
  });

  factory Item.fromJson(Map j, {String? sourceId}) => Item(
        sourceId: (sourceId ?? j['sourceId'] ?? '').toString(),
        id: '${j['id']}',
        title: '${j['title'] ?? ''}',
        cover: _s(j['cover']),
        subtitle: _s(j['subtitle']),
        type: typeFrom(j['type']),
        headers: _hdr(j['headers']),
      );

  Map<String, dynamic> toJson() => {
        'sourceId': sourceId,
        'id': id,
        'title': title,
        'cover': cover,
        'subtitle': subtitle,
        'type': type.name,
        'headers': headers,
      };

  String get key => '$sourceId::$id';
}

class ItemPage {
  final List<Item> items;
  final bool hasMore;
  const ItemPage(this.items, this.hasMore);
}

class SectionDef {
  final String id;
  final String label;
  const SectionDef(this.id, this.label);
}

class Chapter {
  final String id;
  final String title;
  const Chapter(this.id, this.title);
}

class Detail {
  final String id;
  final String title;
  final String? cover;
  final String? description;
  final List<String> tags;
  final MediaType type;
  final List<Chapter> chapters;
  const Detail({
    required this.id,
    required this.title,
    this.cover,
    this.description,
    this.tags = const [],
    this.type = MediaType.other,
    this.chapters = const [],
  });

  factory Detail.fromJson(Map j) => Detail(
        id: '${j['id']}',
        title: '${j['title'] ?? ''}',
        cover: _s(j['cover']),
        description: _s(j['description']),
        tags: ((j['tags'] as List?) ?? const []).map((e) => '$e').toList(),
        type: typeFrom(j['type']),
        chapters: ((j['chapters'] as List?) ?? const [])
            .map((e) => Chapter('${(e as Map)['id']}', '${e['title'] ?? e['id']}'))
            .toList(),
      );
}

class StreamOpt {
  final String url;
  final String label;
  final Map<String, String> headers;
  const StreamOpt(this.url, this.label, this.headers);
}

class SubOpt {
  final String url;
  final String lang;
  const SubOpt(this.url, this.lang);
}

class MediaPayload {
  /// 'images' or 'video'
  final String kind;
  final List<String> images;
  final Map<String, String> imageHeaders;
  final List<StreamOpt> streams;
  final List<SubOpt> subtitles;
  final bool local;
  const MediaPayload({
    required this.kind,
    this.images = const [],
    this.imageHeaders = const {},
    this.streams = const [],
    this.subtitles = const [],
    this.local = false,
  });

  factory MediaPayload.fromJson(Map j) {
    final common = _hdr(j['headers']);
    return MediaPayload(
      kind: '${j['kind']}',
      images: ((j['images'] as List?) ?? const [])
          .map((e) => e is Map ? '${e['url']}' : '$e')
          .toList(),
      imageHeaders: common,
      streams: ((j['streams'] as List?) ?? const []).map((e) {
        final m = e as Map;
        return StreamOpt('${m['url']}', '${m['label'] ?? 'Auto'}',
            {...common, ..._hdr(m['headers'])});
      }).toList(),
      subtitles: ((j['subtitles'] as List?) ?? const [])
          .map((e) => SubOpt('${(e as Map)['url']}', '${e['lang'] ?? ''}'))
          .toList(),
    );
  }
}

class SourceInfo {
  final String id;
  final String name;

  /// 'js' or 'cs3'
  final String kind;
  final String version;
  final String? icon;
  final String path;
  final MediaType type;
  final bool adult;
  final String? lang;
  bool enabled;

  /// Category ids (movies, series, anime ...); see categories.dart.
  List<String> cats;

  SourceInfo({
    required this.id,
    required this.name,
    required this.kind,
    required this.version,
    required this.path,
    this.icon,
    this.type = MediaType.video,
    this.adult = false,
    this.lang,
    this.enabled = true,
    this.cats = const [],
  });

  factory SourceInfo.fromJson(Map j) => SourceInfo(
        id: '${j['id']}',
        name: '${j['name']}',
        kind: '${j['kind']}',
        version: '${j['version']}',
        path: '${j['path']}',
        icon: _s(j['icon']),
        type: typeFrom(j['type']),
        adult: j['adult'] == true,
        lang: _s(j['lang']),
        enabled: j['enabled'] != false,
        cats: (j['cats'] is List)
            ? (j['cats'] as List).map((e) => '$e').toList()
            : <String>[],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind,
        'version': version,
        'path': path,
        'icon': icon,
        'type': type.name,
        'adult': adult,
        'lang': lang,
        'enabled': enabled,
        'cats': cats,
      };
}

class Progress {
  final Item item;
  final String chapterId;
  final String chapterTitle;

  /// milliseconds for video, page index for images
  final int pos;
  final int total;
  final int updated;
  const Progress(this.item, this.chapterId, this.chapterTitle, this.pos,
      this.total, this.updated);

  factory Progress.fromJson(Map j) => Progress(
        Item.fromJson(j['item'] as Map),
        '${j['chapterId']}',
        '${j['chapterTitle']}',
        (j['pos'] as num?)?.toInt() ?? 0,
        (j['total'] as num?)?.toInt() ?? 0,
        (j['updated'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'item': item.toJson(),
        'chapterId': chapterId,
        'chapterTitle': chapterTitle,
        'pos': pos,
        'total': total,
        'updated': updated,
      };
}

class DownloadRec {
  final Item item;
  final String chapterId;
  final String chapterTitle;

  /// 'images' or 'video'
  final String kind;
  final String path;
  final int count;
  final int updated;
  const DownloadRec(this.item, this.chapterId, this.chapterTitle, this.kind,
      this.path, this.count, this.updated);

  factory DownloadRec.fromJson(Map j) => DownloadRec(
        Item.fromJson(j['item'] as Map),
        '${j['chapterId']}',
        '${j['chapterTitle']}',
        '${j['kind']}',
        '${j['path']}',
        (j['count'] as num?)?.toInt() ?? 0,
        (j['updated'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'item': item.toJson(),
        'chapterId': chapterId,
        'chapterTitle': chapterTitle,
        'kind': kind,
        'path': path,
        'count': count,
        'updated': updated,
      };

  String get key => '${item.key}#$chapterId';
}
