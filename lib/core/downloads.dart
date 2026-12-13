import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'engine.dart';
import 'i18n.dart';
import 'models.dart';
import 'state.dart';

/// Sequential, simple offline downloader for images and direct video files.
class DownloadManager {
  /// key -> progress 0..1
  static final ValueNotifier<Map<String, double>> progress =
      ValueNotifier<Map<String, double>>({});
  static final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);

  static void _set(String key, double? v) {
    final m = Map<String, double>.of(progress.value);
    if (v == null) {
      m.remove(key);
    } else {
      m[key] = v;
    }
    progress.value = m;
  }

  static String _safe(String s) =>
      s.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0x7fffffff).toRadixString(16);

  static Future<void> start(Item item, SourceInfo src, Chapter ch) async {
    final key = '${item.key}#${ch.id}';
    if (progress.value.containsKey(key)) return;
    lastError.value = null;
    _set(key, 0);
    try {
      final m = await SourceApi(src).media(item.id, ch.id);
      final root = await getApplicationDocumentsDirectory();
      final dir = Directory(
          '${root.path}/downloads/${_safe(item.key)}/${_safe(ch.id)}');
      if (await dir.exists()) await dir.delete(recursive: true);
      await dir.create(recursive: true);

      if (m.kind == 'images') {
        for (var i = 0; i < m.images.length; i++) {
          final r = await http
              .get(Uri.parse(m.images[i]), headers: m.imageHeaders)
              .timeout(const Duration(seconds: 60));
          if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
          final name = (i + 1).toString().padLeft(4, '0');
          await File('${dir.path}/$name.img').writeAsBytes(r.bodyBytes);
          _set(key, (i + 1) / m.images.length);
        }
        app.addDownload(DownloadRec(item, ch.id, ch.title, 'images', dir.path,
            m.images.length, DateTime.now().millisecondsSinceEpoch));
      } else {
        StreamOpt? pick;
        for (final s in m.streams) {
          if (!s.url.toLowerCase().contains('.m3u8')) {
            pick = s;
            break;
          }
        }
        if (pick == null) throw tr('hlsOffline');
        final client = http.Client();
        try {
          final req = http.Request('GET', Uri.parse(pick.url))
            ..headers.addAll(pick.headers);
          final res = await client.send(req);
          if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
          final file = File('${dir.path}/video.mp4');
          final sink = file.openWrite();
          var got = 0;
          final total = res.contentLength ?? 0;
          await for (final chunk in res.stream) {
            sink.add(chunk);
            got += chunk.length;
            if (total > 0) _set(key, got / total);
          }
          await sink.close();
          app.addDownload(DownloadRec(item, ch.id, ch.title, 'video',
              file.path, 1, DateTime.now().millisecondsSinceEpoch));
        } finally {
          client.close();
        }
      }
    } catch (e) {
      lastError.value = Engine.msg(e);
    } finally {
      _set(key, null);
    }
  }

  /// Builds a payload that points to files stored on the device.
  static Future<MediaPayload?> local(DownloadRec d) async {
    try {
      if (d.kind == 'images') {
        final dir = Directory(d.path);
        if (!await dir.exists()) return null;
        final files = (await dir.list().toList())
            .whereType<File>()
            .map((f) => f.path)
            .toList()
          ..sort();
        if (files.isEmpty) return null;
        return MediaPayload(kind: 'images', images: files, local: true);
      }
      if (!await File(d.path).exists()) return null;
      return MediaPayload(
        kind: 'video',
        streams: [StreamOpt(d.path, 'Offline', const {})],
        local: true,
      );
    } catch (_) {
      return null;
    }
  }
}
