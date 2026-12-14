import 'package:flutter/material.dart';

import '../core/downloads.dart';
import '../core/engine.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/state.dart';
import '../core/theme.dart';
import 'viewer_page.dart';
import 'widgets.dart';

class DetailPage extends StatefulWidget {
  final Item item;
  const DetailPage({super.key, required this.item});

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  late Future<Detail> _f;
  bool _expanded = false;

  SourceInfo? get _src => app.sourceById(widget.item.sourceId);

  Future<Detail> _load() {
    final s = _src;
    if (s == null) return Future.error('Source not installed');
    return SourceApi(s).detail(widget.item.id);
  }

  @override
  void initState() {
    super.initState();
    _f = _load();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Detail>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Scaffold(
              appBar: AppBar(),
              body: const Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: ErrorView(
                message: Engine.msg(snap.error!),
                onRetry: () => setState(() => _f = _load())),
          );
        }
        return _body(context, snap.data!);
      },
    );
  }

  bool _isVideo(Detail d) {
    if (d.type != MediaType.other) return d.type == MediaType.video;
    return widget.item.type == MediaType.video;
  }

  void _open(Detail d, int index) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ViewerPage(
          item: widget.item, src: _src, detail: d, index: index),
    ));
  }

  Widget _body(BuildContext context, Detail d) {
    final cs = Theme.of(context).colorScheme;
    final t = tonesOf(context);
    final item = widget.item;
    final cover = d.cover ?? item.cover;
    final video = _isVideo(d);
    return ListenableBuilder(
      listenable: Listenable.merge([app, DownloadManager.progress]),
      builder: (context, _) {
        final hist = app.history[item.key];
        var resumeIndex = 0;
        if (hist != null) {
          final i = d.chapters.indexWhere((c) => c.id == hist.chapterId);
          if (i >= 0) resumeIndex = i;
        }
        final fav = app.isFav(item.key);
        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 360,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Cover(url: cover, headers: item.headers),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Theme.of(context).scaffoldBackgroundColor,
                            ],
                            stops: const [0.45, 1],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.title.isEmpty ? item.title : d.title,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(_src?.name ?? '',
                          style: TextStyle(color: cs.primary)),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: d.chapters.isEmpty && !video
                                  ? () => _open(d, 0)
                                  : (d.chapters.isEmpty
                                      ? null
                                      : () => _open(d, resumeIndex)),
                              icon: Icon(video
                                  ? Icons.play_arrow_rounded
                                  : Icons.menu_book_rounded),
                              label: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Text(hist != null
                                    ? '${tr('resume')} · ${hist.chapterTitle}'
                                    : (video ? tr('play') : tr('read'))),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton.filledTonal(
                            onPressed: () => app.toggleFav(item),
                            icon: Icon(
                                fav ? Icons.favorite : Icons.favorite_border,
                                color: fav ? cs.primary : null),
                          ),
                        ],
                      ),
                      if (d.tags.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final tag in d.tags.take(40))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                    color: t.field,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: t.line)),
                                child: Text(tag,
                                    style:
                                        Theme.of(context).textTheme.labelMedium),
                              ),
                          ],
                        ),
                      ],
                      if (d.description != null) ...[
                        const SizedBox(height: 18),
                        GestureDetector(
                          onTap: () => setState(() => _expanded = !_expanded),
                          child: Text(d.description!,
                              maxLines: _expanded ? null : 4,
                              overflow:
                                  _expanded ? null : TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Text(tr('chapters'),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                          ),
                          if (d.chapters.length > 1)
                            TextButton.icon(
                              onPressed: () => _downloadAll(d),
                              icon: const Icon(Icons.download_for_offline_outlined),
                              label: Text(tr('downloadAll')),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ),
              if (d.chapters.isEmpty)
                SliverToBoxAdapter(
                    child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Text(tr('noChapters'))))
              else
                SliverList.builder(
                  itemCount: d.chapters.length,
                  itemBuilder: (_, i) => _chapterTile(context, d, i, hist),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        );
      },
    );
  }

  Widget _chapterTile(BuildContext context, Detail d, int i, Progress? hist) {
    final ch = d.chapters[i];
    final cs = Theme.of(context).colorScheme;
    final key = '${widget.item.key}#${ch.id}';
    final prog = DownloadManager.progress.value[key];
    final dl = app.downloadFor(widget.item.key, ch.id);
    final current = hist != null && hist.chapterId == ch.id;
    Widget trailing;
    if (prog != null) {
      trailing = IconButton(
        tooltip: tr('cancel'),
        onPressed: () => DownloadManager.cancel(key),
        icon: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                  strokeWidth: 2.5, value: prog > 0 ? prog : null),
            ),
            const Icon(Icons.close, size: 14),
          ],
        ),
      );
    } else if (dl != null) {
      trailing = IconButton(
        icon: Icon(Icons.download_done, color: cs.primary),
        onPressed: () => _confirmDelete(dl),
      );
    } else {
      trailing = IconButton(
        icon: const Icon(Icons.download_outlined),
        onPressed: () => _download(d, ch),
      );
    }
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18),
      title: Text(ch.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontWeight: current ? FontWeight.w800 : FontWeight.w500,
              color: current ? cs.primary : null)),
      trailing: trailing,
      onTap: () => _open(d, i),
    );
  }

  Future<void> _download(Detail d, Chapter ch) async {
    final s = _src;
    if (s == null) return;
    final messenger = ScaffoldMessenger.of(context);
    await DownloadManager.start(widget.item, s, ch);
    final err = DownloadManager.lastError.value;
    if (err != null) {
      messenger.showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _downloadAll(Detail d) async {
    final s = _src;
    if (s == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final todo = [
      for (final ch in d.chapters)
        if (app.downloadFor(widget.item.key, ch.id) == null &&
            !DownloadManager.progress.value
                .containsKey('${widget.item.key}#${ch.id}'))
          ch
    ];
    if (todo.isEmpty) return;
    messenger.showSnackBar(
        SnackBar(content: Text('${tr('queued')} (${todo.length})')));
    await Future.wait([
      for (final ch in todo) DownloadManager.start(widget.item, s, ch),
    ]);
    final err = DownloadManager.lastError.value;
    if (err != null) messenger.showSnackBar(SnackBar(content: Text(err)));
  }

  Future<void> _confirmDelete(DownloadRec dl) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('delete')),
        content: Text(dl.chapterTitle),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr('cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(c, true), child: Text(tr('delete'))),
        ],
      ),
    );
    if (ok == true) await app.removeDownload(dl);
  }
}
