import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/categories.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/state.dart';
import '../core/theme.dart';
import 'detail_page.dart';

void openItem(BuildContext context, Item item) {
  Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => DetailPage(item: item)));
}

IconData typeIcon(MediaType t) {
  switch (t) {
    case MediaType.video:
      return Icons.play_circle_outline;
    case MediaType.comic:
      return Icons.menu_book_outlined;
    case MediaType.gallery:
      return Icons.photo_library_outlined;
    case MediaType.other:
      return Icons.folder_outlined;
  }
}

class Cover extends StatelessWidget {
  final String? url;
  final Map<String, String> headers;
  final BoxFit fit;
  const Cover({super.key, this.url, this.headers = const {}, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final t = tonesOf(context);
    final ph = Container(color: t.field);
    if (url == null || url!.isEmpty) {
      return Container(
          color: t.field,
          child: Icon(Icons.image_outlined, color: t.line, size: 32));
    }
    return CachedNetworkImage(
      imageUrl: url!,
      httpHeaders: headers,
      fit: fit,
      placeholder: (_, __) => ph,
      errorWidget: (_, __, ___) => Container(
          color: t.field,
          child: Icon(Icons.broken_image_outlined, color: t.line, size: 32)),
    );
  }
}

class MediaCard extends StatelessWidget {
  final Item item;
  final double? width;
  final double? progress;
  const MediaCard({super.key, required this.item, this.width, this.progress});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final card = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 2 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Cover(url: item.cover, headers: item.headers),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                        color: Colors.black.withAlpha(150),
                        borderRadius: BorderRadius.circular(8)),
                    child: Icon(typeIcon(item.type), size: 14, color: Colors.white),
                  ),
                ),
                if (app.isFav(item.key))
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Icon(Icons.favorite, size: 18, color: cs.primary),
                  ),
                if (progress != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: LinearProgressIndicator(
                        value: progress!.clamp(0.0, 1.0), minHeight: 4),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontWeight: FontWeight.w600, height: 1.25)),
        if (item.subtitle != null)
          Text(item.subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: cs.onSurface.withAlpha(150))),
      ],
    );
    final w = InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => openItem(context, item),
      child: card,
    );
    return width == null ? w : SizedBox(width: width, child: w);
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? leading;
  final VoidCallback? onMore;
  const SectionHeader({super.key, required this.title, this.leading, this.onMore});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 8, 8),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 10)],
          Expanded(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
          if (onMore != null)
            TextButton(onPressed: onMore, child: Text(tr('seeAll'))),
        ],
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorView({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline,
                size: 40, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 10),
            Flexible(
              child: SingleChildScrollView(
                child: SelectableText(message, textAlign: TextAlign.center),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              FilledButton.tonal(onPressed: onRetry, child: Text(tr('retry'))),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? hint;
  final Widget? action;
  const EmptyView(
      {super.key, required this.icon, required this.title, this.hint, this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(hint!, textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}

/// Endless grid that pages through [loader] as the user scrolls.
class BrowseGrid extends StatefulWidget {
  final Future<ItemPage> Function(int page) loader;
  const BrowseGrid({super.key, required this.loader});

  @override
  State<BrowseGrid> createState() => _BrowseGridState();
}

class _BrowseGridState extends State<BrowseGrid> {
  final List<Item> _items = [];
  final Set<String> _seen = {};
  final ScrollController _sc = ScrollController();
  int _page = 1;
  bool _loading = false;
  bool _more = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sc.addListener(() {
      if (_sc.hasClients &&
          _sc.position.pixels > _sc.position.maxScrollExtent - 700) {
        _load();
      }
    });
    _load();
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading || !_more) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.loader(_page);
      for (final i in r.items) {
        if (_seen.add(i.key)) _items.add(i);
      }
      _more = r.hasMore && r.items.isNotEmpty;
      _page++;
    } catch (e) {
      _error = Engine.msg(e);
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      if (_error != null) return ErrorView(message: _error!, onRetry: _load);
      return EmptyView(icon: Icons.search_off, title: tr('noResults'));
    }
    return CustomScrollView(
      controller: _sc,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 140,
              childAspectRatio: 0.54,
              mainAxisSpacing: 12,
              crossAxisSpacing: 10,
            ),
            delegate: SliverChildBuilderDelegate(
              (_, i) => MediaCard(item: _items[i]),
              childCount: _items.length,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: _loading
                  ? const CircularProgressIndicator()
                  : (_error != null
                      ? TextButton(onPressed: _load, child: Text(tr('retry')))
                      : const SizedBox.shrink()),
            ),
          ),
        ),
      ],
    );
  }
}

/// Horizontal chips: "All" plus the given categories.
class CategoryChips extends StatelessWidget {
  final List<String> cats;
  final String? value;
  final ValueChanged<String?> onChanged;
  const CategoryChips(
      {super.key, required this.cats, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: [
          for (final c in <String?>[null, ...cats])
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(c == null ? tr('all') : categoryLabel(c)),
                selected: value == c,
                onSelected: (_) => onChanged(c),
              ),
            ),
        ],
      ),
    );
  }
}
