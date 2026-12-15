import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/repo.dart';
import '../core/state.dart';
import '../core/theme.dart';

class ExtensionsPage extends StatefulWidget {
  const ExtensionsPage({super.key});

  @override
  State<ExtensionsPage> createState() => _ExtensionsPageState();
}

class _ExtensionsPageState extends State<ExtensionsPage> {
  final Set<String> _busy = {};
  final TextEditingController _search = TextEditingController();
  String _kind = 'all'; // all | js | cs3
  String _q = '';

  @override
  void initState() {
    super.initState();
    if (app.catalog.isEmpty && !app.catalogLoading) app.refreshCatalog();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _install(RepoEntry e) async {
    setState(() => _busy.add(e.id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      await app.install(e);
      final err = app.loadErrors[e.id];
      if (err != null) {
        messenger.showSnackBar(SnackBar(content: Text('${tr('loadError')}: $err')));
      }
    } catch (ex) {
      messenger.showSnackBar(SnackBar(content: Text(Engine.msg(ex))));
    }
    if (mounted) setState(() => _busy.remove(e.id));
  }

  bool _match(String name, String kind) {
    if (_kind != 'all' && kind != _kind) return false;
    if (_q.isEmpty) return true;
    return name.toLowerCase().contains(_q.toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    final t = tonesOf(context);
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final installed = app.sources.where((s) => _match(s.name, s.kind)).toList();
        final installedIds = app.sources.map((s) => s.id).toSet();
        final available = app.catalog
            .where((e) => !installedIds.contains(e.id) && _match(e.name, e.kind))
            .toList();
        return Scaffold(
          appBar: AppBar(
            title: Text(tr('sources')),
            actions: [
              IconButton(
                tooltip: tr('repos'),
                icon: const Icon(Icons.dns_outlined),
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const _ReposSheet(),
                ),
              ),
              IconButton(
                tooltip: tr('refresh'),
                icon: const Icon(Icons.refresh),
                onPressed: app.catalogLoading ? null : app.refreshCatalog,
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (app.catalogLoading) const LinearProgressIndicator(minHeight: 2),
              if (!app.csAvailable)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.field,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: t.line),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(tr('csOff'),
                              style: Theme.of(context).textTheme.bodySmall)),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _q = v.trim()),
                  decoration: InputDecoration(
                    hintText: tr('search'),
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: t.field,
                    isDense: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: t.line)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: t.line)),
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  children: [
                    for (final k in const ['all', 'js', 'cs3', 'apk'])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: Text(k == 'all'
                              ? tr('all')
                              : (k == 'js' ? 'JS' : (k == 'apk' ? 'Aniyomi' : 'CloudStream'))),
                          selected: _kind == k,
                          onSelected: (_) => setState(() => _kind = k),
                        ),
                      ),
                  ],
                ),
              ),
              for (final e in app.catalogErrors.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text('${e.key}\n${e.value}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12)),
                ),
              if (installed.isNotEmpty) _header(tr('installed')),
              for (final s in installed) _installedTile(context, s),
              if (available.isNotEmpty) _header(tr('available')),
              for (final e in available) _availableTile(context, e),
            ],
          ),
        );
      },
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700)),
      );

  Widget _icon(String? url, String name) {
    final cs = Theme.of(context).colorScheme;
    final letter = Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: cs.primary.withAlpha(40), borderRadius: BorderRadius.circular(12)),
      child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
          style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800)),
    );
    if (url == null) return letter;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(url,
          width: 42,
          height: 42,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => letter),
    );
  }

  Widget _installedTile(BuildContext context, SourceInfo s) {
    RepoEntry? latest;
    for (final e in app.catalog) {
      if (e.id == s.id) latest = e;
    }
    final canUpdate = latest != null && latest.version != s.version;
    final err = app.loadErrors[s.id];
    return ListTile(
      leading: _icon(s.icon, s.name),
      title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        err != null
            ? '${tr('loadError')}: $err'
            : 'v${s.version} · ${_kindName(s.kind)}'
                '${s.lang != null ? ' · ${s.lang}' : ''}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: err != null
            ? TextStyle(color: Theme.of(context).colorScheme.error)
            : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canUpdate)
            _busy.contains(s.id)
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5))
                : IconButton(
                    tooltip: tr('update'),
                    icon: const Icon(Icons.system_update_alt),
                    onPressed: () => _install(latest!),
                  ),
          Switch(value: s.enabled, onChanged: (v) => app.setEnabled(s, v)),
          IconButton(
            tooltip: tr('uninstall'),
            icon: const Icon(Icons.delete_outline),
            onPressed: () => app.remove(s),
          ),
        ],
      ),
    );
  }

  Widget _availableTile(BuildContext context, RepoEntry e) {
    final busy = _busy.contains(e.id);
    return ListTile(
      leading: _icon(e.icon, e.name),
      title: Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
          'v${e.version} · ${_kindName(e.kind)}'
          '${e.lang != null ? ' · ${e.lang}' : ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      trailing: busy
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5))
          : FilledButton.tonal(
              onPressed: (e.kind == 'cs3' && !app.csAvailable)
                  ? null
                  : () => _install(e),
              child: Text(tr('install'))),
    );
  }
}

class _ReposSheet extends StatefulWidget {
  const _ReposSheet();

  @override
  State<_ReposSheet> createState() => _ReposSheetState();
}

class _ReposSheetState extends State<_ReposSheet> {
  final TextEditingController _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('repos'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final r in app.repos)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(r, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => app.removeRepo(r),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _c,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: tr('repoUrl'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(
                onPressed: () {
                  final u = _c.text.trim();
                  if (u.startsWith('http')) {
                    app.addRepo(u);
                    _c.clear();
                  }
                },
                child: Text(tr('addRepo')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _kindName(String k) =>
    k == 'cs3' ? 'CloudStream' : (k == 'apk' ? 'Aniyomi' : 'JS');
