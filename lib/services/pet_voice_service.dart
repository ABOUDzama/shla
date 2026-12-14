import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// صوت اللاعب: بيسجل من المايك وبيرجع يشغّله بصوت أعلى (نفس فكرة Talking Tom).
///
/// التسجيل بـ record، والتشغيل بـ just_audio لأنه بيعرف يرفع الـ pitch من غير
/// ما يغيّر مدة التسجيل (Sonic على أندرويد)، عكس تسريع التشغيل اللي بيقصّر
/// المدة كمان.
class PetVoiceService {
  static final AudioRecorder _recorder = AudioRecorder();
  static final AudioPlayer _player = AudioPlayer();
  static String? _path;
  static bool _pitched = false;

  /// إذن المايك بيتطلب أول مرة بس، ولما اللاعب يدوس بنفسه.
  static Future<bool> requestPermission() => _recorder.hasPermission();

  static Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/pet_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );
    _path = path;
    return true;
  }

  /// بيوقف التسجيل ويرجّع مساره لو التسجيل فيه صوت.
  static Future<String?> stop() async {
    final path = await _recorder.stop();
    if (path != null) _path = path;
    return _path;
  }

  /// بيشغّل آخر تسجيل بصوت أعلى. [semitones] موجب = صوت أعلى.
  /// بيرجّع مدة التسجيل عشان الشاشة تعرف تفضل بتفتح بقّه لحد ما يخلص.
  static Future<Duration?> playBack({double semitones = 5}) async {
    final path = _path;
    if (path == null) return null;
    final pitch = _pitchFor(semitones);
    try {
      await _player.stop();
      await _player.setFilePath(path);
      await _player.setPitch(pitch);
      await _player.setSpeed(1.0);
    } catch (_) {
      return null;
    }
    _pitched = true;
    await _player.play();
    return _player.duration;
  }

  static Future<void> stopPlayback() async {
    if (_pitched) {
      _pitched = false;
      await _player.stop();
      try {
        await _player.setPitch(1.0);
      } catch (_) {
        // مش كل منصة بتدعم تغيير الـ pitch؛ الصوت بيرجع طبيعي لوحده.
      }
    }
  }

  /// سيمي-تون لمعامل سرعة الطول الموجي: ١٢ سيمي-تون = ضعف التردد.
  static double _pitchFor(double semitones) {
    final p = 1.0 * _pow2(semitones / 12.0);
    return p.clamp(0.5, 2.0);
  }

  static double _pow2(double x) {
    // 2^x من غير dart:math عشان الملف يفضل صغير.
    var r = 1.0;
    var n = x;
    while (n >= 1) {
      r *= 2;
      n -= 1;
    }
    while (n <= -1) {
      r /= 2;
      n += 1;
    }
    // تايلور كفاية للجزء الكسري في المدى ده.
    final ln2 = 0.6931471805599453 * n;
    return r * (1 + ln2 + ln2 * ln2 / 2 + ln2 * ln2 * ln2 / 6);
  }

  static Future<void> dispose() async {
    await stopPlayback();
    await _recorder.dispose();
    await _player.dispose();
  }
}
