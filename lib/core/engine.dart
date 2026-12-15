import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

/// Thin client for the native Kotlin engine (MethodChannel).
class Engine {
  static const MethodChannel _ch = MethodChannel('lemex/engine');

  static String msg(Object e) {
    if (e is PlatformException) return e.message ?? e.code;
    return '$e';
  }

  static Future<Map> info() async {
    final r = await _ch.invokeMethod<Map>('info');
    return r ?? const {};
  }

  /// Stack trace of the previous crash (if any); cleared once read.
  static Future<String?> lastCrash() async {
    try {
      return await _ch.invokeMethod<String>('lastCrash');
    } catch (_) {
      return null;
    }
  }

  /// Marks what the app is doing right now (null = idle) so a silent crash can be traced.
  static Future<void> crumb(String? text) async {
    try {
      await _ch.invokeMethod('crumb', {'text': text});
    } catch (_) {}
  }

  static Future<void> load(String id, String kind, String path) async {
    await _ch.invokeMethod('load', {'id': id, 'kind': kind, 'path': path});
  }

  static Future<void> unload(String id) async {
    await _ch.invokeMethod('unload', {'id': id});
  }

  static Future<dynamic> call(String id, String method, Map args) async {
    final r = await _ch
        .invokeMethod<String>('call', {
          'id': id,
          'method': method,
          'args': jsonEncode(args),
        })
        .timeout(const Duration(seconds: 60));
    return jsonDecode(r ?? 'null');
  }
}

/// Typed access to one installed source.
class SourceApi {
  final SourceInfo src;
  SourceApi(this.src);

  Future<List<SectionDef>> sections() async {
    final r = await Engine.call(src.id, 'sections', {});
    return (r as List)
        .map((e) => SectionDef('${(e as Map)['id']}', '${e['label'] ?? e['id']}'))
        .toList();
  }

  ItemPage _page(dynamic r) {
    final m = r as Map;
    final items = ((m['items'] as List?) ?? const [])
        .map((e) => Item.fromJson(e as Map, sourceId: src.id))
        .where((e) => e.id.isNotEmpty && e.title.isNotEmpty)
        .map((e) => e.type == MediaType.other
            ? Item(
                sourceId: e.sourceId,
                id: e.id,
                title: e.title,
                cover: e.cover,
                subtitle: e.subtitle,
                type: src.type,
                headers: e.headers)
            : e)
        .toList();
    return ItemPage(items, m['hasMore'] == true);
  }

  Future<ItemPage> section(String id, int page) async =>
      _page(await Engine.call(src.id, 'section', {'id': id, 'page': page}));

  Future<ItemPage> search(String query, int page) async =>
      _page(await Engine.call(src.id, 'search', {'query': query, 'page': page}));

  Future<Detail> detail(String id) async =>
      Detail.fromJson(await Engine.call(src.id, 'detail', {'id': id}) as Map);

  Future<MediaPayload> media(String id, String chapterId) async =>
      MediaPayload.fromJson(
          await Engine.call(src.id, 'media', {'id': id, 'chapterId': chapterId})
              as Map);
}
