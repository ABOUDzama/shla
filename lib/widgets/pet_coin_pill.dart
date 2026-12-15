import 'package:flutter/material.dart';

import '../services/pet_wallet_service.dart';
import '../theme/flat_theme.dart';
import 'shla_coin.dart';

/// كبسولة رصيد عملة الشلة. بتكبر شوية وتعمل نبضة لما الرصيد يزيد، وبتطلع
/// «+٢» طايرة فوقها، عشان اللاعب يحس إنه كسب حاجة مش بس رقم اتغيّر.
class PetCoinPill extends StatefulWidget {
  const PetCoinPill({
    super.key,
    this.compact = false,
    this.onTap,
  });

  final bool compact;
  final VoidCallback? onTap;

  @override
  State<PetCoinPill> createState() => _PetCoinPillState();
}

class _PetCoinPillState extends State<PetCoinPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final Animation<double> _scale = TweenSequence<double>(<TweenSequenceItem<double>>[
    TweenSequenceItem<double>(tween: Tween<double>(begin: 1, end: 1.18), weight: 35),
    TweenSequenceItem<double>(tween: Tween<double>(begin: 1.18, end: 0.96), weight: 25),
    TweenSequenceItem<double>(tween: Tween<double>(begin: 0.96, end: 1), weight: 40),
  ]).animate(CurvedAnimation(parent: _bounce, curve: Curves.easeOut));

  int _float = 0;
  int _floatKey = 0;

  @override
  void initState() {
    super.initState();
    PetWalletService.gains.listen((amount) {
      if (!mounted) return;
      setState(() {
        _float = amount;
        _floatKey++;
      });
      _bounce.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double height = widget.compact ? 34 : 40;
    return ValueListenableBuilder<int>(
      valueListenable: PetWalletService.coins,
      builder: (context, coins, _) {
        final pill = ScaleTransition(
          scale: _scale,
          child: Container(
            height: height,
            padding: EdgeInsets.symmetric(horizontal: widget.compact ? 9 : 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3D6),
              borderRadius: BorderRadius.circular(height / 2),
              border: Border.all(color: const Color(0xFFF2C14E), width: 1.6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const ShlaCoin(size: 18),
                const SizedBox(width: 6),
                Text(
                  '$coins',
                  style: flatCairo(
                    fontSize: widget.compact ? 13 : 15,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF7A5200),
                  ),
                ),
              ],
            ),
          ),
        );

        return GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: <Widget>[
              pill,
              if (_float > 0)
                Positioned(
                  top: -14,
                  child: IgnorePointer(
                    key: ValueKey<int>(_floatKey),
                    child: _FloatingGain(amount: _float),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FloatingGain extends StatefulWidget {
  const _FloatingGain({required this.amount});
  final int amount;

  @override
  State<_FloatingGain> createState() => _FloatingGainState();
}

class _FloatingGainState extends State<_FloatingGain>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_c.value);
        return Opacity(
          opacity: (1 - t).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, -18 * t),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const ShlaCoin(size: 14),
                const SizedBox(width: 3),
                Text(
                  '+${widget.amount}',
                  style: flatCairo(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF1E9E52),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
