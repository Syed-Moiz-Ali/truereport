import 'dart:convert';

import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:l10n/ui_strings.dart';

final technicianNotificationsProvider = FutureProvider.autoDispose((ref) async {
  final data = await ref
      .watch(apiClientProvider)
      .getDynamic('/api/v1/technician/notifications');
  if (data is! List) throw const FormatException('Expected notification list');
  return data.map((row) => Map<String, dynamic>.from(row as Map)).toList();
});

class NotificationInboxPage extends ConsumerWidget {
  const NotificationInboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t(TechnicianKeys.jobsNotificationsTitle))),
      body: ref
          .watch(technicianNotificationsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: TextButton(
                onPressed: () =>
                    ref.invalidate(technicianNotificationsProvider),
                child: Text(t(TechnicianKeys.retryAction)),
              ),
            ),
            data: (rows) => rows.isEmpty
                ? Center(child: Text(t(TechnicianKeys.jobsNotificationsEmpty)))
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(technicianNotificationsProvider);
                      try {
                        await ref.read(technicianNotificationsProvider.future);
                      } catch (_) {
                        /* Async error is rendered by the provider state. */
                      }
                    },
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        Map<String, dynamic> payload = const {};
                        try {
                          final decoded = jsonDecode(
                            row['payloadJson']?.toString() ?? '{}',
                          );
                          if (decoded is Map) {
                            payload = Map<String, dynamic>.from(decoded);
                          }
                        } on FormatException {
                          /* Historical malformed payload: retain the event title. */
                        }
                        final type = row['type'] as String;
                        final translated = t.raw('notification.$type');
                        final created = DateTime.tryParse(
                          row['createdAt'] as String,
                        );
                        final time = created == null
                            ? ''
                            : '${DateFormat.yMMMd().add_Hm().format(created.toUtc().add(const Duration(hours: 4)))} GST';
                        return ListTile(
                          leading: Icon(
                            row['readAt'] == null
                                ? Icons.mark_email_unread_outlined
                                : Icons.mark_email_read_outlined,
                          ),
                          title: Text(
                            translated.isEmpty
                                ? type.replaceAll('_', ' ')
                                : translated,
                          ),
                          subtitle: Text(
                            [payload['reference'], payload['reason'], time]
                                .whereType<String>()
                                .where((x) => x.isNotEmpty)
                                .join('\n'),
                          ),
                          trailing: row['readAt'] != null
                              ? null
                              : IconButton(
                                  tooltip: t(
                                    TechnicianKeys.jobsNotificationsMarkRead,
                                  ),
                                  icon: const Icon(Icons.done),
                                  onPressed: () async {
                                    try {
                                      await ref
                                          .read(apiClientProvider)
                                          .postDynamic(
                                            '/api/v1/technician/notifications/${row['id']}/read',
                                            body: const {},
                                          );
                                      ref.invalidate(
                                        technicianNotificationsProvider,
                                      );
                                    } catch (_) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              t(TechnicianKeys.genericError),
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                ),
                        );
                      },
                    ),
                  ),
          ),
    );
  }
}
