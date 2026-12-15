import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine.dart';
import 'models.dart';
import 'repo.dart';

/// Repositories added on first launch. Users can add or remove their own.
const defaultRepos = <String>[
  'https://raw.githubusercontent.com/Abodabodd/re-3arabi/refs/heads/builds/plugins.json',
  'https://raw.githubusercontent.com/ali090/Lemex/builds/sources.json',
  'https://raw.githubusercontent.com/yuzono/anime-repo/repo/index.min.json',
];

final AppState app = AppState();

/// A local profile. Everything is stored on this device only.
class Account {
  final String id;
  String name;
  int color; // index into [accountColors]
  Account(this.id, this.name, this.color);

  factory Account.fromJson(Map j) =>
      Account('${j['id']}', '${j['name']}', (j['color'] as num?)?.toInt() ?? 0);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'color': color};
}

const accountColors = <int>[
  0xFF9D6BFF,
  0xFF4DA3FF,
  0xFF3DD6A0,
  0xFFFFB74D,
  0xFFFF6B8A,
  0xFFE05CFF,
  0xFF5CE1E6,
  0xFFB0BEC5,
];

class AppState extends ChangeNotifier {
  late SharedPreferences _p;

  String lang = 'ar';
  String accentId = 'violet';
  bool oled = true;
  bool light = false;

  List<Account> accounts = [];
  Account? current;
  bool signedIn = false;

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
    repos = _p.getStringList('repos') ?? List.of(defaultRepos);
    sources = _list('sources').map(SourceInfo.fromJson).toList();
    accounts = _list('accounts').map(Account.fromJson).toList();
    final last = _p.getString('lastAccount');
    if (accounts.isNotEmpty) {
      current = accounts.firstWhere((a) => a.id == last,
          orElse: () => accounts.first);
      // A single profile signs in automatically; several show the picker.
      if (accounts.length == 1) {
        signedIn = true;
        _loadAccountData();
      }
    }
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

  /// Preference key for per-account data.
  String _k(String name, [Account? a]) => 'a_${(a ?? current)?.id ?? 'none'}_$name';

  void _loadAccountData() {
    favorites.clear();
    history.clear();
    for (final m in _list(_k('favorites'))) {
      final i = Item.fromJson(m);
      favorites[i.key] = i;
    }
    for (final m in _list(_k('history'))) {
      final h = Progress.fromJson(m);
      history[h.item.key] = h;
    }
    downloads = _list(_k('downloads')).map(DownloadRec.fromJson).toList();
  }

  // ---------------------------------------------------------------- accounts

  Future<void> _saveAccounts() async {
    await _put('accounts', accounts.map((a) => a.toJson()).toList());
    if (current != null) await _p.setString('lastAccount', current!.id);
  }

  Future<void> createAccount(String name, int color) async {
    final a = Account(DateTime.now().millisecondsSinceEpoch.toString(),
        name.trim().isEmpty ? 'Lemex' : name.trim(), color);
    final first = accounts.isEmpty;
    accounts = [...accounts, a];
    if (first) {
      // Data saved before accounts existed moves into the first profile.
      for (final n in ['favorites', 'history', 'downloads']) {
        final old = _p.getString(n);
        if (old != null) {
          await _p.setString(_k(n, a), old);
          await _p.remove(n);
        }
      }
    }
    current = a;
    signedIn = true;
    await _saveAccounts();
    _loadAccountData();
    notifyListeners();
  }

  Future<void> signIn(Account a) async {
    current = a;
    signedIn = true;
    await _p.setString('lastAccount', a.id);
    _loadAccountData();
    notifyListeners();
  }

  void signOut() {
    signedIn = false;
    notifyListeners();
  }

  Future<void> updateAccount(Account a, {String? name, int? color}) async {
    if (name != null && name.trim().isNotEmpty) a.name = name.trim();
    if (color != null) a.color = color;
    await _saveAccounts();
    notifyListeners();
  }

  Future<void> deleteAccount(Account a) async {
    for (final n in ['favorites', 'history', 'downloads']) {
      await _p.remove(_k(n, a));
    }
    accounts = accounts.where((x) => x.id != a.id).toList();
    if (current?.id == a.id) {
      current = accounts.isEmpty ? null : accounts.first;
      signedIn = false;
      favorites.clear();
      history.clear();
      downloads = [];
    }
    await _saveAccounts();
    if (accounts.length == 1 && current != null) {
      await signIn(current!);
      return;
    }
    notifyListeners();
  }

