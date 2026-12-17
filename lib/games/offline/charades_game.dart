import 'package:flutter/material.dart';
import '../../screens/global_player_selection_screen.dart';
import 'dart:math';
import 'dart:async';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/offline_game_scaffold.dart';
import '../../services/raw_data_manager.dart';
import '../../services/ai_service.dart';
import '../../widgets/game_intro_widget.dart';
import '../../services/audio_service.dart';
import '../../theme/funky_theme.dart';
import '../../theme/flat_theme.dart';
import '../../services/pool_deck.dart';

class CharadesGame extends StatefulWidget {
  const CharadesGame({
    super.key,
    this.debugCategories,
    this.debugSkipIntro = false,
    this.title = 'تمثيل صامت',
    this.fixedCategories,
    this.introDescription,
  });

  /// فئات جاهزة للاختبارات بس (بتتخطى تحميل البيانات). متستخدمة في الإنتاج.
  final Map<String, List<String>>? debugCategories;

  /// اسم اللعبة زي ما يظهر في الشاشة (لعبة الأفلام بتستخدم نفس المحرّك).
  final String title;

  /// فئات جاهزة في الكود (مش من البيانات) — للعبة الأفلام.
  final Map<String, List<String>>? fixedCategories;

  /// شرح مختلف على الإنترو، لو اللعبة نسخة تانية.
  final String? introDescription;

  /// تعدّي شاشة الإنترو في الاختبارات بس.
  final bool debugSkipIntro;
  @override
  State<CharadesGame> createState() => _CharadesGameState();
}

class _CharadesGameState extends State<CharadesGame> {
  Map<String, List<String>> categoryWords = {};
  bool isLoadingData = true;
  final List<String> _aiHistory = [];

