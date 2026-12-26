import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../models/movie.dart';
import '../models/video_source.dart';
import '../services/library_store.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.movie,
    required this.stream,
    required this.libraryStore,
    this.startPosition = Duration.zero,
  });

  final Movie movie;
  final StreamInfo stream;
  final LibraryStore libraryStore;
  final Duration startPosition;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _controller;
  bool _isLoading = true;
  String? _error;
  bool _showControls = true;
  bool _isMuted = false;
  double _playbackSpeed = 1.0;

  Timer? _hideTimer;
  Timer? _saveProgressTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
    ]);
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    await _controller?.dispose();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.stream.url),
    );
    _controller = controller;

    try {
      await controller.initialize();
      if (!mounted) return;

      if (widget.startPosition > Duration.zero &&
          widget.startPosition < controller.value.duration) {
        await controller.seekTo(widget.startPosition);
      }

      controller.addListener(_onPlayerUpdate);
      await controller.play();

      _saveProgressTimer?.cancel();
      _saveProgressTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _persistProgress(),
      );

      _restartHideTimer();
      setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Не удалось воспроизвести поток.\n$e';
      });
    }
  }

  void _onPlayerUpdate() {
    if (!mounted) return;
    setState(() {});
  }

  void _persistProgress() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final pos = c.value.position;
    final dur = c.value.duration;
    if (dur.inSeconds <= 0) return;
    widget.libraryStore.saveProgress(
      movie: widget.movie,
      position: pos,
      duration: dur,
    );
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && (_controller?.value.isPlaying ?? false)) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _restartHideTimer();
    } else {
      _hideTimer?.cancel();
    }
  }

  Future<void> _togglePlayPause() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      await c.pause();
      _persistProgress();
      _hideTimer?.cancel();
      setState(() => _showControls = true);
    } else {
      await c.play();
      _restartHideTimer();
    }
  }

  Future<void> _seekBy(Duration delta) async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final current = c.value.position;
    final duration = c.value.duration;
    var target = current + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (target > duration) target = duration;
    await c.seekTo(target);
    _restartHideTimer();
  }

  Future<void> _toggleMute() async {
    final c = _controller;
    if (c == null) return;
    final nextMuted = !_isMuted;
    await c.setVolume(nextMuted ? 0 : 1);
    setState(() => _isMuted = nextMuted);
    _restartHideTimer();
  }

  Future<void> _cycleSpeed() async {
    final c = _controller;
    if (c == null) return;
    const speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
    final currentIdx = speeds.indexOf(_playbackSpeed);
    final next = speeds[(currentIdx + 1) % speeds.length];
    await c.setPlaybackSpeed(next);
    setState(() => _playbackSpeed = next);
    _restartHideTimer();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _saveProgressTimer?.cancel();
    _persistProgress();
    _controller?.removeListener(_onPlayerUpdate);
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final initialized = c != null && c.value.isInitialized;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleControls,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (initialized)
              Center(
                child: AspectRatio(
                  aspectRatio: c.value.aspectRatio > 0 ? c.value.aspectRatio : 16 / 9,
                  child: VideoPlayer(c),
                ),
              ),
            if (_isLoading || (initialized && c.value.isBuffering))
              const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.white,
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _initPlayer,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                        ),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Повторить'),
                      ),
                    ],
                  ),
                ),
              ),
            AnimatedOpacity(
              opacity: _showControls || _error != null ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 220),
              child: IgnorePointer(
                ignoring: !_showControls && _error == null,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.72),
                        Colors.transparent,
                        Colors.transparent,
                        Colors.black.withOpacity(0.82),
                      ],
                      stops: const [0.0, 0.25, 0.65, 1.0],
                    ),
                  ),
                  child: SafeArea(
                    child: Column(
                      children: [
                        _buildTopBar(),
                        const Spacer(),
                        if (initialized) _buildCenterControls(c),
                        const Spacer(),
                        if (initialized) _buildBottomBar(c),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.movie.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  widget.stream.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCenterControls(VideoPlayerController c) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: () => _seekBy(const Duration(seconds: -10)),
          iconSize: 40,
          color: Colors.white,
          icon: const Icon(Icons.replay_10),
        ),
        const SizedBox(width: 28),
        InkWell(
          onTap: _togglePlayPause,
          borderRadius: BorderRadius.circular(40),
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.92),
              shape: BoxShape.circle,
            ),
            child: Icon(
              c.value.isPlaying ? Icons.pause : Icons.play_arrow,
              color: Colors.black,
              size: 38,
            ),
          ),
        ),
        const SizedBox(width: 28),
        IconButton(
          onPressed: () => _seekBy(const Duration(seconds: 10)),
          iconSize: 40,
          color: Colors.white,
          icon: const Icon(Icons.forward_10),
        ),
      ],
    );
  }

  Widget _buildBottomBar(VideoPlayerController c) {
    final pos = c.value.position;
    final dur = c.value.duration;
    final maxMs = dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
    final valueMs = pos.inMilliseconds.clamp(0, maxMs.toInt()).toDouble();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: Colors.white,
              inactiveTrackColor: Colors.white24,
              thumbColor: Colors.white,
              overlayColor: Colors.white.withOpacity(0.25),
              trackHeight: 3.5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            ),
            child: Slider(
              min: 0,
              max: maxMs,
              value: valueMs,
              onChanged: (v) {
                c.seekTo(Duration(milliseconds: v.toInt()));
                _restartHideTimer();
              },
            ),
          ),
          Row(
            children: [
              Text(
                '${_formatDuration(pos)} / ${_formatDuration(dur)}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              const Spacer(),
              TextButton(
                onPressed: _cycleSpeed,
                child: Text(
                  '${_playbackSpeed}x',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                onPressed: _toggleMute,
                icon: Icon(
                  _isMuted ? Icons.volume_off : Icons.volume_up,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }
}
