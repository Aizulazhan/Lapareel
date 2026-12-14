import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/admin_review_service.dart';
import '../services/auth_service.dart';
import 'home_feed_screen.dart';
import '../models/food_definition.dart';
import '../services/food_catalog.dart';
import '../widgets/food_picker_sheet.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.user});
  final User user;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _service = AdminReviewService();
  late final _submissions = _service.watchSubmissions();
  String _filter = 'Pending';
  String _search = '';
  static const _navy = Color(0xFF14283F);

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF087F8C)),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF087F8C),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        ),
      ),
    ),
    child: Scaffold(
      backgroundColor: const Color(0xFFF1F5F8),
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        title: const Text('Lapareel Admin'),
        actions: [
          IconButton(
            tooltip: 'Preview Home feed',
            icon: const Icon(Icons.smart_display_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Home feed preview')),
                  body: HomeFeedScreen(user: widget.user),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              try {
                await AuthService().signOut();
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Could not sign out: $error')),
                  );
                }
              }
            },
            icon: const Icon(Icons.logout),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _submissions,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Could not load submissions. Check your connection and administrator access.',
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final all = snapshot.data!.docs;
          bool pending(Map<String, dynamic> data) =>
              !['approved', 'rejected'].contains(data['moderationStatus']);
          final documents =
              all.where((doc) {
                final data = doc.data();
                final matches = _filter == 'Pending'
                    ? pending(data)
                    : data['moderationStatus'] == _filter.toLowerCase();
                return matches &&
                    '${data['title']} ${data['uploaderName']} ${data['uploaderId']}'
                        .toLowerCase()
                        .contains(_search);
              }).toList()..sort(
                (a, b) =>
                    ((a.data()['uploadDate'] as Timestamp?)
                                ?.millisecondsSinceEpoch ??
                            0)
                        .compareTo(
                          (b.data()['uploadDate'] as Timestamp?)
                                  ?.millisecondsSinceEpoch ??
                              0,
                        ),
              );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Text(
                    'Video submissions',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: _navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Welcome, ${widget.user.displayName ?? widget.user.email ?? 'Administrator'}. Review each video before publishing it to Home.',
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      _stat(
                        'Awaiting review',
                        all.where((d) => pending(d.data())).length,
                        Icons.pending_actions,
                        const Color(0xFF9C6500),
                      ),
                      _stat(
                        'Approved',
                        all
                            .where(
                              (d) => d.data()['moderationStatus'] == 'approved',
                            )
                            .length,
                        Icons.check_circle_outline,
                        const Color(0xFF087F8C),
                      ),
                      _stat(
                        'Rejected',
                        all
                            .where(
                              (d) => d.data()['moderationStatus'] == 'rejected',
                            )
                            .length,
                        Icons.block,
                        const Color(0xFFB3261E),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            color: Color(0xFF087F8C),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Manual approval is active. Watch the video, check that it shows food, drinks, ingredients, or cooking, then record your decision.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: ['Pending', 'Approved', 'Rejected']
                        .map(
                          (filter) => ChoiceChip(
                            label: Text(filter),
                            selected: _filter == filter,
                            onSelected: (_) => setState(() => _filter = filter),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search title or creator',
                    ),
                    onChanged: (value) =>
                        setState(() => _search = value.trim().toLowerCase()),
                  ),
                  const SizedBox(height: 16),
                  if (documents.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: Text('No submissions found.')),
                    ),
                  ...documents.map((doc) {
                    final data = doc.data();
                    final date = (data['uploadDate'] as Timestamp?)
                        ?.toDate()
                        .toLocal();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFE0EFF0),
                          child: Icon(
                            Icons.video_library_outlined,
                            color: Color(0xFF087F8C),
                          ),
                        ),
                        title: Text(
                          data['title'] as String? ?? 'Untitled video',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${data['uploaderName'] ?? data['uploaderId'] ?? 'Unknown creator'} · ${data['category'] ?? ''}\n${date == null ? 'Date unavailable' : date.toString().substring(0, 16)}',
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => AdminVideoReviewScreen(
                              document: doc,
                              reviewerId: widget.user.uid,
                              service: _service,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _stat(String label, int count, IconData icon, Color color) => SizedBox(
    width: 240,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(label),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class AdminVideoReviewScreen extends StatefulWidget {
  const AdminVideoReviewScreen({
    super.key,
    required this.document,
    required this.reviewerId,
    required this.service,
  });
  final QueryDocumentSnapshot<Map<String, dynamic>> document;
  final String reviewerId;
  final AdminReviewService service;

  @override
  State<AdminVideoReviewScreen> createState() => _AdminVideoReviewScreenState();
}

class _AdminVideoReviewScreenState extends State<AdminVideoReviewScreen> {
  FoodDefinition? _selectedFood;
  VideoPlayerController? _player;
  bool _choosingReason = false;
  bool _failed = false, _saving = false, _watched = false;
  String? _error;
  Map<String, dynamic> get _data => widget.document.data();
  bool get _decided =>
      ['approved', 'rejected'].contains(_data['moderationStatus']);

  @override
  void initState() {
    super.initState();
    _selectedFood =
        FoodCatalog.byId(_data['foodId'] as String?) ??
        FoodCatalog.byName(_data['dishName'] as String? ?? '');
    _loadVideo();
  }

  Future<void> _loadVideo() async {
    try {
      final uri = Uri.parse(_data['videoUrl'] as String? ?? '');
      if (!['https', 'http'].contains(uri.scheme) || uri.host.isEmpty) {
        throw StateError('Invalid video URL');
      }
      final player = VideoPlayerController.networkUrl(uri);
      _player = player;
      await player.initialize();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _decide(bool approve) async {
    if (_saving || _choosingReason || !_watched || _decided) return;
    if (approve && _selectedFood == null) {
      setState(
        () => _error = 'Choose the food shown in this video before approving.',
      );
      return;
    }
    String? rejectionReason;
    if (!approve) {
      setState(() => _choosingReason = true);
      rejectionReason = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Choose a rejection reason'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...AdminReviewService.rejectionReasons.map(
                  (reason) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.block, size: 20),
                    title: Text(reason),
                    onTap: () => Navigator.pop(context, reason),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      setState(() => _choosingReason = false);
      if (rejectionReason == null) return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.decide(
        videoId: widget.document.id,
        reviewerId: widget.reviewerId,
        expectedStatus: _data['moderationStatus'] as String? ?? 'pending',
        approve: approve,
        rejectionReason: rejectionReason,
        foodId: _selectedFood?.id,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approve
                  ? 'Video approved and available in Home.'
                  : 'Video rejected. The selected reason is visible to the creator.',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not save decision: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = _player;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Review submission')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  _data['title'] as String? ?? 'Untitled video',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Creator: ${_data['uploaderName'] ?? _data['uploaderId'] ?? 'Unknown'}\nFood: ${_data['dishName'] ?? 'Legacy video: no food selected'}\nCategory: ${_data['category'] ?? ''}',
                ),
                if (!_decided) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () async {
                            final food = await pickFood(
                              context,
                              title: 'Correct the video food tag',
                              selectedId: _selectedFood?.id,
                            );
                            if (food != null && mounted) {
                              setState(() {
                                _selectedFood = food;
                                _error = null;
                              });
                            }
                          },
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(_selectedFood?.name ?? 'Choose the food shown'),
                  ),
                  if (_selectedFood != null)
                    Text(
                      'Review tag: ${_selectedFood!.name} · ${_selectedFood!.category}',
                    ),
                  const Text(
                    'The selected food tag is saved together with your approval or rejection.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF777586)),
                  ),
                ],
                const SizedBox(height: 16),
                if (_failed)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Video could not be played. Leave this submission pending until you can watch it.',
                    ),
                  )
                else if (player == null || !player.value.isInitialized)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 440),
                    child: AspectRatio(
                      aspectRatio: player.value.aspectRatio,
                      child: VideoPlayer(player),
                    ),
                  ),
                  VideoProgressIndicator(
                    player,
                    allowScrubbing: true,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: player,
                    builder: (context, value, _) => OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          if (value.isPlaying) {
                            await player.pause();
                          } else {
                            await player.play();
                          }
                        } catch (_) {
                          if (mounted) setState(() => _failed = true);
                        }
                      },
                      icon: Icon(
                        value.isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                      label: Text(
                        value.isPlaying ? 'Pause video' : 'Play video',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(_data['description'] as String? ?? ''),
                const SizedBox(height: 20),
                if (_decided) ...[
                  Text(
                    'Decision: ${_data['moderationStatus']}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(_data['moderationReason'] as String? ?? ''),
                  Text(
                    'Reviewed by: ${_data['moderatedBy'] ?? 'Administrator'}',
                  ),
                ] else ...[
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _watched,
                    onChanged:
                        !_saving &&
                            !_failed &&
                            player?.value.isInitialized == true
                        ? (value) => setState(() => _watched = value ?? false)
                        : null,
                    title: const Text(
                      'I have watched this video and checked its content.',
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  const SizedBox(height: 16),
                  if (_saving)
                    const Center(child: CircularProgressIndicator())
                  else
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          onPressed: _watched && !_failed
                              ? () => _decide(true)
                              : null,
                          icon: const Icon(Icons.check),
                          label: const Text('Approve video'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _watched && !_failed
                              ? () => _decide(false)
                              : null,
                          icon: const Icon(Icons.close),
                          label: const Text('Reject video'),
                        ),
                      ],
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
