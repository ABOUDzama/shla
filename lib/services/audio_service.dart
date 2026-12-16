import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'settings_service.dart';

/// Central game sound effects.
/// Sounds are small synthesized WAVs bundled in assets/sounds/.
/// Respects the user's sound setting and ducks while voice chat is active.
class AudioService {
  // المشغّلات بتتبني أول صوت بس: بناؤها في تحميل الكلاس بيفتح ستريمات على
  // قنوات المنصّة، وده بيوقع في الاختبارات وبيكلّف وقت في أول فتح.
  static AudioPlayer? _playerOrNull;
  static AudioPlayer get _player => _playerOrNull ??= AudioPlayer();

  /// Dedicated player for UI clicks: clicks are the most frequent sound
  /// and used to cut off game sounds (win/success/...) because _play()
  /// stops the shared player first. Clicks now play on their own player,
  /// so a tap can no longer silence a result sound, and vice versa.
  /// Public API is unchanged.
  static AudioPlayer? _clickPlayerOrNull;
  static AudioPlayer get _clickPlayer => _clickPlayerOrNull ??= AudioPlayer();
  static bool _communicationMode = false;

  /// Widget tests set this to skip platform sound calls entirely; the
  /// audioplayers plugin is not registered there and its async event-channel
  /// errors escape the try/catch below and fail the test.
  static bool mutedForTests = false;

  /// The last cue and when it played. Two callers can fire the same cue for one
  /// event (a game's own end handler and the victory widget it then shows), and
  /// the shared player would restart the clip and make it stutter. Repeats of
  /// the same file inside this window are dropped.
  static String _lastFile = '';
  static DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<void> _play(
    String file, {
    double volume = 1.0,
    AudioPlayer Function()? player,
  }) async {
    if (kIsWeb) return;
    if (mutedForTests) return;
    if (_communicationMode) return;
    if (!SettingsService.isSoundEnabled) return;
    final now = DateTime.now();
    if (file == _lastFile && now.difference(_lastAt).inMilliseconds < 300) {
      return;
    }
    _lastFile = file;
    _lastAt = now;
    final p = player != null ? player() : _player;
    try {
      await p.stop();
      await p.play(
        AssetSource('sounds/$file'),
        volume: volume,
        mode: PlayerMode.lowLatency,
      );
    } catch (e) {
      debugPrint('AudioService play failed: $e');
    }
  }

  /// Voice chat switches the device into communication mode; game sounds are
  /// muted meanwhile so the voice stays clear.
  static void setCommunicationMode(bool enabled) {
    _communicationMode = enabled;
    if (enabled) stopAll();
  }

  static Future<void> stopAll() async {
    if (mutedForTests) return;
    try {
      await _playerOrNull?.stop();
    } catch (_) {}
    try {
      await _clickPlayerOrNull?.stop();
    } catch (_) {}
  }

  static Future<void> playClick() =>
      _play('click.wav', volume: 0.6, player: () => _clickPlayer);

  /// Pool for rapid beat sounds (rhythm game): round-robin players so a new
  /// beat never cuts the previous one off the way the shared player does.
  static List<AudioPlayer>? _beatPoolOrNull;
  static List<AudioPlayer> get _beatPool =>
      _beatPoolOrNull ??= List<AudioPlayer>.generate(4, (_) => AudioPlayer());
  static int _beatCursor = 0;

  /// Short drum hit. [accent] is the louder downbeat variant.
  static Future<void> playBeat({bool accent = false}) async {
    if (kIsWeb) return;
    if (mutedForTests) return;
    if (_communicationMode) return;
    if (!SettingsService.isSoundEnabled) return;
    final p = _beatPool[_beatCursor];
    _beatCursor = (_beatCursor + 1) % _beatPool.length;
    try {
      await p.stop();
      await p.play(
        AssetSource('sounds/${accent ? 'beat_accent.wav' : 'beat.wav'}'),
        volume: 0.9,
        mode: PlayerMode.lowLatency,
      );
    } catch (e) {
      debugPrint('AudioService beat failed: $e');
    }
  }

  static Future<void> playTick() => _play('tick.wav', volume: 0.5);
  /// بيرد على أي إجابة في الألعاب، عشان فرفوش يتفاعل مع الصح والغلط من
  /// مكان واحد بدل ما نضيف النداء في كل لعبة.
  static void Function(bool correct)? onAnswer;

  static Future<void> playSuccess() {
    onAnswer?.call(true);
    return _play('success.wav');
  }

  static Future<void> playFailure() {
    onAnswer?.call(false);
    return _play('failure.wav', volume: 0.8);
  }
  static Future<void> playExplosion() => _play('explosion.wav');
  static Future<void> playWinVoice() => _play('win.wav');
  static Future<void> playLoseVoice() => _play('lose.wav');
  static Future<void> playEncouragement() =>
      _play('encourage.wav', volume: 0.7);
}
