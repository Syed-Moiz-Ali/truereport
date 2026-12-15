/// Public entry point for the L1 generated localizations.
///
/// Apps (from L2 on) import this file — never `src/generated/` directly,
/// which would trip the `implementation_imports` lint under
/// `--fatal-infos`. Each namespace class bundles its own delegate; an app
/// composes `CommonLocalizations.delegate` + its own namespace delegate
/// (plus the Global delegates — do not spread two classes'
/// `localizationsDelegates` lists, which would duplicate the Globals).
library;

export 'src/generated/common_localizations.dart';
export 'src/generated/platform_bridge.dart';
export 'src/generated/platform_admin_localizations.dart';
export 'src/generated/technician_localizations.dart';
export 'src/generated/workshop_admin_localizations.dart';
