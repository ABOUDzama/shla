import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shella/services/invite_service.dart';
import 'package:shella/services/pet_wallet_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    PetWalletService.seed(0);
  });

  test('invite code survives a round trip', () async {
    final mine = await InviteService.mine(name: 'أحمد');
    final code = InviteService.encodeInvite(mine);
    final back = InviteService.decodeInvite('  $code  ');
    expect(back, isNotNull);
    expect(back!.id, mine.id);
    expect(back.from, 'أحمد');
    expect(back.coins, InviteService.inviteBonus);
  });

  test('junk is rejected instead of crashing', () {
    expect(InviteService.decodeInvite(''), isNull);
    expect(InviteService.decodeInvite('SHLAINV1-????'), isNull);
    expect(InviteService.decodeInvite('SHLA1-abc'), isNull);
    expect(InviteService.decodeReceipt('SHLAINV1-abc'), isNull);
  });

  test('my code stays the same between calls', () async {
    final a = await InviteService.mine(name: 'أحمد');
    final b = await InviteService.mine(name: 'أحمد');
    expect(a.id, b.id);
  });

  test('redeeming pays once and hands back a receipt', () async {
    final friend = await InviteService.mine(name: 'سارة');
    final result = await InviteService.redeem(friend, myName: 'أحمد');
    expect(result.ok, isTrue);
    expect(result.coins, InviteService.inviteBonus);
    expect(PetWalletService.coins.value, InviteService.inviteBonus);
    expect(result.receipt, isNotNull);
    expect(result.receipt!.inviteId, friend.id);
    expect(result.receipt!.from, 'أحمد');

    final again = await InviteService.redeem(friend, myName: 'أحمد');
    expect(again.ok, isFalse);
    expect(again.already, isTrue);
    expect(PetWalletService.coins.value, InviteService.inviteBonus);
  });

  test('the inviter claims the receipt once', () async {
    final mine = await InviteService.mine(name: 'أحمد');
    final friend = await InviteService.mine(name: 'سارة');
    final redeemed = await InviteService.redeem(friend, myName: 'سارة');
    final code = InviteService.encodeReceipt(redeemed.receipt!);
    final receipt = InviteService.decodeReceipt(code);
    expect(receipt, isNotNull);

    PetWalletService.seed(0);
    final claim = await InviteService.claim(receipt!, myInviteId: mine.id);
    expect(claim.ok, isTrue);
    expect(claim.coins, InviteService.inviterReward);
    expect(PetWalletService.coins.value, InviteService.inviterReward);

    final again = await InviteService.claim(receipt, myInviteId: mine.id);
    expect(again.ok, isFalse);
    expect(again.already, isTrue);
    expect(PetWalletService.coins.value, InviteService.inviterReward);
  });

  test('a receipt from someone else is refused', () async {
    final mine = await InviteService.mine(name: 'أحمد');
    const strangerReceipt = InviteReceipt(
      inviteId: 'inv-from-someone-else',
      from: 'سارة',
      at: 0,
    );
    PetWalletService.seed(0);
    final claim = await InviteService.claim(
      strangerReceipt,
      myInviteId: mine.id,
    );
    expect(claim.ok, isFalse);
    expect(claim.notMine, isTrue);
    expect(PetWalletService.coins.value, 0);
  });
}
