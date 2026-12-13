import 'package:core/core.dart';
import 'package:l10n/l10n.dart';

/// Maps account API failures to the copy the platform administrator sees.
///
/// Lives in its own `*error*` file so the taxonomy gate does not confuse an
/// HTTP failure code with a lifecycle status.
String staffErrorMessage(UiStrings strings, Object error) {
  if (error is AppFailure) {
    switch (error.code) {
      case 'EMAIL_EXISTS':
        return strings(PlatformAdminKeys.errorEmailExists);
      case 'ROLE_NOT_PERMITTED':
        return strings(PlatformAdminKeys.errorRoleNotPermitted);
      case 'LAST_PLATFORM_ADMIN':
        return strings(PlatformAdminKeys.errorLastPlatformAdmin);
      case 'PASSWORD_POLICY_VIOLATION':
        return strings(PlatformAdminKeys.validationPasswordPolicy);
    }
  }
  return strings(CommonKeys.stateError);
}
