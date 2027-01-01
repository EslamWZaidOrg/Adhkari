/// Which system the app runs on. Read through the Flutter value, so that tests
/// can try the iPhone side with `debugDefaultTargetPlatformOverride`.
library;

import 'package:flutter/foundation.dart';

bool get isIOS => defaultTargetPlatform == TargetPlatform.iOS;
