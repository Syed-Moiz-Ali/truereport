import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/secret_once_sheet.dart';

/// Shows the raw API key exactly once, right after creation.
///
/// The server never returns it again (reads are prefix-only), so the sheet is
/// the only chance to copy it.
Future<void> showApiKeySecretSheet(
  BuildContext context,
  CreatedOrgApiKey created,
) {
  return showSecretOnceSheet(
    context,
    keyPrefix: 'api-key-secret',
    name: created.apiKey.name,
    secret: created.secret,
    valueLabel: WorkshopAdminKeys.temporaryPassword,
  );
}
