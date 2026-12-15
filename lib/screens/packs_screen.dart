import 'package:flutter/material.dart';
import '../theme/design_system.dart';

import '../data/arabic_count.dart';
import '../data/pack_model.dart';
import '../data/pack_registry.dart';
import 'package:image_picker/image_picker.dart';

import '../data/image_packs.dart';
import 'image_tag_dialog.dart';
import 'pack_howto_screen.dart';
import '../data/user_packs.dart';
import '../data/premium_packs.dart';
import '../services/game_registry.dart';
import '../services/pack_progress_service.dart';
import '../services/unlock_service.dart';
import '../services/pack_opener.dart';
import '../services/settings_service.dart';
import '../theme/flat_theme.dart';
import '../theme/funky_theme.dart';
import '../widgets/theme_fx.dart';
import 'arcade_section_screen.dart';
import 'store_screen.dart';

/// صفحة الباكات: كل محتوى التطبيق مجمّع باللعبة، بفلتر صعوبة وبحث.
class PacksScreen extends StatefulWidget {
  /// لو جاي من كارت لعبة، بيعرض باكات اللعبة دي بس.
  final String? initialGameTitle;

  const PacksScreen({super.key, this.initialGameTitle});

  @override
  State<PacksScreen> createState() => _PacksScreenState();
}

class _PacksScreenState extends State<PacksScreen> {
  Map<String, List<ContentPack>> _byGame = contentPacksByGame();

  /// null = شبكة كروت الألعاب. معرّف لعبة = جوه باكات اللعبة دي بس.
  String? _gameId;
  final TextEditingController _search = TextEditingController();
  String _level = 'الكل';
  String? _lastPackId;

