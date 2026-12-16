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
  static const String _laugh = 'audio/pet_laugh.wav';
  static const String _sad = 'audio/pet_sad.wav';
  static const String _chirp = 'audio/pet_chirp.wav';
  static const String _dry = 'audio/pet_dry.wav';
  static const String _gulp = 'audio/pet_gulp.wav';

  // المشغّلات بتتبني أول صوت بس. بناؤها في تحميل الكلاس بيفتح ستريمات على
  // قنوات المنصّة، وده بيكسر الاختبارات وبيتفتح من غير لازمة.
  static AudioPlayer? _oneShotOrNull;
  static AudioPlayer? _loopOrNull;
  static AudioPlayer get _oneShot =>
      _oneShotOrNull ??= (AudioPlayer()..setReleaseMode(ReleaseMode.stop));
  static AudioPlayer get _loop =>
      _loopOrNull ??= (AudioPlayer()..setReleaseMode(ReleaseMode.loop));

  static bool _muted = false;

  /// للتستات: بيمنع لمس المشغّل خالص (مفيش بلوجن في بيئة التست).
  static bool mutedForTests = false;

  /// كتم عام، عشان اللاعب يقفل الصوت من الإعدادات.
  static set muted(bool v) {
    _muted = v;
    if (v) {
      // المشغّل ممكن يكون لسه ما اتعملش؛ لو الصوت مش متاح ده مش خطأ.
      _loopOrNull?.stop().catchError((_) {});
    }
  }

  static bool get muted => _muted;

  static Future<void> _play(String asset, {double volume = 1.0}) async {
    if (_muted || mutedForTests) return;
    try {
      await _oneShot.stop();
      await _oneShot.setVolume(volume);
      await _oneShot.play(AssetSource(asset));
    } catch (_) {
      // الصوت مالوش لازمة يوقف اللعبة لو المشغّل مش متاح.
    }
  }

  /// ضحكة فرفوش: أربع نغمات صاعدة قصيرة، بتتنده مع الردّ المرسوم.
  static Future<void> laugh() => _play(_laugh, volume: 0.85);

  /// زعل: نغمة هابطة بطيئة.
  static Future<void> sad() => _play(_sad, volume: 0.8);

  /// تشيب قصير للّمس الخفيف (راس/بطن).
  static Future<void> chirp() => _play(_chirp, volume: 0.72);

  /// هوا التنشيف.
  static Future<void> dryWhoosh() => _play(_dry, volume: 0.72);

  /// بلع لما يشرب.
  static Future<void> gulp() => _play(_gulp, volume: 0.8);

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