  void _generateAiContent() async {
    try {
      final content = await AIService.fetchGameContent(
        'charades',
        count: 10,
        history: _aiHistory,
      );
      if (content.isNotEmpty) {
        for (var item in content) {
          final category = item['category']?.toString() ?? '';
          if (category.isNotEmpty) {
            _aiHistory.add(category);
          }
        }
        if (_aiHistory.length > 50) {
          _aiHistory.removeRange(0, _aiHistory.length - 50);
        }
      }
      Map<String, List<String>> aiCategories = {};

      for (var item in content) {
        // Handle variations in keys for categories and words
        String cat = (item['category'] ?? item['cat'] ?? 'عام').toString();
        if (!aiCategories.containsKey(cat)) aiCategories[cat] = [];

        var itemsRaw = item['items'] ?? item['words'];
        if (itemsRaw is List) {
          aiCategories[cat]!.addAll(
            List<String>.from(itemsRaw.map((e) => e.toString())),
          );
        } else {
          String? word = (item['word'] ?? item['text'])?.toString();
          if (word != null) {
            aiCategories[cat]!.add(word);
          }
        }
      }

      if (aiCategories.isNotEmpty) {
        setState(() {
          categoryWords.addAll(aiCategories);
          _selectedCategories = aiCategories.keys.toList();
          _active = false;
          _roundOver = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تم توليد تصنيفات جديدة بالذكاء الاصطناعي! ✨'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل توليد محتوى AI: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      // Done
    }
  }

  final Map<String, List<String>> _fallbackCategoryWords = {
    '🎬 أفلام ومسلسلات': [
      'تيتانيك',
      'هاري بوتر',
      'الأسد الملك',
      'أفنجرز',
      'توباك',
      'باتمان',
      'سبايدرمان',
      'فروزن',
      'جيمس بوند',
      'ماتريكس',
      'بريكينج باد',
      'صراع العروش',
      'النمر الأسود',
      'إنترستيلار',
      'مدرسة المشاغبين',
      'إنسبشن',
      'ذا ماسك',
      'شريك',
      'كانج فو باندا',
      'لايون كينج',
      'رالف المدمر',
      'توي ستوري',
      'التنين الطيب',
      'الهوية',
      'رمضان كريم',
      'السيف والنار',
      'باب الحارة',
      'ضو القمر',
      'صح النوم',
      'الأصدقاء',
      'توم وجيري',
      'تايتانيك',
      'حرب النجوم',
      'ملك الخواتم',
      'بكار',
      'الكابتن ماجد',
      'عدنان ولينا',
      'سبونج بوب',
      'ميكي ماوس',
    ],
    '🐾 حيوانات': [
      'فيل',
      'قرد',
      'تمساح',
      'طاووس',
      'بطريق',
      'كنغر',
      'أخطبوط',
      'حصان',
      'وحيد القرن',
      'ديناصور',
      'دلفين',
      'عقاب',
      'أسد',
      'دبدوب',
      'كركدن',
      'جوريلا',
      'نمر',
      'زرافة',
      'ببغاء',
      'تمساح النيل',
      'خنزير البحر',
      'قنفذ',
      'أرنب',
      'كوالا',
      'فهد',
      'حيوان القنفذ',
      'جمل',
      'خروف',
      'بطة',
      'ضفدع',
      'نملة',
      'نحلة',
      'عنكبوت',
      'بومة',
      'خفاش',
      'قرش',
      'دجاجة',
      'سلحفاة',
      'ذئب',
      'ثعلب',
    ],
    '⚽ رياضة': [
      'كرة قدم',
      'سباحة',
      'تنس',
      'كرة سلة',
      'جمباز',
      'ملاكمة',
      'ركوب خيل',
      'غوص',
      'كاراتيه',
      'رفع أثقال',
      'جري ماراثون',
      'قفز بالزانة',
      'تنس طاولة',
      'رياضة تزلج',
      'بولينج',
      'كرة طائرة',
      'بيسبول',
      'رغبي',
      'هوكي',
      'سباق دراجات',
      'رماية',
      'مصارعة',
      'قفز بالحبل',
      'سومو',
      'تجديف',
      'قفز سباحة',
      'منافسات أولمبية',
      'ترياثلون',
      'بنتاثلون',
      'جولف',
      'فروسية',
      'تسلق',
      'ركض',
    ],
    '🎭 شخصيات مشهورة': [
      'ميسي',
      'رونالدو',
      'محمد صلاح',
      'أينشتاين',
      'نيوتن',
      'مايكل جاكسون',
      'محمد علي',
      'بيل غيتس',
      'إيلون ماسك',
      'كليوباترا',
      'نابليون',
      'أوباما',
      'شابلن',
      'جاكي شان',
      'ستيف جوبز',
      'مارك زوكربيرج',
      'شكسبير',
      'موتسارت',
      'ليوناردو دافنشي',
      'فريديا كالو',
      'أرسطو',
      'أرشميدس',
      'نيلسون مانديلا',
      'غاندي',
      'تيريزا',
      'إبراهيم الفقي',
      'أم كلثوم',
      'عبد الحليم حافظ',
      'فيروز',
      'عادل إمام',
      'أحمد حلمي',
      'عمرو دياب',
    ],
    '🏠 أشياء يومية': [
      'مكواة ملابس',
      'تلسكوب',
      'مكنسة',
      'ماكينة قهوة',
      'ميكروويف',
      'مزهرية',
      'مظلة في ريح',
      'كاميرا',
      'منظار',
      'ساعة رملية',
      'مراوح يدوية',
      'إبريق شاي',
      'مفتاح',
      'حبل غسيل',
      'لوح تزلج',
      'شمعة في الريح',
      'منبه',
      'أرجوحة',
      'حوض استحمام',
      'فرشة أسنان',
      'ورقة عمل',
      'سبورة',
      'مقلاة',
      'خلاط',
      'شواية',
      'منفاخ',
      'دلو',
      'غلاية',
      'مجفف شعر',
      'فرشاة أسنان',
      'نظارة',
      'ساعة',
      'محفظة',
      'شاحن',
      'مكواة',
      'مروحة',
      'وسادة',
      'شمسية',
      'مظلة',
    ],
    '🎭 أفعال': [
      'يرقص',
      'يبكي',
      'يغني',
      'يطير',
      'يتسلق جبل',
      'يلعب بيانو',
      'يعدو',
      'يتفاوض',
      'يصطاد السمك',
      'يرمي برمح',
      'يتصفح موبايل',
      'يجر حقيبة',
      'يلاكم',
      'يقود سيارة',
      'يطبخ',
      'يرتدي ملابس',
      'يتعثر',
      'يمشي على الحبل',
      'يخيط',
      'يلوّن',
      'يثقب الجدار',
      'يحمل طفل رضيع',
      'يصلح سيارة',
      'يتظاهر بالنوم',
      'يتظاهر بالمرض',
      'ينظف بالمكنسة',
      'يرمي الكرة',
      'يقفز',
      'يمشي عكسي',
      'بيعيط',
      'بيرقص',
      'بينام',
      'بيجري',
      'بيصطاد',
      'بيطبخ',
      'بيسوق',
      'بيغني',
      'بيصرخ',
      'بيضحك',
      'بيقع',
      'بيطير',
    ],
    '🌍 أماكن': [
      'برج إيفل',
      'أهرامات الجيزة',
      'برج بيزا',
      'تمثال الحرية',
      'سور الصين العظيم',
      'كعبة مشرفة',
      'استديو هوليوود',
      'ملعب كرة قدم',
      'مطار',
      'شاطئ بحر',
      'برج خليفة',
      'تاج محل',
      'الكولوسيوم',
      'أكروبوليس',
      'البيت الأبيض',
      'مدينة ديزني',
      'قناة السويس',
      'نهر النيل',
      'أمازون',
      'جبل إيفرست',
      'الصحراء الكبرى',
      'النهر الأصفر',
      'بحيرة فيكتوريا',
      'الحواجز المرجانية الكبرى',
      'مستشفى',
      'مدرسة',
      'مطعم',
      'ملعب',
      'سينما',
      'محطة قطار',
      'سوق',
      'مسجد',
      'بنك',
      'حديقة حيوان',
      'مكتبة',
    ],
  };

  List<String> _selectedCategories = [];
  List<String> _shuffledWords = [];
  int _wordIndex = 0;
  int _correct = 0;
  int _skip = 0;
  bool _active = false;
  bool _roundOver = false;
  int _secondsLeft = 60;
  Timer? _timer;
  final List<String> _players = [];
  int _currentPlayer = 0;
  final _playerCtrl = TextEditingController();
  bool _showIntro = true;
  bool _started = false;
  final _rand = Random();

  // Fixed match: each player acts twice, then a final winner screen.
  static const int _roundsPerPlayer = 2;
  int _roundsPlayed = 0;
  bool _matchOver = false;

  @override
  void initState() {
    super.initState();
    if (widget.debugSkipIntro) _showIntro = false;
    final debug = widget.debugCategories;
    if (debug != null && debug.isNotEmpty) {
      categoryWords = debug;
      isLoadingData = false;
      return;
    }
    _loadGameData();
  }

  Future<void> _loadGameData() async {
    final fixed = widget.fixedCategories;
    if (fixed != null && fixed.isNotEmpty) {
      if (mounted) {
        setState(() {
          categoryWords = fixed;
          isLoadingData = false;
        });
      }
      return;
    }
    final rawData = await RawDataManager.getGameData('charades_game', {});

    // Parse the data (ensure it matches the required format)
    if (rawData.containsKey('categories') && rawData['categories'] is Map) {
      Map<String, List<String>> parsedCategories = {};
      final cats = rawData['categories'] as Map;
      cats.forEach((key, value) {
        if (value is List) {
          parsedCategories[key.toString()] = List<String>.from(
            value.map((e) => e.toString()),
          );
        }
      });

      if (parsedCategories.isNotEmpty) {
        if (mounted) {
          setState(() {
            categoryWords = parsedCategories;
            isLoadingData = false;
          });
        }
        return;
      }
    }

    if (mounted) {
      setState(() {
        categoryWords = _fallbackCategoryWords;
        isLoadingData = false;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _playerCtrl.dispose();
    super.dispose();
  }

  void _startRound() {
    if (_selectedCategories.isEmpty) return;

    // Match cap reached (e.g. single player pressing "العب تاني").
    if (_players.isNotEmpty &&
        _roundsPlayed >= _players.length * _roundsPerPlayer) {
      setState(() => _matchOver = true);
      return;
    }

    final poolWords = <String>[];
    for (String cat in _selectedCategories) {
      if (categoryWords.containsKey(cat)) {
        poolWords.addAll(categoryWords[cat]!);
      }
    }
    if (poolWords.isNotEmpty) {
      // Every round draws its own order from the persistent deck, so a word
      // does not come back until the whole pool has been played.
      _shuffledWords = PoolDeck(
        key:
            'charades.words.${(_selectedCategories.toList()..sort()).join("|")}',
        size: poolWords.length,
        random: _rand,
      ).takeOrder(poolWords.length).map((i) => poolWords[i]).toList();
    }

    if (_shuffledWords.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا توجد كلمات كافية في هذه الفئات')),
      );
      return;
    }

    setState(() {
      _wordIndex = 0;
      _correct = 0;
      _skip = 0;
      _roundOver = false;
      _active = true;
      _secondsLeft = 60;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 0) {
        t.cancel();
        setState(() {
          _active = false;
          _roundOver = true;
        });
        if (_players.isNotEmpty) {
          final parts = _players[_currentPlayer].split('|');
          final prev = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
          _players[_currentPlayer] = '${parts.first}|${prev + _correct}';
        }
        AudioService.playFailure();
      } else {
        setState(() => _secondsLeft--);
        AudioService.playTick();
      }
    });
  }

  void _answer(bool correct) {
    if (!_active) return;
    setState(() {
      if (correct) {
        _correct++;
        AudioService.playSuccess();
      } else {
        _skip++;
        AudioService.playClick();
      }
      _wordIndex = (_wordIndex + 1) % _shuffledWords.length;
    });
  }

  void _nextPlayer() {
    _timer?.cancel();
    setState(() {
      _roundsPlayed++;
      if (_players.isNotEmpty &&
          _roundsPlayed >= _players.length * _roundsPerPlayer) {
        _matchOver = true;
        return;
      }
      _currentPlayer = (_currentPlayer + 1) % _players.length.clamp(1, 99);
      _roundOver = false;
      _active = false;
    });
  }

  String _playerName(String p) => p.split('|').first;
  int _playerScore(String p) {
    final parts = p.split('|');
    return parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  }

  Color _timerColor() {
    if (_secondsLeft > 30) return FlatColors.mintDark;
    if (_secondsLeft > 10) return const Color(0xFF8A5A00);
    return FlatColors.mafia;
  }

  @override
  Widget build(BuildContext context) {
    if (isLoadingData || categoryWords.isEmpty) {
      return OfflineGameScaffold(
        title: widget.title,
        backgroundColor: FunkyColors.violet,
        showAi: false,
        body: Center(child: CircularProgressIndicator(color: FlatColors.ink)),
      );
    }

    if (_showIntro) {
      return OfflineGameScaffold(
        title: widget.title,
        backgroundColor: FunkyColors.violet,
        showAi: false,
        body: GameIntroWidget(
          title: widget.title,
          icon: '🤫',
          description:
              widget.introDescription ??
              'اللعبة اللي بتبين مواهب التمثيل اللي جواك! مثّل الكلمة لفريقك من غير ما تنطق ولا حرف.. أسرع فريق يجمع نقط هو الكسبان!',
          onStart: () => setState(() => _showIntro = false),
        ),
      );
    }

    if (!_started) {
      return OfflineGameScaffold(
        title: widget.title,
        backgroundColor: FunkyColors.violet,
        showAi: false,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Text(
                  '🎭',
                  style: TextStyle(
                    fontSize: 90,
                    fontFamilyFallback: <String>['Noto Color Emoji'],
                  ),
                ).animate().scale(),
                const SizedBox(height: 12),
                Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ).animate().fadeIn(),
                const SizedBox(height: 8),
                Text(
                  widget.fixedCategories == null
                      ? 'مثّل الكلمة من غير ما تتكلم!\nفريقك يخمّن في 60 ثانية 🤫'
                      : 'مثّل اسم الفيلم من غير ما تتكلم!\nفريقك يخمّن في 60 ثانية 🎬',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 15,
                    color: FlatColors.ink.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 20),
                // Category
                Text('اختار الفئة:', style: flatCairo(color: FlatColors.ink)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: categoryWords.keys.map((cat) {
                    final selected = _selectedCategories.contains(cat);
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (selected) {
                            _selectedCategories.remove(cat);
                          } else {
                            _selectedCategories.add(cat);
                          }
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? FlatColors.tilePastels[1]
                              : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selected
                                ? FlatColors.tilePastels[1]
                                : FlatColors.border,
                            width: 2,
                          ),
                        ),
                        child: Text(
                          cat,
                          style: flatCairo(
                            color: FlatColors.ink,
                            fontWeight: selected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                const SizedBox(height: 50),
                ElevatedButton.icon(
                      onPressed: _selectedCategories.isNotEmpty
                          ? () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => GlobalPlayerSelectionScreen(
                                    gameTitle: widget.title,
                                    minPlayers: 2,
                                    onStartGame: (ctx, selectedPlayers) {
                                      Navigator.pop(ctx);
                                      setState(() {
                                        _players.clear();
                                        _players.addAll(
                                          selectedPlayers.map(
                                            (name) => '$name|0',
                                          ),
                                        );
                                        _currentPlayer = 0;
                                        _started = true;
                                        _roundsPlayed = 0;
                                        _matchOver = false;

                                        // تهيئة الكلمات وتوزيعه مرة واحدة لكل اللعبة
                                        _shuffledWords = [];
                                        for (String cat
                                            in _selectedCategories) {
                                          if (categoryWords.containsKey(cat)) {
                                            _shuffledWords.addAll(
                                              categoryWords[cat]!,
                                            );
                                          }
                                        }
                                        _shuffledWords.shuffle(_rand);
                                        _wordIndex = 0;
                                      });
                                    },
                                  ),
                                ),
                              );
                            }
                          : null,
                      icon: const Icon(Icons.people_alt, size: 28),
                      label: Text(
                        'اختار شلتك وابدأ!',
                        style: flatCairo(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      style: flatPrimaryButtonStyle(
                        FlatColors.tilePastels[1],
                        fg: FlatColors.ink,
                      ),
                    )
                    .animate(
                      target: _selectedCategories.isNotEmpty ? 1 : 0,
                      onPlay: (c) => c.repeat(reverse: true),
                    )
                    .scale(
                      begin: const Offset(1, 1),
                      end: const Offset(1.05, 1.05),
                      duration: 1.seconds,
                    ),
              ],
            ),
          ),
        ),
      );
    }

    if (_matchOver) {
      final sorted = List<String>.from(_players)
        ..sort((a, b) => _playerScore(b).compareTo(_playerScore(a)));
      final bestScore = sorted.isEmpty ? 0 : _playerScore(sorted.first);
      final topNames = sorted
          .where((p) => _playerScore(p) == bestScore)
          .map(_playerName)
          .join(' و ');
      return OfflineGameScaffold(
        title: widget.title,
        backgroundColor: FunkyColors.violet,
        showAi: false,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('🏆', style: flatCairo(fontSize: 80)),
                const SizedBox(height: 12),
                Text(
                  'خلصت الجولات!',
                  textAlign: TextAlign.center,
                  style: flatCairo(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: FlatColors.ink,
                  ),
                ),
                if (sorted.isEmpty) ...[
                  // No players: nothing to crown.
                ] else if (bestScore == 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    'تعادل! محدش جاب ولا نقطة',
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.mintDark,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  Text(
                    'الفايز: $topNames 🎉',
                    textAlign: TextAlign.center,
                    style: flatCairo(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.mintDark,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                ...sorted.map(
                  (p) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '${_playerName(p)}: ${_playerScore(p)} ✅',
                      style: flatCairo(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: FlatColors.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: () => setState(() {
                    _matchOver = false;
                    _started = false;
                    _roundsPlayed = 0;
                  }),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(
                    'العب تاني',
                    style: flatCairo(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    disabledBackgroundColor: FlatColors.ink.withValues(
                      alpha: 0.14,
                    ),
                    disabledForegroundColor: FlatColors.ink.withValues(
                      alpha: 0.45,
                    ),
                    backgroundColor: FlatColors.tilePastels[1],
                    foregroundColor: FlatColors.ink,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return OfflineGameScaffold(
      title: widget.title,
      backgroundColor: FunkyColors.violet,
      showAi: false,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // Scoreboard
              if (_players.isNotEmpty)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: _players.asMap().entries.map((e) {
                    final active = e.key == _currentPlayer;
                    return Column(
                      children: [
                        Text(
                          _playerName(e.value),
                          style: flatCairo(
                            color: active
                                ? FlatColors.ink
                                : FlatColors.ink.withValues(alpha: 0.7),
                            fontWeight: active
                                ? FontWeight.w900
                                : FontWeight.normal,
                          ),
                        ),
                        Text(
                          '${_playerScore(e.value)} ✅',
                          style: flatCairo(
                            color: FlatColors.ink.withValues(alpha: 0.7),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              const SizedBox(height: 12),

              if (!_active && !_roundOver) ...[
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_players.isNotEmpty)
                        Text(
                          'دور: ${_playerName(_players[_currentPlayer])}',
                          style: flatCairo(
                            fontSize: 22,
                            color: FlatColors.ink,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      if (_players.isNotEmpty)
                        Text(
                          'الجولة ${_roundsPlayed + 1} من ${_players.length * _roundsPerPlayer}',
                          style: flatCairo(
                            fontSize: 14,
                            color: FlatColors.ink.withValues(alpha: 0.6),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              'الفئات: ${_selectedCategories.join(', ')}',
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: flatCairo(
                                fontSize: 13,
                                color: FlatColors.ink,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'الممثل يرى الكلمة — الفريق يخمّن!\nعندك 60 ثانية 🤫',
                        textAlign: TextAlign.center,
                        style: flatCairo(
                          color: FlatColors.ink.withValues(alpha: 0.75),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 40),
                      ElevatedButton.icon(
                        onPressed: _selectedCategories.isNotEmpty
                            ? _startRound
                            : null,
                        icon: const Icon(Icons.play_arrow, size: 30),
                        label: Text(
                          'ابدأ الجولة!',
                          style: flatCairo(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          disabledBackgroundColor: FlatColors.ink.withValues(
                            alpha: 0.14,
                          ),
                          disabledForegroundColor: FlatColors.ink.withValues(
                            alpha: 0.45,
                          ),
                          elevation: 0,
                          backgroundColor: FlatColors.tilePastels[1],
                          foregroundColor: FlatColors.ink,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 50,
                            vertical: 16,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_active) ...[
                // Timer
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _timerColor().withAlpha(30),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _timerColor(), width: 2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.timer, color: _timerColor()),
                      const SizedBox(width: 8),
                      Text(
                        '$_secondsLeft ثانية',
                        style: flatCairo(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: _timerColor(),
                        ),
                      ),
                    ],
                  ),
                ).animate().scale(),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Chip(
                      label: Text(
                        '✅ $_correct',
                        style: flatCairo(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      backgroundColor: FlatColors.mintDark,
                    ),
                    const SizedBox(width: 10),
                    Chip(
                      label: Text(
                        '⏭️ $_skip',
                        style: flatCairo(color: FlatColors.ink),
                      ),
                      backgroundColor: FlatColors.tilePastels[4],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: Center(
                    child:
                        Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(32),
                              decoration: BoxDecoration(
                                color: FlatColors.tileWhite,
                                borderRadius: BorderRadius.circular(28),
                              ),
                              child: Text(
                                _shuffledWords.isNotEmpty
                                    ? _shuffledWords[_wordIndex %
                                          _shuffledWords.length]
                                    : '',
                                style: flatCairo(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w900,
                                  color: FlatColors.ink,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            )
                            .animate(key: ValueKey(_wordIndex))
                            .scale(duration: 200.ms)
                            .fadeIn(),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _answer(false),
                        child: Container(
                          height: 65,
                          decoration: BoxDecoration(
                            color: FlatColors.tilePastels[4],
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Center(
                            child: Text(
                              '⏭️ تجاوز',
                              style: flatCairo(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: FlatColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _answer(true),
                        child: Container(
                          height: 65,
                          decoration: BoxDecoration(
                            color: FlatColors.mintDark,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Center(
                            child: Text(
                              '✅ خمّنها!',
                              style: flatCairo(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              if (_roundOver) ...[
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '⏰ انتهى الوقت!',
                        style: flatCairo(
                          fontSize: 28,
                          color: FlatColors.ink,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: FlatDecor.card(radius: 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Column(
                              children: [
                                Text('✅', style: const TextStyle(fontSize: 36)),
                                Text(
                                  '$_correct',
                                  style: flatCairo(
                                    fontSize: 40,
                                    fontWeight: FontWeight.w900,
                                    color: FlatColors.mintDark,
                                  ),
                                ),
                                Text(
                                  'خمّن صح',
                                  style: flatCairo(
                                    color: FlatColors.ink.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              children: [
                                Text(
                                  '⏭️',
                                  style: const TextStyle(fontSize: 36),
                                ),
                                Text(
                                  '$_skip',
                                  style: flatCairo(
                                    fontSize: 40,
                                    fontWeight: FontWeight.w900,
                                    color: FlatColors.day,
                                  ),
                                ),
                                Text(
                                  'تجاوز',
                                  style: flatCairo(
                                    color: FlatColors.ink.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (_players.length > 1)
                        ElevatedButton.icon(
                          onPressed: _nextPlayer,
                          icon: const Icon(Icons.arrow_forward),
                          label: Text(
                            'دور ${_playerName(_players[(_currentPlayer + 1) % _players.length])}',
                            style: flatCairo(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            disabledBackgroundColor: FlatColors.ink.withValues(
                              alpha: 0.14,
                            ),
                            disabledForegroundColor: FlatColors.ink.withValues(
                              alpha: 0.45,
                            ),
                            elevation: 0,
                            backgroundColor: FlatColors.tilePastels[1],
                            foregroundColor: FlatColors.ink,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 30,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        )
                      else
                        ElevatedButton.icon(
                          onPressed: _startRound,
                          icon: const Icon(Icons.play_arrow),
                          label: Text(
                            'العب تاني',
                            style: flatCairo(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            disabledBackgroundColor: FlatColors.ink.withValues(
                              alpha: 0.14,
                            ),
                            disabledForegroundColor: FlatColors.ink.withValues(
                              alpha: 0.45,
                            ),
                            elevation: 0,
                            backgroundColor: FlatColors.tilePastels[1],
                            foregroundColor: FlatColors.ink,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 30,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
