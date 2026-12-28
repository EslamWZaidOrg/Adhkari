/// When the welcome card may appear. Pure, so that it can be tested.
library;

import 'package:adhkari/core/settings.dart';

/// Coming back after this long counts as opening the app again.
const reopenAfter = Duration(minutes: 30);

bool shouldShowWelcome({
  required WelcomeMode mode,
  required bool onboarded,
  required bool openedFromLink,
  required bool homeOnTop,
  required String today,
  String? lastShownDay,
}) =>
    onboarded &&
    !openedFromLink &&
    homeOnTop &&
    switch (mode) {
      WelcomeMode.always => true,
      WelcomeMode.daily => lastShownDay != today,
      WelcomeMode.off => false,
    };
