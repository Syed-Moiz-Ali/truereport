import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/settings/support/support_config.dart';

/// The text copied by "Copy diagnostics" on the support card.
///
/// Only what support needs to identify the build and the tenant: the build
/// stamp, the active locale and the active organisation/branch names. It
/// deliberately carries no session token, no user name or email, and no other
/// personal data - the card is a clipboard leak if it ever does.
String supportDiagnosticsText({
  required UiStrings t,
  required String locale,
  required String organisationName,
  required String branchName,
}) {
  final organisation = organisationName.trim();
  final branch = branchName.trim();
  return <String>[
    t(WorkshopAdminKeys.templatesVersionTitle, <String, Object?>{
      'version': appVersion,
    }),
    '${t(WorkshopAdminKeys.settingsLanguage)}: $locale',
    if (organisation.isNotEmpty)
      '${t(WorkshopAdminKeys.settingsWorkshop)}: $organisation',
    if (branch.isNotEmpty) '${t(WorkshopAdminKeys.wsBranch)}: $branch',
  ].join('\n');
}

/// `mailto:` URI for the configured support mailbox.
Uri supportMailtoUri() => Uri(scheme: 'mailto', path: supportEmail);
