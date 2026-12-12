package com.example.flutter_application_2

/// Pure data -> view mapping for the streak widget: no Context, no
/// RemoteViews, so it is unit-testable on the JVM without a device.
object StreakWidgetModel {

  /// "morning" | "evening" | "night" for the background scene.
  fun sceneForHour(hour: Int): String = when (hour) {
    in 5..16 -> "morning"
    in 17..21 -> "evening"
    else -> "night"
  }

  fun titleFor(hour: Int, done: Boolean): String = when {
    done && (hour >= 22 || hour < 5) -> "تصبح على خير.. بكرة نكمّل"
    done -> "اليوم خلص ✅ شوفت بكرة؟"
    hour in 5..16 -> "صباح الفل! ابدأ يومك بجولة"
    hour in 17..21 -> "السلسلة هتقع! جولة واحدة تنقذها"
    else -> "لسه فاضل وقت.. جولة قبل النوم؟"
  }

  fun chipFor(count: Int, goal: Int, done: Boolean, streak: Int): String {
    val flame = if (streak > 0) "   🔥 $streak" else ""
    return if (done) "اليوم خلص ✅$flame" else "اليوم $count/$goal جولات$flame"
  }
}
