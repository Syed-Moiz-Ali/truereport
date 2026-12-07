import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:technician_app/src/features/inspection/assessment_screen.dart';

/// Transparent modal route page for `/jobs/:id/items/:itemCode`.
///
/// Renders [TechnicianItemPage] as a 90% [PitDecisionSheet] over the dimmed
/// job board from the previous route. On a cold deep link where popping is not
/// possible, closing navigates back to `/jobs/:id`.
class ItemSheetPage extends StatelessWidget {
  const ItemSheetPage({
    required this.jobId,
    required this.itemCode,
    super.key,
  });

  final String jobId;
  final String itemCode;

  void _close(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/jobs/${Uri.encodeComponent(jobId)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return TechnicianItemPage(
      jobId: jobId,
      itemCode: itemCode,
      onClose: () => _close(context),
    );
  }
}
