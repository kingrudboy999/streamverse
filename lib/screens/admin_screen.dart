import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../auth/firebase_auth_service.dart';
import '../library.dart';
import '../theme.dart';

/// Owner-only screen: sign in, then upload movies or series (seasons/episodes)
/// to the Supabase-backed library.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _service = LibraryService();
  final _fb = FirebaseAuthService();

  Future<void> _googleSignIn() async {
    setState(() { _busy = true; _message = null; });
    try {
      await _fb.signInWithGoogle();
    } catch (e) {
      _message = e.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // auth
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;

  // shared title fields
  final _title = TextEditingController();
  final _year = TextEditingController();
  final _genre = TextEditingController();
  final _desc = TextEditingController();
  Uint8List? _posterBytes;
  String? _posterName;

  // single-movie video
  Uint8List? _videoBytes;
  String? _videoName;

  // series
  bool _isSeries = false;
  String? _seriesId;
  int _episodeCount = 0;
  final _epSeason = TextEditingController(text: '1');
  final _epNumber = TextEditingController(text: '1');
  final _epTitle = TextEditingController();
  Uint8List? _epVideoBytes;
  String? _epVideoName;

  @override
  void dispose() {
    for (final c in [_email, _password, _title, _year, _genre, _desc, _epSeason, _epNumber, _epTitle]) {
      c.dispose();
    }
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
      if (!_service.isSignedIn) _message = 'Check your email to confirm, then sign in.';
    } catch (e) {
      _message = e.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Uint8List?> _pick({required bool image}) async {
    final res = await FilePicker.platform.pickFiles(
      type: image ? FileType.image : FileType.custom,
      allowedExtensions: image ? null : ['mp4', 'm4v', 'mov', 'webm', 'mkv'],
      withData: true,
    );
    if (res != null && res.files.isNotEmpty) return res.files.first.bytes;
    return null;
  }

  Future<void> _pickPoster() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (res != null && res.files.isNotEmpty) {
      setState(() { _posterBytes = res.files.first.bytes; _posterName = res.files.first.name; });
    }
  }

  Future<void> _pickVideo() async {
    final res = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['mp4', 'm4v', 'mov', 'webm', 'mkv'], withData: true);
    if (res != null && res.files.isNotEmpty) {
      setState(() { _videoBytes = res.files.first.bytes; _videoName = res.files.first.name; });
    }
  }

  Future<void> _pickEpisodeVideo() async {
    final res = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['mp4', 'm4v', 'mov', 'webm', 'mkv'], withData: true);
    if (res != null && res.files.isNotEmpty) {
      setState(() { _epVideoBytes = res.files.first.bytes; _epVideoName = res.files.first.name; });
    }
  }

  String _ct(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.webm')) return 'video/webm';
    if (n.endsWith('.mov')) return 'video/quicktime';
    if (n.endsWith('.mkv')) return 'video/x-matroska';
    return 'video/mp4';
  }

  Future<String?> _uploadPoster(int stamp) async {
    if (_posterBytes == null) return null;
    return _service.uploadBytes('posters/${stamp}_$_posterName', _posterBytes!, 'image/jpeg');
  }

  // --- single movie ---
  Future<void> _uploadMovie() async {
    if (_title.text.trim().isEmpty || _videoBytes == null) {
      setState(() => _message = 'A title and a video file are required.');
      return;
    }
    setState(() { _busy = true; _message = 'Uploading… (large files take a while)'; });
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final posterUrl = await _uploadPoster(stamp);
      final videoUrl = await _service.uploadBytes(
          'videos/${stamp}_$_videoName', _videoBytes!, _ct(_videoName ?? ''));
      await _service.addMovie(
        title: _title.text.trim(),
        description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        year: int.tryParse(_year.text.trim()),
        genre: _genre.text.trim().isEmpty ? null : _genre.text.trim(),
        posterUrl: posterUrl ?? '',
        videoUrl: videoUrl,
      );
      _resetAll('✓ "${_title.text.trim()}" added to your library!');
    } catch (e) {
      setState(() => _message = 'Upload failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // --- series ---
  Future<void> _createSeries() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _message = 'A series title is required.');
      return;
    }
    setState(() { _busy = true; _message = 'Creating series…'; });
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final posterUrl = await _uploadPoster(stamp);
      final id = await _service.addSeries(
        title: _title.text.trim(),
        description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        year: int.tryParse(_year.text.trim()),
        genre: _genre.text.trim().isEmpty ? null : _genre.text.trim(),
        posterUrl: posterUrl,
      );
      setState(() { _seriesId = id; _message = 'Series created — now add episodes below.'; });
    } catch (e) {
      setState(() => _message = 'Could not create series: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addEpisode() async {
    if (_epVideoBytes == null) {
      setState(() => _message = 'Pick a video for this episode.');
      return;
    }
    setState(() { _busy = true; _message = 'Uploading episode…'; });
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final url = await _service.uploadBytes(
          'videos/${stamp}_$_epVideoName', _epVideoBytes!, _ct(_epVideoName ?? ''));
      await _service.addEpisode(
        movieId: _seriesId!,
        season: int.tryParse(_epSeason.text.trim()) ?? 1,
        episode: int.tryParse(_epNumber.text.trim()) ?? 1,
        title: _epTitle.text.trim().isEmpty ? null : _epTitle.text.trim(),
        videoUrl: url,
      );
      final next = (int.tryParse(_epNumber.text.trim()) ?? 1) + 1;
      setState(() {
        _episodeCount++;
        _message = '✓ $_episodeCount episode(s) added.';
        _epNumber.text = '$next';
        _epTitle.clear();
        _epVideoBytes = null;
        _epVideoName = null;
      });
    } catch (e) {
      setState(() => _message = 'Episode upload failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _resetAll(String? msg) {
    setState(() {
      _title.clear(); _year.clear(); _genre.clear(); _desc.clear();
      _posterBytes = null; _posterName = null;
      _videoBytes = null; _videoName = null;
      _isSeries = false; _seriesId = null; _episodeCount = 0;
      _epSeason.text = '1'; _epNumber.text = '1'; _epTitle.clear();
      _epVideoBytes = null; _epVideoName = null;
      _message = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: const Text('My Library — Admin'),
        actions: [
          if (_service.isSignedIn || _fb.currentUser != null)
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await _service.signOut();
                await _fb.signOut();
                if (mounted) setState(() {});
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
        const Text('Owner sign-in', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('Content uploads use an email owner account. '
            'You can also continue with Google.',
            style: TextStyle(color: kMuted, fontSize: 13)),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _busy ? null : _googleSignIn,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF1F1F1F),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: Image.asset('assets/images/google_g.png', width: 20, height: 20),
          label: const Text('Continue with Google', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 16),
        Row(children: const [
          Expanded(child: Divider(color: kSurfaceAlt)),
          Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text('or', style: TextStyle(color: kMuted))),
          Expanded(child: Divider(color: kSurfaceAlt)),
        ]),
        const SizedBox(height: 16),
        _field(_email, 'Email', keyboard: TextInputType.emailAddress),
        const SizedBox(height: 12),
        _field(_password, 'Password (min 6 chars)', obscure: true),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: FilledButton(
            onPressed: _busy ? null : () => _auth(false),
            style: FilledButton.styleFrom(backgroundColor: kAccent, padding: const EdgeInsets.symmetric(vertical: 14)),
            child: const Text('Sign In'))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(
            onPressed: _busy ? null : () => _auth(true),
            style: FilledButton.styleFrom(backgroundColor: kSurfaceAlt, padding: const EdgeInsets.symmetric(vertical: 14)),
            child: const Text('Create Account'))),
        ]),
        if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator(minHeight: 2)),
        if (_message != null)
          Padding(padding: const EdgeInsets.only(top: 14), child: Text(_message!, style: const TextStyle(color: kMuted))),
      ],
    );
  }

  Widget _uploadForm() {
    final seriesStarted = _isSeries && _seriesId != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Signed in as ${_service.email ?? ""}', style: const TextStyle(color: kMuted, fontSize: 12)),
        const SizedBox(height: 14),
        Text(_isSeries ? 'Add a series' : 'Add a movie',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: kAccent,
          title: const Text('This is a series (seasons & episodes)'),
          value: _isSeries,
          onChanged: seriesStarted || _busy ? null : (v) => setState(() => _isSeries = v),
        ),
        const SizedBox(height: 6),
        // Shared title info (locked once a series shell is created)
        AbsorbPointer(
          absorbing: seriesStarted,
          child: Opacity(
            opacity: seriesStarted ? 0.5 : 1,
            child: Column(
              children: [
                _field(_title, _isSeries ? 'Series title *' : 'Title *'),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _field(_year, 'Year', keyboard: TextInputType.number)),
                  const SizedBox(width: 12),
                  Expanded(child: _field(_genre, 'Genre')),
                ]),
                const SizedBox(height: 12),
                _field(_desc, 'Description', maxLines: 3),
                const SizedBox(height: 12),
                _pickTile('Poster image', _posterName, _pickPoster, Icons.image),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (!_isSeries) ...[
          _pickTile('Video file *', _videoName, _pickVideo, Icons.movie),
          const SizedBox(height: 20),
          _primaryButton('Upload to My Library', Icons.cloud_upload, _uploadMovie),
        ] else if (!seriesStarted) ...[
          _primaryButton('Create Series', Icons.playlist_add, _createSeries),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Add episodes to "${_title.text.trim()}"  ($_episodeCount added)',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _field(_epSeason, 'Season', keyboard: TextInputType.number)),
                  const SizedBox(width: 12),
                  Expanded(child: _field(_epNumber, 'Episode #', keyboard: TextInputType.number)),
                ]),
                const SizedBox(height: 12),
                _field(_epTitle, 'Episode title (optional)'),
                const SizedBox(height: 12),
                _pickTile('Episode video *', _epVideoName, _pickEpisodeVideo, Icons.movie_creation),
                const SizedBox(height: 14),
                _primaryButton('Add Episode', Icons.add, _addEpisode),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _resetAll('Done! Series saved to your library.'),
            icon: const Icon(Icons.check),
            label: const Text('Finish this series'),
          ),
        ],
        if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator(minHeight: 2)),
        if (_message != null)
          Padding(padding: const EdgeInsets.only(top: 14), child: Text(_message!, style: const TextStyle(color: kMuted))),
      ],
    );
  }

  Widget _primaryButton(String label, IconData icon, VoidCallback onTap) => FilledButton.icon(
        onPressed: _busy ? null : onTap,
        style: FilledButton.styleFrom(backgroundColor: kAccent, padding: const EdgeInsets.symmetric(vertical: 15)),
        icon: Icon(icon),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      );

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
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
      ),
    );
  }

  Widget _pickTile(String label, String? picked, VoidCallback onTap, IconData icon) {
    return InkWell(
      onTap: _busy ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          Icon(icon, color: kAccent),
          const SizedBox(width: 12),
          Expanded(child: Text(picked ?? label,
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: picked != null ? Colors.white : kMuted))),
          const Icon(Icons.attach_file, color: kMuted, size: 18),
        ]),
      ),
    );
  }
}
