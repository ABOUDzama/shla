package com.example.flutter_application_2

import org.junit.Assert.assertEquals
import org.junit.Test

/// JVM unit tests for the streak widget's data -> view mapping.
/// No device, no RemoteViews: run with `./gradlew :app:testDebugUnitTest`.
class StreakWidgetModelTest {

  @Test
  fun sceneBoundaries() {
    assertEquals("night", StreakWidgetModel.sceneForHour(4))
    assertEquals("morning", StreakWidgetModel.sceneForHour(5))
    assertEquals("morning", StreakWidgetModel.sceneForHour(16))
    assertEquals("evening", StreakWidgetModel.sceneForHour(17))
    assertEquals("evening", StreakWidgetModel.sceneForHour(21))
    assertEquals("night", StreakWidgetModel.sceneForHour(22))
    assertEquals("night", StreakWidgetModel.sceneForHour(0))
  }

  @Test
  fun titleDependsOnHourAndDone() {
    assertEquals("صباح الفل! ابدأ يومك بجولة", StreakWidgetModel.titleFor(9, false))
    assertEquals("السلسلة هتقع! جولة واحدة تنقذها", StreakWidgetModel.titleFor(20, false))
    assertEquals("لسه فاضل وقت.. جولة قبل النوم؟", StreakWidgetModel.titleFor(23, false))
    assertEquals("اليوم خلص ✅ شوفت بكرة؟", StreakWidgetModel.titleFor(14, true))
    assertEquals("تصبح على خير.. بكرة نكمّل", StreakWidgetModel.titleFor(23, true))
    assertEquals("تصبح على خير.. بكرة نكمّل", StreakWidgetModel.titleFor(2, true))
  }

  @Test
  fun chipShowsProgressAndStreak() {
    assertEquals("اليوم 0/3 جولات", StreakWidgetModel.chipFor(0, 3, false, 0))
    assertEquals("اليوم 2/3 جولات   🔥 4", StreakWidgetModel.chipFor(2, 3, false, 4))
    assertEquals("اليوم خلص ✅", StreakWidgetModel.chipFor(3, 3, true, 0))
    assertEquals("اليوم خلص ✅   🔥 5", StreakWidgetModel.chipFor(3, 3, true, 5))
  }
}
