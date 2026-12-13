import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../core/downloads.dart';
import '../core/engine.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/state.dart';
import 'widgets.dart';

/// Resolves one chapter and shows it with the reader or the video player.
class ViewerPage extends StatefulWidget {
  final Item item;
  final SourceInfo? src;
  final Detail detail;
  final int index;
  const ViewerPage(
      {super.key,
      required this.item,
      required this.src,
      required this.detail,
      required this.index});

  @override
  State<ViewerPage> createState() => _ViewerPageState();
}

class _ViewerPageState extends State<ViewerPage> {
  late int _idx = widget.index;
  late Future<MediaPayload> _f = _load();

  Chapter get _ch => widget.detail.chapters.isEmpty
      ? Chapter('', widget.item.title)
      : widget.detail.chapters[_idx];

  Future<MediaPayload> _load() async {
    final dl = app.downloadFor(widget.item.key, _ch.id);
    if (dl != null) {
      final local = await DownloadManager.local(dl);
      if (local != null) return local;
    }
    final s = widget.src;
    if (s == null) throw 'Source not installed';
    return SourceApi(s).media(widget.item.id, _ch.id);
  }

  void _go(int i) {
    if (i < 0 || i >= widget.detail.chapters.length) return;
    setState(() {
      _idx = i;
      _f = _load();
    });
  }

  int get _startPos {
    final h = app.history[widget.item.key];
    if (h != null && h.chapterId == _ch.id) return h.pos;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.detail.chapters.length;
    return FutureBuilder<MediaPayload>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(title: Text(_ch.title)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: Text(_ch.title)),
            body: ErrorView(
                message: Engine.msg(snap.error!),
                onRetry: () => setState(() => _f = _load())),
          );
        }
        final p = snap.data!;
        void save(int pos, int total) =>
            app.setProgress(widget.item, _ch, pos, total);
        final next = _idx + 1 < n ? () => _go(_idx + 1) : null;
        final prev = _idx > 0 ? () => _go(_idx - 1) : null;
        if (p.kind == 'images') {
          return ReaderView(
            key: ValueKey('r$_idx'),
            payload: p,
            title: _ch.title,
            startPage: _startPos,
            onProgress: save,
            onNext: next,
            onPrev: prev,
          );
        }
        return PlayerView(
          key: ValueKey('p$_idx'),
          payload: p,
          title: '${widget.item.title} · ${_ch.title}',
          startMs: _startPos,
          onProgress: save,
          onNext: next,
          onPrev: prev,
        );
      },
    );
  }
}

// ======================================================================= reader

class ReaderView extends StatefulWidget {
  final MediaPayload payload;
  final String title;
  final int startPage;
  final void Function(int page, int total) onProgress;
  final VoidCallback? onNext;
  final VoidCallback? onPrev;
  const ReaderView({
    super.key,
    required this.payload,
    required this.title,
    required this.startPage,
    required this.onProgress,
    this.onNext,
    this.onPrev,
  });

  @override
  State<ReaderView> createState() => _ReaderViewState();
}

class _ReaderViewState extends State<ReaderView> {
  bool _bars = true;
  bool _paged = false;
  int _page = 0;
  final ItemScrollController _isc = ItemScrollController();
  final ItemPositionsListener _ipl = ItemPositionsListener.create();
  late final PageController _pc;

  int get _n => widget.payload.images.length;

  @override
  void initState() {
    super.initState();
    _page = widget.startPage.clamp(0, _n > 0 ? _n - 1 : 0);
    _pc = PageController(initialPage: _page);
    _ipl.itemPositions.addListener(_onScroll);
  }

