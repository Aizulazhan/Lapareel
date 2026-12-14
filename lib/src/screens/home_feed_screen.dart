import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/video_post.dart';
import '../models/cart.dart';
import 'cart_screen.dart';
import '../services/video_feed_service.dart';
import '../services/cart_storage.dart';
import '../widgets/video_post_page.dart';
import 'public_profile_screen.dart';

class HomeFeedScreen extends StatefulWidget {
  const HomeFeedScreen({
    required this.user,
    super.key,
    this.onUpload,
    this.onDiscover,
    this.cart,
    this.onCartChanged,
    this.onHome,
    this.feedService,
  });

  final User user;
  final VoidCallback? onUpload;
  final VoidCallback? onDiscover;
  final Cart? cart;
  final VoidCallback? onCartChanged, onHome;
  final VideoFeedService? feedService;

  @override
  State<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends State<HomeFeedScreen> {
  late final _feedService = widget.feedService ?? VideoFeedService();
  late final _cart = widget.cart ?? Cart();
  CartStorage? _cartStorage;
  bool _cartReady = false;

  void _cartChanged() {
    if (mounted) setState(() {});
    widget.onCartChanged?.call();
  }

  Future<void> _openCart() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CartScreen(
          userId: widget.user.uid,
          cart: _cart,
          onHome: widget.onHome ?? () {},
          onCartChanged: _cartChanged,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  late Stream<List<VideoPost>> _videos;
  late Stream<List<VideoPost>> _following;
  int _currentPage = 0;
  String _pageIds = '';
  int _selectedFeedTab = 1;

  @override
  void initState() {
    super.initState();
    if (widget.cart == null) {
      _cartStorage = CartStorage(userId: widget.user.uid, cart: _cart);
      _restoreCart();
    } else {
      _cartReady = true;
    }
    _videos = _feedService.watchVideos();
    _following = _feedService.watchFollowingVideos(widget.user.uid);
  }

  Future<void> _restoreCart() async {
    try {
      await _cartStorage!.restore();
    } catch (error) {
      debugPrint('Could not restore cart: $error');
    }
    if (mounted) setState(() => _cartReady = true);
  }

  @override
  void dispose() {
    _cartStorage?.dispose();
    if (widget.cart == null) _cart.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_cartReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: Colors.black,
      body: StreamBuilder<List<VideoPost>>(
        key: ValueKey(_selectedFeedTab),
        stream: _selectedFeedTab == 0 ? _following : _videos,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _FeedMessage(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load the video feed',
              subtitle:
                  'Check your connection and Firestore access, then try again.\n'
                  '${snapshot.error}',
              action: TextButton.icon(
                onPressed: () => setState(() {
                  _videos = _feedService.watchVideos();
                  _following = _feedService.watchFollowingVideos(
                    widget.user.uid,
                  );
                }),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF6C63FF)),
            );
          }

          final videos = snapshot.data ?? const <VideoPost>[];
          return _buildVideoPages(videos);
        },
      ),
    );
  }

  Widget _buildVideoPages(List<VideoPost> videos) {
    final pageIds =
        '$_selectedFeedTab:${videos.map((video) => video.id).join(',')}';
    if (_pageIds != pageIds) {
      _pageIds = pageIds;
      _currentPage = 0;
    }

    if (videos.isEmpty) {
      final followingTab = _selectedFeedTab == 0;
      return _FeedMessage(
        icon: followingTab
            ? Icons.people_outline_rounded
            : Icons.video_library_outlined,
        title: followingTab
            ? 'No videos from followed creators yet'
            : 'Your reel starts here',
        subtitle: followingTab
            ? 'Follow creators and their videos will appear here.'
            : 'There are no videos in Firestore yet. Add a document to '
                  'Videos with a videoUrl to see it in this feed. You can still '
                  'explore food and publish your first reel.',
        action: followingTab
            ? TextButton(
                onPressed: () => setState(() => _selectedFeedTab = 1),
                child: const Text('Explore videos'),
              )
            : Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                children: [
                  FilledButton.icon(
                    onPressed: widget.onUpload,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Upload a video'),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onDiscover,
                    icon: const Icon(Icons.explore_outlined),
                    label: const Text('Discover food'),
                  ),
                ],
              ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          key: ValueKey(_pageIds),
          scrollDirection: Axis.vertical,
          itemCount: videos.length,
          onPageChanged: (index) => setState(() => _currentPage = index),
          itemBuilder: (context, index) {
            final video = videos[index];
            return VideoPostPage(
              key: ValueKey(video.id),
              video: video,
              userId: widget.user.uid,
              onOpenProfile: video.uploaderId == widget.user.uid
                  ? null
                  : () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PublicProfileScreen(
                            userId: video.uploaderId,
                            currentUserId: widget.user.uid,
                          ),
                        ),
                      );
                    },
              active: index == _currentPage,
              showNearbyRestaurants: true,
              cart: _cart,
              onCartChanged: _cartChanged,
              onHome: widget.onHome,
            );
          },
        ),
        Positioned(
          top: MediaQuery.paddingOf(context).top + 5,
          right: 4,
          child: Badge(
            isLabelVisible: _cart.itemCount > 0,
            label: Text('${_cart.itemCount}'),
            child: IconButton(
              tooltip: 'Open cart',
              onPressed: _openCart,
              icon: const Icon(
                Icons.shopping_bag_outlined,
                color: Colors.white,
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _FeedTab(
                    label: 'Following',
                    selected: _selectedFeedTab == 0,
                    onTap: () => setState(() {
                      _selectedFeedTab = 0;
                      _currentPage = 0;
                    }),
                  ),
                  const SizedBox(width: 21),
                  _FeedTab(
                    label: 'For You',
                    selected: _selectedFeedTab == 1,
                    onTap: () => setState(() {
                      _selectedFeedTab = 1;
                      _currentPage = 0;
                    }),
                  ),
                  const SizedBox(width: 21),
                  _FeedTab(
                    label: 'Nearby',
                    selected: _selectedFeedTab == 2,
                    onTap: () => setState(() {
                      _selectedFeedTab = 2;
                      _currentPage = 0;
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FeedTab extends StatelessWidget {
  const _FeedTab({required this.label, this.selected = false, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: selected ? 1 : 0.78),
              fontSize: selected ? 14 : 13,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
          const SizedBox(height: 5),
          Container(
            height: 2,
            width: selected ? 42 : 0,
            decoration: BoxDecoration(
              color: const Color(0xFF756BFF),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedMessage extends StatelessWidget {
  const _FeedMessage({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: const Color(0xFF6C63FF), size: 54),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, height: 1.5),
              ),
              if (action != null) ...[const SizedBox(height: 18), action!],
            ],
          ),
        ),
      ),
    );
  }
}
