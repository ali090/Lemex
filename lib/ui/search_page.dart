import 'package:flutter/material.dart';

import '../core/categories.dart';
import '../core/engine.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/state.dart';
import '../core/theme.dart';
import 'home_page.dart';
import 'source_page.dart';
import 'widgets.dart';

/// Searches every active source at the same time and streams results in.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _c = TextEditingController();
  final Map<String, ItemPage> _results = {};
  final Map<String, String> _errors = {};
  final Set<String> _running = {};
  String? _cat;
  String _query = '';
  int _token = 0;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _run(String q) async {
    q = q.trim();
    if (q.isEmpty) return;
    final token = ++_token;
    setState(() {
      _query = q;
      _results.clear();
      _errors.clear();
      _running.clear();
    });
    final queue = app.activeSources
        .where((s) => _cat == null || categoriesOf(s).contains(_cat))
        .toList();
    Future<void> worker() async {
      while (queue.isNotEmpty && token == _token) {
        final s = queue.removeAt(0);
        if (mounted) setState(() => _running.add(s.id));
        try {
          final r = await SourceApi(s).search(q, 1);
          if (token == _token) _results[s.id] = r;
        } catch (e) {
          if (token == _token) _errors[s.id] = Engine.msg(e);
        }
        if (mounted && token == _token) setState(() => _running.remove(s.id));
      }
    }

    await Future.wait(List.generate(4, (_) => worker()));
  }

  @override
  Widget build(BuildContext context) {
    final t = tonesOf(context);
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _c,
              textInputAction: TextInputAction.search,
              onSubmitted: _run,
              decoration: InputDecoration(
                hintText: tr('searchHint'),
                filled: true,
                fillColor: t.field,
                prefixIcon: Icon(Icons.search, color: cs.primary),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _c.clear();
                    _token++;
                    setState(() {
                      _query = '';
                      _results.clear();
                      _errors.clear();
                      _running.clear();
                    });
                  },
                ),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(28),
                    borderSide: BorderSide(color: t.line)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(28),
                    borderSide: BorderSide(color: t.line)),
              ),
            ),
          ),
          CategoryChips(
              cats: categoryOrder
                  .where((c) =>
                      app.activeSources.any((s) => categoriesOf(s).contains(c)))
                  .toList(),
              value: _cat,
              onChanged: (v) {
                setState(() => _cat = v);
                if (_query.isNotEmpty) _run(_query);
              }),
          if (_running.isNotEmpty) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_query.isEmpty) {
      return EmptyView(icon: Icons.manage_search, title: tr('searchHint'));
    }
    final groups = app.activeSources.where((s) =>
        _results[s.id]?.items.isNotEmpty == true || _errors.containsKey(s.id));
    if (groups.isEmpty && _running.isEmpty) {
      return EmptyView(icon: Icons.search_off, title: tr('noResults'));
    }
    return ListView(
      children: [
        for (final s in groups) ...[
          SectionHeader(
            title: s.name,
            leading: SourceAvatar(source: s),
            onMore: _errors.containsKey(s.id)
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => SourcePage(source: s, initialQuery: _query))),
          ),
          if (_errors.containsKey(s.id))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(_errors[s.id]!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            )
          else
            SizedBox(
              height: 214,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _results[s.id]!.items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) =>
                    MediaCard(item: _results[s.id]!.items[i], width: 118),
              ),
            ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}
