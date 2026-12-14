import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'home_page.dart';
import 'widgets.dart';

/// Full browser for one source: its sections plus an in-source search.
class SourcePage extends StatefulWidget {
  final SourceInfo source;
  final String? initialQuery;
  final String? initialSection;
  const SourcePage(
      {super.key, required this.source, this.initialQuery, this.initialSection});

  @override
  State<SourcePage> createState() => _SourcePageState();
}

class _SourcePageState extends State<SourcePage> {
  late final SourceApi _api = SourceApi(widget.source);
  late final TextEditingController _c =
      TextEditingController(text: widget.initialQuery ?? '');
  List<SectionDef>? _sections;
  String? _section;
  String? _sectionsError;
  late String _query = widget.initialQuery ?? '';
  late bool _searching = (widget.initialQuery ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadSections();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _loadSections() async {
    try {
      final s = await _api.sections();
      if (!mounted) return;
      setState(() {
        _sections = s;
        _section = s.isEmpty
            ? null
            : (s.any((x) => x.id == widget.initialSection)
                ? widget.initialSection
                : s.first.id);
        _sectionsError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _sectionsError = Engine.msg(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = tonesOf(context);
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _c,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                    hintText: tr('searchIn'), border: InputBorder.none),
                onSubmitted: (v) => setState(() => _query = v.trim()),
              )
            : Row(children: [
                SourceAvatar(source: widget.source, size: 26),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(widget.source.name, overflow: TextOverflow.ellipsis)),
              ]),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) {
                _query = '';
                _c.clear();
              }
            }),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!_searching && _sections != null && _sections!.length > 1)
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final s in _sections!)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(s.label),
                        selected: _section == s.id,
                        onSelected: (_) => setState(() => _section = s.id),
                      ),
                    ),
                ],
              ),
            ),
          Divider(height: 1, color: t.line),
          Expanded(child: _content()),
        ],
      ),
    );
  }

  Widget _content() {
    if (_query.isNotEmpty) {
      return BrowseGrid(
        key: ValueKey('q|$_query'),
        loader: (p) => _api.search(_query, p),
      );
    }
    if (_sectionsError != null) {
      return ErrorView(message: _sectionsError!, onRetry: _loadSections);
    }
    if (_sections == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_section == null) {
      return EmptyView(icon: Icons.search_off, title: tr('noResults'));
    }
    final id = _section!;
    return BrowseGrid(
      key: ValueKey('s|$id'),
      loader: (p) => _api.section(id, p),
    );
  }
}
