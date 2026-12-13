import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/state.dart';
import '../core/theme.dart';
import 'source_page.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenSources;
  const HomePage(
      {super.key, required this.onOpenSearch, required this.onOpenSources});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  MediaType? _filter;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = tonesOf(context);
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final list = app.activeSources
            .where((s) => _filter == null || s.type == _filter)
            .toList();
        final recent = app.recent.take(12).toList();
        return SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                  child: Text('Lemex',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
                          letterSpacing: 0.5)),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(28),
                    onTap: widget.onOpenSearch,
                    child: Container(
                      height: 52,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: t.field,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: t.line),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.search, color: cs.primary),
                          const SizedBox(width: 12),
                          Text(tr('searchHint'),
                              style: TextStyle(color: cs.onSurface.withAlpha(150))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
              SliverToBoxAdapter(
                  child: TypeChips(
                      value: _filter, onChanged: (v) => setState(() => _filter = v))),
              if (recent.isNotEmpty && _filter == null) ...[
                SliverToBoxAdapter(child: SectionHeader(title: tr('continue'))),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 214,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: recent.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, i) {
                        final h = recent[i];
                        return MediaCard(
                          item: h.item,
                          width: 118,
                          progress: h.total > 0 ? h.pos / h.total : null,
                        );
                      },
                    ),
                  ),
                ),
              ],
              if (app.sources.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyView(
                    icon: Icons.extension_outlined,
                    title: tr('noSources'),
                    hint: tr('noSourcesHint'),
                    action: FilledButton(
                        onPressed: widget.onOpenSources,
                        child: Text(tr('openSources'))),
                  ),
                )
              else
                SliverList.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) =>
                      SourceRow(key: ValueKey(list[i].id), source: list[i]),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        );
      },
    );
  }
}

class SourceAvatar extends StatelessWidget {
  final SourceInfo source;
  final double size;
  const SourceAvatar({super.key, required this.source, this.size = 28});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final letter = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: cs.primary.withAlpha(40),
          borderRadius: BorderRadius.circular(size / 3)),
      child: Text(source.name.isEmpty ? '?' : source.name[0].toUpperCase(),
          style: TextStyle(
              color: cs.primary,
              fontWeight: FontWeight.w800,
              fontSize: size * 0.5)),
    );
    if (source.icon == null) return letter;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 3),
      child: CachedNetworkImage(
        imageUrl: source.icon!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorWidget: (_, __, ___) => letter,
        placeholder: (_, __) => letter,
      ),
    );
  }
}

/// One horizontal row on the home page for a single installed source.
class SourceRow extends StatefulWidget {
  final SourceInfo source;
  const SourceRow({super.key, required this.source});

  @override
  State<SourceRow> createState() => _SourceRowState();
}

class _SourceRowState extends State<SourceRow> {
  late Future<ItemPage> _f;

  Future<ItemPage> _load() async {
    final api = SourceApi(widget.source);
    final secs = await api.sections();
    if (secs.isEmpty) return const ItemPage([], false);
    return api.section(secs.first.id, 1);
  }

  @override
  void initState() {
    super.initState();
    _f = app.homeCache.putIfAbsent(widget.source.id, _load);
  }

  void _retry() {
    app.homeCache.remove(widget.source.id);
    setState(() => _f = app.homeCache.putIfAbsent(widget.source.id, _load));
  }

  @override
  Widget build(BuildContext context) {
    final t = tonesOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: widget.source.name,
          leading: SourceAvatar(source: widget.source),
          onMore: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => SourcePage(source: widget.source))),
        ),
        SizedBox(
          height: 214,
          child: FutureBuilder<ItemPage>(
            future: _f,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: 5,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, __) => Container(
                    width: 118,
                    decoration: BoxDecoration(
                        color: t.card, borderRadius: BorderRadius.circular(14)),
                  ),
                );
              }
              if (snap.hasError) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(Engine.msg(snap.error!),
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                      ),
                      TextButton(onPressed: _retry, child: Text(tr('retry'))),
                    ],
                  ),
                );
              }
              final items = snap.data!.items;
              if (items.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(tr('noResults')),
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) => MediaCard(item: items[i], width: 118),
              );
            },
          ),
        ),
      ],
    );
  }
}