  // ------------------------------------------------------------------ backup

  /// Everything except downloaded files and installed plugin files.
  Map<String, dynamic> exportBackup() {
    return {
      'app': 'lemex',
      'version': 1,
      'exported': DateTime.now().toIso8601String(),
      'settings': {
        'lang': lang,
        'accent': accentId,
        'oled': oled,
        'light': light,
      },
      'repos': repos,
      'accounts': [
        for (final a in accounts)
          {
            'account': a.toJson(),
            'favorites': a.id == current?.id
                ? favorites.values.map((e) => e.toJson()).toList()
                : _list(_k('favorites', a)),
            'history': a.id == current?.id
                ? history.values.map((e) => e.toJson()).toList()
                : _list(_k('history', a)),
          }
      ],
    };
  }

  /// Returns the number of accounts restored; throws on an invalid file.
  Future<int> restoreBackup(String text) async {
    final data = jsonDecode(text);
    if (data is! Map || data['app'] != 'lemex') {
      throw const FormatException('not a Lemex backup');
    }
    final st = data['settings'];
    if (st is Map) {
      lang = '${st['lang'] ?? lang}';
      accentId = '${st['accent'] ?? accentId}';
      oled = st['oled'] is bool ? st['oled'] as bool : oled;
      light = st['light'] is bool ? st['light'] as bool : light;
      await _p.setString('lang', lang);
      await _p.setString('accent', accentId);
      await _p.setBool('oled', oled);
      await _p.setBool('light', light);
    }
    final rs = data['repos'];
    if (rs is List) {
      repos = {...repos, ...rs.map((e) => '$e')}.toList();
      await _p.setStringList('repos', repos);
    }
    var n = 0;
    for (final e in (data['accounts'] as List? ?? const []).cast<Map>()) {
      final a = Account.fromJson(e['account'] as Map);
      final i = accounts.indexWhere((x) => x.id == a.id);
      if (i >= 0) {
        accounts[i] = a;
      } else {
        accounts = [...accounts, a];
      }
      await _put(_k('favorites', a), e['favorites'] ?? []);
      await _put(_k('history', a), e['history'] ?? []);
      n++;
    }
    if (accounts.isNotEmpty && current == null) current = accounts.first;
    if (current != null) {
      current = accounts.firstWhere((x) => x.id == current!.id,
          orElse: () => accounts.first);
    }
    await _saveAccounts();
    if (current != null) _loadAccountData();
    if (accounts.length == 1 && current != null) signedIn = true;
    notifyListeners();
    return n;
  }

  /// Folder where backup files are written (reachable with a file manager on most phones).
  Future<Directory> backupDir() async {
    Directory? d;
    try {
      d = await getExternalStorageDirectory();
    } catch (_) {}
    d ??= await getApplicationDocumentsDirectory();
    final dir = Directory('${d.path}/backups');
    await dir.create(recursive: true);
    return dir;
  }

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
    // Sources installed before categories existed get theirs from the catalog.
    var changed = false;
    for (final src in sources) {
      if (src.cats.isNotEmpty) continue;
      for (final e in all) {
        if (e.id == src.id && e.cats.isNotEmpty) {
          src.cats = e.cats;
          changed = true;
          break;
        }
      }
    }
    if (changed) {
      await _put('sources', sources.map((e) => e.toJson()).toList());
    }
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
    _put(_k('favorites'), favorites.values.map((e) => e.toJson()).toList());
    notifyListeners();
  }

  void setProgress(Item item, Chapter ch, int pos, int total) {
    history[item.key] = Progress(item, ch.id, ch.title, pos, total,
        DateTime.now().millisecondsSinceEpoch);
    _put(_k('history'), history.values.map((e) => e.toJson()).toList());
    notifyListeners();
  }

  void removeHistory(String key) {
    history.remove(key);
    _put(_k('history'), history.values.map((e) => e.toJson()).toList());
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
    _put(_k('downloads'), downloads.map((e) => e.toJson()).toList());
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
    await _put(_k('downloads'), downloads.map((e) => e.toJson()).toList());
    notifyListeners();
  }
}
