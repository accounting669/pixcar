import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import '../../core/logging/boot_logger.dart';

class AudioPlaybackSnapshot {
  const AudioPlaybackSnapshot({
    required this.state,
    required this.position,
    required this.duration,
    required this.volume,
    this.sourceLabel,
  });

  final PlayerState state;
  final Duration position;
  final Duration duration;
  final double volume;
  final String? sourceLabel;

  bool get isPlaying => state == PlayerState.playing;
}

/// Cross-platform audio playback service backed by `audioplayers`
/// (supports Android ExoPlayer/MediaPlayer and Windows WinRT MediaPlayer).
class AudioService {
  AudioService({required BootLogger logger}) : _logger = logger;

  final BootLogger _logger;
  final AudioPlayer _player = AudioPlayer();

  final StreamController<AudioPlaybackSnapshot> _snapshotController =
      StreamController<AudioPlaybackSnapshot>.broadcast();

  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];

  PlayerState _state = PlayerState.stopped;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _volume = 0.85;
  String? _sourceLabel;

  Stream<AudioPlaybackSnapshot> get snapshots => _snapshotController.stream;

  AudioPlaybackSnapshot get current => AudioPlaybackSnapshot(
        state: _state,
        position: _position,
        duration: _duration,
        volume: _volume,
        sourceLabel: _sourceLabel,
      );

  Future<void> initialize() async {
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setVolume(_volume);

    _subscriptions.add(
      _player.onPlayerStateChanged.listen((state) {
        _state = state;
        _emit();
      }),
    );
    _subscriptions.add(
      _player.onPositionChanged.listen((position) {
        _position = position;
        _emit();
      }),
    );
    _subscriptions.add(
      _player.onDurationChanged.listen((duration) {
        _duration = duration;
        _emit();
      }),
    );

    _logger.log('AudioService', 'AudioPlayer initialized (volume=$_volume)');
  }

  Future<void> playFile(String filePath) async {
    try {
      _sourceLabel = filePath.split(RegExp(r'[/\\]')).last;
      await _player.play(DeviceFileSource(filePath));
      _logger.log('AudioService', 'Playing local file: $_sourceLabel');
    } catch (error, stackTrace) {
      _logger.error('AudioService', error, stackTrace);
      rethrow;
    }
  }

  Future<void> playAsset(String assetRelativePath) async {
    try {
      _sourceLabel = assetRelativePath;
      await _player.play(AssetSource(assetRelativePath));
      _logger.log('AudioService', 'Playing asset: $assetRelativePath');
    } catch (error, stackTrace) {
      _logger.error('AudioService', error, stackTrace);
      rethrow;
    }
  }

  Future<void> playUrl(String url) async {
    try {
      _sourceLabel = url;
      await _player.play(UrlSource(url));
      _logger.log('AudioService', 'Streaming URL: $url');
    } catch (error, stackTrace) {
      _logger.error('AudioService', error, stackTrace);
      rethrow;
    }
  }

  Future<void> pause() async {
    await _player.pause();
  }

  Future<void> resume() async {
    await _player.resume();
  }

  Future<void> stop() async {
    await _player.stop();
    _position = Duration.zero;
    _emit();
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0.0, 1.0);
    await _player.setVolume(_volume);
    _emit();
  }

  void _emit() {
    if (!_snapshotController.isClosed) {
      _snapshotController.add(current);
    }
  }

  Future<void> dispose() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    await _player.dispose();
    await _snapshotController.close();
  }
}
