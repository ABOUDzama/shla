import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../services/audio_service.dart';
import '../services/challenge_service.dart';
import '../services/results_service.dart';
import '../services/settings_service.dart';
import '../theme/app_themes.dart';
import '../theme/flat_theme.dart';

/// تحدي بين صاحبين من غير سيرفر: بتعمل كود بلعبة ونتيجتك، صاحبك بيلزقه في
/// التطبيق بتاعه، والتطبيق بيقارن بنتيجته هو ويقول مين كسب.
class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key, this.preselectedGame});

  final String? preselectedGame;

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  final TextEditingController _codeCtl = TextEditingController();
  List<MatchResult> _results = const <MatchResult>[];
  String _game = '';
  Challenge? _opened;
  int _myWins = 0;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await ResultsService.instance.load();
    // الألعاب اللي اللاعب لعبها فعلاً، ولو مفيش نبدأ بأشهر لعبة عنده.
    final games = <String>[];
    for (final r in results.reversed) {
      if (!games.contains(r.game)) games.add(r.game);
    }
    if (!mounted) return;
    setState(() {
      _results = results;
      _game = widget.preselectedGame ?? (games.isNotEmpty ? games.first : '');
      _loading = false;
    });
  }

  @override
  void dispose() {
    _codeCtl.dispose();
    super.dispose();
  }

  List<String> get _games {
    final games = <String>[];
    for (final r in _results.reversed) {
      if (!games.contains(r.game)) games.add(r.game);
    }
    return games;
  }

  Future<void> _share() async {
    if (_game.isEmpty) return;
    AudioService.playClick();
    final myWins = ChallengeService.winsIn(
      _results,
      _game,
      SettingsService.userName,
    );
    final challenge = Challenge(
      game: _game,
      from: SettingsService.userName.isEmpty
          ? 'صاحبك'
          : SettingsService.userName,
      wins: myWins,
      at: DateTime.now().millisecondsSinceEpoch,
      id: ResultsService.newRoundId(),
    );
    final code = ChallengeService.encode(challenge);
    await SharePlus.instance.share(
      ShareParams(
        text:
            'بتحداك في «$_game» على شِلَّة!\n'
            'عندي $myWins فوز. افتح التطبيق → تحدي صاحبين → الزق الكود:\n'
            '$code',
        subject: 'تحدي شِلَّة',
      ),
    );
  }

  Future<void> _open(String code) async {
    AudioService.playClick();
    final c = ChallengeService.decode(code);
    if (c == null) {
      setState(() => _error = 'الكود مش مفهوم — اتأكد إنك نسخته كامل');
      return;
    }
    await ChallengeService.addIncoming(c);
    final mine = ChallengeService.winsIn(
      _results,
      c.game,
      SettingsService.userName,
    );
    if (!mounted) return;
    setState(() {
      _opened = c;
      _myWins = mine;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeService.palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: <Widget>[
            Row(
              children: <Widget>[
                _roundButton(
                  icon: Icons.arrow_forward_rounded,
                  onTap: () => Navigator.maybePop(context),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'تحدي صاحبين',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FlatDecor.title(size: 26, color: p.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'من غير نت: بتعمل كود، صاحبك بيلزقه في التطبيق عنده، والتطبيق '
              'بيقارن نتايجكم ويقول مين كسب.',
              textDirection: TextDirection.rtl,
              style: flatCairo(
                fontSize: 12,
                height: 1.5,
                color: p.ink.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else ...<Widget>[
              _createCard(p),
              const SizedBox(height: 14),
              _acceptCard(p),
              if (_opened != null) ...<Widget>[
                const SizedBox(height: 14),
                _resultCard(p, _opened!),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _roundButton({required IconData icon, required VoidCallback onTap}) {
    final p = ThemeService.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: p.surface,
          border: Border.all(color: p.border, width: 2),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Icon(icon, size: 20, color: p.ink),
        ),
      ),
    );
  }

  Widget _createCard(dynamic p) {
    final games = _games;
    final wins = _game.isEmpty
        ? 0
        : ChallengeService.winsIn(_results, _game, SettingsService.userName);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'اعمل تحدي',
            style: flatCairo(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          if (games.isEmpty)
            Text(
              'العب لعبة الأول عشان يبقى عندك رقم تتحدى بيه',
              textDirection: TextDirection.rtl,
              style: flatCairo(
                fontSize: 12,
                color: p.ink.withValues(alpha: 0.6),
              ),
            )
          else ...<Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: p.bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _game,
                  dropdownColor: p.surface,
                  icon: Icon(Icons.expand_more_rounded, color: p.ink),
                  style: flatCairo(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                  items: <DropdownMenuItem<String>>[
                    for (final g in games)
                      DropdownMenuItem<String>(
                        value: g,
                        child: Text(
                          g,
                          textDirection: TextDirection.rtl,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _game = v ?? _game),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'عندك $wins فوز في «$_game»',
              textDirection: TextDirection.rtl,
              style: flatCairo(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.ink.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _share,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: p.accent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.ios_share_rounded,
                      size: 17,
                      color: p.isDark ? p.bg : Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'شارك كود التحدي',
                      style: flatCairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: p.isDark ? p.bg : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _acceptCard(dynamic p) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'عندك كود من صاحبك؟',
            style: flatCairo(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _codeCtl,
            textDirection: TextDirection.ltr,
            style: flatCairo(fontSize: 13, color: p.ink),
            decoration: InputDecoration(
              hintText: 'SHLA1-…',
              hintStyle: flatCairo(
                fontSize: 13,
                color: p.ink.withValues(alpha: 0.4),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onSubmitted: _open,
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              _error!,
              textDirection: TextDirection.rtl,
              style: flatCairo(fontSize: 12, color: p.playerRed),
            ),
          ],
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => _open(_codeCtl.text),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: p.bg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border, width: 1.6),
              ),
              child: Center(
                child: Text(
                  'افتح التحدي',
                  style: flatCairo(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: p.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(dynamic p, Challenge c) {
    final outcome = ChallengeService.outcome(challenge: c, myWins: _myWins);
    final win = outcome < 0;
    final draw = outcome == 0;
    final color = draw
        ? p.ink
        : (win ? const Color(0xFF1E9E52) : p.playerRed);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 1.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            draw
                ? 'تعادل! انتو الاتنين عندكم $_myWins'
                : win
                ? 'انت كسبت التحدي! $_myWins مقابل ${c.wins}'
                : '${c.from} كسب التحدي: ${c.wins} مقابل $_myWins',
            textDirection: TextDirection.rtl,
            style: flatCairo(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'التحدي في «${c.game}» من ${c.from}. العب جولات أكتر عشان تسبقه — '
            'الرقم بيتحدث من سجلك على طول.',
            textDirection: TextDirection.rtl,
            style: flatCairo(
              fontSize: 12,
              height: 1.5,
              color: p.ink.withValues(alpha: 0.65),
            ),
          ),
        ],
      ),
    );
  }
}
