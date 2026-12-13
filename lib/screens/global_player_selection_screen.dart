import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/avatar_service.dart';
import '../widgets/avatar_picker_sheet.dart';
import '../services/settings_service.dart';
import '../services/score_service.dart';
import '../theme/funky_theme.dart';
import '../theme/flat_theme.dart';

/// Harness only: لما يبقى true شاشة اختيار اللاعبين بتختار أول لاعب متاح
/// وتدوس «ابدأ» لوحدها، عشان أداة تصوير «جوه اللعبة» توصل للملعب من غير
/// إدخال أسماء يدوي. مش بيتفعّل في التطبيق العادي.
bool kAutoPickPlayers = false;

class GlobalPlayerSelectionScreen extends StatefulWidget {
  final int minPlayers;
  final int? maxPlayers;
  final String gameTitle;
  final Function(BuildContext context, List<String> selectedPlayers)
  onStartGame;

  const GlobalPlayerSelectionScreen({
    super.key,
    required this.gameTitle,
    required this.onStartGame,
    this.minPlayers = 2,
    this.maxPlayers,
  });

  @override
  State<GlobalPlayerSelectionScreen> createState() =>
      _GlobalPlayerSelectionScreenState();
}

class _GlobalPlayerSelectionScreenState
    extends State<GlobalPlayerSelectionScreen> {
  final TextEditingController _playerCtrl = TextEditingController();
  List<Map<String, String>> _allSavedPlayers = [];
  final Set<String> _selectedPlayerNames = {};
  String? _tempAvatarBase64;
  bool _isPickingImage = false;

  @override
  void initState() {
    super.initState();
    _loadPlayers();
    if (kAutoPickPlayers) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _autoPickAndStart();
      });
    }
  }

  /// للتصوير بس: يكمّل عدد اللاعبين المطلوب بأسماء من الرصيد أو أسماء مؤقتة،
  /// وبعدها يبدأ اللعبة.
  Future<void> _autoPickAndStart() async {
    var guard = 0;
    while (_selectedPlayerNames.length < widget.minPlayers && guard < 8) {
      guard++;
      final roster = SettingsService.getSavedPlayersProfiles()
          .map((p) => (p['name'] ?? '').trim())
          .where((n) => n.isNotEmpty && !_selectedPlayerNames.contains(n))
          .toList();
      if (roster.isNotEmpty) {
        setState(() => _selectedPlayerNames.add(roster.first));
      } else {
        final n = 'لاعب ${_selectedPlayerNames.length + 1}';
        if (_selectedPlayerNames.contains(n)) break;
        setState(() => _selectedPlayerNames.add(n));
      }
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (!mounted) return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    _startGame();
  }

  void _loadPlayers() {
    setState(() {
      _refreshRoster();
    });
  }

  /// Re-reads the roster from SettingsService. Called on every build so
  /// friends added/edited/deleted in شلتي while this screen sits in the
  /// navigation stack appear the moment the user returns to it.
  void _refreshRoster() {
    final me = SettingsService.userName;
    _allSavedPlayers = SettingsService.getSavedPlayersProfiles()
        .where((p) => p['name'] != me)
        .toList();
    if (me.isNotEmpty) _selectedPlayerNames.add(me);
  }

  /// The profile owner: always first, always playing.
  Widget _meRow() {
    final me = SettingsService.userName;
    final provider = AvatarService.providerFor(SettingsService.userAvatar);
    return Container(
      key: const ValueKey('me_row'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: FlatColors.tileWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: FlatColors.ink.withValues(alpha: 0.5),
          width: 2,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: FlatColors.ink.withValues(alpha: 0.5),
                width: 2,
              ),
              image: provider == null
                  ? null
                  : DecorationImage(image: provider, fit: BoxFit.cover),
            ),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              '$me (أنت)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cairo(
                fontSize: 17,
                color: FlatColors.ink,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Icon(Icons.check_circle, color: FlatColors.mintDark, size: 24),
        ],
      ),
    );
  }

  Future<void> _pickTempAvatar() async {
    if (_isPickingImage) return;
    final value = await showAvatarPickerSheet(context);
    if (value != null && mounted) {
      setState(() => _tempAvatarBase64 = value);
    }
  }

  void _addPlayer() {
    final name = _playerCtrl.text.trim();
    if (name.isNotEmpty) {
      bool exists =
          name == SettingsService.userName ||
          _allSavedPlayers.any((p) => p['name'] == name);
      if (!exists) {
        setState(() {
          final newPlayer = {'name': name, 'avatar': _tempAvatarBase64 ?? ''};
          _allSavedPlayers.insert(0, newPlayer);
          _selectedPlayerNames.add(name);
          _tempAvatarBase64 = null;
        });
        SettingsService.savePlayersProfiles(_allSavedPlayers);
        _playerCtrl.clear();
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('هذا الاسم موجود بالفعل')));
      }
    }
  }

  void _removePlayer(Map<String, String> player) {
    setState(() {
      _allSavedPlayers.removeWhere((p) => p['name'] == player['name']);
      _selectedPlayerNames.remove(player['name']);
    });
    SettingsService.savePlayersProfiles(_allSavedPlayers);
  }

  void _toggleSelection(String name) {
    setState(() {
      if (_selectedPlayerNames.contains(name)) {
        _selectedPlayerNames.remove(name);
      } else {
        if (widget.maxPlayers == null ||
            _selectedPlayerNames.length < widget.maxPlayers!) {
          _selectedPlayerNames.add(name);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'الحد الأقصى ${widget.maxPlayers} لاعبين',
                style: GoogleFonts.cairo(),
              ),
              backgroundColor: FlatColors.mafia,
            ),
          );
        }
      }
    });
  }

  void _startGame() {
    if (_selectedPlayerNames.length >= widget.minPlayers) {
      final scoreService = ScoreService();
      final me = SettingsService.userName;
      final selectedList = _selectedPlayerNames.toList();
      if (me.isNotEmpty) {
        selectedList.remove(me);
        selectedList.insert(0, me);
      }

      if (scoreService.players.isEmpty) {
        scoreService.setPlayers(selectedList);
      }

      widget.onStartGame(context, selectedList);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تحتاج على الأقل ${widget.minPlayers} لاعبين للبدء',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: FlatColors.day,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    _refreshRoster(); // always in sync with شلتي edits made while pushed
    final canStart = _selectedPlayerNames.length >= widget.minPlayers;

    return Scaffold(
      backgroundColor: FlatColors.bg,
      body: Container(
        color: FlatColors.bg,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 14),
                // Header: round back chip + neon game title
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: FlatColors.tileWhite,
                          border: Border.all(
                            color: FlatColors.border,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new,
                          color: FlatColors.ink,
                          size: 18,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        widget.gameTitle,
                        textAlign: TextAlign.center,
                        style:
                            GoogleFonts.cairo(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: FlatColors.ink,
                            ).copyWith(
                              fontFamilyFallback: const ['Noto Color Emoji'],
                            ),
                      ),
                    ),
                    const SizedBox(width: 42),
                  ],
                ),
                const SizedBox(height: 26),

                SizedBox(
                  height: 72,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final f in [
                        'assets/avatars/card_purple.webp',
                        'assets/avatars/card_blue.webp',
                        'assets/avatars/card_yellow.webp',
                        'assets/avatars/card_green.webp',
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: FlatColors.ink,
                                width: 2.5,
                              ),
                              image: DecorationImage(
                                image: AssetImage(f),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Center(
                  child: Text(
                    'مين هيلعب؟',
                    style: GoogleFonts.cairo(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: FlatColors.ink,
                    ).copyWith(fontFamilyFallback: const ['Noto Color Emoji']),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: FlatDecor.tag(),
                    child: Text(
                      'العدد المسموح: ${widget.minPlayers} - ${widget.maxPlayers ?? "مفتوح"}',
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: FlatColors.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Add-player card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: FlatDecor.card(radius: 22),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: _pickTempAvatar,
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: FlatColors.tileWhite,
                            border: Border.all(
                              color: FlatColors.border,
                              width: 2,
                            ),
                          ),
                          child:
                              AvatarService.providerFor(_tempAvatarBase64) !=
                                  null
                              ? ClipOval(
                                  child: Image(
                                    image: AvatarService.providerFor(
                                      _tempAvatarBase64,
                                    )!,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : Icon(
                                  Icons.camera_alt_outlined,
                                  color: FlatColors.ink,
                                  size: 22,
                                ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: TextField(
                          controller: _playerCtrl,
                          style: GoogleFonts.cairo(
                            color: FlatColors.ink,
                            fontSize: 16,
                          ),
                          decoration: InputDecoration(
                            hintText: 'اسم لاعب جديد',
                            hintStyle: GoogleFonts.cairo(
                              color: FlatColors.ink.withValues(alpha: 0.5),
                            ),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onSubmitted: (_) => _addPlayer(),
                        ),
                      ),
                      GestureDetector(
                        onTap: _addPlayer,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: FlatColors.tilePastels[0],
                            border: Border.all(
                              color: FlatColors.ink.withValues(alpha: 0.2),
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            Icons.add_rounded,
                            color: FlatColors.ink,
                            size: 26,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // Player list: ticket cards, selected = accent gradient edge
                Expanded(
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    children: [
                      if (SettingsService.userName.isNotEmpty) _meRow(),
                      if (_allSavedPlayers.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: Center(
                            child: Text(
                              'لا يوجد لاعبين مسجلين حالياً\nقم بإضافة أصدقائك للبدء',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.cairo(
                                fontSize: 15,
                                color: FlatColors.ink.withValues(alpha: 0.5),
                              ),
                            ).animate().fadeIn(),
                          ),
                        )
                      else
                        ...List.generate(_allSavedPlayers.length, (index) {
                          final player = _allSavedPlayers[index];
                          final name = player['name'] ?? '';
                          final avatar = player['avatar'];
                          final isSelected = _selectedPlayerNames.contains(
                            name,
                          );
                          final accent = FunkyColors
                              .accents[index % FunkyColors.accents.length];

                          return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: FlatColors.tileWhite,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: isSelected
                                        ? FlatColors.ink.withValues(alpha: 0.5)
                                        : FlatColors.border,
                                    width: 2,
                                  ),
                                ),
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: ListTile(
                                    onTap: () => _toggleSelection(name),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 4,
                                    ),
                                    leading: Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color:
                                            FlatColors.tilePastels[index %
                                                FlatColors.tilePastels.length],
                                        border: Border.all(
                                          color: FlatColors.ink.withValues(
                                            alpha: isSelected ? 0.5 : 0.2,
                                          ),
                                          width: 2,
                                        ),
                                      ),
                                      child:
                                          AvatarService.providerFor(avatar) !=
                                              null
                                          ? ClipOval(
                                              child: Image(
                                                image:
                                                    AvatarService.providerFor(
                                                      avatar,
                                                    )!,
                                                fit: BoxFit.cover,
                                              ),
                                            )
                                          : Center(
                                              child: Text(
                                                name.isNotEmpty ? name[0] : '?',
                                                style: GoogleFonts.cairo(
                                                  color: FlatColors.ink,
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 17,
                                                ),
                                              ),
                                            ),
                                    ),
                                    title: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.cairo(
                                        fontSize: 17,
                                        color: FlatColors.ink,
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                      ),
                                    ),
                                    trailing: isSelected
                                        ? Icon(
                                            Icons.check_circle,
                                            color: FlatColors.mintDark,
                                            size: 24,
                                          )
                                        : IconButton(
                                            icon: Icon(
                                              Icons.close,
                                              color: FlatColors.ink,
                                              size: 18,
                                            ),
                                            onPressed: () =>
                                                _removePlayer(player),
                                          ),
                                  ),
                                ),
                              )
                              .animate()
                              .fadeIn(duration: 300.ms)
                              .slideX(begin: 0.05, curve: Curves.easeOut);
                        }),
                    ],
                  ),
                ),

                // Start button
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: Opacity(
                      opacity: canStart ? 1 : 0.4,
                      child: FunkyButton(
                        label: 'بدء اللعبة',
                        onPressed: canStart ? _startGame : () {},
                        accent: FunkyColors.magenta,
                        icon: Icons.play_arrow_rounded,
                        fontSize: 19,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
