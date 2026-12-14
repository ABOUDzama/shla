import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

/// مؤثرات صوت البيت. كلها نغمات مولّدة بـ ffmpeg في `assets/audio`، مفيش
/// كلام ولا أصوات بشرية.
///
/// اللوب (مية/تنفّس) ليه مشغّل خاص بيه بيتفتح ويتقفل، والمؤثرات القصيرة
/// بتتستخدم على مشغّل واحد بيتقطع لو اتنده تاني بسرعة.
class PetSfx {
  static const String _chew = 'audio/chew.wav';
  static const String _water = 'audio/water.wav';
  static const String _spray = 'audio/spray.wav';
  static const String _breath = 'audio/breath.wav';
  static const String _steps = 'audio/steps.wav';

  static final AudioPlayer _oneShot = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
  static final AudioPlayer _loop = AudioPlayer()..setReleaseMode(ReleaseMode.loop);

  static bool _muted = false;

  /// كتم عام، عشان اللاعب يقفل الصوت من الإعدادات.
  static set muted(bool v) {
    _muted = v;
    if (v) {
      _loop.stop();
    }
  }

  static bool get muted => _muted;

  static Future<void> _play(String asset, {double volume = 1.0}) async {
    if (_muted) return;
    try {
      await _oneShot.stop();
      await _oneShot.setVolume(volume);
      await _oneShot.play(AssetSource(asset));
    } catch (_) {
      // الصوت مالوش لازمة يوقف اللعبة لو المشغّل مش متاح.
    }
  }

  /// صوت مضغ: بيتنده مع كل لقمة.
  static Future<void> chew() => _play(_chew, volume: 0.9);

  /// خطوات: اتنين دبدوب قصيرين.
  static Future<void> steps() => _play(_steps, volume: 0.6);

  /// مية بتنزل (لوب لحد ما الدش يقف).
  static Future<void> waterStart() async {
    if (_muted) return;
    try {
      await _loop.setVolume(0.7);
      await _loop.play(AssetSource(_water));
    } catch (_) {}
  }

  static Future<void> waterStop() async {
    try {
      await _loop.stop();
    } catch (_) {}
  }

  /// رشاش المية (نفس اللوب بس أعلى وأقصر، بيتنده مع الصابون).
  static Future<void> spray() async {
    if (_muted) return;
    try {
      await _loop.setVolume(0.55);
      await _loop.play(AssetSource(_spray));
    } catch (_) {}
  }

  /// تنفّس وهو نايم: لوب هادي.
  static Future<void> breathStart() async {
    if (_muted) return;
    try {
      await _loop.setVolume(0.5);
      await _loop.play(AssetSource(_breath));
    } catch (_) {}
  }

  static Future<void> breathStop() => waterStop();

  static Future<void> dispose() async {
    await _oneShot.dispose();
    await _loop.dispose();
  }
}