  @override
  void dispose() {
    _ipl.itemPositions.removeListener(_onScroll);
    _pc.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_paged) return;
    final pos = _ipl.itemPositions.value;
    if (pos.isEmpty) return;
    final visible =
        pos.where((p) => p.itemTrailingEdge > 0.05).map((p) => p.index);
    if (visible.isEmpty || _n == 0) return;
    var first = visible.reduce((a, b) => a < b ? a : b);
    if (first >= _n) first = _n - 1;
    if (first != _page) _setPage(first);
  }

  void _setPage(int p) {
    setState(() => _page = p);
    widget.onProgress(p, _n);
  }

  Widget _image(String src, {BoxFit fit = BoxFit.fitWidth}) {
    if (widget.payload.local) {
      return Image.file(File(src), fit: fit, width: double.infinity);
    }
    return CachedNetworkImage(
      imageUrl: src,
      httpHeaders: widget.payload.imageHeaders,
      fit: fit,
      width: double.infinity,
      placeholder: (_, __) => const SizedBox(
          height: 420, child: Center(child: CircularProgressIndicator())),
      errorWidget: (_, __, ___) => const SizedBox(
          height: 200, child: Center(child: Icon(Icons.broken_image_outlined))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => setState(() => _bars = !_bars),
            child: _paged ? _pagedView() : _scrollView(),
          ),
          if (_bars)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                color: Colors.black.withAlpha(200),
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    children: [
                      const BackButton(color: Colors.white),
                      Expanded(
                        child: Text(widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white)),
                      ),
                      IconButton(
                        tooltip: _paged ? tr('scrollMode') : tr('pageMode'),
                        icon: Icon(
                            _paged ? Icons.view_day_outlined : Icons.view_carousel_outlined,
                            color: Colors.white),
                        onPressed: () {
                          final target = _page;
                          setState(() => _paged = !_paged);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (_paged) {
                              if (_pc.hasClients) _pc.jumpToPage(target);
                            } else if (_isc.isAttached) {
                              _isc.jumpTo(index: target);
                            }
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_bars)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                color: Colors.black.withAlpha(200),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      IconButton(
                          onPressed: widget.onPrev,
                          icon: const Icon(Icons.skip_previous),
                          color: Colors.white),
                      Expanded(
                        child: _n > 1
                            ? Slider(
                                min: 0,
                                max: (_n - 1).toDouble(),
                                divisions: _n - 1,
                                value: _page.clamp(0, _n - 1).toDouble(),
                                activeColor: cs.primary,
                                onChanged: (v) {
                                  final p = v.round();
                                  _setPage(p);
                                  if (_paged) {
                                    _pc.jumpToPage(p);
                                  } else {
                                    _isc.jumpTo(index: p);
                                  }
                                },
                              )
                            : const SizedBox.shrink(),
                      ),
                      Text('${_page + 1}/$_n',
                          style: const TextStyle(color: Colors.white)),
                      IconButton(
                          onPressed: widget.onNext,
                          icon: const Icon(Icons.skip_next),
                          color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _scrollView() {
    return ScrollablePositionedList.builder(
      itemScrollController: _isc,
      itemPositionsListener: _ipl,
      initialScrollIndex: _page,
      itemCount: _n + 1,
      minCacheExtent: 2500,
      itemBuilder: (_, i) {
        if (i == _n) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.onPrev != null)
                  FilledButton.tonal(
                      onPressed: widget.onPrev, child: Text(tr('prev'))),
                const SizedBox(width: 12),
                if (widget.onNext != null)
                  FilledButton(onPressed: widget.onNext, child: Text(tr('next'))),
              ],
            ),
          );
        }
        return _image(widget.payload.images[i]);
      },
    );
  }

  Widget _pagedView() {
    return PageView.builder(
      controller: _pc,
      itemCount: _n,
      onPageChanged: _setPage,
      itemBuilder: (_, i) => InteractiveViewer(
        minScale: 1,
        maxScale: 4,
        child: Center(child: _image(widget.payload.images[i], fit: BoxFit.contain)),
      ),
    );
  }
}

// ======================================================================= player

class PlayerView extends StatefulWidget {
  final MediaPayload payload;
  final String title;
  final int startMs;
  final void Function(int pos, int total) onProgress;
  final VoidCallback? onNext;
  final VoidCallback? onPrev;
  const PlayerView({
    super.key,
    required this.payload,
    required this.title,
    required this.startMs,
    required this.onProgress,
    this.onNext,
    this.onPrev,
  });

  @override
  State<PlayerView> createState() => _PlayerViewState();
}

class _PlayerViewState extends State<PlayerView> {
  late final Player _player = Player();
  late final VideoController _controller = VideoController(_player);
  final List<StreamSubscription> _subs = [];
  int _sel = 0;
  int _lastSaved = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    if (widget.payload.streams.isNotEmpty) _open(0, widget.startMs);
    _subs.add(_player.stream.position.listen((p) {
      final ms = p.inMilliseconds;
      if ((ms - _lastSaved).abs() > 5000) {
        _lastSaved = ms;
        widget.onProgress(ms, _player.state.duration.inMilliseconds);
      }
    }));
    _subs.add(_player.stream.completed.listen((c) {
      if (c && !_done) {
        _done = true;
        final total = _player.state.duration.inMilliseconds;
        widget.onProgress(total, total);
        widget.onNext?.call();
      }
    }));
  }

  Future<void> _open(int i, int startMs) async {
    final s = widget.payload.streams[i];
    _sel = i;
    await _player.open(
      Media(
        s.url,
        httpHeaders: s.headers.isEmpty ? null : s.headers,
        start: startMs > 0 ? Duration(milliseconds: startMs) : null,
      ),
      play: true,
    );
    if (widget.payload.subtitles.isNotEmpty) {
      final sub = widget.payload.subtitles.first;
      try {
        await _player.setSubtitleTrack(
            SubtitleTrack.uri(sub.url, title: sub.lang, language: sub.lang));
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    final ms = _player.state.position.inMilliseconds;
    final total = _player.state.duration.inMilliseconds;
    if (ms > 0) widget.onProgress(ms, total);
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final streams = widget.payload.streams;
    return Scaffold(
      backgroundColor: Colors.black,
      body: streams.isEmpty
          ? Center(
              child: Text(tr('noStreams'),
                  style: const TextStyle(color: Colors.white)))
          : Stack(
              children: [
                Video(controller: _controller),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      children: [
                        const BackButton(color: Colors.white),
                        Expanded(
                          child: Text(widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white)),
                        ),
                        if (widget.onPrev != null)
                          IconButton(
                              onPressed: widget.onPrev,
                              icon: const Icon(Icons.skip_previous),
                              color: Colors.white),
                        if (widget.onNext != null)
                          IconButton(
                              onPressed: widget.onNext,
                              icon: const Icon(Icons.skip_next),
                              color: Colors.white),
                        if (streams.length > 1)
                          PopupMenuButton<int>(
                            tooltip: tr('quality'),
                            icon: const Icon(Icons.high_quality_outlined,
                                color: Colors.white),
                            initialValue: _sel,
                            onSelected: (i) =>
                                _open(i, _player.state.position.inMilliseconds),
                            itemBuilder: (_) => [
                              for (var i = 0; i < streams.length; i++)
                                PopupMenuItem(
                                    value: i, child: Text(streams[i].label)),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
