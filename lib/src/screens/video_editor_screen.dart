import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../services/video_editing_service.dart';

class EditedVideo {
  const EditedVideo(this.path, this.cover);
  final String path;
  final Uint8List cover;
}

class VideoEditorScreen extends StatefulWidget {
  const VideoEditorScreen({super.key, required this.path});
  final String path;
  @override
  State<VideoEditorScreen> createState() => _VideoEditorScreenState();
}

class _VideoEditorScreenState extends State<VideoEditorScreen> {
  final _service = VideoEditingService();
  VideoPlayerController? _player;
  RangeValues _trim = const RangeValues(0, 1);
  double _duration = 1, _volume = 1;
  bool _busy = false, _ready = false;
  String? _error;
  final List<Uint8List?> _frames = List.filled(8, null);
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final player = VideoPlayerController.file(File(widget.path));
    _player = player;
    try {
      await player.initialize();
      if (!mounted) return;
      _duration = player.value.duration.inMilliseconds.toDouble();
      if (_duration < 500) {
        throw StateError('Choose a video at least half a second long.');
      }
      _trim = RangeValues(0, _duration);
      player.addListener(_loopTrim);
      setState(() => _ready = true);
      _loadFrames();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not open video: $e');
    }
  }

  Future<void> _loadFrames() async {
    for (var i = 0; i < _frames.length; i++) {
      try {
        final frame = await _service.frame(
          widget.path,
          (_duration * i / _frames.length).round(),
        );
        if (!mounted) return;
        setState(() => _frames[i] = frame);
      } catch (_) {
        // The timeline remains usable if a thumbnail cannot be extracted.
      }
    }
  }

  String _time(double ms) {
    final seconds = (ms / 1000).floor();
    return '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  void _moveHandle(bool start, double delta, double width) {
    final change = delta / width * _duration;
    final value = start
        ? RangeValues((_trim.start + change).clamp(0, _trim.end - 500), _trim.end)
        : RangeValues(_trim.start, (_trim.end + change).clamp(_trim.start + 500, _duration));
    setState(() => _trim = value);
    _player!.pause();
    _player!.seekTo(Duration(milliseconds: (start ? value.start : value.end - 1).round()));
  }

  void _loopTrim() {
    final p = _player!;
    if (p.value.isPlaying && p.value.position.inMilliseconds >= _trim.end) {
      p.pause();
      p.seekTo(Duration(milliseconds: _trim.start.round()));
    }
  }

  Future<void> _next() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? output;
    try {
      await _player!.pause();
      output = await _service.export(
        widget.path,
        _trim.start.round(),
        _trim.end.round(),
        _volume,
      );
      if (!mounted) {
        await File(output).delete();
        return;
      }
      final cover = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(builder: (_) => VideoCoverScreen(path: output!)),
      );
      if (cover != null && mounted) {
        Navigator.pop(context, EditedVideo(output, cover));
      } else {
        await File(output).delete();
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not prepare video: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _player?.removeListener(_loopTrim);
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('Edit video'), actions: [
        TextButton(onPressed: _ready && !_busy ? _next : null, child: Text(_busy ? 'Preparing…' : 'Next')),
      ]),
      body: !_ready
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Text(_error!),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SizedBox(
                  height: 320,
                  child: Center(
                    child: Container(
                      decoration: BoxDecoration(border: Border.all(color: Colors.white)),
                      child: AspectRatio(
                        aspectRatio: _player!.value.aspectRatio,
                        child: VideoPlayer(_player!),
                      ),
                    ),
                  ),
                ),
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: _player!,
                  builder: (_, value, _) => Row(children: [
                    Expanded(child: Text('${_time(value.position.inMilliseconds.toDouble())}/${_time(_duration)}', style: const TextStyle(color: Colors.white70))),
                    IconButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            if (value.isPlaying) {
                              await _player!.pause();
                            } else {
                              await _player!.play();
                            }
                          },
                    icon: Icon(
                      value.isPlaying ? Icons.pause : Icons.play_arrow,
                      color: Colors.white,
                    ),
                  ), const Expanded(child: SizedBox())]),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(_time(_trim.start), style: const TextStyle(color: Colors.white70)),
                  Text(_time(_trim.end), style: const TextStyle(color: Colors.white70)),
                ]),
                const SizedBox(height: 8),
                LayoutBuilder(builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final left = _trim.start / _duration * width;
                  final right = _trim.end / _duration * width;
                  return SizedBox(height: 64, child: Stack(children: [
                    Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Row(children: _frames.map((frame) => Expanded(child: frame == null ? Container(color: Colors.white24) : Image.memory(frame, fit: BoxFit.cover, height: 64))).toList()))),
                    Positioned(left: 0, width: left, top: 0, bottom: 0, child: Container(color: Colors.black54)),
                    Positioned(left: right, right: 0, top: 0, bottom: 0, child: Container(color: Colors.black54)),
                    Positioned(left: left, width: right - left, top: 0, bottom: 0, child: IgnorePointer(child: Container(decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 2), borderRadius: BorderRadius.circular(6))))),
                    for (final isStart in [true, false])
                      Positioned(left: ((isStart ? left : right) - 12).clamp(0.0, width - 24), top: 0, bottom: 0, width: 24, child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragUpdate: _busy ? null : (details) => _moveHandle(isStart, details.delta.dx, width),
                        child: Center(child: Container(width: 10, height: 48, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)), child: Icon(isStart ? Icons.chevron_left : Icons.chevron_right, size: 10, color: Colors.black))),
                      )),
                  ]));
                }),
                const SizedBox(height: 12),
                Center(child: Text('Drag the handles to trim', style: TextStyle(color: Colors.grey.shade400))),
                const SizedBox(height: 16),
                Text('Volume · ${(_volume * 100).round()}%', style: const TextStyle(color: Colors.white)),
                Slider(
                  value: _volume,
                  min: 0,
                  max: Platform.isIOS ? 1 : 2,
                  divisions: Platform.isIOS ? 10 : 20,
                  onChanged: _busy
                      ? null
                      : (value) {
                          setState(() => _volume = value);
                          _player!.setVolume(value.clamp(0, 1));
                        },
                ),
                if (_volume > 1)
                  const Text(
                    'Volume boost is applied when you continue. Preview uses original volume.', style: TextStyle(color: Colors.white70),
                  ),
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : _next,
                  child: Text(
                    _busy ? 'Preparing video…' : 'Next: choose cover',
                  ),
                ),
              ],
            ),
    ),
  );
}

