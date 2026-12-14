import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../models/video_post.dart';
import '../models/cart.dart';
import '../screens/public_profile_screen.dart';
import 'comments_sheet.dart';
import 'nearby_restaurants_sheet.dart';
import '../services/dish_matcher.dart';

class VideoPostPage extends StatefulWidget {
  const VideoPostPage({
    required this.video,
    required this.userId,
    required this.active,
    this.onOpenProfile,
    this.showNearbyRestaurants = false,
    this.cart,
    this.onCartChanged,
    this.onHome,
    super.key,
  });

  final VideoPost video;
  final String userId;
  final bool active;
  final bool showNearbyRestaurants;
  final Cart? cart;
  final VoidCallback? onCartChanged, onHome;
  final Future<void> Function()? onOpenProfile;

  @override
  State<VideoPostPage> createState() => _VideoPostPageState();
}

class _VideoPostPageState extends State<VideoPostPage>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  Timer? _watchTimer;
  late final DocumentReference<Map<String, dynamic>> _interaction;
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _creatorProfile;
  bool _isInitialized = false;
  bool _isLiked = false;
  bool _liking = false;
  late final _videoLikes = FirebaseFirestore.instance
      .collection('VideoLikes')
      .where('videoId', isEqualTo: widget.video.id)
      .snapshots();
  bool _ownerActionBusy = false;
  bool _deleted = false;
  bool get _isOwner => widget.userId == widget.video.uploaderId;
  late final _videoComments = FirebaseFirestore.instance
      .collection('Comments')
      .where('videoId', isEqualTo: widget.video.id)
      .snapshots();
  bool _isSaved = false;
  bool _isPlaying = false;
  bool _following = false;
  late final _follow = FirebaseFirestore.instance
      .collection('Follows')
      .doc('${widget.userId}_${widget.video.uploaderId}');
  bool _userPaused = false;
  bool _isSaving = false;
  bool _isDirty = false;
  bool _interactionCreated = false;
  String? _playbackError;
  int _watchDurationSeconds = 0;
  double _completionRate = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _interaction = FirebaseFirestore.instance.collection('Interactions').doc();
    _creatorProfile = FirebaseFirestore.instance
        .collection('Profiles')
        .doc(widget.video.uploaderId)
        .snapshots();
    FirebaseFirestore.instance
        .collection('VideoLikes')
        .doc('${widget.video.id}_${widget.userId}')
        .get()
        .then((doc) {
          if (mounted) setState(() => _isLiked = doc.exists);
        })
        .catchError((Object error) {
          debugPrint('Could not load video like: $error');
        });
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    final videoUri = Uri.tryParse(widget.video.videoUrl);
    if (videoUri == null || !videoUri.hasScheme) {
      if (mounted) {
        setState(
          () => _playbackError = 'This video has an invalid video link.',
        );
      }
      return;
    }

    if (VideoPost.isTikTokUrl(widget.video.videoUrl)) {
      setState(
        () => _playbackError =
            'TikTok links are no longer supported. Upload the video file instead.',
      );
      return;
    }

    final controller = VideoPlayerController.networkUrl(videoUri);
    _controller = controller;
    controller.addListener(_onPlayerChanged);

    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (!mounted) return;
      setState(() => _isInitialized = true);
      if (widget.active) await _play();
    } catch (error) {
      if (!mounted) return;
      setState(() => _playbackError = error.toString());
    }
  }

  @override
  void didUpdateWidget(covariant VideoPostPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;

    if (widget.active) {
      _userPaused = false;
      if (_isInitialized) _play();
    } else {
      _controller?.pause();
      if (mounted) setState(() => _isPlaying = false);
      _stopWatchTimer();
      _saveInteraction();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (widget.active && !_userPaused && _isInitialized) {
        _play();
      }
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _controller?.pause();
      if (mounted) setState(() => _isPlaying = false);
      _stopWatchTimer();
      _saveInteraction();
    }
  }

  Future<void> _play() async {
    if (_deleted) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      await controller.setVolume(1);
      await controller.play();
      await controller.setVolume(1);
    } catch (error) {
      if (mounted) setState(() => _playbackError = error.toString());
    }
  }

  String get _currentUserName {
    final user = FirebaseAuth.instance.currentUser;
    final displayName = user?.displayName?.trim() ?? '';
    if (displayName.isNotEmpty) return displayName;
    final emailName = user?.email?.split('@').first.trim() ?? '';
    return emailName.isNotEmpty ? emailName : 'Food Explorer';
  }

  Future<void> _openCreatorProfile() async {
    final openProfile =
        widget.onOpenProfile ??
        () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PublicProfileScreen(
                userId: widget.video.uploaderId,
                currentUserId: widget.userId,
              ),
            ),
          );
        };
    final shouldResume = _isPlaying;
    _userPaused = true;
    await _controller?.pause();
    _stopWatchTimer();
    await openProfile();
    if (!mounted || !widget.active || !shouldResume) return;
    _userPaused = false;
    await _play();
  }

  Future<void> _openNearbyRestaurants() async {
    final shouldResume = _isPlaying;
    _userPaused = true;
    await _controller?.pause();
    _stopWatchTimer();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.92,
        child: NearbyRestaurantsSheet(
          userId: widget.userId,
          cart: widget.cart,
          onCartChanged: widget.onCartChanged,
          onHome: widget.onHome,
          initialDish: DishMatcher.forVideo(widget.video),
        ),
      ),
    );
    if (!mounted || !widget.active || !shouldResume) return;
    _userPaused = false;
    await _play();
  }

  void _onPlayerChanged() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final value = controller.value;
    if (value.duration.inMilliseconds > 0) {
      _completionRate =
          (value.position.inMilliseconds / value.duration.inMilliseconds).clamp(
            0.0,
            1.0,
          );
    }

    if (value.isPlaying == _isPlaying) return;
    if (!mounted) return;

    setState(() => _isPlaying = value.isPlaying);
    if (value.isPlaying) {
      _startWatchTimer();
    } else {
      _stopWatchTimer();
      if (value.isCompleted) _completionRate = 1;
      _saveInteraction();
    }
  }

  void _startWatchTimer() {
    _watchTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _watchDurationSeconds++;
        _isDirty = true;
      });
    });
  }

  void _stopWatchTimer() {
    _watchTimer?.cancel();
    _watchTimer = null;
  }

  Future<void> _togglePlayback() async {
    if (!_isInitialized) return;
    if (_isPlaying) {
      _userPaused = true;
      await _controller?.pause();
    } else {
      _userPaused = false;
      await _play();
    }
  }

  Future<void> _followCreator() async {
    if (_following || widget.userId == widget.video.uploaderId) return;
    setState(() => _following = true);
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        if (!(await tx.get(_follow)).exists) {
          tx.set(_follow, {
            'followerId': widget.userId,
            'followingId': widget.video.uploaderId,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      });
      if (mounted) {
        final name = widget.video.uploaderName.trim();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              name.isEmpty
                  ? 'You are now following this user.'
                  : 'You are now following $name.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not follow. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _following = false);
    }
  }

  Future<void> _toggleLike() async {
    if (_liking) return;
    _liking = true;
    try {
      final ref = FirebaseFirestore.instance
          .collection('VideoLikes')
          .doc('${widget.video.id}_${widget.userId}');
      final liked = await FirebaseFirestore.instance.runTransaction((tx) async {
        final doc = await tx.get(ref);
        if (doc.exists) {
          tx.delete(ref);
        } else {
          tx.set(ref, {
            'videoId': widget.video.id,
            'userId': widget.userId,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        return !doc.exists;
      });
      if (mounted) {
        setState(() {
          _isLiked = liked;
          _isDirty = true;
        });
      }
      if (!_isPlaying) await _saveInteraction();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update like. Please try again.'),
          ),
        );
      }
    } finally {
      _liking = false;
    }
  }

  Future<void> _toggleSaved() async {
    setState(() {
      _isSaved = !_isSaved;
      _isDirty = true;
    });
    if (!_isPlaying) await _saveInteraction();
  }

  Future<void> _writeComment() async {
    final shouldResume = _isPlaying;
    _userPaused = true;
    await _controller?.pause();
    _stopWatchTimer();
    if (!mounted) return;

    try {
      await showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        builder: (_) => CommentsSheet(
          videoId: widget.video.id,
          userId: widget.userId,
          userName: _currentUserName,
        ),
      );
    } finally {
      if (mounted && widget.active && shouldResume) {
        _userPaused = false;
        await _play();
      }
    }
  }

  Future<void> _shareVideo() async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          text: '${widget.video.title}\n${widget.video.videoUrl}',
          subject: 'Watch this food reel on Lapareel',
        ),
      );
      if (result.status == ShareResultStatus.success) {
        await FirebaseFirestore.instance.collection('VideoShares').add({
          'videoId': widget.video.id,
          'userId': widget.userId,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not share this reel: $error')),
      );
    }
  }

  Future<void> _ownerAction(String action) async {
    if (!_isOwner || _ownerActionBusy || _deleted) return;
    setState(() => _ownerActionBusy = true);
    try {
      switch (action) {
        case 'share':
          await _shareVideo();
        case 'download':
          final message = await const MethodChannel(
            'lapareel/video_download',
          ).invokeMethod<String>('download', {'url': widget.video.videoUrl});
          if (mounted && message != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(message)));
          }
        case 'delete':
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Delete video?'),
              content: const Text(
                'This will remove the video from your profile and the home feed.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Delete'),
                ),
              ],
            ),
          );
          if (confirmed != true || !mounted) return;
          await FirebaseFirestore.instance
              .collection('Videos')
              .doc(widget.video.id)
              .delete();
          _userPaused = true;
          _stopWatchTimer();
          await _controller?.pause();
          if (mounted) setState(() => _deleted = true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not $action this video. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _ownerActionBusy = false);
    }
  }

  Future<void> _saveInteraction() async {
    if (!_isDirty || _isSaving) return;
    _isSaving = true;
    final savedDuration = _watchDurationSeconds;
    final savedLiked = _isLiked;
    final savedCompletion = _completionRate;
    var saveSucceeded = false;

    try {
      final interactionData = <String, Object?>{
        'userId': widget.userId,
        'videoId': widget.video.id,
        'watchDuration': savedDuration,
        'completionRate': savedCompletion,
        'liked': savedLiked,
        'saved': _isSaved,
        'comment': '',
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (!_interactionCreated) {
        interactionData['createdAt'] = FieldValue.serverTimestamp();
      }
      await _interaction.set(interactionData, SetOptions(merge: true));
      _interactionCreated = true;
      saveSucceeded = true;
      _isDirty =
          _watchDurationSeconds != savedDuration ||
          _isLiked != savedLiked ||
          _completionRate != savedCompletion;
    } catch (error, stackTrace) {
      _isDirty = true;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Lapareel interaction logging',
          context: ErrorDescription('while saving a video interaction'),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save your interaction: $error')),
        );
      }
    } finally {
      _isSaving = false;
      if (saveSucceeded && _isDirty && !_isPlaying) {
        unawaited(_saveInteraction());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopWatchTimer();
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onPlayerChanged);
      controller.dispose();
    }
    _saveInteraction();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_deleted) {
      return const Center(
        child: Text('Video deleted.', style: TextStyle(color: Colors.white)),
      );
    }
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _creatorProfile,
      builder: (context, snapshot) {
        final creator = snapshot.data?.data();
        final storedName = (creator?['displayName'] as String? ?? '').trim();
        final emailName = (creator?['email'] as String? ?? '')
            .split('@')
            .first
            .trim();
        final creatorName = storedName.isNotEmpty
            ? storedName
            : emailName.isNotEmpty
            ? emailName
            : widget.video.uploaderName.isNotEmpty
            ? widget.video.uploaderName
            : 'Food Explorer';
        final profileImageUrl = creator?['profileImageUrl'] as String? ?? '';
        final caption = widget.video.description.trim().isNotEmpty
            ? widget.video.description.trim()
            : widget.video.title;

        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _togglePlayback,
              child: _buildVideo(),
            ),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x99000000),
                      Colors.transparent,
                      Colors.transparent,
                      Color(0xEE000000),
                    ],
                    stops: [0, 0.2, 0.52, 1],
                  ),
                ),
              ),
            ),
            if (_isInitialized &&
                _playbackError == null &&
                !_isPlaying &&
                _userPaused)
              Center(
                child: IconButton.filled(
                  tooltip: 'Resume video',
                  onPressed: _togglePlayback,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.48),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(64, 64),
                  ),
                  icon: Icon(Icons.play_arrow_rounded, size: 38),
                ),
              ),
            Positioned(
              right: 9,
              bottom: 54,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    stream: _follow.snapshots(),
                    builder: (context, snapshot) => _CreatorAvatar(
                      imageUrl: profileImageUrl,
                      onTap: _openCreatorProfile,
                      onFollow:
                          widget.userId == widget.video.uploaderId ||
                              !snapshot.hasData ||
                              snapshot.data!.exists ||
                              _following
                          ? null
                          : _followCreator,
                    ),
                  ),
                  const SizedBox(height: 11),
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _videoLikes,
                    builder: (context, likes) => _ActionButton(
                      icon: _isLiked ? Icons.favorite : Icons.favorite_border,
                      color: _isLiked ? const Color(0xFFFF4D79) : Colors.white,
                      label: likes.hasError
                          ? '–'
                          : _formatCount(likes.data?.docs.length ?? 0),
                      onPressed: _toggleLike,
                    ),
                  ),
                  const SizedBox(height: 9),
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _videoComments,
                    builder: (context, comments) {
                      final docs = comments.data?.docs ?? [];
                      final removed = docs
                          .where((d) => d.data()['deleted'] == true)
                          .map((d) => d.id)
                          .toSet();
                      final total = docs
                          .where(
                            (d) =>
                                d.data()['deleted'] != true &&
                                !removed.contains(d.data()['parentId']),
                          )
                          .length;
                      return _ActionButton(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: comments.hasError ? '–' : _formatCount(total),
                        onPressed: _writeComment,
                      );
                    },
                  ),
                  const SizedBox(height: 9),
                  _ActionButton(
                    icon: _isSaved ? Icons.bookmark : Icons.bookmark_border,
                    color: _isSaved ? const Color(0xFFB4AEFF) : Colors.white,
                    label: _isSaved ? 'Saved' : 'Save',
                    onPressed: _toggleSaved,
                  ),
                  if (_isOwner) ...[
                    const SizedBox(height: 9),
                    PopupMenuButton<String>(
                      tooltip: 'Video options',
                      enabled: !_ownerActionBusy,
                      icon: const Icon(
                        Icons.more_horiz,
                        color: Colors.white,
                        size: 30,
                      ),
                      onSelected: _ownerAction,
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'share',
                          child: ListTile(
                            leading: Icon(Icons.share_outlined),
                            title: Text('Share'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'download',
                          child: ListTile(
                            leading: Icon(Icons.download_outlined),
                            title: Text('Download'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: ListTile(
                            leading: Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            title: Text(
                              'Delete',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              left: 18,
              right: 78,
              bottom: 21,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: _openCreatorProfile,
                    child: Text(
                      creatorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    caption,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.3,
                      shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                    ),
                  ),
                  if (widget.showNearbyRestaurants) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _openNearbyRestaurants,
                      icon: const Icon(Icons.restaurant_rounded, size: 18),
                      label: Text(
                        DishMatcher.forVideo(widget.video).isEmpty
                            ? 'Find this dish nearby'
                            : 'Find ${DishMatcher.forVideo(widget.video)} nearby',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: const Color(0xDD5248CA),
                        side: const BorderSide(color: Color(0xFF9B94FF)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_playbackError != null)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xCC000000),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: Color(0xFFFF8E7A),
                            size: 42,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'This reel could not be played',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _playbackError!,
                            textAlign: TextAlign.center,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildVideo() {
    final controller = _controller;
    if (_playbackError != null) return const ColoredBox(color: Colors.black);
    if (!_isInitialized || controller == null) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFF6C63FF)),
        ),
      );
    }

    final size = controller.value.size;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: VideoPlayer(controller),
          ),
        ),
      ),
    );
  }
}

String _formatCount(int count) {
  if (count >= 1000000) {
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }
  if (count >= 1000) {
    return '${(count / 1000).toStringAsFixed(1)}K';
  }
  return count > 0 ? '$count' : 'Like';
}

class _CreatorAvatar extends StatelessWidget {
  const _CreatorAvatar({required this.imageUrl, this.onTap, this.onFollow});

  final String imageUrl;
  final VoidCallback? onTap, onFollow;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: SizedBox(
        width: 46,
        height: 50,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: const Color(0xFF766DFF),
              backgroundImage: imageUrl.isEmpty ? null : NetworkImage(imageUrl),
              child: imageUrl.isEmpty
                  ? const Icon(
                      Icons.person_rounded,
                      color: Colors.white,
                      size: 25,
                    )
                  : null,
            ),
            if (onFollow != null)
              Positioned(
                bottom: 0,
                child: GestureDetector(
                  onTap: onFollow,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: const Color(0xFF756BFF),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 15,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    this.color = Colors.white,
    this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.1,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
