import 'package:flutter/widgets.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// The opening film on a phone.
abstract interface class FilmClip {
  /// How large it was drawn.
  static const size = Size(640, 1280);

  /// Gets it ready to start. False if this phone can't play it.
  Future<bool> load();

  Widget get view;
  Future<void> play();

  /// How far it is.
  Future<Duration> at();
  Future<void> close();
}

/// Played by Android itself, so it runs smoothly while the app is busy getting ready.
class AndroidFilm implements FilmClip {
  // The one the website shows on phones. Its name changes when it does.
  static const _file = 'web/film/tall.33db72b2.mp4';

  final _player = VideoPlayerPlatform.instance;
  int? _id;
  bool _closed = false;

  @override
  Future<bool> load() async {
    try {
      await _player.init();
      // It has no sound, so whatever music is playing goes on.
      await _player.setMixWithOthers(true);
      final id = _id = await _player.createWithOptions(
        VideoCreationOptions(
          dataSource: DataSource(sourceType: DataSourceType.asset, asset: _file),
          viewType: VideoViewType.textureView,
        ),
      );
      if (_closed) await close();
      await _player.videoEventsFor(id!).firstWhere((e) => e.eventType == VideoEventType.initialized);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Widget get view => _player.buildViewWithOptions(VideoViewOptions(playerId: _id!));

  @override
  Future<void> play() => _player.play(_id!);

  @override
  Future<Duration> at() => _player.getPosition(_id!);

  @override
  Future<void> close() async {
    _closed = true;
    final id = _id;
    _id = null;
    if (id != null) await _player.dispose(id);
  }
}
