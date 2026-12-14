import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'engine.dart';
import 'i18n.dart';
import 'models.dart';
import 'state.dart';

/// Offline downloader for images, direct video files and (unencrypted) HLS streams.
/// At most two downloads run at once; the rest wait in a queue.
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

  static final Set<String> _cancelled = {};
  static int _running = 0;
  static final List<Completer<void>> _waiters = [];

  static void cancel(String key) => _cancelled.add(key);

  static void _check(String key) {
    if (_cancelled.contains(key)) throw 'cancelled';
  }

  static Future<void> _acquire() async {
    if (_running < 2) {
      _running++;
      return;
    }
    final c = Completer<void>();
    _waiters.add(c);
    await c.future;
  }

  static void _release() {
    if (_waiters.isNotEmpty) {
      _waiters.removeAt(0).complete();
    } else {
      _running--;
    }
  }

  static String _safe(String s) =>
      s.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0x7fffffff).toRadixString(16);

  static Future<void> start(Item item, SourceInfo src, Chapter ch) async {
    final key = '${item.key}#${ch.id}';
    if (progress.value.containsKey(key)) return;
    lastError.value = null;
    _set(key, 0);
    Directory? made;
    await _acquire();
    try {
      _check(key);
      final m = await SourceApi(src).media(item.id, ch.id);
      _check(key);
      final root = await getApplicationDocumentsDirectory();
      final dir = Directory(
          '${root.path}/downloads/${_safe(item.key)}/${_safe(ch.id)}');
      if (await dir.exists()) await dir.delete(recursive: true);
      await dir.create(recursive: true);
      made = dir;

      if (m.kind == 'images') {
        for (var i = 0; i < m.images.length; i++) {
          _check(key);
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
        StreamOpt? direct;
        StreamOpt? hls;
        for (final s in m.streams) {
          final isHls = s.url.toLowerCase().contains('.m3u8');
          if (!isHls) {
            direct ??= s;
          } else {
            hls ??= s;
          }
        }
        if (direct == null && hls == null) throw tr('noStreams');
        if (direct != null) {
          final client = http.Client();
          try {
            final req = http.Request('GET', Uri.parse(direct.url))
              ..headers.addAll(direct.headers);
            final res = await client.send(req);
            if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
            final file = File('${dir.path}/video.mp4');
            final sink = file.openWrite();
            var got = 0;
            final total = res.contentLength ?? 0;
            try {
              await for (final chunk in res.stream) {
                _check(key);
                sink.add(chunk);
                got += chunk.length;
                if (total > 0) _set(key, got / total);
              }
            } finally {
              await sink.close();
            }
            app.addDownload(DownloadRec(item, ch.id, ch.title, 'video',
                file.path, 1, DateTime.now().millisecondsSinceEpoch));
          } finally {
            client.close();
          }
        } else {
          final file = await _hls(hls!, dir, key);
          app.addDownload(DownloadRec(item, ch.id, ch.title, 'video',
              file.path, 1, DateTime.now().millisecondsSinceEpoch));
        }
      }
    } catch (e) {
      if (made != null) {
        try {
          if (await made.exists()) await made.delete(recursive: true);
        } catch (_) {}
      }
      if (!_cancelled.contains(key)) lastError.value = Engine.msg(e);
    } finally {
      _cancelled.remove(key);
      _set(key, null);
      _release();
    }
  }

  // ------------------------------------------------------------------ HLS

  static Future<File> _hls(StreamOpt s, Directory dir, String key) async {
    final headers = s.headers;
    Future<String> getText(String url) async {
      final r = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
      return r.body;
    }

    var url = s.url;
    var text = await getText(url);
    if (text.contains('#EXT-X-STREAM-INF')) {
      // Master playlist: take the highest-bandwidth variant.
      final lines = text.split('\n').map((l) => l.trim()).toList();
      String? best;
      var bestBw = -1;
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].startsWith('#EXT-X-STREAM-INF')) continue;
        final m = RegExp(r'BANDWIDTH=(\d+)').firstMatch(lines[i]);
        final bw = int.tryParse(m?.group(1) ?? '') ?? 0;
        var j = i + 1;
        while (j < lines.length && (lines[j].isEmpty || lines[j].startsWith('#'))) {
          j++;
        }
        if (j < lines.length && bw > bestBw) {
          bestBw = bw;
          best = lines[j];
        }
      }
      if (best == null) throw 'Empty playlist';
      url = Uri.parse(url).resolve(best).toString();
      text = await getText(url);
    }
    if (RegExp(r'#EXT-X-KEY:METHOD=(?!NONE)').hasMatch(text)) {
      throw tr('hlsEncrypted');
    }
    final base = Uri.parse(url);
    String? init;
    final segs = <String>[];
    for (final raw in text.split('\n')) {
      final l = raw.trim();
      if (l.isEmpty) continue;
      if (l.startsWith('#EXT-X-MAP')) {
        final m = RegExp(r'URI="([^"]+)"').firstMatch(l);
        if (m != null) init = base.resolve(m.group(1)!).toString();
        continue;
      }
      if (l.startsWith('#')) continue;
      segs.add(base.resolve(l).toString());
    }
    if (segs.isEmpty) throw 'Empty playlist';

    // Segments are joined into one file: a single .ts (or .mp4 when fragmented).
    final out = File('${dir.path}/video.${init != null ? 'mp4' : 'ts'}');
    final sink = out.openWrite();
    try {
      if (init != null) sink.add(await _fetch(init, headers, key));
      const batch = 4;
      for (var i = 0; i < segs.length; i += batch) {
        _check(key);
        final end = math.min(i + batch, segs.length);
        final parts = await Future.wait(
            [for (var k = i; k < end; k++) _fetch(segs[k], headers, key)]);
        for (final p in parts) {
          sink.add(p);
        }
        _set(key, end / segs.length);
      }
    } finally {
      await sink.close();
    }
    return out;
  }

  static Future<List<int>> _fetch(
      String url, Map<String, String> headers, String key) async {
    Object? last;
    for (var a = 0; a < 3; a++) {
      _check(key);
      try {
        final r = await http
            .get(Uri.parse(url), headers: headers)
            .timeout(const Duration(seconds: 60));
        if (r.statusCode == 200) return r.bodyBytes;
        last = 'HTTP ${r.statusCode}';
      } catch (e) {
        last = e;
      }
      await Future.delayed(Duration(milliseconds: 500 * (a + 1)));
    }
    throw last ?? 'download failed';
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
