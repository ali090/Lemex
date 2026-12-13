import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine.dart';
import 'models.dart';
import 'repo.dart';

/// Repositories added on first launch. Users can add or remove their own.
const defaultRepos = <String>[
  'https://raw.githubusercontent.com/Abodabodd/re-3arabi/refs/heads/builds/plugins.json',
  'https://raw.githubusercontent.com/ali090/Lemex/builds/sources.json',
];

final AppState app = AppState();

class AppState extends ChangeNotifier {
  late SharedPreferences _p;

  String lang = 'ar';
  String accentId = 'violet';
  bool oled = true;
  bool light = false;
  bool ageOk = false;

  List<SourceInfo> sources = [];
  List<String> repos = [];
  final Map<String, Item> favorites = {};
  final Map<String, Progress> history = {};
  List<DownloadRec> downloads = [];

  bool csAvailable = false;
  final Map<String, String> loadErrors = {};
  final Set<String> ready = {};

  List<RepoEntry> catalog = [];
  final Map<String, String> catalogErrors = {};
  bool catalogLoading = false;

  /// Cache of the first row shown for each source on the home page.
  final Map<String, Future<ItemPage>> homeCache = {};

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    lang = _p.getString('lang') ?? 'ar';
    accentId = _p.getString('accent') ?? 'violet';
    oled = _p.getBool('oled') ?? true;
    light = _p.getBool('light') ?? false;
    ageOk = _p.getBool('ageOk') ?? false;
    repos = _p.getStringList('repos') ?? List.of(defaultRepos);
    sources = _list('sources').map(SourceInfo.fromJson).toList();
    for (final m in _list('favorites')) {
      final i = Item.fromJson(m);
      favorites[i.key] = i;
    }
    for (final m in _list('history')) {
      final h = Progress.fromJson(m);
      history[h.item.key] = h;
    }
    downloads = _list('downloads').map(DownloadRec.fromJson).toList();
    unawaited(bootEngine());
  }

  List<Map> _list(String k) {
    final s = _p.getString(k);
    if (s == null) return [];
    try {
      return (jsonDecode(s) as List).cast<Map>();
    } catch (_) {
      return [];
    }
  }

  Future<void> _put(String k, Object v) => _p.setString(k, jsonEncode(v));

  // ---------------------------------------------------------------- settings

  void setLang(String v) {
    lang = v;
    _p.setString('lang', v);
    notifyListeners();
  }

  void setAccent(String v) {
    accentId = v;
    _p.setString('accent', v);
    notifyListeners();
  }

  void setOled(bool v) {
    oled = v;
    _p.setBool('oled', v);
    notifyListeners();
  }

  void setLight(bool v) {
    light = v;
    _p.setBool('light', v);
    notifyListeners();
  }

  void confirmAge() {
    ageOk = true;
    _p.setBool('ageOk', true);
    notifyListeners();
  }

  void resetAge() {
    ageOk = false;
    _p.setBool('ageOk', false);
    notifyListeners();
  }

  // ----------------------------------------------------------------- engine

  Future<void> bootEngine() async {
    try {
      final i = await Engine.info();
      csAvailable = i['cloudstream'] == true;
    } catch (_) {}
    for (final s in sources.where((s) => s.enabled)) {
      await loadSource(s);
    }
    notifyListeners();
  }

  Future<void> loadSource(SourceInfo s) async {
    try {
      await Engine.load(s.id, s.kind, s.path);
      ready.add(s.id);
      loadErrors.remove(s.id);
    } catch (e) {
      ready.remove(s.id);
      loadErrors[s.id] = Engine.msg(e);
    }
    notifyListeners();
  }

  List<SourceInfo> get activeSources =>
      sources.where((s) => s.enabled && ready.contains(s.id)).toList();

  SourceInfo? sourceById(String id) {
    for (final s in sources) {
      if (s.id == id) return s;
    }
    return null;
  }

  Future<void> install(RepoEntry e) async {
    final old = sourceById(e.id);
    if (old != null) {
      try {
        await Engine.unload(old.id);
      } catch (_) {}
    }
    final s = await downloadSource(e);
    sources.removeWhere((x) => x.id == s.id);
    sources.add(s);
    await _put('sources', sources.map((e) => e.toJson()).toList());
    homeCache.remove(s.id);
    await loadSource(s);
  }

  Future<void> remove(SourceInfo s) async {
    try {
      await Engine.unload(s.id);
    } catch (_) {}
    try {
      final f = File(s.path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    sources.removeWhere((x) => x.id == s.id);
    ready.remove(s.id);
    loadErrors.remove(s.id);
    homeCache.remove(s.id);
    await _put('sources', sources.map((e) => e.toJson()).toList());
    notifyListeners();
  }

  Future<void> setEnabled(SourceInfo s, bool v) async {
    s.enabled = v;
    await _put('sources', sources.map((e) => e.toJson()).toList());
    if (v && !ready.contains(s.id)) {
      await loadSource(s);
    }
    notifyListeners();
  }

  // ----------------------------------------------------------------- repos

  Future<void> addRepo(String url) async {
    if (!repos.contains(url)) {
      repos = [...repos, url];
      await _p.setStringList('repos', repos);
    }
    notifyListeners();
    await refreshCatalog();
  }

  Future<void> removeRepo(String url) async {
    repos = repos.where((r) => r != url).toList();
    await _p.setStringList('repos', repos);
    notifyListeners();
    await refreshCatalog();
  }

  Future<void> refreshCatalog() async {
    catalogLoading = true;
    catalogErrors.clear();
    notifyListeners();
    final all = <RepoEntry>[];
    await Future.wait(repos.map((r) async {
      try {
        all.addAll(await fetchRepo(r));
      } catch (e) {
        catalogErrors[r] = '$e';
      }
    }));
    catalog = all;
    catalogLoading = false;
    notifyListeners();
  }

  // ------------------------------------------------------------- library

  bool isFav(String key) => favorites.containsKey(key);

  void toggleFav(Item i) {
    if (favorites.containsKey(i.key)) {
      favorites.remove(i.key);
    } else {
      favorites[i.key] = i;
    }
    _put('favorites', favorites.values.map((e) => e.toJson()).toList());
    notifyListeners();
  }

  void setProgress(Item item, Chapter ch, int pos, int total) {
    history[item.key] = Progress(item, ch.id, ch.title, pos, total,
        DateTime.now().millisecondsSinceEpoch);
    _put('history', history.values.map((e) => e.toJson()).toList());
    notifyListeners();
  }

  void removeHistory(String key) {
    history.remove(key);
    _put('history', history.values.map((e) => e.toJson()).toList());
    notifyListeners();
  }

  List<Progress> get recent {
    final l = history.values.toList()
      ..sort((a, b) => b.updated.compareTo(a.updated));
    return l;
  }

  DownloadRec? downloadFor(String itemKey, String chapterId) {
    for (final d in downloads) {
      if (d.item.key == itemKey && d.chapterId == chapterId) return d;
    }
    return null;
  }

  void addDownload(DownloadRec d) {
    downloads.removeWhere((x) => x.key == d.key);
    downloads.insert(0, d);
    _put('downloads', downloads.map((e) => e.toJson()).toList());
    notifyListeners();
  }

  Future<void> removeDownload(DownloadRec d) async {
    try {
      final f = File(d.path);
      if (await f.exists()) {
        await f.delete();
      } else {
        final dir = Directory(d.path);
        if (await dir.exists()) await dir.delete(recursive: true);
      }
    } catch (_) {}
    downloads.removeWhere((x) => x.key == d.key);
    await _put('downloads', downloads.map((e) => e.toJson()).toList());
    notifyListeners();
  }
}
