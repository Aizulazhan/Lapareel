import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/media_storage_service.dart';
import '../services/profile_service.dart';
import '../widgets/profile_header.dart';
import 'profile_photo_editor.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.user});
  final User user;
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _username = TextEditingController(),
      _bio = TextEditingController();
  ProfilePhotoSelection? _photo;
  String _photoUrl = '';
  bool _loading = true, _saving = false, _picking = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('Users')
          .doc(widget.user.uid)
          .get();
      if (!mounted) return;
      final data = doc.data() ?? {};
      _name.text =
          data['displayName'] as String? ?? widget.user.displayName ?? '';
      _username.text = data['username'] as String? ?? '';
      _bio.text = data['bio'] as String? ?? '';
      _photoUrl =
          data['profileImageUrl'] as String? ?? widget.user.photoURL ?? '';
      setState(() => _loading = false);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not load your profile. Please try again.',
        );
      }
    }
  }

  Future<void> _choosePhoto() async {
    setState(() => _picking = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final result = await Navigator.push<ProfilePhotoSelection>(
        context,
        MaterialPageRoute(
          builder: (_) => ProfilePhotoEditor(bytes: bytes, fileName: file.name),
        ),
      );
      if (result != null && mounted) setState(() => _photo = result);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not select this photo. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final photo = _photo;
      if (photo != null) {
        _photoUrl = await MediaStorageService().uploadProfilePhoto(
          userId: widget.user.uid,
          bytes: photo.bytes,
          fileName: photo.fileName,
        );
        _photo = null;
      }
      await ProfileService(FirebaseFirestore.instance).save(
        userId: widget.user.uid,
        name: _name.text,
        username: _username.text.trim().toLowerCase(),
        bio: _bio.text,
        photoUrl: _photoUrl,
      );
      try {
        await widget.user.updateDisplayName(_name.text.trim());
        await widget.user.updatePhotoURL(_photoUrl);
      } catch (_) {
        /* Firestore is the canonical profile; auth sync can retry later. */
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not save profile: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Edit profile'),
        backgroundColor: Colors.white,
        actions: [
          TextButton(
            onPressed: _loading || _saving || _picking ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
      body: _loading
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : TextButton(onPressed: _load, child: Text(_error!)),
            )
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Center(
                    child: InkWell(
                      onTap: _saving || _picking ? null : _choosePhoto,
                      customBorder: const CircleBorder(),
                      child: _photo == null
                          ? IgnorePointer(
                              child: ProfileAvatar(url: _photoUrl, radius: 48),
                            )
                          : ClipOval(
                              child: Image.memory(
                                _photo!.bytes,
                                width: 96,
                                height: 96,
                                fit: BoxFit.cover,
                              ),
                            ),
                    ),
                  ),
                  TextButton(
                    onPressed: _saving || _picking ? null : _choosePhoto,
                    child: Text(
                      _picking ? 'Opening photo…' : 'Change profile photo',
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _name,
                    enabled: !_saving,
                    maxLength: 50,
                    decoration: const InputDecoration(labelText: 'Name'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter your name.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _username,
                    enabled: !_saving,
                    maxLength: 24,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixText: '@',
                      helperText: 'Only you can see your username.',
                    ),
                    validator: (value) =>
                        value!.trim().isEmpty ||
                            RegExp(
                              r'^[a-z0-9_.]{3,24}$',
                            ).hasMatch(value.trim().toLowerCase())
                        ? null
                        : 'Use 3–24 letters, numbers, dots or underscores.',
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _bio,
                    enabled: !_saving,
                    maxLength: 160,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Bio (optional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
              ),
            ),
    ),
  );
}
