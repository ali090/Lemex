import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/state.dart';
import 'viewer_page.dart';
import 'widgets.dart';

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            TabBar(tabs: [
              Tab(text: tr('favorites')),
              Tab(text: tr('history')),
              Tab(text: tr('downloads')),
            ]),
            Expanded(
              child: ListenableBuilder(
                listenable: app,
                builder: (context, _) => TabBarView(children: [
                  _favorites(context),
                  _history(context),
                  _downloads(context),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _favorites(BuildContext context) {
    final favs = app.favorites.values.toList().reversed.toList();
    if (favs.isEmpty) {
      return EmptyView(icon: Icons.favorite_border, title: tr('emptyFav'));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 140,
        childAspectRatio: 0.54,
        mainAxisSpacing: 12,
        crossAxisSpacing: 10,
      ),
      itemCount: favs.length,
      itemBuilder: (_, i) => MediaCard(item: favs[i]),
    );
  }

  Widget _history(BuildContext context) {
    final list = app.recent;
    if (list.isEmpty) {
      return EmptyView(icon: Icons.history, title: tr('emptyHistory'));
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 4),
      itemBuilder: (_, i) {
        final h = list[i];
        final frac = h.total > 0 ? (h.pos / h.total).clamp(0.0, 1.0) : 0.0;
        return ListTile(
          leading: SizedBox(
            width: 48,
            height: 68,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Cover(url: h.item.cover, headers: h.item.headers),
            ),
          ),
          title: Text(h.item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(h.chapterTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: frac, minHeight: 3),
            ],
          ),
          trailing: IconButton(
            tooltip: tr('clearHistory'),
            icon: const Icon(Icons.close),
            onPressed: () => app.removeHistory(h.item.key),
          ),
          onTap: () => openItem(context, h.item),
        );
      },
    );
  }

  Widget _downloads(BuildContext context) {
    final list = app.downloads;
    if (list.isEmpty) {
      return EmptyView(icon: Icons.download_outlined, title: tr('emptyDl'));
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final d = list[i];
        return ListTile(
          leading: SizedBox(
            width: 48,
            height: 68,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Cover(url: d.item.cover, headers: d.item.headers),
            ),
          ),
          title: Text(d.item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
              '${d.chapterTitle}${d.kind == 'images' ? ' · ${d.count} ${tr('pages')}' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => app.removeDownload(d),
          ),
          onTap: () {
            final detail = Detail(
              id: d.item.id,
              title: d.item.title,
              cover: d.item.cover,
              type: d.item.type,
              chapters: [Chapter(d.chapterId, d.chapterTitle)],
            );
            Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ViewerPage(
                  item: d.item,
                  src: app.sourceById(d.item.sourceId),
                  detail: detail,
                  index: 0),
            ));
          },
        );
      },
    );
  }
}
