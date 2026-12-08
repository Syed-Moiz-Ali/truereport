import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Pops back to the previous route if possible, or falls back to `/workshop/jobs`
/// when `/workshop/jobs/:id` was opened cold with no navigation history.
void backToJobs(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (Navigator.of(context).canPop()) {
    Navigator.of(context).pop();
    return;
  }
  if (router != null) {
    router.go('/workshop/jobs');
  }
}
