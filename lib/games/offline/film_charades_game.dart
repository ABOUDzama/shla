import 'package:flutter/material.dart';

import '../../data/film_charades_data.dart';
import 'charades_game.dart';

/// تمثيل بالأفلام — نفس محرّك التمثيل الصامت، بس بعناوين أفلام ومسلسلات
/// حقيقية (مصرية وأجنبية وكرتون) بدل الكلمات العامة.
class FilmCharadesGame extends StatelessWidget {
  const FilmCharadesGame({super.key});

  @override
  Widget build(BuildContext context) {
    return const CharadesGame(
      title: 'تمثيل بالأفلام',
      fixedCategories: kFilmCharadesCategories,
      introDescription:
          'مثّل اسم فيلم بصمت والباقي يخمّن! عناوين أفلام مصرية قديمة وجديدة، '
          'ومسلسلات، وأفلام أجنبية وكرتون — ١٥٠+ عنوان حقيقي. '
          'اللي يخمّنوا أكتر في الدقيقة ياخدوا النقطة.',
    );
  }
}
