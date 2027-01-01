import 'package:adhkari/app/widgets/glyphs.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:material_ui/material_ui.dart';

/// Every icon of the app, from Phosphor Icons (see docs/SOURCES.md). Arrows
/// set `matchTextDirection`, so that they turn over in Arabic.
///
/// Every [IconData] stays `const`, so that the release build can drop the
/// glyphs nobody uses.
abstract final class AppIcons {
  static const String _regular = 'Phosphor';
  static const String _fill = 'PhosphorFill';

  // The Quran.
  /// Phosphor `book-open`.
  static const IconData quran = IconData(0xe0e6, fontFamily: _regular);

  /// Phosphor `book-open` (fill).
  static const IconData quranFill = IconData(0xe0e6, fontFamily: _fill);

  // Tabs and navigation.
  /// Phosphor `house`.
  static const IconData home = IconData(0xe2c2, fontFamily: _regular);

  /// Phosphor `house` (fill).
  static const IconData homeFill = IconData(0xe2c2, fontFamily: _fill);

  /// Phosphor `books`.
  static const IconData library = IconData(0xe758, fontFamily: _regular);

  /// Phosphor `books` (fill).
  static const IconData libraryFill = IconData(0xe758, fontFamily: _fill);

  /// Phosphor `brain`.
  static const IconData memorize = IconData(0xe74e, fontFamily: _regular);

  /// Phosphor `brain` (fill).
  static const IconData memorizeFill = IconData(0xe74e, fontFamily: _fill);

