import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../services/audio_service.dart';
import '../services/invite_service.dart';
import '../services/pet_wallet_service.dart';
import '../services/settings_service.dart';
import '../theme/app_themes.dart';
import '../theme/flat_theme.dart';

/// مكافأة الدعوة من غير سيرفر: كود دعوة بيتشارك، واللي يستخدمه بياخد عملات،
/// وبيرجّع «كود إرسال» لصاحب الدعوة عشان ياخد مكافأتُه هو كمان.
class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key});

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final TextEditingController _inviteCtl = TextEditingController();
  final TextEditingController _receiptCtl = TextEditingController();

  Invite? _mine;
  String? _inviteError;
  String? _receiptError;
  RedeemResult? _redeemed;
  ClaimResult? _claimed;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await PetWalletService.init();
    final invite = await InviteService.mine(name: SettingsService.userName);
    if (!mounted) return;
    setState(() {
      _mine = invite;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _inviteCtl.dispose();
    _receiptCtl.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    final mine = _mine;
    if (mine == null) return;
    AudioService.playClick();
    final code = InviteService.encodeInvite(mine);
    await SharePlus.instance.share(
      ShareParams(
        text:
            'تعالى العب شِلَّة معايا!\n'
            'افتح التطبيق → مكافأة الدعوة → الزق الكود ده وهتاخد '
            '${mine.coins} عملة:\n'
            '$code',
        subject: 'دعوة شِلَّة',
      ),
    );
  }

  Future<void> _copy(String text, String message) async {
    AudioService.playClick();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _redeem() async {
    AudioService.playClick();
    final invite = InviteService.decodeInvite(_inviteCtl.text);
    if (invite == null) {
      setState(() {
        _inviteError = 'الكود مش مفهوم — اتأكد إنك نسخته كامل';
        _redeemed = null;
      });
      return;
    }
    final result = await InviteService.redeem(
      invite,
      myName: SettingsService.userName,
    );
    if (!mounted) return;
    setState(() {
      _inviteError = result.already
          ? 'الكود ده اتستخدم قبل كده على الجهاز — المكافأة مرة واحدة بس'
          : null;
      _redeemed = result.ok ? result : null;
    });
  }

  Future<void> _claim() async {
    AudioService.playClick();
    final mine = _mine;
    if (mine == null) return;
    final receipt = InviteService.decodeReceipt(_receiptCtl.text);
    if (receipt == null) {
      setState(() {
        _receiptError = 'الكود مش كود إرسال — اسأل صاحبك يبعتهولك تاني';
        _claimed = null;
      });
      return;
    }
    final result = await InviteService.claim(
      receipt,
      myInviteId: mine.id,
    );
    if (!mounted) return;
    setState(() {
      if (result.notMine) {
        _receiptError = 'كود الإرسال ده مش من دعوة انت بعتها';
        _claimed = null;
      } else if (result.already) {
        _receiptError = 'المكافأة دي اتقبضت قبل كده';
        _claimed = null;
      } else {
        _receiptError = null;
        _claimed = result;
      }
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
                    'مكافأة الدعوة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FlatDecor.title(size: 26, color: p.ink),
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<int>(
                  valueListenable: PetWalletService.coins,
                  builder: (BuildContext context, int coins, Widget? _) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: p.border, width: 1.6),
                      ),
                      child: Text(
                        '$coins عملة',
                        style: flatCairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: p.ink,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'من غير نت ومن غير حساب: ابعت كودك لصاحبك، ياخد هو '
              '${InviteService.inviteBonus} عملة، ويرجّعلك كود إرسال تاخد بيه '
              '${InviteService.inviterReward} عملة.',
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
              _myCodeCard(p),
              const SizedBox(height: 14),
              _redeemCard(p),
              if (_redeemed?.receipt != null) ...<Widget>[
                const SizedBox(height: 14),
                _receiptCard(p, _redeemed!),
              ],
              const SizedBox(height: 14),
              _claimCard(p),
              if (_claimed != null) ...<Widget>[
                const SizedBox(height: 14),
                _claimedCard(p, _claimed!),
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

  Widget _card(dynamic p, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border, width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _label(dynamic p, String text, {double size = 15}) {
    return Text(
      text,
      textDirection: TextDirection.rtl,
      style: flatCairo(
        fontSize: size,
        fontWeight: FontWeight.w900,
        color: p.ink,
      ),
    );
  }

  Widget _hint(dynamic p, String text) {
    return Text(
      text,
      textDirection: TextDirection.rtl,
      style: flatCairo(
        fontSize: 12,
        height: 1.5,
        color: p.ink.withValues(alpha: 0.6),
      ),
    );
  }

  Widget _codeBox(dynamic p, String code) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Text(
        code,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.left,
        style: flatCairo(
          fontSize: 10.5,
          height: 1.5,
          fontWeight: FontWeight.w700,
          color: p.ink.withValues(alpha: 0.8),
        ),
      ),
    );
  }

  Widget _field(dynamic p, TextEditingController ctl, String hint) {
    return TextField(
      controller: ctl,
      textDirection: TextDirection.ltr,
      style: flatCairo(fontSize: 11, color: p.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintTextDirection: TextDirection.rtl,
        hintStyle: flatCairo(
          fontSize: 12,
          color: p.ink.withValues(alpha: 0.4),
        ),
        filled: true,
        fillColor: p.bg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.border),
        ),
      ),
    );
  }

  Widget _button(dynamic p, String text, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: p.ink,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Center(
          child: Text(
            text,
            textDirection: TextDirection.rtl,
            style: flatCairo(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: p.surface,
            ),
          ),
        ),
      ),
    );
  }

  Widget _ghostButton(dynamic p, String text, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: p.bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.border, width: 1.4),
        ),
        child: Text(
          text,
          textDirection: TextDirection.rtl,
          style: flatCairo(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: p.ink,
          ),
        ),
      ),
    );
  }

  Widget _error(dynamic p, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        text,
        textDirection: TextDirection.rtl,
        style: flatCairo(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Colors.red.shade600,
        ),
      ),
    );
  }

  Widget _myCodeCard(dynamic p) {
    final mine = _mine!;
    final code = InviteService.encodeInvite(mine);
    return _card(p, <Widget>[
      _label(p, 'كودك'),
      const SizedBox(height: 6),
      _hint(p, 'ابعت الكود ده لأي صاحب. أول مرة يستخدمه بياخد '
          '${mine.coins} عملة.'),
      const SizedBox(height: 10),
      _codeBox(p, code),
      const SizedBox(height: 10),
      Row(
        children: <Widget>[
          Expanded(
            child: _button(p, 'شارك الكود', _share),
          ),
          const SizedBox(width: 10),
          _ghostButton(p, 'نسخ', () => _copy(code, 'الكود اتنسخ')),
        ],
      ),
    ]);
  }

  Widget _redeemCard(dynamic p) {
    return _card(p, <Widget>[
      _label(p, 'عندك كود دعوة؟'),
      const SizedBox(height: 6),
      _hint(p, 'الزق كود صاحبك هنا وهتاخد عملات على طول.'),
      const SizedBox(height: 10),
      _field(p, _inviteCtl, 'SHLAINV1-…'),
      const SizedBox(height: 10),
      _button(p, 'استخدم الكود', _redeem),
      if (_inviteError != null) _error(p, _inviteError!),
    ]);
  }

  Widget _receiptCard(dynamic p, RedeemResult result) {
    final receipt = InviteService.encodeReceipt(result.receipt!);
    return _card(p, <Widget>[
      _label(p, '+${result.coins} عملة', size: 18),
      const SizedBox(height: 6),
      _hint(p, 'دلوقتي ابعت الكود ده لصاحبك، ولما يلزقه هو كمان ياخد '
          '${InviteService.inviterReward} عملة.'),
      const SizedBox(height: 10),
      _codeBox(p, receipt),
      const SizedBox(height: 10),
      Row(
        children: <Widget>[
          Expanded(
            child: _button(
              p,
              'ابعت الكود لصاحبك',
              () async {
                AudioService.playClick();
                await SharePlus.instance.share(
                  ShareParams(
                    text:
                        'استخدمت كود دعوتك على شِلَّة، وده كود الإرسال بتاعك:\n'
                        '$receipt',
                    subject: 'كود إرسال شِلَّة',
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
          _ghostButton(p, 'نسخ', () => _copy(receipt, 'كود الإرسال اتنسخ')),
        ],
      ),
    ]);
  }

  Widget _claimCard(dynamic p) {
    return _card(p, <Widget>[
      _label(p, 'وصلك كود إرسال؟'),
      const SizedBox(height: 6),
      _hint(p, 'لو صاحبك استخدم كودك وبعتلك كود الإرسال، الزقه هنا وخد '
          '${InviteService.inviterReward} عملة.'),
      const SizedBox(height: 10),
      _field(p, _receiptCtl, 'SHLARCP1-…'),
      const SizedBox(height: 10),
      _button(p, 'استلم المكافأة', _claim),
      if (_receiptError != null) _error(p, _receiptError!),
    ]);
  }

  Widget _claimedCard(dynamic p, ClaimResult result) {
    return _card(p, <Widget>[
      _label(p, '+${result.coins} عملة', size: 18),
      const SizedBox(height: 6),
      _hint(p, 'مبروك! مكافأة الدعوة وصلت محفظتك.'),
    ]);
  }
}