class VideoCoverScreen extends StatefulWidget {
  const VideoCoverScreen({super.key, required this.path});
  final String path;
  @override
  State<VideoCoverScreen> createState() => _VideoCoverScreenState();
}

class _VideoCoverScreenState extends State<VideoCoverScreen> {
  final _service = VideoEditingService();
  VideoPlayerController? _player;
  Uint8List? _frame;
  double _position = 0, _duration = 1;
  int _request = 0;
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = VideoPlayerController.file(File(widget.path));
      _player = p;
      await p.initialize();
      if (!mounted) return;
      _duration = (p.value.duration.inMilliseconds - 1)
          .clamp(1, double.maxFinite)
          .toDouble();
      await _extract();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _extract() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bytes = await _service.frame(widget.path, _position.round());
      if (mounted && request == _request) {
        setState(() {
          _frame = bytes;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted && request == _request) {
        setState(() {
          _error = 'Could not load frame. Try another position.';
          _loading = false;
          _frame = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Choose video cover')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        SizedBox(
          height: 360,
          child: _frame == null
              ? (_player?.value.isInitialized == true
                    ? Center(
                        child: AspectRatio(
                          aspectRatio: _player!.value.aspectRatio,
                          child: VideoPlayer(_player!),
                        ),
                      )
                    : const Center(child: Icon(Icons.movie_outlined, size: 64)))
              : Image.memory(_frame!, fit: BoxFit.contain),
        ),
        if (_loading) const LinearProgressIndicator(),
        const SizedBox(height: 20),
        Text('Cover frame · ${(_position / 1000).toStringAsFixed(1)}s'),
        Slider(
          value: _position,
          max: _duration,
          onChanged: _player?.value.isInitialized != true
              ? null
              : (value) => setState(() {
                  _position = value;
                  _request++;
                  _loading = false;
                  _frame = null;
                  _player!.seekTo(Duration(milliseconds: value.round()));
                }),
          onChangeEnd: (_) => _extract(),
        ),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.red)),
        FilledButton(
          onPressed: _loading || _frame == null
              ? null
              : () => Navigator.pop(context, _frame),
          child: const Text('Use this cover'),
        ),
      ],
    ),
  );
}
