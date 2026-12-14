import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/cart.dart';
import '../services/auth_service.dart';
import '../services/cart_storage.dart';
import '../services/push_notifications_service.dart';
import 'cart_screen.dart';
import 'discover_screen.dart';
import 'home_feed_screen.dart';
import 'order_history_screen.dart';
import 'profile_screen.dart';
import 'upload_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({required this.user, super.key});

  final User user;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _cart = Cart();
  late final _cartStorage = CartStorage(userId: widget.user.uid, cart: _cart);
  bool _cartReady = false;
  int _selectedIndex = 0;
  int _uploadRefresh = 0;

  @override
  void initState() {
    super.initState();
    _restoreCart();
    PushNotificationsService.instance.start(widget.user.uid);
    AuthService().ensureCurrentProfile(widget.user).catchError((Object error) {
      debugPrint('Could not synchronize public profile: $error');
    });
  }

  Future<void> _restoreCart() async {
    try {
      await _cartStorage.restore();
    } catch (error) {
      debugPrint('Could not restore cart: $error');
    }
    if (mounted) setState(() => _cartReady = true);
  }

  @override
  void dispose() {
    _cartStorage.dispose();
    _cart.dispose();
    super.dispose();
  }

  String get _uploaderName {
    final displayName = widget.user.displayName?.trim() ?? '';
    if (displayName.isNotEmpty) return displayName;

    final emailName = widget.user.email?.split('@').first.trim() ?? '';
    return emailName.isNotEmpty ? emailName : 'Food Explorer';
  }

  void _goHome() {
    if (mounted) setState(() => _selectedIndex = 0);
  }

  void _openCart() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CartScreen(
          userId: widget.user.uid,
          cart: _cart,
          onHome: _goHome,
          onCartChanged: () => setState(() {}),
        ),
      ),
    );
  }

  void _onPublished() {
    setState(() {
      _selectedIndex = 0;
      _uploadRefresh++;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Your reel is now in the feed.')),
    );
  }

  Widget _buildPage(int index) => switch (index) {
    0 => HomeFeedScreen(
      key: ValueKey('home-$_uploadRefresh'),
      user: widget.user,
      cart: _cart,
      onHome: _goHome,
      onCartChanged: () {
        if (mounted) setState(() {});
      },
      onUpload: () => setState(() => _selectedIndex = 2),
      onDiscover: () => setState(() => _selectedIndex = 1),
    ),
    1 => DiscoverScreen(
      cart: _cart,
      userId: widget.user.uid,
      onHome: _goHome,
      onOpenCart: _openCart,
      onCartChanged: () => setState(() {}),
    ),
    2 => UploadScreen(
      key: ValueKey('upload-$_uploadRefresh'),
      userId: widget.user.uid,
      uploaderName: _uploaderName,
      onPublished: _onPublished,
    ),
    3 => const OrderHistoryScreen(),
    _ => ProfileScreen(
      user: widget.user,
      onUpload: () => setState(() => _selectedIndex = 2),
      onOrders: () => setState(() => _selectedIndex = 3),
    ),
  };

  Widget _navigationItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final selected = _selectedIndex == index;
    final color = selected ? const Color(0xFF756BFF) : Colors.white54;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedIndex = index),
        child: SizedBox(
          height: 54,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 21),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigation() {
    return ColoredBox(
      color: const Color(0xF20A090D),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              _navigationItem(
                index: 0,
                icon: _selectedIndex == 0
                    ? Icons.home_rounded
                    : Icons.home_outlined,
                label: 'Home',
              ),
              _navigationItem(
                index: 1,
                icon: _selectedIndex == 1
                    ? Icons.explore_rounded
                    : Icons.explore_outlined,
                label: 'Discover',
              ),
              Expanded(
                child: Center(
                  child: Transform.translate(
                    offset: const Offset(0, -4),
                    child: InkWell(
                      onTap: () => setState(() => _selectedIndex = 2),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0xFF6C63FF),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFF6C63FF,
                              ).withValues(alpha: 0.38),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _navigationItem(
                index: 3,
                icon: _selectedIndex == 3
                    ? Icons.shopping_bag_rounded
                    : Icons.shopping_bag_outlined,
                label: 'Orders',
              ),
              _navigationItem(
                index: 4,
                icon: _selectedIndex == 4
                    ? Icons.person_rounded
                    : Icons.person_outline_rounded,
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_cartReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: List.generate(5, _buildPage),
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }
}
