import 'package:flutter/material.dart';

void showProfilePhoto(BuildContext context, String url) {
  if (url.trim().isEmpty) return;
  Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => ProfilePhotoViewer(url: url)));
}

class ProfilePhotoViewer extends StatelessWidget {
  const ProfilePhotoViewer({super.key, required this.url});
  final String url;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: const Text('Profile photo'),
      leading: IconButton(
        tooltip: 'Close photo',
        icon: const Icon(Icons.close),
        onPressed: () => Navigator.pop(context),
      ),
    ),
    body: SafeArea(
      child: Center(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Image.network(
            url,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
            errorBuilder: (_, _, _) => const Center(
              child: Text(
                'Could not load this profile photo.',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
