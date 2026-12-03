import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/profile/notification_inbox_page.dart';

void main() {
  testWidgets('Inbox shows recipient event, feedback and read action', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          technicianNotificationsProvider.overrideWith(
            (ref) async => [
              {
                'id': 'n1',
                'type': 'JOB_REJECTED',
                'readAt': null,
                'createdAt': '2026-12-03T05:00:00Z',
                'payloadJson':
                    '{"reference":"QA-ONLY","reason":"Confirm oil reading"}',
              },
            ],
          ),
        ],
        child: MaterialApp(
          home: UiStringsScope(
            strings: UiStrings.fromMessages({
              'jobsNotificationsTitle': 'Notification center',
              'jobsNotificationsMarkRead': 'Mark as read',
              'notification.JOB_REJECTED': 'Changes requested',
            }),
            child: const NotificationInboxPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Changes requested'), findsOneWidget);
    expect(find.textContaining('Confirm oil reading'), findsOneWidget);
    expect(find.byTooltip('Mark as read'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