  @override
  void initState() {
    super.initState();
    _lastPackId = SettingsService.getLastPackId();
    PackProgressService.init().then((_) {
      if (mounted) setState(() {});
    });
    _search.addListener(() => setState(() {}));
    final only = widget.initialGameTitle;
    if (only != null) {
      _byGame = {
        for (final e in _byGame.entries)
          if (e.value.any((p) => p.gameTitle == only)) e.key: e.value,
      };
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(ContentPack p) {
    if (_level != 'الكل' && p.level != _level) return false;
    final q = _search.text.trim();
    if (q.isEmpty) return true;
    return p.name.contains(q) || p.gameTitle.contains(q);
  }

  Future<void> _openPack(ContentPack pack) async {
    setState(() => _lastPackId = pack.id);
    await PackProgressService.markOpened(pack.id);
    if (mounted) setState(() {});
    await openContentPack(context, pack);
  }

  @override
  Widget build(BuildContext context) {
    final groups = <MapEntry<String, List<ContentPack>>>[];
    var total = 0;
    for (final e in _byGame.entries) {
      final visible = e.value.where(_matches).toList();
      if (visible.isEmpty) continue;
      groups.add(MapEntry(e.key, visible));
      total += visible.length;
    }

    // اللعبة اللي اتفتحت (لو فيه): الباكات بتاعتها بس.
    MapEntry<String, List<ContentPack>>? open;
    if (_gameId != null) {
      for (final g in groups) {
        if (g.key == _gameId) open = g;
      }
    }
    final inside = open != null;

    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            _header(
              inside ? open.value.length : total,
              title: inside ? open.value.first.gameTitle : null,
              onBack: inside ? () => setState(() => _gameId = null) : null,
            ),
            if (inside) _filters(),
            const SizedBox(height: 6),
            Expanded(
              child: !inside ? _gamesGrid(groups) : _packsOf(open),
            ),
          ],
        ),
      ),
    );
  }

  /// شبكة كروت الألعاب: غلاف اللعبة، اسمها، عدد باكاتها، وشريط تقدّمها.
  /// الباكات نفسها مابتظهرش هنا: تدوس على اللعبة تفتح باكاتها لوحدها.
  Widget _gamesGrid(List<MapEntry<String, List<ContentPack>>> groups) {
    if (groups.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: Ds.emptyState(
            title: 'مفيش باك بالاسم ده',
            body: 'جرّب كلمة تانية، أو شيل الفلتر وشوف كل الباكات.',
            birdSize: 96,
          ),
        ),
      );
    }
    // كروت عريضة تحت بعض: الغلاف بانر بالعرض والاسم والتقدم تحته، مش مربعات.
    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemCount: groups.length,
      itemBuilder: (context, i) {
        final g = groups[i];
        final opened = PackProgressService.openedIn(g.value.map((p) => p.id));
        return _GameCard(
          title: g.value.first.gameTitle,
          icon: g.value.first.icon,
          total: g.value.length,
          opened: opened,
          onTap: () => setState(() => _gameId = g.key),
        );
      },
    );
  }

  /// باكات لعبة واحدة، ومعاها زر رجوع لكروت الألعاب (في الهيدر).
  Widget _packsOf(MapEntry<String, List<ContentPack>> g) {
    final opened = PackProgressService.openedIn(g.value.map((p) => p.id));
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
            child: _GameBanner(
              title: g.value.first.gameTitle,
              icon: g.value.first.icon,
              total: g.value.length,
              opened: opened,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.55,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) => _packCard(g.value[i]),
              childCount: g.value.length,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _header(int total, {String? title, VoidCallback? onBack}) {
    // هيدر جديد: بانر من ألوان الثيم نفسه مع حركته، مش سطر عنوان.
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 10),
      decoration: FlatDecor.card(radius: 22),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [FlatColors.heroA, FlatColors.heroB],
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(child: ThemeFxLayer(count: 16, scale: 1.5)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
            child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: onBack ?? () => Navigator.pop(context),
          ),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title ?? 'الباكات',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ds.display().copyWith(color: Colors.white),
                  ),
                ),
                if (title == null) const SizedBox(width: 6),
                if (title == null)
                Flexible(
                  child: Text(
                    arabicPacks(total),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: flatCairo(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // شرح الخطوات — جنب زرار الإضافة بالظبط.
          PressScale(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PackHowToScreen()),
            ),
            child: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.help_outline_rounded,
                  size: 17, color: Colors.white),
            ),
          ),
          const SizedBox(width: 8),
          // باك من عند المستخدم
          PressScale(
              onTap: _addPack,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: FlatColors.tileWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: FlatColors.ink.withValues(alpha: 0.12)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add, size: 16, color: FlatColors.ink),
                  const SizedBox(width: 4),
                  Text('باك من عندك', style: flatCairo(fontSize: 12, fontWeight: FontWeight.w900, color: FlatColors.ink)),
                ],
              ),
            ),
          ),
            ],
            ),
          ),
        ],
      ),
    );
  }

  /// الألعاب اللي الباك بتاعها سطور بسيطة، والمفتاح اللي العنصر بيتحفظ بيه.
  static const List<Map<String, String>> _lineGames = [
    {'id': 'just_one', 'title': 'كلمة واحدة', 'key': 'word', 'icon': '🗣️'},
    {'id': 'most_likely', 'title': 'مين فينا؟', 'key': 'question', 'icon': '👥'},
    {'id': 'psych', 'title': 'الملاحظة النفسية', 'key': 'question', 'icon': '🧠'},
    {'id': 'codenames', 'title': 'كود نيمز', 'key': 'word', 'icon': '🕵️'},
    {'id': 'five_seconds', 'title': '٥ ثواني', 'key': 'question', 'icon': '⏱️'},
    {'id': 'never_have_i', 'title': 'أنا عمري ما', 'key': 'text', 'icon': '🙊'},
    {'id': 'travel_bag', 'title': 'شنطة السفر', 'key': 'item', 'icon': '🧳'},
    {'id': 'password', 'title': 'كلمة السر', 'key': 'word', 'icon': '🔑'},
    {'id': 'bus_complete', 'title': 'أتوبيس كومبليت', 'key': 'category', 'icon': '🚌'},
  ];

  /// المؤشر: زوج على كل سطر.
  static const List<Map<String, String>> _pairGames = [
    {'id': 'wavelength', 'title': 'المؤشر', 'icon': '🎯'},
    {'id': 'would_rather', 'title': 'لو خيروك', 'icon': '🤔'},
    {'id': 'proverb', 'title': 'أكمل المثل', 'icon': '📜'},
  ];

  /// باكات صور: بنختار صور من الجهاز وبتتنسخ جوه مخزن التطبيق.
  static const List<Map<String, String>> _imageGames = [
    {'id': 'bluff', 'title': 'حقيقي ولا خدعة', 'icon': '🖼️'},
    {'id': 'ai_real', 'title': 'حقيقي ولا AI', 'icon': '🤖'},
  ];

  /// عناصر مركّبة: الأول | الباقي بفواصل.
  static const List<Map<String, String>> _fieldGames = [
    {'id': 'taboo', 'title': 'كلمات ممنوعة', 'icon': '🚫'},
    {'id': 'emoji_guess', 'title': 'إيموجي إيه؟', 'icon': '😀'},
    {'id': 'pair_quiz', 'title': 'مين يعرف مين؟', 'icon': '🫂'},
    {'id': 'ranking_challenge', 'title': 'تحدي الترتيب', 'icon': '📊'},
    {'id': 'who_am_i', 'title': 'مين أنا؟', 'icon': '🕵️'},
    {'id': 'truth_or_lie', 'title': 'صح ولا كدب', 'icon': '🤔'},
    {'id': 'reactor_quiz', 'title': 'صح ولا غلط؟', 'icon': '⚡'},
  ];

  /// تصنيف + كلمات.
  static const List<Map<String, String>> _categoryGames = [
    {'id': 'heads_up', 'title': 'خمّنها', 'icon': '🙌'},
    {'id': 'fake_artist', 'title': 'الرسام المزيف', 'icon': '🎨'},
  ];

  /// كل لعبة ليها محرر باك، بيتقرأ من الاختبار عشان أي لعبة جديدة متعديش
  /// من غير محرر من غير ما حد ياخد باله.
  static List<String> editorGameIds() => <String>[
        'quiz_game',
        for (final g in _lineGames) g['id']!,
        for (final g in _pairGames) g['id']!,
        for (final g in _imageGames) g['id']!,
        for (final g in _fieldGames) g['id']!,
        for (final g in _categoryGames) g['id']!,
      ];

  Future<void> _addPack() async {
    final name = TextEditingController();
    final body = TextEditingController();
    String gameId = 'quiz_game';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: FlatColors.tileWhite,
        title: Text('باك من عندك', style: flatCairo(fontSize: 16, fontWeight: FontWeight.w900, color: FlatColors.ink)),
        content: StatefulBuilder(
          builder: (context, setDialogState) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButton<String>(
              value: gameId,
              isExpanded: true,
              items: [
                DropdownMenuItem(value: 'quiz_game', child: Text('لعبة الأسئلة (سؤال | إجابة)', style: flatCairo(fontSize: 13, color: FlatColors.ink))),
                for (final g in _lineGames)
                  DropdownMenuItem(value: g['id'], child: Text('${g['icon']} ${g['title']} (سطر لكل عنصر)', style: flatCairo(fontSize: 13, color: FlatColors.ink))),
                for (final g in _pairGames)
                  DropdownMenuItem(value: g['id'], child: Text('${g['icon']} ${g['title']} (أ | ب)', style: flatCairo(fontSize: 13, color: FlatColors.ink))),
                for (final g in _categoryGames)
                  DropdownMenuItem(value: g['id'], child: Text('${g['icon']} ${g['title']} (تصنيف | كلمة، كلمة)', style: flatCairo(fontSize: 13, color: FlatColors.ink))),
                for (final g in _imageGames)
                  DropdownMenuItem(value: g['id'], child: Text('${g['icon']} ${g['title']} (صور من الجهاز)', style: flatCairo(fontSize: 13, color: FlatColors.ink))),
                for (final g in _fieldGames)
                  DropdownMenuItem(value: g['id'], child: Text('${g['icon']} ${g['title']} (الأول | الباقي بفواصل)', style: flatCairo(fontSize: 13, color: FlatColors.ink))),
              ],
              onChanged: (v) => setDialogState(() => gameId = v ?? 'quiz_game'),
            ),
            TextField(
              controller: name,
              style: flatCairo(fontSize: 14, color: FlatColors.ink),
              decoration: InputDecoration(
                hintText: 'اسم الباك',
                hintStyle: flatCairo(fontSize: 13, color: FlatColors.ink.withValues(alpha: 0.45)),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: body,
              maxLines: 6,
              style: flatCairo(fontSize: 14, color: FlatColors.ink),
              decoration: InputDecoration(
                hintText: gameId == 'quiz_game'
                    ? 'كل سطر: السؤال | الإجابة'
                    : _pairGames.any((g) => g['id'] == gameId)
                        ? 'كل سطر: حاجة | عكسها'
                        : gameId == 'truth_or_lie'
                        ? 'كل سطر: الجملة | صح أو غلط'
                        : _categoryGames.any((g) => g['id'] == gameId)
                            ? 'كل سطر: التصنيف | كلمة، كلمة، كلمة'
                            : _fieldGames.any((g) => g['id'] == gameId)
                                ? 'كل سطر: الأول | الباقي بفواصل'
                                : 'كل سطر عنصر واحد',
                hintStyle: flatCairo(fontSize: 13, color: FlatColors.ink.withValues(alpha: 0.45)),
              ),
            ),
          ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('إلغاء', style: flatCairo(fontSize: 13, color: FlatColors.ink.withValues(alpha: 0.6))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('احفظ', style: flatCairo(fontSize: 13, fontWeight: FontWeight.w900, color: FlatColors.ink)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      if (gameId == 'quiz_game') {
        await UserPacks.addQuizPack(name: name.text, rawLines: body.text);
      } else if (_pairGames.any((g) => g['id'] == gameId)) {
        await UserPacks.addPairPack(name: name.text, rawLines: body.text);
      } else if (_imageGames.any((g) => g['id'] == gameId)) {
        final g = _imageGames.firstWhere((e) => e['id'] == gameId);
        final picked = await ImagePicker().pickMultiImage();
        if (picked.isEmpty) return;
        if (!mounted) return;
        // لكل صورة تصنيفها: حقيقية ولا مولّدة، بدل ما نعتبر صوره كلها حقيقية.
        final tagged = await showDialog<List<PickedImage>>(
          context: context,
          builder: (context) =>
              ImageTagDialog(paths: picked.map((f) => f.path).toList()),
        );
        if (tagged == null || tagged.isEmpty) return;
        await ImagePacks.addImagePack(
          gameId: g['id']!,
          gameTitle: g['title']!,
          name: name.text,
          images: tagged,
          icon: g['icon']!,
        );
      } else if (_fieldGames.any((g) => g['id'] == gameId)) {
        final g = _fieldGames.firstWhere((e) => e['id'] == gameId);
        await UserPacks.addFieldsPack(
          gameId: g['id']!,
          gameTitle: g['title']!,
          name: name.text,
          rawLines: body.text,
          icon: g['icon']!,
        );
      } else if (_categoryGames.any((g) => g['id'] == gameId)) {
        final g = _categoryGames.firstWhere((e) => e['id'] == gameId);
        await UserPacks.addCategoryPack(
          gameId: g['id']!,
          gameTitle: g['title']!,
          name: name.text,
          rawLines: body.text,
          icon: g['icon']!,
        );
      } else {
        final g = _lineGames.firstWhere((e) => e['id'] == gameId);
        await UserPacks.addLinePack(
          gameId: g['id']!,
          gameTitle: g['title']!,
          itemKey: g['key']!,
          name: name.text,
          rawLines: body.text,
          icon: g['icon']!,
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اكتب سؤال وإجابة على الأقل، بالشكل: سؤال | إجابة')),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _byGame = contentPacksByGame());
  }

  Widget _filters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
      child: Column(
        children: [
          Row(
            children: [
              for (final l in ['الكل', 'سهل', 'صعب'])
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: PressScale(
                      onTap: () => setState(() => _level = l),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 7,
                      ),
                      // الشيب بيتبع الثيم: المختار بلون الثيم، وغيره سطح بحد.
                      decoration: _level == l
                          ? BoxDecoration(
                              color: FlatColors.accent,
                              borderRadius: const BorderRadius.all(
                                Radius.circular(20),
                              ),
                              border: Border.all(
                                color: FlatColors.ink.withValues(alpha: 0.35),
                                width: 2,
                              ),
                            )
                          : FlatDecor.card(radius: 20),
                      child: Text(
                        l,
                        style: flatCairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: _level == l
                              ? FlatDecor.onFill(FlatColors.accent)
                              : FlatColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: FlatDecor.card(radius: 14),
            child: Row(
              children: [
                Icon(Icons.search, size: 18, color: FlatColors.ink),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _search,
                    style: flatCairo(fontSize: 13, color: FlatColors.ink),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: 'دوّر على باك',
                      hintStyle: flatCairo(
                        fontSize: 13,
                        color: FlatColors.ink.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
                if (_search.text.isNotEmpty)
                  PressScale(
                      onTap: () => setState(_search.clear),
                    child: Icon(
                      Icons.close,
                      size: 16,
                      color: FlatColors.ink,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Color levelColor(String level) {
    switch (level) {
      case 'سهل':
        return const Color(0xFF2E9E5B);
      case 'صعب':
        return const Color(0xFFD1495B);
      default:
        return const Color(0xFF6B5B95);
    }
  }

  /// سطر معاينة: أول ٣ عناصر في الباك، عشان الكارت يقول فيه إيه مش اسمه بس.
  /// القص على آخر كلمة كاملة وبعده نقطة: «…» في نص الجملة كانت بتقطع الكلام.
  String _previewOf(ContentPack p, {int maxChars = 46}) {
    final out = <String>[];
    for (final it in p.items) {
      for (final v in it.values) {
        if (v is String && v.trim().isNotEmpty && !v.startsWith('http')) {
          out.add(v.trim());
          break;
        }
      }
      if (out.length >= 3) break;
    }
    var text = _arDigits(out.join(' · '));
    if (text.length > maxChars) {
      var cut = text.substring(0, maxChars);
      final sp = cut.lastIndexOf(' ');
      if (sp > maxChars ~/ 2) cut = cut.substring(0, sp);
      // فاصل «·» في الآخر بيبان غلط قبل النقطة، فبيتشال.
      text = '${cut.trimRight().replaceAll(RegExp(r'[·،,\s]+$'), '')}.';
    }
    return text;
  }

  /// أرقام لاتينية جوه نص عربي بتقلب اتجاه السطر، فبتتحوّل عربي هنا.
  static String _arDigits(String t) {
    const map = <String, String>{
      '0': '٠', '1': '١', '2': '٢', '3': '٣', '4': '٤',
      '5': '٥', '6': '٦', '7': '٧', '8': '٨', '9': '٩',
    };
    return t.split('').map((c) => map[c] ?? c).join();
  }

  Widget _packCard(ContentPack pack) {
    final isLast = pack.id == _lastPackId;
    final color = levelColor(pack.level);
    final locked = isPremiumPack(pack.id) && !UnlockService.unlocked.value;
    return PressScale(
        onTap: () => _openPack(pack),
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
        // كارت الباك بشكل الثيم (حواف/حدود/ظل)، والمقفول بيبهت لونه بس.
        decoration: locked
            ? FlatDecor.card(radius: 16).copyWith(
                color: Color.alphaBlend(
                  FlatColors.ink.withValues(alpha: 0.06),
                  FlatColors.tileWhite,
                ),
              )
            : FlatDecor.card(radius: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Opacity(
                  opacity: locked ? 0.45 : 1,
                  child: Text(
                    pack.icon,
                    style: const TextStyle(
                      fontSize: 16,
                      fontFamilyFallback: FunkyText.emojiFallback,
                    ),
                  ),
                ),
                const Spacer(),
                if (locked)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: FlatColors.ink.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_rounded,
                            size: 10, color: FlatColors.ink),
                        const SizedBox(width: 3),
                        Text(
                          'كاملة',
                          style: flatCairo(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: FlatColors.ink,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    pack.level,
                    style: flatCairo(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              pack.name,
              style: flatCairo(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: FlatColors.ink.withValues(alpha: locked ? 0.5 : 1),
                height: 1.25,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            // معاينة من عناصر الباك نفسها: الكارت مايبقاش فراغ.
            Text(
              _previewOf(pack),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: flatCairo(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: FlatColors.ink.withValues(alpha: locked ? 0.32 : 0.55),
              ),
            ),
            const Spacer(),
            Row(
              children: <Widget>[
                Text(
                  arabicItems(pack.count),
                  style: flatCairo(
                    fontSize: 10,
                    color: FlatColors.ink.withValues(alpha: 0.6),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const Spacer(),
                // علامة إن اللاعب فتح الباك قبل كده.
                if (PackProgressService.isOpened(pack.id))
                  Icon(Icons.check_circle_rounded,
                      size: 13, color: FlatColors.mintDark),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// بانر اللعبة أعلى باكاتها: غلافها، اسمها، عدد الباكات، وشريط تقدّم.
/// الغلاف هو نفسه غلاف كارت اللعبة في الأركيد، فاللاعب يعرف اللعبة من صورتها
/// قبل ما يقرا اسمها.
/// غلاف اللعبة: مطابقة مباشرة، وبعدها مطابقة بتجاهل المسافات لأن أسماء
/// الألعاب في السجل والباكات مش مكتوبة بنفس المسافات.
String? _coverFor(String title) {
  final direct = ArcadeSectionScreen.covers[title];
  if (direct != null) return direct;
  final norm = title.replaceAll(' ', '');
  for (final e in ArcadeSectionScreen.covers.entries) {
    if (e.key.replaceAll(' ', '') == norm) return e.value;
  }
  return null;
}

class _GameBanner extends StatelessWidget {
  const _GameBanner({
    required this.title,
    required this.icon,
    required this.total,
    required this.opened,
  });

  final String title;
  final String icon;
  final int total;
  final int opened;

  @override
  Widget build(BuildContext context) {
    final cover = _coverFor(title);
    final pct = total == 0 ? 0 : (opened / total * 100).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 138,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (cover != null)
              Image.asset(
                cover,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, _, _) => _placeholder(),
              )
            else
              _placeholder(),
            // تعتيم من تحت لفوق عشان النص يتقري على أي غلاف.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    FlatColors.ink.withValues(alpha: 0.10),
                    FlatColors.ink.withValues(alpha: 0.55),
                    FlatColors.ink.withValues(alpha: 0.92),
                  ],
                  stops: const <double>[0.0, 0.42, 1],
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 11,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Ds.display().copyWith(
                            color: Colors.white,
                            fontSize: 17,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          arabicPacks(total),
                          style: flatCairo(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: <Widget>[
                      Text(
                        '${arabicDigits(opened)} من ${arabicDigits(total)} مفتوح',
                        style: flatCairo(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${arabicDigits(pct)}٪',
                        style: flatCairo(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0 : opened / total,
                      minHeight: 6,
                      backgroundColor: Colors.white.withValues(alpha: 0.22),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        FlatColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// لعبة مالهاش غلاف مرسوم لسه: تدرّج الثيم وأيقونة الباك، مش مربع فاضي.
  Widget _placeholder() => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              FlatColors.accent.withValues(alpha: 0.95),
              FlatColors.ink.withValues(alpha: 0.9),
            ],
          ),
        ),
        child: Center(
          child: Text(
            icon,
            style: const TextStyle(
              fontSize: 44,
              fontFamilyFallback: FunkyText.emojiFallback,
            ),
          ),
        ),
      );
}

/// IDs لكل لعبة ليها محرر باك. الاختبار بيقارنها بلعبات الباكات عشان أي لعبة
/// جديدة متعديش من غير محرر.
List<String> packEditorGameIds() => _PacksScreenState.editorGameIds();

/// كارت لعبة في شبكة الباكات: غلاف اللعبة، اسمها، عدد باكاتها، وتقدّمها.
/// الكارت هو الباب الوحيد للباكات: مفيش باكات بتتعرض قبل ما تفتح لعبة.
class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.title,
    required this.icon,
    required this.total,
    required this.opened,
    required this.onTap,
  });

  final String title;
  final String icon;
  final int total;
  final int opened;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cover = _coverFor(title);
    final pct = total == 0 ? 0 : (opened / total * 100).round();
    return PressScale(
      onTap: onTap,
      child: Container(
        decoration: FlatDecor.card(radius: 18),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 16 / 7,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (cover != null)
                    Image.asset(
                      cover,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, _, _) => _ph(),
                    )
                  else
                    _ph(),
                  // شارة عدد الباكات فوق الغلاف.
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: FlatColors.ink.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        arabicPacks(total),
                        style: flatCairo(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: flatCairo(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                            value: total == 0 ? 0 : opened / total,
                            minHeight: 6,
                            backgroundColor:
                                FlatColors.ink.withValues(alpha: 0.10),
                            valueColor: AlwaysStoppedAnimation<Color>(
                                FlatColors.accent),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${arabicDigits(opened)} من ${arabicDigits(total)} مفتوح',
                        maxLines: 1,
                        style: flatCairo(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: FlatColors.ink.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ph() => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              FlatColors.accent.withValues(alpha: 0.9),
              FlatColors.ink.withValues(alpha: 0.85),
            ],
          ),
        ),
        child: Center(
          child: Text(
            icon,
            style: const TextStyle(
              fontSize: 34,
              fontFamilyFallback: FunkyText.emojiFallback,
            ),
          ),
        ),
      );
}
