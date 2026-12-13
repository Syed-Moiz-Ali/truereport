import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/settings/workshop_settings_page.dart';
import 'package:workshop_admin_app/src/models.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> _en = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'jobsNotificationsTab': 'Notifications',
  'settingsSubtitle': 'Account, language, and session',
  'settingsWorkshop': 'Workshop',
  'settingsAccount': 'Account',
  'settingsLanguage': 'Language',
  'settingsSession': 'Session',
  'delivery': 'Delivery',
  'channelEmail': 'Email',
  'channelSms': 'SMS',
  'channelWhatsapp': 'WhatsApp',
  'deliveryEnabled': 'Enabled',
  'deliveryDisabled': 'Not configured',
  'deliveryRestricted': 'Restricted to {count} approved recipients',
  'deliveryLastOutcome': 'Last delivery: {status} · {channel} · {time}',
  'deliveryStatusQueued': 'Queued',
  'deliveryStatusSent': 'Sent',
  'deliveryStatusDelivered': 'Delivered',
  'deliveryStatusFailed': 'Failed',
  'deliveryStatusRetryPending': 'Retry pending',
  'deliveryStatusDeadLetter': 'Dead letter',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'settingsSignOutBody': 'Sign out of this device.',
  'settingsSignOutConfirm': 'Sign out of your account?',
  'cancel': 'Cancel',
  'save': 'Save',
  'roleWorkshopAdmin': 'Workshop Admin',
  'workshopAdminTitle': 'Workshop Admin',
  'changePassword': 'Change password',
  'changePasswordSubtitle': 'Other sessions are revoked after updating.',
  'currentPassword': 'Current password',
  'newPassword': 'New password',
  'confirmPasswordLabel': 'Confirm password',
  'confirmPasswordHint': 'Re-enter new password',
  'showPassword': 'Show password',
  'hidePassword': 'Hide password',
  'requiredField': 'Required',
  'staffPasswordTooShort': 'At least 12 characters',
  'staffPasswordTooLong': 'Too long',
  'staffPasswordNeedUpper': 'Needs uppercase',
  'staffPasswordNeedLower': 'Needs lowercase',
  'staffPasswordNeedDigit': 'Needs digit',
  'staffPasswordNeedSymbol': 'Needs symbol',
  'staffPasswordMismatch': 'Passwords do not match',
  'staffPasswordStrengthWeak': 'Weak',
  'staffPasswordStrengthFair': 'Fair',
  'staffPasswordStrengthStrong': 'Strong',
};

const Map<String, String> _ar = <String, String>{
  'dashboardTab': 'نظرة عامة',
  'jobsTab': 'المهام',
  'staffTab': 'الموظفون',
  'templatesTab': 'القوالب',
  'settings': 'الإعدادات',
  'signOut': 'تسجيل الخروج',
  'navMain': 'التنقل الرئيسي',
  'jobsNotificationsTab': 'الإشعارات',
  'settingsSubtitle': 'الحساب واللغة والجلسة',
  'settingsWorkshop': 'الورشة',
  'settingsAccount': 'الحساب',
  'settingsLanguage': 'اللغة',
  'settingsSession': 'الجلسة',
  'settingsSignOutBody': 'تسجيل الخروج من هذا الجهاز.',
  'settingsSignOutConfirm': 'هل تريد تسجيل الخروج من حسابك؟',
  'cancel': 'إلغاء',
  'save': 'حفظ',
  'roleWorkshopAdmin': 'مدير الورشة',
  'workshopAdminTitle': 'مدير الورشة',
  'changePassword': 'تغيير كلمة المرور',
  'changePasswordSubtitle': 'سيتم إنهاء الجلسات الأخرى بعد التحديث.',
  'currentPassword': 'كلمة المرور الحالية',
  'newPassword': 'كلمة المرور الجديدة',
  'confirmPasswordLabel': 'تأكيد كلمة المرور',
  'confirmPasswordHint': 'أعد إدخال كلمة المرور',
  'showPassword': 'إظهار',
  'hidePassword': 'إخفاء',
  'requiredField': 'مطلوب',
  'staffPasswordTooShort': '١٢ حرفاً على الأقل',
  'staffPasswordTooLong': 'طويلة جداً',
  'staffPasswordNeedUpper': 'حرف كبير',
  'staffPasswordNeedLower': 'حرف صغير',
  'staffPasswordNeedDigit': 'رقم',
  'staffPasswordNeedSymbol': 'رمز',
  'staffPasswordMismatch': 'كلمتا المرور غير متطابقتين',
  'staffPasswordStrengthWeak': 'ضعيفة',
  'staffPasswordStrengthFair': 'متوسطة',
  'staffPasswordStrengthStrong': 'قوية',
};