  /// Phosphor `arrow-left`.
  static const IconData back = IconData(
    0xe058,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `caret-left`.
  static const IconData previous = IconData(
    0xe138,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `caret-right`.
  static const IconData next = IconData(
    0xe13a,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `play`.
  static const IconData play = IconData(0xe3d0, fontFamily: _regular);

  /// Phosphor `pause`.
  static const IconData pause = IconData(0xe39e, fontFamily: _regular);

  /// Phosphor `headphones`.
  static const IconData listen = IconData(0xe2a6, fontFamily: _regular);

  /// Phosphor `users`.
  static const IconData reciters = IconData(0xe4d6, fontFamily: _regular);

  /// Phosphor `skip-back`.
  static const IconData previousTrack = IconData(
    0xe5a4,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `skip-forward`.
  static const IconData nextTrack = IconData(
    0xe5a6,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `download-simple`.
  static const IconData download = IconData(0xe20c, fontFamily: _regular);

  /// Phosphor `repeat`.
  static const IconData repeat = IconData(0xe3f6, fontFamily: _regular);

  /// Phosphor `wifi-slash`.
  static const IconData offline = IconData(0xe4f2, fontFamily: _regular);

  /// Phosphor `stop`.
  static const IconData stop = IconData(0xe46c, fontFamily: _regular);

  /// Phosphor `caret-down`.
  static const IconData expand = IconData(0xe136, fontFamily: _regular);

  /// Phosphor `caret-up`.
  static const IconData collapse = IconData(0xe13c, fontFamily: _regular);

  /// Phosphor `gear-six`.
  static const IconData settings = IconData(0xe272, fontFamily: _regular);

  /// Phosphor `x`.
  static const IconData close = IconData(0xe4f6, fontFamily: _regular);

  /// Phosphor `magnifying-glass`.
  static const IconData search = IconData(0xe30c, fontFamily: _regular);

  /// Phosphor `magnifying-glass-minus`.
  static const IconData noResults = IconData(0xe30e, fontFamily: _regular);

  // Actions.
  /// Phosphor `share-network`.
  static const IconData share = IconData(0xe408, fontFamily: _regular);

  /// Phosphor `copy`.
  static const IconData copy = IconData(0xe1ca, fontFamily: _regular);

  /// Phosphor `check`.
  static const IconData check = IconData(0xe182, fontFamily: _regular);

  /// Phosphor `check-circle`.
  static const IconData checkCircle = IconData(0xe184, fontFamily: _regular);

  /// Phosphor `plus`.
  static const IconData add = IconData(0xe3d4, fontFamily: _regular);

  /// Phosphor `minus`.
  static const IconData remove = IconData(0xe32a, fontFamily: _regular);

  /// Phosphor `minus-circle`.
  static const IconData removeCircle = IconData(0xe32c, fontFamily: _regular);

  /// Phosphor `arrow-u-up-left`.
  static const IconData undo = IconData(
    0xe08a,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `arrow-counter-clockwise`.
  static const IconData reset = IconData(0xe038, fontFamily: _regular);

  /// Phosphor `arrows-clockwise`.
  static const IconData refresh = IconData(0xe094, fontFamily: _regular);

  /// Phosphor `pencil-simple`.
  static const IconData edit = IconData(0xe3b4, fontFamily: _regular);

  /// Phosphor `info`.
  static const IconData info = IconData(0xe2ce, fontFamily: _regular);

  /// Phosphor `question`.
  static const IconData help = IconData(
    0xe3e8,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `flag`.
  static const IconData report = IconData(0xe244, fontFamily: _regular);

  /// Phosphor `target`.
  static const IconData target = IconData(0xe47c, fontFamily: _regular);

  /// Phosphor `paper-plane-tilt`.
  static const IconData send = IconData(
    0xe398,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `image`.
  static const IconData image = IconData(0xe2ca, fontFamily: _regular);

  /// Phosphor `text-aa`.
  static const IconData largeText = IconData(0xe6ee, fontFamily: _regular);

  /// Phosphor `article`.
  static const IconData text = IconData(0xe0a8, fontFamily: _regular);

  /// Phosphor `hourglass`.
  static const IconData busy = IconData(0xe2b2, fontFamily: _regular);

  /// Phosphor `star`.
  static const IconData star = IconData(0xe46a, fontFamily: _regular);

  /// Phosphor `star` (fill).
  static const IconData starFill = IconData(0xe46a, fontFamily: _fill);

  /// Phosphor `list-bullets`.
  static const IconData list = IconData(
    0xe2f2,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `clock-counter-clockwise`.
  static const IconData history = IconData(0xe1a0, fontFamily: _regular);

  /// Phosphor `sliders-horizontal`.
  static const IconData tune = IconData(0xe434, fontFamily: _regular);

  /// Phosphor `radio-button`.
  static const IconData radioOn = IconData(0xeb08, fontFamily: _regular);

  /// Phosphor `circle`.
  static const IconData radioOff = IconData(0xe18a, fontFamily: _regular);

  /// Phosphor `prohibit`.
  static const IconData blocked = IconData(0xe3de, fontFamily: _regular);

  // Where a picture can go. Neutral signs: we have no license for any logo.
  /// Phosphor `chats-circle`.
  static const IconData telegram = IconData(0xe17e, fontFamily: _regular);

  /// Phosphor `users-three`.
  static const IconData facebook = IconData(0xe68e, fontFamily: _regular);

  /// Phosphor `camera`.
  static const IconData instagram = IconData(0xe10e, fontFamily: _regular);

  /// Phosphor `chat-circle-dots`.
  static const IconData messenger = IconData(0xe16c, fontFamily: _regular);

  /// Phosphor `download-simple`.
  static const IconData savePicture = IconData(0xe20c, fontFamily: _regular);

  /// Phosphor `dots-three-outline`.
  static const IconData moreApps = IconData(0xe204, fontFamily: _regular);

  /// Phosphor `file-arrow-up`.
  static const IconData appFile = IconData(0xe61e, fontFamily: _regular);

  /// Phosphor `gift`.
  static const IconData gift = IconData(0xe276, fontFamily: _regular);

  // The wird of the user.
  /// Phosphor `list-heart`.
  static const IconData myWird = IconData(
    0xebde,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `list-plus`.
  static const IconData addToWird = IconData(
    0xe2f8,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `list-checks`.
  static const IconData inWird = IconData(
    0xeadc,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  /// Phosphor `trash`.
  static const IconData trash = IconData(0xe4a6, fontFamily: _regular);

  /// Phosphor `dots-six-vertical`.
  static const IconData drag = IconData(0xeae2, fontFamily: _regular);

  /// Phosphor `caret-up`.
  static const IconData moveUp = IconData(0xe13c, fontFamily: _regular);

  /// Phosphor `caret-down`.
  static const IconData moveDown = IconData(0xe136, fontFamily: _regular);

  /// Phosphor `qr-code`.
  static const IconData qrCode = IconData(0xe3e6, fontFamily: _regular);

  /// Phosphor `clipboard-text`.
  static const IconData paste = IconData(0xe198, fontFamily: _regular);
  static const IconData link = IconData(0xe2e2, fontFamily: _regular);

  // Settings, times and places.
  /// Phosphor `clock`.
  static const IconData clock = IconData(0xe19a, fontFamily: _regular);

  /// Phosphor `timer`.
  static const IconData moreTime = IconData(0xe492, fontFamily: _regular);

  /// Phosphor `calendar-dots`.
  static const IconData calendar = IconData(0xe7b4, fontFamily: _regular);

  /// Phosphor `bell`.
  static const IconData bell = IconData(0xe0ce, fontFamily: _regular);

  /// Phosphor `bell-ringing`.
  static const IconData bellActive = IconData(0xe5e8, fontFamily: _regular);

  /// Phosphor `tray`: the notifications that passed. Not a bell, which is of
  /// the adhan.
  static const IconData inbox = IconData(0xe4aa, fontFamily: _regular);

  /// Phosphor `envelope-open`.
  static const IconData ownerMessage = IconData(0xe216, fontFamily: _regular);

  /// Phosphor `newspaper`.
  static const IconData libraryNews = IconData(0xe344, fontFamily: _regular);

  /// Phosphor `bell-slash`.
  static const IconData bellOff = IconData(0xe0d4, fontFamily: _regular);

  /// Phosphor `circle-half`.
  static const IconData themeAuto = IconData(0xe18c, fontFamily: _regular);

  /// Phosphor `sun`.
  static const IconData sun = IconData(0xe472, fontFamily: _regular);

  /// Phosphor `moon`.
  static const IconData moon = IconData(0xe330, fontFamily: _regular);

  /// Phosphor `translate`.
  static const IconData language = IconData(0xe4a2, fontFamily: _regular);

  /// Phosphor `sparkle`.
  static const IconData sparkle = IconData(0xe6a2, fontFamily: _regular);

  /// Phosphor `book-open`.
  static const IconData sources = IconData(0xe0e6, fontFamily: _regular);

  /// Phosphor `lock-simple`.
  static const IconData privacy = IconData(0xe308, fontFamily: _regular);

  /// Phosphor `file-text`.
  static const IconData licences = IconData(0xe23a, fontFamily: _regular);

  /// Phosphor `download-simple`.
  static const IconData exportFile = IconData(0xe20c, fontFamily: _regular);

  /// Phosphor `upload-simple`.
  static const IconData importFile = IconData(0xe4c0, fontFamily: _regular);

  /// Phosphor `calculator`.
  static const IconData calculate = IconData(0xe538, fontFamily: _regular);

  /// Phosphor `map-pin`.
  static const IconData city = IconData(0xe316, fontFamily: _regular);

  /// Phosphor `map-pin-simple-area`.
  static const IconData cityOff = IconData(0xee3c, fontFamily: _regular);
  static const IconData myLocation = IconData(0xe1d6, fontFamily: _regular);
  static const IconData warning = IconData(0xe4e0, fontFamily: _regular);

  /// Phosphor `compass`.
  static const IconData compass = IconData(0xe1c8, fontFamily: _regular);

  /// Phosphor `bed`.
  static const IconData sleep = IconData(0xe0cc, fontFamily: _regular);

  // Wirds.
  /// Phosphor `sun-horizon`.
  static const IconData morning = IconData(0xe5b6, fontFamily: _regular);

  /// Phosphor `moon-stars`.
  static const IconData evening = IconData(0xe58e, fontFamily: _regular);

  /// Phosphor `alarm`.
  static const IconData waking = IconData(0xe006, fontFamily: _regular);

  /// Phosphor `mosque`.
  static const IconData mosque = IconData(0xecee, fontFamily: _regular);

  // Chapters.
  /// Phosphor `medal`.
  static const IconData best = IconData(0xe320, fontFamily: _regular);

  /// Phosphor `door-open`.
  static const IconData places = IconData(0xe7e6, fontFamily: _regular);

  /// Phosphor `megaphone-simple`.
  static const IconData adhan = IconData(0xe642, fontFamily: _regular);

  /// Phosphor `star-and-crescent`.
  static const IconData prayer = IconData(0xecf4, fontFamily: _regular);

  /// Phosphor `fork-knife`.
  static const IconData food = IconData(0xe262, fontFamily: _regular);

  /// Phosphor `airplane-tilt`.
  static const IconData travel = IconData(0xe5d6, fontFamily: _regular);

  /// Phosphor `compass`.
  static const IconData hajj = IconData(0xe1c8, fontFamily: _regular);

  /// Phosphor `cloud-rain`.
  static const IconData nature = IconData(0xe1b4, fontFamily: _regular);

  /// Phosphor `lifebuoy`.
  static const IconData distress = IconData(0xe63a, fontFamily: _regular);

  /// Phosphor `heartbeat`.
  static const IconData illness = IconData(0xe2ac, fontFamily: _regular);

  /// Phosphor `tree`.
  static const IconData funeral = IconData(0xe6da, fontFamily: _regular);

  /// Phosphor `house-line`.
  static const IconData life = IconData(0xe2c4, fontFamily: _regular);

  /// Phosphor `hand-heart`.
  static const IconData duas = IconData(0xe810, fontFamily: _regular);

  /// Phosphor `book-open-text`.
  static const IconData quranDuas = IconData(0xe8f2, fontFamily: _regular);

  /// Phosphor `drop`.
  static const IconData istighfar = IconData(0xe210, fontFamily: _regular);

  /// Phosphor `infinity`.
  static const IconData dhikr = IconData(0xe634, fontFamily: _regular);

  /// Phosphor `quotes`.
  static const IconData hadiths = IconData(0xe660, fontFamily: _regular);

  /// One icon for each wird, the same on every screen.
  static IconData wird(WirdKind kind) => switch (kind) {
    WirdKind.morning => morning,
    WirdKind.evening => evening,
    WirdKind.sleep => sleep,
    WirdKind.waking => waking,
    WirdKind.afterPrayer => mosque,
  };

  /// The drawn icon of a chapter that has one, in place of [chapter].
  static Widget? chapterGlyph(Chapter chapter) =>
      chapter == Chapter.duas ? const DuaGlyph() : null;

  /// One icon for each chapter.
  static IconData chapter(Chapter chapter) => switch (chapter) {
    Chapter.best => best,
    Chapter.places => places,
    Chapter.adhan => adhan,
    Chapter.prayer => prayer,
    Chapter.food => food,
    Chapter.travel => travel,
    Chapter.hajj => hajj,
    Chapter.nature => nature,
    Chapter.distress => distress,
    Chapter.illness => illness,
    Chapter.funeral => funeral,
    Chapter.life => life,
    Chapter.duas => duas,
    Chapter.quranDuas => quranDuas,
    Chapter.istighfar => istighfar,
    Chapter.dhikr => dhikr,
    Chapter.hadiths => hadiths,
  };

  /// Phosphor `envelope-simple`.
  static const IconData note = IconData(0xe218, fontFamily: _regular);

  // The prayer tab, the saved adhkar and the qibla.
  /// Phosphor `clock`.
  static const IconData prayerTab = IconData(0xe19a, fontFamily: _regular);

  /// Phosphor `clock` (fill).
  static const IconData prayerTabFill = IconData(0xe19a, fontFamily: _fill);

  /// Phosphor `bookmark-simple`.
  static const IconData saved = IconData(0xe0ea, fontFamily: _regular);

  /// Phosphor `bookmark-simple` (fill).
  static const IconData savedFill = IconData(0xe0ea, fontFamily: _fill);

  /// Phosphor `arrow-clockwise`. Never mirrored: it shows a turn of the body.
  static const IconData turnRight = IconData(0xe036, fontFamily: _regular);

  /// Phosphor `arrow-counter-clockwise`.
  static const IconData turnLeft = IconData(0xe038, fontFamily: _regular);
}
