import 'dart:math';

/// ترتيب الأرقام: شبكة أرقام مخلوطة، بتدوس عليها بالترتيب من ١ لآخر رقم.
/// الغلطة بتتحسب، والوقت هو اللي بيحدد نتيجتك.
class NumberOrderRun {
  NumberOrderRun({this.size = 16, Random? random})
    : _random = random ?? Random() {
    tiles = List<int>.generate(size, (i) => i + 1)..shuffle(_random);
  }

  final int size;
  final Random _random;

  late final List<int> tiles;
  final Set<int> done = <int>{};
  int next = 1;
  int mistakes = 0;
  bool _startedAtFirstTap = false;
  final Stopwatch _watch = Stopwatch();

  bool get isDone => done.length == size;
  Duration get elapsed => _watch.elapsed;

  /// بيسجل دوسة على رقم ويرجّع true لو كانت صح. أول دوسة بتبدأ الوقت.
  bool tap(int value) {
    if (isDone) return false;
    if (!_startedAtFirstTap) {
      _startedAtFirstTap = true;
      _watch.start();
    }
    if (value == next) {
      done.add(value);
      next += 1;
      if (isDone) _watch.stop();
      return true;
    }
    mistakes += 1;
    return false;
  }

  /// ثواني بجزء عشري، للعرض.
  String get elapsedLabel {
    final ms = elapsed.inMilliseconds;
    final seconds = (ms / 1000).toStringAsFixed(1);
    return '$seconds ث';
  }

  /// نتيجة من ١٠٠: الوقت المثالي (نص ثانية لكل رقم) والغلطات بتحسب.
  int get score {
    if (!isDone) return 0;
    final ideal = size * 0.5;
    final actual = elapsed.inMilliseconds / 1000;
    final over = actual > ideal ? ((actual - ideal) * 4).round() : 0;
    var value = 100 - over - mistakes * 5;
    if (value < 10) value = 10;
    if (value > 100) value = 100;
    return value;
  }

  void reset() {
    tiles.shuffle(_random);
    done.clear();
    next = 1;
    mistakes = 0;
    _startedAtFirstTap = false;
    _watch
      ..stop()
      ..reset();
  }
}