/// Now-relative fixture time (1d12h ago sits mid-bucket, so the rendered
/// "{count}d ago" is stable on any run date — see the RELEASE.1 guard).
String _isoAgo(Duration ago) =>
    DateTime.now().toUtc().subtract(ago).toIso8601String();

Widget _shell(Widget child) => WorkshopAdminShell(
  location: '/workshop/settings',
  child: child,
);

void main() {
  testWidgets('settings_delivery_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: workshopOverrides(
        deliveryReadinessOverride: deliveryReadinessProvider.overrideWith(
          (_) async => DeliveryReadiness(
            emailEnabled: true,
            smsEnabled: false,
            whatsappEnabled: true,
            allowlistEnforced: true,
            emailRecipientCount: 2,
            phoneRecipientCount: 1,
            lastOutcome: DeliveryLastOutcome(
              status: 'SENT',
              channel: 'EMAIL',
              createdAt: _isoAgo(const Duration(days: 1, hours: 12)),
            ),
          ),
        ),
      ),
      messages: _en,
      child: _shell(const WorkshopSettingsPage()),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pumpAndSettle();
    await expectShot(tester, 'goldens/settings_delivery_1440.png');
  });

  testWidgets('settings_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: workshopOverrides(),
      messages: _en,
      child: _shell(const WorkshopSettingsPage()),
    );
    await expectShot(tester, 'goldens/settings_390.png');
  });

  testWidgets('settings_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: workshopOverrides(activeLanguage: 'ar'),
      messages: _ar,
      child: _shell(const WorkshopSettingsPage()),
    );
    await expectShot(tester, 'goldens/settings_390_rtl.png');
  });

  testWidgets('settings_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: workshopOverrides(),
      messages: _en,
      child: _shell(const WorkshopSettingsPage()),
    );
    await expectShot(tester, 'goldens/settings_390_200.png');
  });

  testWidgets('settings_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: workshopOverrides(),
      messages: _en,
      child: _shell(const WorkshopSettingsPage()),
    );
    await expectShot(tester, 'goldens/settings_768.png');
  });

  testWidgets('settings_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      overrides: workshopOverrides(),
      messages: _en,
      child: _shell(const WorkshopSettingsPage()),
    );
    await expectShot(tester, 'goldens/settings_1024.png');
  });

  testWidgets('settings_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: workshopOverrides(),
      messages: _en,
      child: _shell(const WorkshopSettingsPage()),
    );
    await expectShot(tester, 'goldens/settings_1440.png');
  });

  testWidgets('settings_password_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      overrides: workshopOverrides(),
      messages: _en,
      child: _shell(const WorkshopSettingsPage()),
    );
    await tester.ensureVisible(find.byKey(const Key('settings-password-save')));
    await tester.tap(find.byKey(const Key('settings-password-save')));
    await tester.pumpAndSettle();
    await expectShot(tester, 'goldens/settings_password_error.png');
  });

  testWidgets('settings_signout_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: workshopOverrides(),
      messages: _en,
      child: _shell(const WorkshopSettingsPage()),
    );
    await tester.drag(
      find.byKey(const Key('settings-screen')),
      const Offset(0, -800),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('settings-sign-out')));
    await tester.tap(find.byKey(const Key('settings-sign-out')));
    await tester.pumpAndSettle();
    await expectShot(tester, 'goldens/settings_signout_sheet.png');
  });
}
