import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'categories.dart';
import 'models.dart';

/// One installable source listed by a repository.
class RepoEntry {
  final String id;
  final String name;

  /// 'js' or 'cs3'
  final String kind;
  final String url;
  final String version;
  final String? icon;
  final String? lang;
  final MediaType type;
  final bool adult;
  final String repo;
  final List<String> cats;
  const RepoEntry({
    required this.id,
    required this.name,
    required this.kind,
    required this.url,
    required this.version,
    required this.repo,
    this.icon,
    this.lang,
    this.type = MediaType.video,
    this.adult = false,
    this.cats = const [],
  });
}

String _abs(String base, String ref) {
  try {
    return Uri.parse(base).resolve(ref).toString();
  } catch (_) {
    return ref;
  }
}

MediaType _csType(List types) {
  final t = types.map((e) => '$e'.toLowerCase()).toList();
  if (t.any((e) => e.contains('manga') || e.contains('comic'))) {
    return MediaType.comic;
  }
  return MediaType.video;
}

/// Reads a repository index. Supported formats:
///  * CloudStream plugins.json  (a JSON array of plugin objects with .cs3 urls)
///  * CloudStream repo.json     ({"pluginLists": [urls]})
///  * Aniyomi anime index.min.json (extension APKs)
///  * Lemex sources.json        ({"sources": [ ... ]})
Future<List<RepoEntry>> fetchRepo(String url) async {
  final res = await http
      .get(Uri.parse(url), headers: {'User-Agent': 'Lemex'})
      .timeout(const Duration(seconds: 30));
  if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
  final j = jsonDecode(utf8.decode(res.bodyBytes));
  final out = <RepoEntry>[];
  if (j is List && j.isNotEmpty && j.first is Map && (j.first as Map)['apk'] != null) {
    // Aniyomi extension index (index.min.json); the apks live in apk/ next to it.
    final baseDir = url.substring(0, url.lastIndexOf('/') + 1);
    for (final m in j) {
      if (m is! Map || m['apk'] == null) continue;
      final lang = '${m['lang'] ?? ''}';
      final name = '${m['name'] ?? m['pkg']}'.replaceFirst(RegExp(r'^Aniyomi:\s*'), '');
      out.add(RepoEntry(
        id: 'ani:${m['pkg']}',
        name: name,
        kind: 'apk',
        url: _abs(baseDir, 'apk/${m['apk']}'),
        version: '${m['version'] ?? m['code'] ?? 1}',
        lang: lang.isEmpty ? null : lang,
        type: MediaType.video,
        adult: (m['nsfw'] ?? 0) == 1 || m['nsfw'] == true,
        cats: const ['anime'],
        repo: url,
      ));
    }
  } else if (j is List) {
    for (final m in j) {
      if (m is! Map || m['url'] == null) continue;
      if (m['status'] == 0) continue; // marked as down by its author
      final name = '${m['name'] ?? m['internalName']}';
      out.add(RepoEntry(
        id: 'cs:${m['internalName'] ?? name}',
        name: name,
        kind: 'cs3',
        url: _abs(url, '${m['url']}'),
        version: '${m['version'] ?? 1}',
        icon: m['iconUrl'] == null ? null : '${m['iconUrl']}',
        lang: m['language'] == null ? null : '${m['language']}',
        type: _csType((m['tvTypes'] as List?) ?? const []),
        cats: categoriesFromTypes((m['tvTypes'] as List?) ?? const []).toList(),
        repo: url,
      ));
    }
  } else if (j is Map && j['pluginLists'] is List) {
    for (final u in j['pluginLists'] as List) {
      try {
        out.addAll(await fetchRepo(_abs(url, '$u')));
      } catch (_) {}
    }
  } else if (j is Map && j['sources'] is List) {
    for (final m in j['sources'] as List) {
      if (m is! Map || m['id'] == null || m['url'] == null) continue;
      out.add(RepoEntry(
        id: 'js:${m['id']}',
        name: '${m['name'] ?? m['id']}',
        kind: 'js',
        url: _abs(url, '${m['url']}'),
        version: '${m['version'] ?? 1}',
        icon: m['icon'] == null ? null : _abs(url, '${m['icon']}'),
        lang: m['lang'] == null ? null : '${m['lang']}',
        type: typeFrom(m['type']),
        adult: m['adult'] == true,
        cats: categoriesFromTypes(
                (m['categories'] as List?) ?? const []).toList(),
        repo: url,
      ));
    }
  } else {
    throw 'Unknown repository format';
  }
  return out;
}

/// Downloads the source file of [e] into app storage and returns its record.
Future<SourceInfo> downloadSource(RepoEntry e) async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory('${base.path}/sources');
  await dir.create(recursive: true);
  final safe = e.id.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
  final file = File('${dir.path}/$safe.${e.kind == 'cs3' ? 'cs3' : (e.kind == 'apk' ? 'apk' : 'js')}');
  final res = await http
      .get(Uri.parse(e.url), headers: {'User-Agent': 'Lemex'})
      .timeout(const Duration(seconds: 90));
  if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
  if (await file.exists()) await file.delete(); // may be read-only (dex)
  await file.writeAsBytes(res.bodyBytes, flush: true);
  return SourceInfo(
    id: e.id,
    name: e.name,
    kind: e.kind,
    version: e.version,
    path: file.path,
    icon: e.icon,
    type: e.type,
    adult: e.adult,
    lang: e.lang,
    cats: e.cats,
  );
}
