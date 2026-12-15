import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../core/engine.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/state.dart';

/// Full-screen video player with its own controls: play/pause, seek bar,
/// double-tap seek, speed, quality, audio/subtitle tracks, aspect ratio,
/// orientation, volume swipe, long-press 2x and control lock.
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

  bool _controlsVisible = true;
  bool _locked = false;
  bool _playing = false;
  bool _buffering = true;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  Duration _buffered = Duration.zero;
  double? _dragValue; // seconds while the user drags the seek bar
  double _rate = 1.0;
  double _prevRate = 1.0;
  bool _longPress = false;
  int _fitIndex = 0;
  bool _landscape = true;
  double _volume = 100;
  String? _flash; // transient on-screen message
  Timer? _hideTimer;
  Timer? _flashTimer;
  late Tracks _tracks = _player.state.tracks;

  static const _fits = [BoxFit.contain, BoxFit.cover, BoxFit.fill];
  static const _rates = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  bool get _ar => app.lang == 'ar';
  String _t(String ar, String en) => _ar ? ar : en;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    if (widget.payload.streams.isNotEmpty) _open(0, widget.startMs);

    final st = _player.stream;
    _subs.add(st.playing.listen((v) => _set(() => _playing = v)));
    _subs.add(st.buffering.listen((v) => _set(() => _buffering = v)));
    _subs.add(st.duration.listen((v) => _set(() => _dur = v)));
    _subs.add(st.buffer.listen((v) => _set(() => _buffered = v)));
    _subs.add(st.tracks.listen((v) => _set(() => _tracks = v)));
    _subs.add(st.position.listen((p) {
      _set(() => _pos = p);
      final ms = p.inMilliseconds;
      if ((ms - _lastSaved).abs() > 5000) {
        _lastSaved = ms;
        widget.onProgress(ms, _player.state.duration.inMilliseconds);
      }
    }));
    _subs.add(st.completed.listen((c) {
      if (c && !_done) {
        _done = true;
        final total = _player.state.duration.inMilliseconds;
        widget.onProgress(total, total);
        widget.onNext?.call();
      }
    }));
    _scheduleHide();
  }

  void _set(VoidCallback f) {
    if (mounted) setState(f);
  }

  Future<void> _open(int i, int startMs) async {
    final s = widget.payload.streams[i];
    _sel = i;
    _done = false;
    Engine.crumb('player open ${s.url.length > 160 ? s.url.substring(0, 160) : s.url}');
    await _player.open(
      Media(
        s.url,
        httpHeaders: s.headers.isEmpty ? null : s.headers,
        start: startMs > 0 ? Duration(milliseconds: startMs) : null,
      ),
      play: true,
    );
    await _player.setRate(_rate);
    if (widget.payload.subtitles.isNotEmpty) {
      final sub = widget.payload.subtitles.first;
      try {
        await _player.setSubtitleTrack(
            SubtitleTrack.uri(sub.url, title: sub.lang, language: sub.lang));
      } catch (_) {}
    }
    _set(() {});
  }

  @override
  void dispose() {
    Engine.crumb(null);
    _hideTimer?.cancel();
    _flashTimer?.cancel();
    final ms = _player.state.position.inMilliseconds;
    final total = _player.state.duration.inMilliseconds;
    if (ms > 0) widget.onProgress(ms, total);
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const []);
    super.dispose();
  }

  // ------------------------------------------------------------- helpers

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (_playing) _set(() => _controlsVisible = false);
    });
  }

  void _toggleControls() {
    _set(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleHide();
  }

  void _showFlash(String text) {
    _flashTimer?.cancel();
    _set(() => _flash = text);
    _flashTimer = Timer(const Duration(milliseconds: 900), () => _set(() => _flash = null));
  }

  void _seekBy(int seconds) {
    var t = _player.state.position + Duration(seconds: seconds);
    if (t < Duration.zero) t = Duration.zero;
    final d = _player.state.duration;
    if (d > Duration.zero && t > d) t = d;
    _player.seek(t);
    _showFlash(seconds > 0 ? '+${seconds}s' : '${seconds}s');
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  void _toggleOrientation() {
    _landscape = !_landscape;
    SystemChrome.setPreferredOrientations(_landscape
        ? const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
        : const [DeviceOrientation.portraitUp]);
    _set(() {});
  }

  Future<T?> _menu<T>(String title, List<_Opt<T>> opts) {
    _hideTimer?.cancel();
    return showModalBottomSheet<T>(
      context: context,
      backgroundColor: const Color(0xFF16121F),
      constraints: const BoxConstraints(maxWidth: 420),
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
              child: Text(title,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            for (final o in opts)
              ListTile(
                dense: true,
                title: Text(o.label, style: const TextStyle(color: Colors.white)),
                trailing: o.selected
                    ? const Icon(Icons.check, color: Color(0xFF9D6BFF))
                    : null,
                onTap: () => Navigator.pop(context, o.value),
              ),
          ],
        ),
      ),
    ).whenComplete(_scheduleHide);
  }

  Future<void> _pickQuality() async {
    final streams = widget.payload.streams;
    final i = await _menu<int>(tr('quality'), [
      for (var k = 0; k < streams.length; k++)
        _Opt(k, streams[k].label.isEmpty ? '#${k + 1}' : streams[k].label, k == _sel),
    ]);
    if (i != null && i != _sel) _open(i, _player.state.position.inMilliseconds);
  }

  Future<void> _pickSpeed() async {
    final r = await _menu<double>(_t('السرعة', 'Speed'), [
      for (final v in _rates) _Opt(v, '${v}x', v == _rate),
    ]);
    if (r != null) {
      _rate = r;
      _player.setRate(r);
      _showFlash('${r}x');
    }
  }

  String _trackName(String? title, String? lang, String id, int n) {
    final parts = [
      if (title != null && title.isNotEmpty) title,
      if (lang != null && lang.isNotEmpty) lang,
    ];
    return parts.isEmpty ? '${_t('مسار', 'Track')} $n' : parts.join(' · ');
  }

  Future<void> _pickAudio() async {
    final list = _tracks.audio
        .where((t) => t.id != 'auto' && t.id != 'no')
        .toList();
    final cur = _player.state.track.audio;
    final t = await _menu<AudioTrack>(_t('الصوت', 'Audio'), [
      for (var i = 0; i < list.length; i++)
        _Opt(list[i], _trackName(list[i].title, list[i].language, list[i].id, i + 1),
            list[i].id == cur.id),
    ]);
    if (t != null) _player.setAudioTrack(t);
  }

  Future<void> _pickSubtitle() async {
    final list = _tracks.subtitle
        .where((t) => t.id != 'auto' && t.id != 'no')
        .toList();
    final cur = _player.state.track.subtitle;
    final t = await _menu<SubtitleTrack>(_t('الترجمة', 'Subtitles'), [
      _Opt(SubtitleTrack.no(), _t('بدون', 'Off'), cur.id == 'no'),
      for (var i = 0; i < list.length; i++)
        _Opt(list[i], _trackName(list[i].title, list[i].language, list[i].id, i + 1),
            list[i].id == cur.id),
    ]);
    if (t != null) _player.setSubtitleTrack(t);
  }

  // ------------------------------------------------------------- gestures

  void _onVerticalDrag(DragUpdateDetails d) {
    if (_locked) return;
    _volume = (_volume - d.delta.dy * 0.6).clamp(0, 100).toDouble();
    _player.setVolume(_volume);
    _showFlash('${_t('الصوت', 'Volume')} ${_volume.round()}%');
  }

  void _onDoubleTap(TapDownDetails d, double width) {
    if (_locked) return;
    _seekBy(d.localPosition.dx < width / 2 ? -10 : 10);
  }

  // ------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final streams = widget.payload.streams;
    if (streams.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black),
        body: Center(
            child: Text(tr('noStreams'),
                style: const TextStyle(color: Colors.white))),
      );
    }
    final total = _dur.inMilliseconds <= 0 ? 1.0 : _dur.inMilliseconds / 1000;
    final value = (_dragValue ?? _pos.inMilliseconds / 1000).clamp(0.0, total).toDouble();

    return PopScope(
      canPop: !_locked,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: LayoutBuilder(builder: (context, box) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggleControls,
            onDoubleTapDown: (d) => _onDoubleTap(d, box.maxWidth),
            onDoubleTap: () {},
            onVerticalDragUpdate: _onVerticalDrag,
            onLongPressStart: (_) {
              if (_locked) return;
              _prevRate = _rate;
              _longPress = true;
              _player.setRate(2.0);
              _showFlash('2x');
            },
            onLongPressEnd: (_) {
              if (_longPress) {
                _longPress = false;
                _player.setRate(_prevRate);
              }
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                Video(
                  controller: _controller,
                  controls: NoVideoControls,
                  fit: _fits[_fitIndex],
                  fill: Colors.black,
                ),
                if (_buffering)
                  const Center(
                      child: CircularProgressIndicator(color: Color(0xFF9D6BFF))),
                if (_flash != null)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20)),
                      child: Text(_flash!,
                          style: const TextStyle(color: Colors.white, fontSize: 18)),
                    ),
                  ),
                if (_controlsVisible && !_locked) ..._controls(value, total),
                if (_controlsVisible && _locked)
                  Positioned(
                    left: 16,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: IconButton.filledTonal(
                        onPressed: () {
                          _set(() => _locked = false);
                          _scheduleHide();
                        },
                        icon: const Icon(Icons.lock),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  List<Widget> _controls(double value, double total) {
    const white = Colors.white;
    return [
      // top bar
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black87, Colors.transparent]),
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                const BackButton(color: white),
                Expanded(
                  child: Text(widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: white)),
                ),
                if (widget.payload.streams.length > 1)
                  IconButton(
                      tooltip: tr('quality'),
                      onPressed: _pickQuality,
                      icon: const Icon(Icons.high_quality_outlined, color: white)),
                if (_tracks.audio.where((t) => t.id != 'auto' && t.id != 'no').length > 1)
                  IconButton(
                      tooltip: _t('الصوت', 'Audio'),
                      onPressed: _pickAudio,
                      icon: const Icon(Icons.audiotrack_outlined, color: white)),
                IconButton(
                    tooltip: _t('الترجمة', 'Subtitles'),
                    onPressed: _pickSubtitle,
                    icon: const Icon(Icons.subtitles_outlined, color: white)),
                IconButton(
                    tooltip: _t('السرعة', 'Speed'),
                    onPressed: _pickSpeed,
                    icon: const Icon(Icons.speed, color: white)),
              ],
            ),
          ),
        ),
      ),
      // centre transport
      Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
                iconSize: 38,
                onPressed: widget.onPrev,
                icon: const Icon(Icons.skip_previous),
                color: widget.onPrev == null ? Colors.white24 : white),
            const SizedBox(width: 12),
            IconButton(
                iconSize: 40,
                onPressed: () => _seekBy(-10),
                icon: const Icon(Icons.replay_10),
                color: white),
            const SizedBox(width: 8),
            IconButton.filled(
              iconSize: 48,
              style: IconButton.styleFrom(backgroundColor: Colors.black45),
              onPressed: () {
                _player.playOrPause();
                _scheduleHide();
              },
              icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
            ),
            const SizedBox(width: 8),
            IconButton(
                iconSize: 40,
                onPressed: () => _seekBy(10),
                icon: const Icon(Icons.forward_10),
                color: white),
            const SizedBox(width: 12),
            IconButton(
                iconSize: 38,
                onPressed: widget.onNext,
                icon: const Icon(Icons.skip_next),
                color: widget.onNext == null ? Colors.white24 : white),
          ],
        ),
      ),
      // bottom bar
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Colors.black87, Colors.transparent]),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: [
                        Text(_fmt(Duration(seconds: value.round())),
                            style: const TextStyle(color: white, fontSize: 12)),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 7),
                            ),
                            child: Slider(
                              min: 0,
                              max: total,
                              value: value,
                              secondaryTrackValue: (_buffered.inMilliseconds / 1000)
                                  .clamp(0.0, total)
                                  .toDouble(),
                              activeColor: const Color(0xFF9D6BFF),
                              secondaryActiveColor: Colors.white30,
                              inactiveColor: Colors.white24,
                              onChangeStart: (_) => _hideTimer?.cancel(),
                              onChanged: (v) => _set(() => _dragValue = v),
                              onChangeEnd: (v) {
                                _player.seek(Duration(milliseconds: (v * 1000).round()));
                                _set(() => _dragValue = null);
                                _scheduleHide();
                              },
                            ),
                          ),
                        ),
                        Text(_fmt(_dur),
                            style: const TextStyle(color: white, fontSize: 12)),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(children: [
                        IconButton(
                            tooltip: _t('قفل', 'Lock'),
                            onPressed: () => _set(() => _locked = true),
                            icon: const Icon(Icons.lock_open, color: white)),
                        TextButton(
                            onPressed: _pickSpeed,
                            child: Text('${_rate}x',
                                style: const TextStyle(color: white))),
                      ]),
                      Row(children: [
                        IconButton(
                            tooltip: _t('حجم الصورة', 'Aspect'),
                            onPressed: () {
                              _set(() => _fitIndex = (_fitIndex + 1) % _fits.length);
                              _showFlash(const ['Fit', 'Zoom', 'Stretch'][_fitIndex]);
                            },
                            icon: const Icon(Icons.aspect_ratio, color: white)),
                        IconButton(
                            tooltip: _t('تدوير', 'Rotate'),
                            onPressed: _toggleOrientation,
                            icon: Icon(
                                _landscape
                                    ? Icons.stay_current_portrait
                                    : Icons.stay_current_landscape,
                                color: white)),
                      ]),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

class _Opt<T> {
  final T value;
  final String label;
  final bool selected;
  _Opt(this.value, this.label, this.selected);
}
