import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// صوت اللاعب: بيسجل من المايك وبيرجع يشغّله بصوت أعلى (نفس فكرة Talking Tom).
///
/// التسجيل بـ record، والتشغيل بـ just_audio لأنه بيعرف يرفع الـ pitch من غير
/// ما يغيّر مدة التسجيل (Sonic على أندرويد)، عكس تسريع التشغيل اللي بيقصّر
/// المدة كمان.
class PetVoiceService {
  // بلجنات الصوت بتتبني أول استخدام بس: بنائها في تحميل الكلاس بيفتح
  // ستريمات على قنوات المنصّة، وده بيوقع في الاختبارات وبيبطّي أول فتح
  // لبيت الحيوان من غير داعي.
  static AudioRecorder? _recorderOrNull;
  static AudioPlayer? _playerOrNull;
  static AudioRecorder get _recorder => _recorderOrNull ??= AudioRecorder();
  static AudioPlayer get _player => _playerOrNull ??= AudioPlayer();
  static String? _path;

  /// في الاختبارات مفيش بلجنات صوت مركّبة، فإغلاق المشغّل بيرمي استثناء
  /// مالوش علاقة بالتطبيق. نفس نمط AudioService.mutedForTests.
  static bool mutedForTests = false;
  static bool _pitched = false;

  // ---- الاستماع المستمر ----
  /// فوق العتبة دي يعني فيه صوت. -32 dBFS تقريباً حد الكلام العادي.
  static const double voiceDb = -32;
  /// سكوت بعد كلام = خلص.
  static const int silenceMs = 700;
  /// أقصى مدة تسجيل، عشان مايفضلش بيسجل للأبد.
  static const int maxMs = 8000;
  static const int _stepMs = 80;

  static StreamSubscription<Amplitude>? _amp;
  static bool _listening = false;
  static bool get listening => _listening;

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

  /// استماع مستمر: بيسجل لوحده أول ما يسمع صوت، وبيقفل لوحده بعد سكوت،
  /// وبيرجّع المسار لصاحب الشاشة عشان يشغّله.
  static Future<bool> startAutoListen({
    void Function()? onSpeechStart,
    Future<void> Function(String? path)? onRecorded,
  }) async {
    if (_listening) return true;
    if (!await _recorder.hasPermission()) return false;
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/pet_auto_${DateTime.now().millisecondsSinceEpoch}.m4a';
    try {
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          autoGain: true,
          echoCancel: true,
          noiseSuppress: true,
        ),
        path: path,
      );
    } catch (_) {
      return false;
    }
    _path = path;
    _listening = true;
    var heard = false;
    var announced = false;
    var silentMs = 0;
    var totalMs = 0;
    _amp = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: _stepMs))
        .listen((a) async {
      if (!_listening) return;
      totalMs += _stepMs;
      if (a.current > voiceDb) {
        heard = true;
        silentMs = 0;
        if (!announced) {
          announced = true;
          onSpeechStart?.call();
        }
      } else if (heard) {
        silentMs += _stepMs;
      }
      final done = (heard && silentMs >= silenceMs) || totalMs >= maxMs;
      if (done) {
        final saved = await _finishAuto();
        await onRecorded?.call(heard ? saved : null);
      }
    });
    return true;
  }

  /// بيوقف الاستماع من غير تشغيل (اللاعب دخل غرفة تانية أو قاطع).
  static Future<void> stopAutoListen() async {
    await _finishAuto();
  }

  static Future<String?> _finishAuto() async {
    if (!_listening) return null;
    _listening = false;
    await _amp?.cancel();
    _amp = null;
    try {
      final path = await _recorder.stop();
      if (path != null) _path = path;
    } catch (_) {
      // لو الإيقاف فشل، آخر مسار محفوظ هو اللي بيتشغّل.
    }
    return _path;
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
    if (mutedForTests) return;
    await stopAutoListen();
    await stopPlayback();
    await _recorderOrNull?.dispose();
    await _playerOrNull?.dispose();
    _recorderOrNull = null;
    _playerOrNull = null;
  }
}
