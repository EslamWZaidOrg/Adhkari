/// Address for "report a mistake". Set at build time with
/// --dart-define=SUPPORT_EMAIL=... so that it is not stored in the repository.
const supportEmail = String.fromEnvironment('SUPPORT_EMAIL');

/// Keep in sync with "version" in pubspec.yaml (checked by a test).
const appVersion = '1.10.0';
