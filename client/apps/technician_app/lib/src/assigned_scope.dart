import 'package:domain/domain.dart';

/// The technician's active assignment (2026-12-16 founder decision:
/// management controls organisation/branch assignment; technicians never
/// switch). The server resolves the active branch, so these helpers only
/// read the served session and never offer a selection.
Membership? assignedMembership(Session? session) {
  if (session == null || session.memberships.isEmpty) {
    return null;
  }
  final activeId = session.workshopId;
  for (final membership in session.memberships) {
    if (membership.workshopId == activeId) {
      return membership;
    }
  }
  return session.memberships.first;
}

/// Read-only assigned workshop name (empty when the session has none).
String assignedWorkshopName(Session? session) {
  return assignedMembership(session)?.workshopName.trim() ?? '';
}
