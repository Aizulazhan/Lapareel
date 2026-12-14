import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class ProfilePhotoSelection {
  const ProfilePhotoSelection(this.bytes, this.fileName);
  final Uint8List bytes;
  final String fileName;
}

Rect profileCropRect(Size image, double zoom, Offset center) {
  final side = math.min(image.width, image.height) / zoom.clamp(1.0, 4.0);
  final x = (center.dx * image.width).clamp(side / 2, image.width - side / 2);
  final y = (center.dy * image.height).clamp(side / 2, image.height - side / 2);
  return Rect.fromLTWH(x - side / 2, y - side / 2, side, side);
}

class ProfilePhotoEditor extends StatefulWidget {
  const ProfilePhotoEditor({
    super.key,
    required this.bytes,
    required this.fileName,
  });
  final Uint8List bytes;
  final String fileName;
  @override
  State<ProfilePhotoEditor> createState() => _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends State<ProfilePhotoEditor> {
  ui.Image? _image;
  String? _error;
  double _zoom = 1, _startZoom = 1;
  Offset _center = const Offset(.5, .5),
      _startCenter = const Offset(.5, .5),
      _startFocal = Offset.zero;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      late ui.Image image;
      try {
        image = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() => _image = image);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'This photo cannot be previewed. Choose a different photo.',
        );
      }
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _saveCrop() async {
    final image = _image;
    if (image == null || _saving) return;
    setState(() => _saving = true);
    try {
      final recorder = ui.PictureRecorder();
      final source = profileCropRect(
        Size(image.width.toDouble(), image.height.toDouble()),
        _zoom,
        _center,
      );
      final size = math.min(768, source.width.round()).clamp(1, 768);
      Canvas(recorder).drawImageRect(
        image,
        source,
        Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      late ui.Image cropped;
      try {
        cropped = await picture.toImage(size, size);
      } finally {
        picture.dispose();
      }
      late ByteData? bytes;
      try {
        bytes = await cropped.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        cropped.dispose();
      }
      if (bytes == null) throw StateError('No image data');
      if (mounted) {
        Navigator.pop(
          context,
          ProfilePhotoSelection(bytes.buffer.asUint8List(), 'profile.png'),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not crop this photo. Try again or use the original.';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      backgroundColor: const Color(0xFF171523),
      appBar: AppBar(
        title: const Text('Adjust profile photo'),
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF171523),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Text(
                  'Drag to reposition · Pinch to zoom',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 20),
                Center(
                  child: SizedBox(
                    width: math.min(440, constraints.maxWidth - 40),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final image = _image;
                          if (image == null) {
                            return Center(
                              child: _error == null
                                  ? const CircularProgressIndicator()
                                  : const Icon(
                                      Icons.broken_image_outlined,
                                      color: Colors.white70,
                                      size: 50,
                                    ),
                            );
                          }
                          final dimensions = Size(
                            image.width.toDouble(),
                            image.height.toDouble(),
                          );
                          return GestureDetector(
                            onScaleStart: _saving
                                ? null
                                : (details) {
                                    _startZoom = _zoom;
                                    _startCenter = _center;
                                    _startFocal = details.localFocalPoint;
                                  },
                            onScaleUpdate: _saving
                                ? null
                                : (details) {
                                    final zoom = (_startZoom * details.scale)
                                        .clamp(1.0, 4.0);
                                    final side =
                                        math.min(
                                          dimensions.width,
                                          dimensions.height,
                                        ) /
                                        zoom;
                                    final delta =
                                        details.localFocalPoint - _startFocal;
                                    final proposed =
                                        _startCenter -
                                        Offset(
                                          delta.dx *
                                              side /
                                              box.maxWidth /
                                              dimensions.width,
                                          delta.dy *
                                              side /
                                              box.maxWidth /
                                              dimensions.height,
                                        );
                                    final rect = profileCropRect(
                                      dimensions,
                                      zoom,
                                      proposed,
                                    );
                                    setState(() {
                                      _zoom = zoom;
                                      _center = Offset(
                                        rect.center.dx / dimensions.width,
                                        rect.center.dy / dimensions.height,
                                      );
                                    });
                                  },
                            child: CustomPaint(
                              painter: _CropPainter(
                                image,
                                profileCropRect(dimensions, _zoom, _center),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Icon(Icons.zoom_out, color: Colors.white70),
                    Expanded(
                      child: Slider(
                        value: _zoom,
                        min: 1,
                        max: 4,
                        onChanged: _saving || _image == null
                            ? null
                            : (value) => setState(() => _zoom = value),
                      ),
                    ),
                    const Icon(Icons.zoom_in, color: Colors.white70),
                  ],
                ),
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          _zoom = 1;
                          _center = const Offset(.5, .5);
                        }),
                  child: const Text('Reset'),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _image == null || _saving ? null : _saveCrop,
                    child: Text(_saving ? 'Preparing photo…' : 'Save crop'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _image == null || _saving
                      ? null
                      : () => Navigator.pop(
                          context,
                          ProfilePhotoSelection(widget.bytes, widget.fileName),
                        ),
                  child: const Text(
                    'Use original',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _CropPainter extends CustomPainter {
  const _CropPainter(this.image, this.source);
  final ui.Image image;
  final Rect source;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawImageRect(
      image,
      source,
      bounds,
      Paint()..filterQuality = FilterQuality.high,
    );
    final mask = Path.combine(
      PathOperation.difference,
      Path()..addRect(bounds),
      Path()..addOval(bounds),
    );
    canvas.drawPath(mask, Paint()..color = Colors.black54);
    canvas.drawOval(
      bounds.deflate(1),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.image != image || old.source != source;
}
