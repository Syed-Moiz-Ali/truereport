/// Compile-time support contact configuration (M7-07).
///
/// The workshop app has no runtime environment: these are `--dart-define`
/// values with the documented placeholders as defaults, so a release build
/// overrides them without a code change:
///
///   flutter build web --dart-define=SUPPORT_EMAIL=support@truereport.example
///
/// Q98 (the real support mailbox and published response target) and Q97 (the
/// apex domain) are founder decisions; the placeholders stay until they land.
library;

/// Support mailbox used by the in-app contact card.
const String supportEmail = String.fromEnvironment(
  'SUPPORT_EMAIL',
  defaultValue: 'support@your-domain.com',
);

/// Public help centre (the marketing site, M7-06).
const String supportHelpCentreUrl = String.fromEnvironment(
  'HELP_CENTRE_URL',
  defaultValue: 'https://your-domain.com/help.html',
);

/// Build stamp shown in diagnostics.
///
/// `dev` marks a local build; release builds pass the pubspec version with
/// `--dart-define=APP_VERSION=<version>+<build>`.
const String appVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: 'dev',
);
