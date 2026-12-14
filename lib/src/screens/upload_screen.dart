import 'dart:io';
import 'video_editor_screen.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/food_catalog.dart';
import '../widgets/food_picker_sheet.dart';
import 'package:flutter/services.dart';
import '../services/media_storage_service.dart';
import 'package:video_player/video_player.dart';
import 'package:image_picker/image_picker.dart';
import '../services/video_publish_service.dart';

class UploadScreen extends StatefulWidget {
  const UploadScreen({
    required this.userId,
    required this.uploaderName,
    super.key,
    this.onPublished,
    this.imagePicker,
  });

  final ImagePicker? imagePicker;
  final String userId;
  final String uploaderName;
  final VoidCallback? onPublished;

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  final _storage = MediaStorageService();
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _dishName = TextEditingController();
  String? _foodId;
  String _category = 'Nasi';
  bool _publishing = false;
  bool _picking = false;
  XFile? _selectedVideo;
  double? _progress;
  VideoPlayerController? _preview;
  bool _previewFailed = false;
  int _fileBytes = 0;
  String? _pendingVideoId;
  String? _uploadedUrl;
  Uint8List? _coverBytes;
  String? _coverName, _coverUrl;

  Future<void> _loadPreview(XFile video) async {
    final previous = _preview;
    final controller = VideoPlayerController.file(File(video.path));
    setState(() {
      _preview = controller;
      _previewFailed = false;
    });
    await previous?.dispose();
    try {
      await controller.initialize();
      if (!mounted || _preview != controller) return;
      await controller.setLooping(true);
      if (mounted && _preview == controller) setState(() {});
    } catch (_) {
      if (mounted && _preview == controller) {
        setState(() => _previewFailed = true);
      }
    }
  }

  Future<void> _discardEditedFile(XFile? video) async {
    if (video == null) return;
    try {
      await File(video.path).delete();
    } catch (_) {
      /* Temporary files may already have been cleared by the OS. */
    }
  }

  void _removeVideo() {
    final previous = _preview;
    final oldVideo = _selectedVideo;
    setState(() {
      _preview = null;
      _selectedVideo = null;
      _previewFailed = false;
      _pendingVideoId = null;
      _uploadedUrl = null;
      _coverBytes = null;
      _coverName = null;
      _coverUrl = null;
      _error = null;
    });
    (previous?.dispose() ?? Future<void>.value()).then(
      (_) => _discardEditedFile(oldVideo),
    );
  }

