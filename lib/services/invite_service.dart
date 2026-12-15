import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pet_wallet_service.dart';

/// مكافأة الدعوة من غير سيرفر.
///
/// اللاعب بيعمل كود دعوة (اسمه + مكافأة الطرف التاني). صاحبه بيلزق الكود في
/// التطبيق بتاعه فياخد عملات مرة واحدة، والتطبيق بيطلّع «كود إرسال» بيرجع
/// لصاحب الدعوة، ولما يلزقه بياخد مكافأتُه هو كمان مرة واحدة. مفيش شبكة ولا
/// حساب — كل حاجة محفوظة على الجهاز، ومحدش يقدر ياخد نفس المكافأة مرتين.
class Invite {
  const Invite({
    required this.id,
    required this.from,
    required this.coins,
    required this.at,
  });

  final String id;
  final String from;
  final int coins;
  final int at;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'i': id,
    'n': from,
    'c': coins,
    't': at,
  };

  static Invite? fromJson(Map<String, dynamic> m) {
    try {
      final id = (m['i'] as String?) ?? '';
      if (id.isEmpty) return null;
      return Invite(
        id: id,
        from: (m['n'] as String?) ?? 'صاحبك',
        coins: (m['c'] as num?)?.toInt() ?? InviteService.inviteBonus,
        at: (m['t'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}

/// الكود اللي بيرجع لصاحب الدعوة بعد ما صاحبه استخدم دعوتُه.
class InviteReceipt {
  const InviteReceipt({
    required this.inviteId,
    required this.from,
    required this.at,
  });

  final String inviteId;
  final String from;
  final int at;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'i': inviteId,
    'n': from,
    't': at,
  };

  static InviteReceipt? fromJson(Map<String, dynamic> m) {
    try {
      final id = (m['i'] as String?) ?? '';
      if (id.isEmpty) return null;
      return InviteReceipt(
        inviteId: id,
        from: (m['n'] as String?) ?? 'صاحبك',
        at: (m['t'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}

class RedeemResult {
  const RedeemResult({
    required this.ok,
    required this.already,
    required this.coins,
    this.receipt,
  });

  final bool ok;
  final bool already;
  final int coins;
  final InviteReceipt? receipt;
}

class ClaimResult {
  const ClaimResult({
    required this.ok,
    required this.already,
    required this.notMine,
    required this.coins,
  });

  final bool ok;
  final bool already;
  final bool notMine;
  final int coins;
}

class InviteService {
  InviteService._();

  static const String invitePrefix = 'SHLAINV1-';
  static const String receiptPrefix = 'SHLARCP1-';

  /// مكافأة اللي اتسمى بالكود، ومكافأة صاحب الدعوة.
  static const int inviteBonus = 150;
  static const int inviterReward = 250;

  static const String _mineKey = 'invite_mine_v1';
  static const String _redeemedKey = 'invite_redeemed_v1';
  static const String _claimedKey = 'invite_claimed_v1';

  static String encodeInvite(Invite i) => '$invitePrefix${_pack(i.toJson())}';

  static String encodeReceipt(InviteReceipt r) =>
      '$receiptPrefix${_pack(r.toJson())}';

  static String _pack(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m)));

  static Map<String, dynamic>? _unpack(String code, String prefix) {
    final clean = code.replaceAll(RegExp(r'\s+'), '');
    if (!clean.toUpperCase().startsWith(prefix)) return null;
    final body = clean.substring(prefix.length);
    if (body.isEmpty) return null;
    try {
      final padded = body.padRight((body.length + 3) ~/ 4 * 4, '=');
      final text = utf8.decode(base64Url.decode(padded));
      final map = jsonDecode(text);
      return map is Map<String, dynamic> ? map : null;
    } catch (_) {
      return null;
    }
  }

  static Invite? decodeInvite(String code) {
    final m = _unpack(code, invitePrefix);
    return m == null ? null : Invite.fromJson(m);
  }

  static InviteReceipt? decodeReceipt(String code) {
    final m = _unpack(code, receiptPrefix);
    return m == null ? null : InviteReceipt.fromJson(m);
  }

  /// كود اللاعب نفسه — بيتعمل مرة واحدة ويفضل ثابت عشان أكواد الإرسال
  /// اللي بترجع له تتعرف عليه.
  static Future<Invite> mine({String? name}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_mineKey);
    if (raw != null) {
      try {
        final parsed = Invite.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        if (parsed != null) return parsed;
      } catch (e) {
        debugPrint('InviteService.mine parse: $e');
      }
    }
    final invite = Invite(
      id: _newId(),
      from: (name == null || name.trim().isEmpty) ? 'صاحبك' : name.trim(),
      coins: inviteBonus,
      at: DateTime.now().millisecondsSinceEpoch,
    );
    await prefs.setString(_mineKey, jsonEncode(invite.toJson()));
    return invite;
  }

  static Future<void> renameMine(String name) async {
    if (name.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_mineKey);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      m['n'] = name.trim();
      await prefs.setString(_mineKey, jsonEncode(m));
    } catch (e) {
      debugPrint('InviteService.renameMine: $e');
    }
  }

  /// الطرف اللي اتسمى: بياخد المكافأة مرة واحدة لكل كود دعوة.
  static Future<RedeemResult> redeem(Invite invite, {String? myName}) async {
    final prefs = await SharedPreferences.getInstance();
    final used = prefs.getStringList(_redeemedKey) ?? const <String>[];
    if (used.contains(invite.id)) {
      return const RedeemResult(ok: false, already: true, coins: 0);
    }
    await prefs.setStringList(_redeemedKey, <String>[...used, invite.id]);
    await PetWalletService.add(invite.coins);
    final receipt = InviteReceipt(
      inviteId: invite.id,
      from: (myName == null || myName.trim().isEmpty)
          ? 'صاحبك'
          : myName.trim(),
      at: DateTime.now().millisecondsSinceEpoch,
    );
    return RedeemResult(
      ok: true,
      already: false,
      coins: invite.coins,
      receipt: receipt,
    );
  }

  /// صاحب الدعوة: بيلزق كود الإرسال وياخد مكافأتُه مرة واحدة لكل كود.
  static Future<ClaimResult> claim(
    InviteReceipt receipt, {
    required String myInviteId,
  }) async {
    if (receipt.inviteId != myInviteId) {
      return const ClaimResult(
        ok: false,
        already: false,
        notMine: true,
        coins: 0,
      );
    }
    final prefs = await SharedPreferences.getInstance();
    final used = prefs.getStringList(_claimedKey) ?? const <String>[];
    if (used.contains(receipt.inviteId)) {
      return const ClaimResult(
        ok: false,
        already: true,
        notMine: false,
        coins: 0,
      );
    }
    await prefs.setStringList(_claimedKey, <String>[...used, receipt.inviteId]);
    await PetWalletService.add(inviterReward);
    return const ClaimResult(
      ok: true,
      already: false,
      notMine: false,
      coins: inviterReward,
    );
  }

  /// للاختبارات: بيمسح الذاكرة المؤقتة للأكواد المستخدمة.
  @visibleForTesting
  static Future<void> resetForTest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_mineKey);
    await prefs.remove(_redeemedKey);
    await prefs.remove(_claimedKey);
  }

  static String _newId() {
    final now = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final salt = (DateTime.now().microsecond % 1296).toRadixString(36);
    return 'inv$now$salt';
  }
}
