import 'package:flutter/material.dart';

import '../services/pet_house_service.dart';

/// أرت الأكل في البيت: الصورة اللي في assets، والإيموجي fallback لو
/// الصورة مش موجودة لأي سبب.
class PetFoodIcon extends StatelessWidget {
  const PetFoodIcon({super.key, required this.food, this.size = 40});

  final PetFood food;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      food.image,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => Text(
        food.emoji,
        style: TextStyle(fontSize: size * 0.8),
      ),
    );
  }
}
