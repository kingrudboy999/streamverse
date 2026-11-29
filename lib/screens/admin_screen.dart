import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../library.dart';
import '../theme.dart';

/// Owner-only screen: sign in, then upload movies (poster + video) to the
/// Supabase-backed library.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _service = LibraryService();

  // auth
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;

  // upload form
  final _title = TextEditingController();
  final _year = TextEditingController();
  final _genre = TextEditingController();
  final _desc = TextEditingController();
  Uint8List? _posterBytes;
  String? _posterName;
  Uint8List? _videoBytes;
  String? _videoName;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _title.dispose();
    _year.dispose();
    _genre.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _auth(bool signUp) async {
    setState(() { _busy = true; _message = null; });
    try {
      if (signUp) {
        await _service.signUp(_email.text.trim(), _password.text);
      } else {
        await _service.signIn(_email.text.trim(), _password.text);
      }
      if (!_service.isSignedIn) {
        _message = 'Check your email to confirm, then sign in.';
      }
    } catch (e) {
      _message = e.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickPoster() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (res != null && res.files.isNotEmpty) {
      setState(() {
        _posterBytes = res.files.first.bytes;
        _posterName = res.files.first.name;
      });
    }
  }

  Future<void> _pickVideo() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp4', 'm4v', 'mov', 'webm', 'mkv'],
      withData: true,
    );
    if (res != null && res.files.isNotEmpty) {
      setState(() {
        _videoBytes = res.files.first.bytes;
        _videoName = res.files.first.name;
      });
    }
  }

  Future<void> _upload() async {
    if (_title.text.trim().isEmpty || _videoBytes == null) {
      setState(() => _message = 'A title and a video file are required.');
      return;
    }
    setState(() { _busy = true; _message = 'Uploading… (large files take a while)'; });
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      String? posterUrl;
      if (_posterBytes != null) {
        posterUrl = await _service.uploadBytes(
          'posters/${stamp}_$_posterName',
          _posterBytes!,
          'image/jpeg',
        );
      }
      final videoUrl = await _service.uploadBytes(
        'videos/${stamp}_$_videoName',
        _videoBytes!,
        _contentTypeFor(_videoName ?? ''),
      );
      await _service.addMovie(
        title: _title.text.trim(),
        description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        year: int.tryParse(_year.text.trim()),
        genre: _genre.text.trim().isEmpty ? null : _genre.text.trim(),
        posterUrl: posterUrl ?? '',
        videoUrl: videoUrl,
      );
      setState(() {
        _message = '✓ "${_title.text.trim()}" added to your library!';
        _title.clear(); _year.clear(); _genre.clear(); _desc.clear();
        _posterBytes = null; _posterName = null;
        _videoBytes = null; _videoName = null;
      });
    } catch (e) {
      setState(() => _message = 'Upload failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _contentTypeFor(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.webm')) return 'video/webm';
    if (n.endsWith('.mov')) return 'video/quicktime';
    if (n.endsWith('.mkv')) return 'video/x-matroska';
    return 'video/mp4';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: const Text('My Library — Admin'),
        actions: [
          if (_service.isSignedIn)
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await _service.signOut();
                setState(() {});
              },
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _service.isSignedIn ? _uploadForm() : _authForm(),
      ),
    );
  }

  Widget _authForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        const Text('Owner sign-in',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('Sign in (or create your account once) to upload movies.',
            style: TextStyle(color: kMuted, fontSize: 13)),
        const SizedBox(height: 18),
        _field(_email, 'Email', keyboard: TextInputType.emailAddress),
        const SizedBox(height: 12),
        _field(_password, 'Password (min 6 chars)', obscure: true),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : () => _auth(false),
                style: FilledButton.styleFrom(
                    backgroundColor: kAccent, padding: const EdgeInsets.symmetric(vertical: 14)),
                child: const Text('Sign In'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : () => _auth(true),
                style: FilledButton.styleFrom(
                    backgroundColor: kSurfaceAlt, padding: const EdgeInsets.symmetric(vertical: 14)),
                child: const Text('Create Account'),
              ),
            ),
          ],
        ),
        if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator(minHeight: 2)),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(_message!, style: const TextStyle(color: kMuted)),
          ),
      ],
    );
  }

  Widget _uploadForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Signed in as ${_service.email ?? ""}',
            style: const TextStyle(color: kMuted, fontSize: 12)),
        const SizedBox(height: 14),
        const Text('Add a movie', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        _field(_title, 'Title *'),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _field(_year, 'Year', keyboard: TextInputType.number)),
          const SizedBox(width: 12),
          Expanded(child: _field(_genre, 'Genre')),
        ]),
        const SizedBox(height: 12),
        _field(_desc, 'Description', maxLines: 3),
        const SizedBox(height: 16),
        _pickTile('Poster image', _posterName, _pickPoster, Icons.image),
        const SizedBox(height: 10),
        _pickTile('Video file *', _videoName, _pickVideo, Icons.movie),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _busy ? null : _upload,
          style: FilledButton.styleFrom(
              backgroundColor: kAccent, padding: const EdgeInsets.symmetric(vertical: 15)),
          icon: const Icon(Icons.cloud_upload),
          label: const Text('Upload to My Library', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator(minHeight: 2)),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(_message!, style: const TextStyle(color: kMuted)),
          ),
      ],
    );
  }

  Widget _field(TextEditingController c, String label,
      {bool obscure = false, int maxLines = 1, TextInputType? keyboard}) {
    return TextField(
      controller: c,
      obscureText: obscure,
      maxLines: obscure ? 1 : maxLines,
      keyboardType: keyboard,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: kMuted),
        filled: true,
        fillColor: kSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _pickTile(String label, String? picked, VoidCallback onTap, IconData icon) {
    return InkWell(
      onTap: _busy ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(8)),
        child: Row(
          children: [
            Icon(icon, color: kAccent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(picked ?? label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: picked != null ? Colors.white : kMuted)),
            ),
            const Icon(Icons.attach_file, color: kMuted, size: 18),
          ],
        ),
      ),
    );
  }
}
