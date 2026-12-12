import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lifecycle commands define job, review and publication transitions.
/// The historical transition graph remains readable but is not an editable workflow.
final workflowEditingEnabledProvider = Provider<bool>((ref) => false);
