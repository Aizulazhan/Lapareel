import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'src/screens/auth_screen.dart';
import 'src/screens/app_shell.dart';
import 'src/screens/admin_dashboard_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Object? firebaseStartupError;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on FirebaseException catch (error) {
    firebaseStartupError = error;
  } catch (error) {
    firebaseStartupError = error;
  }

  runApp(LapareelApp(firebaseStartupError: firebaseStartupError));
}

class LapareelApp extends StatelessWidget {
  const LapareelApp({super.key, this.firebaseStartupError});

  final Object? firebaseStartupError;

  static const _background = Color(0xFFF8F7FC);
  static const _accent = Color(0xFF6C63FF);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lapareel',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: _background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _accent,
          brightness: Brightness.light,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF201F2B),
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF7F6FB),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFEAE8F2)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFEAE8F2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _accent, width: 1.5),
          ),
          labelStyle: const TextStyle(color: Color(0xFF777586)),
          prefixIconColor: const Color(0xFF8B899A),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 17,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      home: firebaseStartupError == null
          ? const LaunchSplashScreen()
          : FirebaseSetupScreen(error: firebaseStartupError!),
    );
  }
}

class LaunchSplashScreen extends StatefulWidget {
  const LaunchSplashScreen({super.key});

  @override
  State<LaunchSplashScreen> createState() => _LaunchSplashScreenState();
}

class _LaunchSplashScreenState extends State<LaunchSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );
    _animationController.forward();
    _navigationTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          PageRouteBuilder<void>(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const AuthGate(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) =>
                    FadeTransition(opacity: animation, child: child),
            transitionDuration: const Duration(milliseconds: 250),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF897FFF), Color(0xFF6C63FF), Color(0xFF5147D9)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF292079).withValues(alpha: 0.2),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.restaurant_menu_rounded,
                      color: Colors.white,
                      size: 54,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Lapareel',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Discover Food Through Videos',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 15,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 25),
                  const Wrap(
                    spacing: 9,
                    children: [
                      _FoodChip(label: '🍜 Nasi'),
                      _FoodChip(label: '🍔 Burgers'),
                      _FoodChip(label: '🍰 Desserts'),
                    ],
                  ),
                  const SizedBox(height: 36),
                  SizedBox(
                    width: 110,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: const LinearProgressIndicator(
                        minHeight: 4,
                        color: Colors.white,
                        backgroundColor: Color(0x668F88FF),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Loading…',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.76),
                      fontSize: 12,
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
}

class _FoodChip extends StatelessWidget {
  const _FoodChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<User?>? _subscription;
  Timer? _timer;
  User? _user;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  void _listen() {
    _timer?.cancel();
    _subscription?.cancel();
    _user = FirebaseAuth.instance.currentUser;
    _ready = _user != null;
    _failed = false;
    if (!_ready) {
      _timer = Timer(const Duration(seconds: 15), () {
        if (mounted) setState(() => _failed = true);
      });
    }
    // Authentication events drive navigation; reading role tokens must not
    // recreate the listener or cause another authentication check.
    _subscription = FirebaseAuth.instance.authStateChanges().listen(
      (user) {
        _timer?.cancel();
        if (mounted) {
          setState(() {
            _user = user;
            _ready = true;
            _failed = false;
          });
        }
      },
      onError: (Object error) {
        _timer?.cancel();
        if (mounted) setState(() => _failed = true);
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Unable to check your sign-in status.'),
              const Text('Check your connection, then try again.'),
              TextButton(
                onPressed: () => setState(_listen),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (!_ready) return const _AuthLoadingScreen();
    if (_user == null) return const AuthScreen();
    return AccountWorkspace(key: ValueKey(_user!.uid), user: _user!);
  }
}

class AccountWorkspace extends StatefulWidget {
  const AccountWorkspace({
    super.key,
    required this.user,
    this.accessTimeout = const Duration(seconds: 15),
  });
  final User user;
  final Duration accessTimeout;

  @override
  State<AccountWorkspace> createState() => _AccountWorkspaceState();
}

class _AccountWorkspaceState extends State<AccountWorkspace> {
  late Future<IdTokenResult> _role;

  @override
  void initState() {
    super.initState();
    _role = _loadRole();
  }

  Future<IdTokenResult> _loadRole({bool refresh = false}) =>
      widget.user.getIdTokenResult(refresh).timeout(widget.accessTimeout);

  @override
  Widget build(BuildContext context) => FutureBuilder<IdTokenResult>(
    future: _role,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const _AuthLoadingScreen();
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Unable to check account access.'),
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'The account check could not finish. Check your connection and retry.',
                    textAlign: TextAlign.center,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _role = _loadRole(refresh: true);
                  }),
                  child: const Text('Retry'),
                ),
                TextButton(
                  onPressed: () => FirebaseAuth.instance.signOut(),
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        );
      }
      if (!snapshot.hasData) return const _AuthLoadingScreen();
      return snapshot.data!.claims?['admin'] == true
          ? AdminDashboardScreen(user: widget.user)
          : AppShell(user: widget.user);
    },
  );
}

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.movie_filter_rounded,
              color: Color(0xFF6C63FF),
              size: 58,
            ),
            SizedBox(height: 12),
            Text(
              'Lapareel',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
            ),
            SizedBox(height: 20),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Color(0xFF6C63FF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FirebaseSetupScreen extends StatelessWidget {
  const FirebaseSetupScreen({required this.error, super.key});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.movie_filter_rounded,
                    color: Color(0xFF6C63FF),
                    size: 58,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Connect your Firebase project',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Add the Firebase app configuration for this Flutter app, '
                    'then restart it to enable sign-in and the video feed.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF777586), height: 1.5),
                  ),
                  const SizedBox(height: 20),
                  const SelectableText(
                    'App ID: com.lapareel.lapareel\n\n'
                    'Run: flutterfire configure --platforms=android,ios',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF383644),
                      fontFamily: 'monospace',
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Setup diagnostic'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: SelectableText(
                          error.toString(),
                          style: const TextStyle(color: Color(0xFF777586)),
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
}
