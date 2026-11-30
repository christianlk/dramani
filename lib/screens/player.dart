import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/api.dart';
import 'paywall.dart';

class PlayerScreen extends StatefulWidget {
  final Map<String, dynamic> drama;
  final List<Map<String, dynamic>> episodes;
  final int index;
  const PlayerScreen({super.key, required this.drama, required this.episodes, required this.index});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _c;
  late int _i;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _i = widget.index;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final old = _c;
    _c = null;
    await old?.dispose();
    try {
      final url = await Api.play(widget.episodes[_i]['id'] as String);
      final c = VideoPlayerController.networkUrl(Uri.parse(url));
      await c.initialize();
      c.addListener(_onTick);
      await c.play();
      if (!mounted) return c.dispose();
      setState(() {
        _c = c;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (e.code == 'SUBSCRIPTION_REQUIRED' && mounted) {
        final paid = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const PaywallScreen()));
        if (paid == true) return _load();
      }
      if (mounted) setState(() {
        _error = frenchError(e);
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() {
        _error = 'Impossible de lire la vidéo. Vérifiez votre connexion.';
        _loading = false;
      });
    }
  }

  Future<void> _toggle(VideoPlayerController c) async {
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      await c.play();
    }
    if (mounted) setState(() {});
  }

  bool _advancing = false;
  void _onTick() {
    final c = _c;
    if (c == null || _advancing) return;
    final v = c.value;
    if (v.isInitialized && v.duration > Duration.zero && v.position >= v.duration - const Duration(milliseconds: 300)) {
      if (_i < widget.episodes.length - 1) {
        _advancing = true;
        _i++;
        _load().whenComplete(() => _advancing = false);
      }
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text('${widget.drama['title']} · Ép. ${widget.episodes[_i]['number']}'),
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: _loading
                  ? const CircularProgressIndicator()
                  : _error != null
                      ? Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center))
                      : GestureDetector(
                          onTap: () => _toggle(c!),
                          child: AspectRatio(aspectRatio: c!.value.aspectRatio, child: VideoPlayer(c)),
                        ),
            ),
          ),
          if (c != null) VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.all(8)),
          SafeArea(
            top: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  iconSize: 36,
                  icon: const Icon(Icons.skip_previous),
                  onPressed: _i > 0 ? () { _i--; _load(); } : null,
                ),
                IconButton(
                  iconSize: 48,
                  icon: Icon(c != null && c.value.isPlaying ? Icons.pause_circle : Icons.play_circle),
                  onPressed: c == null ? null : () => _toggle(c),
                ),
                IconButton(
                  iconSize: 36,
                  icon: const Icon(Icons.skip_next),
                  onPressed: _i < widget.episodes.length - 1 ? () { _i++; _load(); } : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
