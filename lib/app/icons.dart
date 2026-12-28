import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:material_ui/material_ui.dart';

/// One icon for each group of adhkar, the same on every screen.
abstract final class AppIcons {
  static IconData wird(WirdKind kind) => switch (kind) {
    WirdKind.morning => Icons.wb_twilight,
    WirdKind.evening => Icons.nights_stay_outlined,
    WirdKind.sleep => Icons.bedtime_outlined,
    WirdKind.waking => Icons.alarm_outlined,
    WirdKind.afterPrayer => Icons.done_all,
  };

  static IconData chapter(Chapter chapter) => switch (chapter) {
    Chapter.best => Icons.workspace_premium_outlined,
    Chapter.places => Icons.door_front_door_outlined,
    Chapter.adhan => Icons.campaign_outlined,
    Chapter.prayer => Icons.layers_outlined,
    Chapter.food => Icons.restaurant_outlined,
    Chapter.travel => Icons.luggage_outlined,
    Chapter.hajj => Icons.explore_outlined,
    Chapter.nature => Icons.thunderstorm_outlined,
    Chapter.distress => Icons.spa_outlined,
    Chapter.illness => Icons.healing_outlined,
    Chapter.funeral => Icons.park_outlined,
    Chapter.life => Icons.home_work_outlined,
    Chapter.duas => Icons.front_hand_outlined,
    Chapter.quranDuas => Icons.menu_book_outlined,
    Chapter.istighfar => Icons.water_drop_outlined,
    Chapter.dhikr => Icons.all_inclusive,
    Chapter.hadiths => Icons.format_quote,
  };
}