  Future<void> _pickVideo(ImageSource source) async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final video = await (widget.imagePicker ?? ImagePicker()).pickVideo(
        source: source,
        maxDuration: const Duration(minutes: 3),
      );
      if (video == null || !mounted) return;
      final edit = await Navigator.push<EditedVideo>(
        context,
        MaterialPageRoute(builder: (_) => VideoEditorScreen(path: video.path)),
      );
      if (edit == null || !mounted) return;
      final edited = XFile(edit.path);
      final size = await edited.length();
      if (size == 0 || size >= _storage.config.maxVideoBytes) {
        await File(edit.path).delete();
        throw MediaStorageException(
          'Edited video must be smaller than ${_storage.config.videoLimitLabel}. Try a shorter cut.',
        );
      }
      final oldVideo = _selectedVideo;
      setState(() {
        _selectedVideo = edited;
        _fileBytes = size;
        _pendingVideoId = null;
        _uploadedUrl = null;
        _coverBytes = edit.cover;
        _coverName = 'cover.jpg';
        _coverUrl = null;
      });
      await _loadPreview(edited);
      await _discardEditedFile(oldVideo);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _error =
              'Could not open camera or gallery. Check camera, microphone and photo permissions in Settings. ${error.message ?? ""}',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickCover() async {
    setState(() => _picking = true);
    try {
      await _preview?.pause();
      if (!mounted) return;
      final bytes = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(
          builder: (_) => VideoCoverScreen(path: _selectedVideo!.path),
        ),
      );
      if (bytes != null && mounted) {
        setState(() {
          _coverBytes = bytes;
          _coverName = 'cover.jpg';
          _coverUrl = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not select cover: $error');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Widget _coverPicker() => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: _coverBytes == null
          ? const SizedBox(
              width: 48,
              height: 64,
              child: Icon(Icons.add_photo_alternate_outlined),
            )
          : Image.memory(
              _coverBytes!,
              width: 48,
              height: 64,
              fit: BoxFit.cover,
            ),
    ),
    title: Text(
      _coverBytes == null ? 'Choose video cover' : 'Change video cover',
    ),
    subtitle: const Text('Shown on your profile'),
    onTap: _busy ? null : _pickCover,
    trailing: const Icon(Icons.chevron_right),
  );

  String? _error;

  @override
  void dispose() {
    _title.dispose();
    (_preview?.dispose() ?? Future<void>.value()).then(
      (_) => _discardEditedFile(_selectedVideo),
    );
    _description.dispose();
    _dishName.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (_selectedVideo == null ||
        _coverBytes == null ||
        _publishing ||
        _picking) {
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _publishing = true;
      _progress = null;
      _error = null;
    });

    try {
      await _preview?.pause();
      final videoRef = FirebaseFirestore.instance
          .collection('Videos')
          .doc(_pendingVideoId);
      _pendingVideoId = videoRef.id;
      var videoUrl = _uploadedUrl;
      final selected = _selectedVideo;
      if (videoUrl == null && selected != null) {
        videoUrl = await _storage.uploadVideo(
          userId: widget.userId,
          videoId: videoRef.id,
          bytes: await selected.readAsBytes(),
          fileName: selected.name,
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress);
          },
        );
      }
      _uploadedUrl = videoUrl;
      if (_coverBytes != null && _coverUrl == null) {
        _coverUrl = await _storage.uploadVideoCover(
          userId: widget.userId,
          bytes: _coverBytes!,
          fileName: _coverName!,
        );
      }
      await createPendingVideo(videoRef, {
        'videoId': videoRef.id,
        'uploaderId': widget.userId,
        'uploaderName': widget.uploaderName,
        'title': _title.text.trim(),
        'description': _description.text.trim(),
        'dishName': _dishName.text.trim(),
        'foodId': _foodId,
        'category': _category,
        'videoUrl': videoUrl,
        'thumbnailUrl': _coverUrl ?? '',
        'likesCount': 0,
        'moderationStatus': 'pending',
        'uploadDate': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Video submitted. It will appear in Home after an administrator approves it.',
          ),
        ),
      );
      _removeVideo();
      setState(() {
        _progress = null;
        _category = 'Nasi';
      });
      _title.clear();
      _description.clear();
      _dishName.clear();
      _foodId = null;
      widget.onPublished?.call();
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _error =
              'Could not publish video: ${error.message ?? error.code}',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not publish video: $error');
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  static const _ink = Color(0xFF242238);
  static const _purple = Color(0xFF6C63FF);
  bool get _busy => _publishing || _picking;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_publishing,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F7FC),
        appBar: AppBar(
          title: const Text(
            'Create reel',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          centerTitle: true,
          backgroundColor: const Color(0xFFF8F7FC),
          scrolledUnderElevation: 0,
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFEEECF5))),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_publishing) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _progress,
                      color: _purple,
                      minHeight: 5,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _purple,
                      disabledBackgroundColor: const Color(0xFFECEAF4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed:
                        _busy || _selectedVideo == null || _coverBytes == null
                        ? null
                        : _publish,
                    icon: _publishing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.arrow_upward_rounded, size: 20),
                    label: Text(
                      _publishing
                          ? (_progress == null
                                ? 'Uploading your reel…'
                                : _progress! < 1
                                ? 'Uploading ${(_progress! * 100).round()}%'
                                : 'Publishing your reel…')
                          : 'Publish reel',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _selectedVideo == null
                      ? 'Choose a video to get started'
                      : 'Your reel will be visible to everyone',
                  style: const TextStyle(
                    color: Color(0xFF858194),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  const Text(
                    'Something delicious?',
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Share your next food find with everyone.',
                    style: TextStyle(color: Color(0xFF858194), height: 1.5),
                  ),
                  const SizedBox(height: 22),
                  if (_selectedVideo != null) ...[
                    _selectedMedia(),
                    _coverPicker(),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: _sourceButton(
                          'Record video',
                          Icons.videocam_outlined,
                          ImageSource.camera,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _sourceButton(
                          'Choose video',
                          Icons.video_library_outlined,
                          ImageSource.gallery,
                        ),
                      ),
                    ],
                  ),
                  if (_picking)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: LinearProgressIndicator(color: _purple),
                    ),
                  const SizedBox(height: 22),
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEEF0),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 20,
                            color: Color(0xFFB3261E),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: Color(0xFFB3261E),
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'The delicious details',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextFormField(
                          key: const ValueKey('reel-title'),
                          controller: _title,
                          enabled: !_publishing,
                          maxLength: 80,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Give your reel a title',
                            hintText: 'The crispiest ayam goreng in town',
                          ),
                          validator: (value) => (value?.trim().isEmpty ?? true)
                              ? 'Add a title for your reel.'
                              : null,
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _description,
                          enabled: !_publishing,
                          maxLength: 300,
                          minLines: 3,
                          maxLines: 5,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Caption (optional)',
                            hintText: 'Where is it? What makes it worth a try?',
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey('reel-dish'),
                          controller: _dishName,
                          enabled: !_publishing,
                          readOnly: true,
                          onTap: () async {
                            final food = await pickFood(
                              context,
                              selectedId: _foodId,
                            );
                            if (food != null && mounted) {
                              setState(() {
                                _foodId = food.id;
                                _dishName.text = food.name;
                                _category = food.category;
                              });
                            }
                          },
                          validator: (value) =>
                              FoodCatalog.byId(_foodId)?.name != value ||
                                  _foodId == null
                              ? 'Select the food shown in your video.'
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Food name (required)',
                            hintText: 'Choose from 100 Malaysian foods',
                            helperText: 'Select the food shown in this video.',
                            suffixIcon: Icon(Icons.expand_more),
                            prefixIcon: Icon(Icons.restaurant_menu),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Food category',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (_foodId == null)
                          const Text('Choose a food to set its category.')
                        else
                          Chip(label: Text(_category)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.auto_awesome_outlined,
                        size: 17,
                        color: _purple,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'An administrator will watch your video and approve it before it appears in Home. Check your profile for the review status and feedback.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: Color(0xFF858194),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sourceButton(String label, IconData icon, ImageSource source) =>
      OutlinedButton.icon(
        onPressed: _busy ? null : () => _pickVideo(source),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          foregroundColor: _ink,
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFE7E4F0)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        icon: Icon(icon, size: 19),
        label: Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      );

  Widget _selectedMedia() {
    final controller = _preview;
    final ready = controller?.value.isInitialized ?? false;
    return Column(
      key: ValueKey(_selectedVideo!.path),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Container(
            height: 300,
            width: double.infinity,
            color: const Color(0xFF171523),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (ready)
                  AspectRatio(
                    aspectRatio: controller!.value.aspectRatio,
                    child: VideoPlayer(controller),
                  )
                else if (_previewFailed)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Preview unavailable on this device.\nYou can still upload this video.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                  )
                else
                  const CircularProgressIndicator(color: Colors.white),
                if (ready)
                  ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: controller!,
                    builder: (context, value, _) => IconButton.filled(
                      tooltip: value.isPlaying
                          ? 'Pause preview'
                          : 'Play preview',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                        iconSize: 32,
                      ),
                      onPressed: _publishing
                          ? null
                          : () {
                              value.isPlaying
                                  ? controller.pause()
                                  : controller.play();
                            },
                      icon: Icon(
                        value.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                    ),
                  ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'PREVIEW',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: IconButton(
                    tooltip: 'Remove selected video',
                    onPressed: _busy ? null : _removeVideo,
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: Color(0xFF31A881),
              size: 18,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                _selectedVideo!.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: _ink),
              ),
            ),
            Text(
              '${(_fileBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
              style: const TextStyle(fontSize: 11, color: Color(0xFF858194)),
            ),
          ],
        ),
      ],
    );
  }
}
